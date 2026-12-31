# Builds the game model and textures from "KV-1 Tank.blend" into addon\.
#   powershell -ExecutionPolicy Bypass -File tools\build.ps1 [-Stage model|textures]
# The two stages are independent, so by default they run at the same time.
# Intermediate files go to a temporary folder. Nothing is written to the Garry's Mod folder.
param(
    [ValidateSet("all", "model", "textures")][string]$Stage = "all",
    [string]$SteamCommon = "C:\Program Files (x86)\Steam\steamapps\common",
    [string]$BuildDir = (Join-Path $env:TEMP "kv128_build")
)
$ErrorActionPreference = "Stop"

$project = Split-Path $PSScriptRoot -Parent
$addon = Join-Path $project "addon"
$blender = Join-Path $SteamCommon "Blender\blender.exe"
$gmodBin = Join-Path $SteamCommon "GarrysMod\bin"
$game = Join-Path $BuildDir "game"
$textures = "kv128_tank", "kv128_tank_normal", "kv128_track", "kv128_track_normal"

# Starts a program without waiting for it, so several can run at the same time. Its output goes to a log file.
function Start-Tool([string]$Exe, [string[]]$Arguments, [string]$Log) {
    $quoted = $Arguments | ForEach-Object { if ($_ -match '\s') { "`"$_`"" } else { $_ } }
    $process = Start-Process $Exe -ArgumentList $quoted -NoNewWindow -PassThru -RedirectStandardOutput $Log -RedirectStandardError "$Log.err"
    $null = $process.Handle # keeps ExitCode readable after the process ends
    [pscustomobject]@{ Name = Split-Path $Exe -Leaf; Process = $process; Log = $Log }
}

# Waits for programs from Start-Tool and stops the build if one of them has failed.
function Wait-Tool($Tools) {
    foreach ($tool in $Tools) {
        $tool.Process.WaitForExit()
        if ($tool.Process.ExitCode -ne 0) { throw "$($tool.Name) failed, see $($tool.Log)" }
    }
}

# Lets a model stop walking players and NPCs only. The QC language has no word for that, so the contents
# flags are changed in the compiled file: once for the model and once for its single bone.
function Set-ClipContents([string]$Path) {
    $playerAndMonsterClip = 0x30000
    $bytes = [IO.File]::ReadAllBytes($Path)
    $firstBone = [BitConverter]::ToInt32($bytes, 160)
    foreach ($offset in 332, ($firstBone + 180)) {
        if ([BitConverter]::ToInt32($bytes, $offset) -ne 1) { throw "Unexpected layout of $Path" }
        [BitConverter]::GetBytes($playerAndMonsterClip).CopyTo($bytes, $offset)
    }
    [IO.File]::WriteAllBytes($Path, $bytes)
}

# --- Build ----------------------------------------------------------------------------------------

$stages = if ($Stage -eq "all") { "model", "textures" } else { , $Stage }

# Stand-in game folder, so the compilers do not write into the real one.
$materialSource = Join-Path $game "materialsrc\models\kv128"
New-Item -ItemType Directory -Force $materialSource, (Join-Path $game "materials\models\kv128") | Out-Null
'"GameInfo" { game "kv128 build" type multiplayer_only FileSystem { SteamAppId 4000 SearchPaths { game+mod+mod_write+default_write_path |gameinfo_path|. } } }' |
    Set-Content (Join-Path $game "gameinfo.txt") -Encoding ascii

Write-Host "Exporting from Blender: $stages"
Wait-Tool @(foreach ($name in $stages) {
    Start-Tool $blender @("-b", "--disable-autoexec", "--python-exit-code", "1", (Join-Path $project "KV-1 Tank.blend"),
        "-P", (Join-Path $PSScriptRoot "export_model.py"), "--", $BuildDir, $addon, $name) (Join-Path $BuildDir "blender_$name.log")
})

Write-Host "Compiling"
Wait-Tool @(
    if ($stages -contains "model") {
        foreach ($name in "kv128_tank", "kv128_cage") {
            Start-Tool (Join-Path $gmodBin "studiomdl.exe") @("-nop4", "-game", $game, (Join-Path $BuildDir "$name.qc")) (Join-Path $BuildDir "studiomdl_$name.log")
        }
    }
    if ($stages -contains "textures") {
        foreach ($name in $textures) {
            Copy-Item (Join-Path $BuildDir "$name.tga") $materialSource
            $options = if ($name -like "*_normal") { "normal 1" } else { "" }
            Set-Content (Join-Path $materialSource "$name.txt") $options -Encoding ascii
            Start-Tool (Join-Path $gmodBin "vtex.exe") @("-nopause", "-nop4", "-game", $game, (Join-Path $materialSource "$name.tga")) (Join-Path $BuildDir "vtex_$name.log")
        }
    }
)

# Copy the results into the addon
$models = New-Item -ItemType Directory -Force (Join-Path $addon "models\kv128")
$materials = New-Item -ItemType Directory -Force (Join-Path $addon "materials\models\kv128")
if ($stages -contains "model") {
    Set-ClipContents (Join-Path $game "models\kv128\kv128_cage.mdl")
    # Garry's Mod only reads the DirectX 9 strip file.
    Get-ChildItem (Join-Path $game "models\kv128\*") | Where-Object Name -NotMatch '\.(sw|dx80)\.vtx$' |
        Copy-Item -Destination $models -Force
}
if ($stages -contains "textures") {
    Copy-Item (Join-Path $game "materials\models\kv128\*.vtf") $materials -Force
}
Get-ChildItem $models, $materials | Select-Object Name, Length
