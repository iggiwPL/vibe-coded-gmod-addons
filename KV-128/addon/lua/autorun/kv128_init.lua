--[[ Entry point: loads the modules in lua/kv128/. Entities and effects are loaded by the game itself.

	Everything shared between files lives in the global KV128 table. Prefixes of the modules:
		sh_  both sides       sv_  server only       cl_  client only

	Where to look for what:
		Balance, handling, crew stations   kv128/sh_config.lua
		Armour and guns of other vehicles  kv128/sv_vehicle_data.lua
		The tank itself                    entities/kv128_tank/   (driving, seats, guns, damage, animation)
		Flight and hit of a 128 mm shell   entities/kv128_shell/
		Muzzle flash, impacts, explosions  effects/, made of the particles in kv128/cl_particles.lua

	What happens when the gun is fired:
		1. sv_weapons.lua (tank) aims at the point the player looks at and creates a kv128_shell.
		2. The shell flies along KV128.GetShellPosition, which the clients use to draw it.
		3. On a hit sv_armor.lua finds the plate and sv_penetration.lua decides between
		   "pierced", "bounced" and "stopped".
		4. The shell deals the damage and tells the clients to show the impact.
]]
KV128 = KV128 or {}

local ROOT = "kv128/"

-- Order matters: later files use what earlier ones define.
local SHARED_FILES = { "sh_geometry", "sh_config", "sh_sounds", "sh_crew", "sh_kinematics", "sh_ballistics", "sh_spawning" }
local SERVER_FILES = { "sv_crew", "sv_vehicle_data", "sv_armor", "sv_penetration", "sv_lvs", "sv_incoming", "sv_push", "sv_cage" }
local CLIENT_FILES = { "cl_particles", "cl_blasts", "cl_tracers", "cl_input", "cl_camera", "cl_hud_style", "cl_hud_reticle", "cl_hud", "cl_tracks" }

--- Calls back with the path of every named module, in the order of the list.
local function forEachPath(names, callback)
	for _, name in ipairs(names) do callback(ROOT .. name .. ".lua") end
end

-- Clients can only include what the server has marked for download.
if SERVER then
	forEachPath(SHARED_FILES, AddCSLuaFile)
	forEachPath(CLIENT_FILES, AddCSLuaFile)
end

forEachPath(SHARED_FILES, include)
forEachPath(SERVER and SERVER_FILES or CLIENT_FILES, include)
