# KV-128: KV-1 tank with a 128 mm gun, a Garry's Mod addon

Project documentation and context for Claude. As of 2027-01-01.

## Goal and status

A fictional tank: a KV-1 with a long 128 mm barrel modelled on the German 12.8 cm K 44. A working, standalone Garry's Mod addon.

- **Done:** Blender model, game model with animations and collision, VTF textures, sounds, Lua code, three shell types, icon.
- **Not done:** testing on a dedicated server and with a second live player.
- The directory is not a git repository.

## Rules for working with the user

- Talk to the user in Polish. This file, names in Blender and in code, and code comments are in English.
- **The user's requirements for the addon:**
  - independent of LVS, simfphys and other bases; their controls may only serve as inspiration;
  - everything we bundle (e.g. sounds) must be public domain / CC0;
  - readable code that follows good practice;
  - no conflicts with other addons and no errors;
  - every significant change must be described in this file.
- **HUD in English only**, whatever the game language (the user's wish); the texts are written directly in `cl_hud.lua` and `sh_config.lua`. The look was refreshed at the user's request on 2026-12-29. Shell names are German with the type in brackets.
- **No `kv128_*` console commands or variables** and no settings panel (the user's wish: the vehicle must not be modifiable). Balance is only in `sh_config.lua`. The tank is on the Vehicles tab, not under Entities.
- Decisions about the look: grey metal, wooden MG42 stock, side skirts on the hull only, a mesh cage on the turret along the full length of the sides and at the rear.
- Change only what the user asks for. Make a copy before any larger change to `KV-1 Tank.blend`, and once the change is accepted ask whether to delete the copy.

## Files

| Path | Contents |
|---|---|
| `KV-1 Tank.blend` | Source model with the armature and the atlas |
| `baked_texture/` | Baked 4096×4096 PNG atlas, used by the `.blend` and the export |
| `metal_texture/`, `stock_texture/` | Source textures Metal055A and Wood066 (names from ambientCG, CC0 licence) |
| `sound_sources/` | Source recordings of the sounds, CC0 (listed in "Sound sources") |
| `addon/` | **The addon. Only this directory goes into the game** |
| `tools/` | Scripts that build the contents of `addon/` |
| `kv128.gma` | `addon/` packed for the Workshop. Not updated by itself: after a change run `gmad.exe create -folder addon -out kv128.gma` (`gmad.exe` is in `GarrysMod\bin`) |
| `description.txt` | Steam Workshop description in Steam's BBCode, at most 8000 characters. Not part of the addon. Keep it in step with controls, shells and tests. It links to the public repository with the code: https://github.com/iggiwPL/vibe-coded-gmod-addons/tree/main/KV-128. The warning at the top (made entirely by AI, vibe coded, with Claude, which also finished the 3D model the user had started) and the joke below it are the user's wish |

The user had the old `KV-1 Tank (...).blend` copies deleted. The version with separate, editable materials also went to the Recycle Bin, so changing the shades means editing the PNGs or recreating the materials.

The addon is on the Steam Workshop (3866111558, published by the user on 2026-12-29), and the game loads it from there. The Workshop copy of 2026-12-31 (17:55) has everything up to the ramming, but not the LVS fixes of 2027-01-01; `addon/` and `kv128.gma` have them. The former `release/kv128/` was only a copy of `addon/` and was deleted with the user's consent. The junction `GarrysMod\garrysmod\addons\kv128` → `addon\` no longer exists, so changes in the project reach the game only through a Workshop update or a new junction. Removing a junction does not remove the project, as long as only the junction itself is removed.

## Building

```powershell
powershell -ExecutionPolicy Bypass -File tools\build.ps1
```

Takes about a minute. `-Stage model` or `-Stage textures` builds only one part. Intermediate files go to `%TEMP%\kv128_build`, nothing is written to the game folder.

| Script | What it does |
|---|---|
| `build.ps1` | Blender → studiomdl and vtex → `addon/models`, `addon/materials` |
| `export_model.py` | SMD, QC, collision, LODs, animations, track texture, `lua/kv128/sh_geometry.lua` |
| `build_sounds.py` | Cuts the sounds out of the recordings in `sound_sources/` and makes the loops |
| `render_icon.py` | Spawn menu icon |

The last two are run with Blender, the command is in the header of each. The `.vmt` files are written by hand.

## Game model

- `models/kv128/kv128_tank.mdl`, front +X, left side +Y, bottom of the tracks at Z = 0. Scale: 1 m = 39.37 units (matches the player character), so 1 Blender unit = 30.28.
- 54 bones with zero rest rotation, 21 pose parameters (the engine limit is 24): `turret_yaw`, `gun_pitch`, `gun_recoil`, `mg42_yaw/pitch`, `hullmg_yaw/pitch`, `wheels_l/r`, `susp_l1`–`susp_r6`.
- Each parameter is a delta sequence with autoplay. An "up" angle is positive, although Source counts the other way round.
- Collision: 4 convex pieces (hull, two tracks, turret). The collision turret is fixed and roughly round, **the barrel has no collision**.
- **The turret cage** has its own collision model, `kv128_cage.mdl`, because it turns with the turret and the physics of the tank cannot. It is one convex piece from cage to cage (the export takes the size from the `KV-1 Turret Cage` collection), with its origin on the turret axis. It only stops walking players and NPCs. For this, `build.ps1` sets the PLAYERCLIP and MONSTERCLIP flags in the finished `.mdl`, because QC has no keyword for it.
- **The vertex total of all LODs must be below 65536** (it is 56826). Above that the game draws no bullet marks on the model.
- In the LODs, armour plates must not be simplified with the Decimate modifier, because it tears the texture. Only small parts disappear, and Decimate applies to the running gear.
- The tracks are a closed band with a scrolling `kv128_track` texture, not separate links. The `KV128Track` material proxy moves it, computed separately for each tank.

## Lua code (`addon/lua`)

Everything shared is in the global `KV128` table. Names of classes, hooks, sounds, effects and network messages have the prefix `kv128_` / `KV128.`.

| File | Role |
|---|---|
| `autorun/kv128_init.lua` | Loads the modules in a fixed order |
| `kv128/sh_config.lua` | **Balance, handling, crew stations** |
| `kv128/sh_geometry.lua` | Generated by the export, do not edit by hand |
| `kv128/sh_crew.lua` | Who sits in which seat |
| `kv128/sh_kinematics.lua` | Gun positions and aiming angles, without the model bones |
| `kv128/sh_ballistics.lua` | Shell trajectory, aiming ray |
| `kv128/sh_sounds.lua` | Sound definitions |
| `kv128/sh_spawning.lua` | Vehicles tab, orientation after spawning, duplicator copies |
| `kv128/sv_crew.lua` | Entering, leaving, key actions, crew protection |
| `kv128/sv_vehicle_data.lua` | **Tables of armour and guns of simfphys vehicles (mm)**; a new tank is added here |
| `kv128/sv_armor.lua` | Recognising the vehicle and the plate that was hit |
| `kv128/sv_penetration.lua` | Penetration, ricochet, amount of damage |
| `kv128/sv_lvs.lua` | Damage of our shells and explosions to LVS vehicles |
| `kv128/sv_incoming.lua` | simfphys and LVS shells hitting the KV-128 |
| `kv128/sv_push.lua` | Moves people out of solid parts; used by the cage and by ramming |
| `kv128/sv_cage.lua` | Adds the cage to the tank and the wreck |
| `kv128/cl_hud.lua` | HUD: status panel, key hints |
| `kv128/cl_hud_reticle.lua` | Crosshair, gun sight, circle at the point of impact |
| `kv128/cl_hud_style.lua` | HUD **colours, fonts** and shapes |
| `kv128/cl_particles.lua` | Single particles: smoke, dust, fire, flash, spark, debris |
| `kv128/cl_blasts.lua` | Groups of particles: thrown-up earth, dust wave, spark shower; **ground colours** |
| `kv128/cl_tracers.lua` | Drawing the tracers of the shell and the machine guns |
| other `kv128/cl_*.lua` | Keys, camera, track proxy |
| `entities/kv128_tank/` | The tank: `sv_drive`, `sv_seats`, `sv_weapons`, `sv_damage`, `sv_targeting` (NPCs attack the crew), `sv_ramming` (running over NPCs), `cl_animation`, `cl_sounds`, `cl_effects` |
| `entities/kv128_shell/` | 128 mm shell: `init` (flight, hits, damage), `cl_init` (tracer, impact message) |
| `entities/kv128_cage.lua` | Invisible collision of the cage: turns with the turret and pushes players away |
| `entities/kv128_wreck.lua` | Burning wreck, disappears after 60 s |
| `effects/kv128_*.lua` | Cannon and machine-gun shot, impact, ricochet, shell smoke trail, tank explosion |

**Comments** (the user's wish, 2026-12-29): every file starts with what it does and where it fits in, every function has a `---` line above it, long files are divided by `-- Section ---` banners. Comments say why and in which units, not what the line does. Keep new code the same way. `kv128_init.lua` holds the overview of the addon.

### How it works

- **Driving:** one physics body. In `PhysicsSimulate` the server traces the ground under 12 wheels and computes the springs and track forces as accelerations, so the mass (20 t) only matters in collisions.
- **Aiming:** mouse angles are treated as world angles, so the camera does not turn with the hull. The camera lies on a ray through `ViewPivot`, so the server does not need to know its distance. The server reads the view direction from the player (`LocalEyeAngles`) and adds the hull's turning speed to the turret speed.
- **Networking:** the server sends the turret and gun angles, the throttle and the shot times. The client computes the movement of wheels, tracks and suspension itself.
- **Machine-gun tracers:** the server computes the hit and sends one `kv128_mg_shot` effect per shot (tank, machine-gun number, hit point). The client works out the muzzle itself from what is visible on screen (`KV128.GetMuzzle(tank, gun, tank.Aim)`), so the flash and the tracer always start at the barrel, also on the move. Every third round is a tracer, counted separately for each machine gun (`TracerEvery`).
- **Seats:** invisible `prop_vehicle_prisoner_pod` entities attached to the tank. The crew is hidden and invulnerable as long as the tank exists, and dies with it.

- **Cage:** shells, aiming, the physgun, tools and vehicles pass through it as before. A player hit by the turning cage is moved outside by the shortest way by `PushPlayersOut` (with `sv_push.lua`), so as not to get stuck. The body ends just below the turret roof, because only the tank itself carries people standing on it.

### NPCs attack the tank

The user's wish, 2026-12-30. Before, only the Hunter Chopper noticed the tank, because the hull hid the crew sitting inside it. `sv_targeting.lua` solves this with two things, and both are needed:

- `EFL_DONTBLOCKLOS` on the tank while anybody is inside: the sight of NPCs passes through the hull. An empty tank blocks it as usual. Side effect: people behind an occupied tank can be seen through it too, but shots still hit the hull.
- Engine health (`SetHealth`) that follows `HullHealth`: soldiers only fire at something in front of their enemy if it has health. `HullHealth` still decides about the tank.

The enemy is the player, not the tank, so friendly NPCs, `notarget` and `ai_ignoreplayers` work as on foot. Armour is unchanged: bullets do nothing, RPGs and other explosions do damage.

Tried and rejected: a tank with `FL_OBJECT` (NPCs do not react), an `npc_bullseye` on the roof (RPGs miss the tank), `ENT:TestCollision` with `EnableCustomCollisions` (see the pitfalls).

### Ramming

The user's wish, 2026-12-31. The engine only hurts an NPC at the moment of impact: at half speed a Combine soldier lost 10 of 50 health and then stood inside the hull. `sv_ramming.lua` checks every tick which NPCs the moving hull is about to touch.

- Damage = speed towards the victim (380 at full speed), again every 0.5 s while the tank keeps pushing; nothing below 30 units/s. Values: `Ramming` in `sh_config.lua`. A tank that brushes past hurts nobody.
- Whoever survives is pushed out of the way, so nobody passes through the tank. `START_GAP` does the same at a standstill; without it somebody standing right at the hull (Antlion Guard) kept the tank from starting.
- Friendly NPCs are hurt too, but important characters (`CLASS_PLAYER_ALLY_VITAL`: Alyx and others) are only pushed, because their death can end the campaign and the game protected them from this before.
- The driver gets the credit, without a driver the tank.
- Left to the engine as before: players, NPCs that are physics objects (manhack, floor turret), and the Strider and aircraft. A Strider stops the tank.

### HUD

- All sizes are multiples of `HUD.GetUnit()` (1/120 of the screen height), so the layout is the same at every resolution.
- **Panel at the bottom:** the tank from above (hull colour = condition, light barrel = cannon, orange = machine gun of the station, grey wedge = view direction), three shells with the selected one highlighted, reloading, hull, speed. Machine gunners have a shorter version.
- The shell type and name in the boxes come from `Shells[].Name`, written as "name (TYPE)".
- **Condition colours:** green, orange from 65%, red from `Armor.CriticalHealth` (the tank then smokes too).
- **The circle** shows where the shot will land and fills up while reloading. The gun sight has triangles like German sights.
- In the tank the player's own health and armour are hidden too, because the crew is invulnerable inside.

### Effects

Rebuilt at the user's request on 2026-12-29: they should be spectacular, close to realism and without dependencies.

- **Only textures built into Garry's Mod** (the `garrysmod` and `hl2` archives, without CS:S and the Episodes). Textures with the `Spritecard` shader are invisible in a Lua emitter, do not use them.
- **Cannon:** fire from the barrel and sideways through the muzzle brake, smoke, dust under the barrel and around the hull, then 3.5 s of smoke from the barrel. APDS sheds pieces of the sabot (`HasSabot`).
- **128 mm shell:** an orange tracer, light on the ground and a smoke trail that disperses after 1.1 s.
- **Impact:** a column of earth and a dust wave in the colour of the ground when hitting the ground, a spark shower when hitting armour. The size is `EffectScale` in `Shells`.
- **Machine guns:** the MG 42 tracer is yellow-orange, that of the DT machine guns green, as in Soviet ammunition (`TracerColor`; colours from general knowledge, not checked in sources). Some tracers ricochet, which is only decoration. The MG 42 ejects cases.
- **Wreck:** a fireball and burning debris, 4 s of a fire jet from the hatch, ammunition going off, 25 s of fire with black smoke, then smouldering.
- **Synchronisation:** in multiplayer, a `util.Effect` sent from the server waits for the interpolation delay (about 0.1 s) and lags behind the shell. That is why the client triggers the cannon flash itself when `LastShotTime` changes and the ricochet when `LaunchTime` changes, the wreck starts the tank explosion, and the impact is sent as the `KV128.ShellImpact` message. The machine guns stayed with `util.Effect`.

### Armour penetration

- **The shells** are in `sh_config.lua` (`Shells`): each has its own speed, calibre, damage and penetration table. Add a new one at the end, because the shell number goes into saved games.
- **Pzgr. 43 (APHE)**, 12.8 cm Pak 44 L/55 gun: 238 mm at 100 m, 228 at 400 m, 215 at 800 m, 182 at 2000 m, vertical plate. Source: wwiitanks.co.uk (calculated with the Krupp formula). Wikipedia, citing Hogg, gives more (230 mm at a 30° angle at 1000 m), but without a complete and consistent table.
- **Sprgr. L/5,0 (HE)** penetrates 10 mm.
- **Pzgr. TS (APDS)**, full name 12,8/8,8 cm Pzgr. TS: an 8.8 cm shell in a discarding sabot (Treibspiegel), about 1230 m/s. 272 mm at 100 m, 238 at 800 m, 191 at 2000 m. **This is an estimate:** the Pzgr. 43 table multiplied by the ratio of the two shells in War Thunder (the game calls it APCBC), because no table from the period was found. It flies faster and penetrates thicker armour, but hardly explodes and needs a margin of 1.6 times to destroy a target with one shot.
- **Plate resistance** = thickness / cos of the impact angle. Above 70° it ricochets: the shell flies on with half the speed and 40% of the penetration. Plates thinner than 1/3 of the shell's calibre do not deflect it (for APDS, 88 mm counts).
- **Penetration** with a margin of at least 1.5 times (`FullDamageRatio`, APDS 1.6) destroys the target with one shot, e.g. an IS-2 from the front (the user's wish). A smaller margin takes 35–100% of full health, no less than 1500 (APDS 1200). **APHE or APDS that does not penetrate** deals no damage. HE then only acts through its blast.
- **simfphys** has no armour thickness. `sv_armor.lua` recognises the tank by its name in the vehicle list. The thicknesses already include the slope of the plates, so for the sides only the horizontal angle counts. An unknown vehicle with `IsArmored` gets the armour of a medium tank (from 7000 health) or a light one. A new tank is one line in `KV128.ArmorProfiles` (`sv_vehicle_data.lua`); the order matters.
- Damage for simfphys is `DMG_DIRECT`, because `DMG_BLAST` is multiplied by 10 there. The shell skips simfphys wheels, because the tanks drive on invisible ones.
- **LVS** checks its own plates, for HE too. It gets `DMG_AIRBOAT` with a force of 100 per 1 mm; the scale comes from their Pak 40 (14500). Details in "LVS vehicles" below.
- **The Hunter Chopper** (`npc_helicopter`) only accepts `DMG_AIRBOAT` and ignores ordinary explosions. We treat it as an unarmoured vehicle: every 128 mm shell shoots it down with one hit, and a close explosion hurts it separately (`BlastHelicopters`). The machine guns do nothing to it, as in HL2.
- A target without armour (`NO_ARMOR`) does not stop a shell at any angle. Previously HE hitting at a sharp angle was "stopped" by sheet metal.
- **The Gunship and the Strider** also die from one direct hit by any 128 mm shell (the user's wish). The engine takes a fixed portion of their health whatever the force, so `ENT:DamageTarget` leaves 1 health point and finishes them off with a normal hit, which gives a normal death and a credited kill. The Strider only counts explosions with `SetMaxDamage` set. A nearby explosion works as before. The Dropship is indestructible and is to stay that way.
- The KV-128 follows the same rules: front 85, side 75, rear 70, top 35 mm.

### LVS vehicles

Fixed 2027-01-01, after the first test with the real LVS. Its own plates and angles still decide whether a shell gets through; `sv_lvs.lua` and `ENT:HitLVS` correct what happens next:

- **One hit with a surplus destroys the vehicle**, as everywhere else. A pierced LVS plate swallows damage in proportion to its own health, so a Tiger used to need four hits. The missing part is added as `DMG_BURN` without force, the only damage LVS does not hold against the plates again. There is no minimum of 1500 or 1200 here, because LVS tanks only have about 1000 to 4000 health. Without a pierced plate a hit takes full health.
- **Separate parts** (wheels, tracks, turret collision) are not parented to the vehicle, so `findVehicle` also follows `GetBase()`. They get the hit themselves, because LVS passes it on and breaks tyres and turrets this way. A shell that only tears through a track with no hull behind it does next to nothing.
- **Explosions count once per vehicle** (`KV128.BlastDamage`, also used when our tank blows up). The engine hurts every part separately and each passes it on, so an HE shell landing next to a Tiger killed it. The parts are made invulnerable (`m_takedamage`) for the moment of the explosion. Everything that is not LVS is hurt exactly as before.
- **HE** no longer ignores the armour on a direct hit: it pierces 10 mm, otherwise only its explosion counts (about 10 to 30% of a tank).
- Howitzer shells, rockets and bombs of LVS are entities of their own (`lvsProjectile`). Their explosions used to take full damage from the KV-128 and now follow the 25% rule.
- The sloped front plate of some tanks bounces our shells off, e.g. the LVS IS-2 (120 mm at about 74 degrees) and Tiger (100 mm at about 79 degrees). Their turrets and the other plates are pierced.
- The AI of LVS only attacks a player whose LVS team is set and different from its own. The team is 0 until the player has sat in an LVS vehicle (`lvs_default_teams`).
- Ramming an LVS vehicle pushes it, but deals no damage.

### KV-128 armour against simfphys and LVS

Rules approved by the user on 2026-12-29:

- A shell penetrates when it has more mm than plate / cos of the angle. Above 70° it always bounces off. Without penetration there is no damage, after penetration it takes as much as it has in its own addon.
- A simfphys or LVS vehicle explosion below 600 damage does nothing, a stronger one takes 25% (`VehicleBlastThreshold`, `VehicleBlastShare`).
- Unchanged: 128 mm shells, RPG, grenades and hand weapons.
- **simfphys** only provides the damage, so we recognise the gun by the vehicle name (`KV128.VehicleGuns`), and unknown ones and secondary weapons by the damage (`PENETRATION_BY_DAMAGE`). Distance does not count. A shell whose blast is greater than its damage is treated as HE (10 mm).
- The millimetres in `KV128.VehicleGuns` come from wwiitanks.co.uk (100 m, vertical plate). The F-34 was calculated from Wikipedia data, the 122 and 152 mm howitzers with the de Marre formula, and the 8.8 cm KwK 43 and post-war tanks are estimates.
- **LVS** gives the penetration as the force of the shell (100 = 1 mm) and reduces it with distance itself. Its main guns take 500 to 4500 damage per hit, so the heaviest howitzers (200 mm of penetration, 4500 damage) destroy the KV-128 with one shot.
- The check is in `ENT:OnTraceAttack`, because only there is the hit plate known. The engine also passes explosions through it, so `GetIncomingPenetration` skips them.

### Controls

| Key | Action |
|---|---|
| E | enter (first free seat) and leave |
| W S A D, space | drive, brake |
| left / right mouse button | 128 mm cannon / coaxial machine gun |
| R | change shell APHE → HE → APDS (requires reloading) |
| Shift | gun sight |
| mouse wheel | camera distance |
| Alt | look around without moving the guns |
| F | headlight |
| 1 2 3 | driver, commander (MG 42), radio operator (hull machine gun) |

### Spawning

Q menu → Vehicles → section "iggiwPL's Fictional Tanks" → "[Fictional] KV-1 Pak 44 (12.8 cm)" (`sh_spawning.lua`, the `Vehicles` list). The user gave both names. The vehicle name is in `KV128.DisplayName` in `sh_config.lua`, and the identical addon title separately in `addon.json`. "KV-128" is the old name, kept as the working name: in classes, files and this document. Do not change the class `kv128_tank`, because saved games and copies would stop working. The label is longer than the icon, so the game crops it and scrolls it with the cursor, and shows the whole name in the tooltip. The tank counts towards the `sbox_maxvehicles` limit, also as a copy. The game places vehicles facing the player, so the `PlayerSpawnedVehicle` hook turns it with the barrel away from the player. `ENT.Spawnable = false` removes it from Entities, so the duplicator has its own function (`pasteTank`), otherwise an ordinary player could not paste a copy. An administrator can still use the game's general command `gm_spawnsent`.

Fixed values: health 4000 (`Armor.Health`), reloading 7 s (`Cannon.ReloadTime`), gun sight sensitivity 0.35 (`cl_camera.lua`).

## Sound sources

All sounds are recordings from Freesound under the **Creative Commons 0** licence (public domain, https://creativecommons.org/publicdomain/zero/1.0/). The licence of each was checked on its page on 2026-12-29. Crediting the authors is not required.

| File in `addon/sound/kv128/` | Recording and author | What it is |
|---|---|---|
| `engine_start`, `engine_idle_loop` | [FORD LTL 9000 engine start and idle](https://freesound.org/s/435656/), YellowJacketStudios | Start and idling of a truck with a diesel engine |
| `engine_stop` | [FORD LTL 9000 back up and engine shutdown](https://freesound.org/s/435667/), YellowJacketStudios | Shutting down the same engine |
| `engine_run_loop` | [tank_engine](https://freesound.org/s/572294/), monosfera | Tank engine under load (type not stated) |
| `tracks_loop` | [tracked vehicle](https://freesound.org/s/121531/), cognito perceptu | Tracked construction machine on the move |
| `turret_loop` | [SFX Electric Actuator Under Load 1](https://freesound.org/s/683806/), mpuffenbarger | Electric actuator under load |
| `cannon_fire` | [Tank Shots](https://freesound.org/s/239135/), qubodup | Tank shots from a US government agency film (type not stated) |
| `explosion` | [Explosion](https://freesound.org/s/182429/), qubodup | Explosion from a US government agency film |
| `mg42_fire` | [M240 Machine Gun Single Shot](https://freesound.org/s/854641/), qubodup | M240 machine gun, US Army film |
| `dt_fire` | [Authentic M60 Firing](https://freesound.org/s/538302/), FranklinRook1984 | M60 machine gun, last shot of a burst |
| `cannon_reload` | [Opening and closing a small metal hatch](https://freesound.org/s/488221/), Irolan | Opening the breech: a metal hatch |
| `cannon_reload` | [Mortar Shell Loading Slide 3](https://freesound.org/s/854481/), qubodup | Inserting the shell: a round in the barrel of an M120 mortar, US Army film |
| `cannon_reload` | [Metal_Hatch_Small_Open_03](https://freesound.org/s/718445/), Rudmer_Rotteveel | Closing the breech: a metal hatch |
| `armor_hit` | [2lb sledge on anvil](https://freesound.org/s/554012/), itinerantmonk108 | Hammer on an anvil |
| `armor_hit` | [Duct impacts](https://freesound.org/s/178835/), j1987 | Blow on a large metal box |
| `switch` | [toggle switch 1](https://freesound.org/s/795663/), TheTechTinkerer | Old switch |

- No genuine CC0 recordings of the MG 42, the DT or the 12.8 cm gun were found, hence the substitutes. The M60 and M240 have a similar calibre.
- **Do not use** "MG42 SFX" (387508) and "M1919" (387692): they are marked CC0, but according to their descriptions they contain sounds from the game Day of Infamy.
- The files in `sound_sources/` are public OGG previews from Freesound (the originals require logging in). The name is the recording number and the author.
- `build_sounds.py` only cuts, filters, evens out the volume and layers the recordings. The ricochet is `armor_hit` played at a higher pitch.

## Pitfalls already encountered

- A trace mask without `CONTENTS_MONSTER` also skips props. That is why the wheels use `MASK_SOLID` and the filter `ENT:GetGroundFilter()`.
- Other addons may return a value from `EntityTakeDamage` and block our hook. That is why crew protection is also in `PlayerShouldTakeDamage`.
- The same happens with `StartCommand`, so aiming does not use that hook.
- The jamming turret (fixed 2026-12-29) had several causes: an aiming point right next to the axis of rotation when something touched the tank above the turret; the hull turning faster than the turret; Alt "held down" after Alt+Tab. A message on the HUD now shows when Alt is locking the guns.
- **Turret standing still after a pause** (fixed 2026-12-29): on the client, `ENT:Think` must call `SetNextClientThink` and return `true` on every call, also while paused (`FrameTime()` = 0). One early `return` and the engine never calls `Think` again. The server then kept turning the turret, but on screen the turret, wheels, sounds and smoke stood still.
- The duplicator copies the Lua fields of an entity, so a copy had the original's seats in `Seats`. `ENT:PostEntityPaste` clears this; new state fields must be added there.
- **Level changes in a campaign (HL2) and loaded saves** (fixed 2026-12-30): the engine keeps the tank, seats, cage, crew, Lua fields and NetworkVars, but not `SetNWInt` values, `DeleteOnRemove` links, timers and the motion controller, and `CurTime()` starts again at zero. `ENT:OnRestore` → `FinishRestore` repairs this; new state with points in time belongs in `ENT:ResetState`. Before the fix the driver had no HUD, camera or gun control on the new map.
- **The crash at a level change is not ours** (found 2026-12-30): "[RDV] Library (v2)" (Workshop 2696785946) marks the player in `ply.RDVReadyForNetworking`, the game carries the mark to the next map, and the library then calls `ply:Kick()`. `kickid` on the only player of a single-player game crashes `engine.dll`. It happens on foot too. The remedy is to disable the library while playing a campaign; "[RDV] NPC Relationship Manager" (2904126839) uses it. A small separate addon that clears the mark was offered to the user, but not made. It does not belong in the tank.
- Killing a Hunter with `DMG_VEHICLE` makes the game spin the vehicle by 180° (its reaction to cars in Episode Two). That is why ramming uses `DMG_CLUB`. `DMG_CRUSH` is refused by Alyx, vortigaunts and the Antlion Guard when it comes from the player.
- `EnableCustomCollisions` on the tank makes every trace of the **client** miss it (aiming, physgun, context menu, prediction), even if `ENT:TestCollision` returns `true`. `EnableCustomCollisions(false)` does not undo it, so compare with a tank that never had it.
- `SetNoDraw` on an entity with collision turns off sending it to the client, and the player then "jumps" at the wall. The cage has an empty `ENT:Draw` instead.
- `EyePos()` outside of rendering returns a wrong point. In `Think` use `KV128.IsNearPlayer()`.
- A standing tank crept down a slope by one step of gravity. The fix is in `ENT:SimulateTracks`.
- The almost flat front of a modern tank (T-72) looked like a roof. The roof only counts for a shot from above or an almost horizontal plate.
- Name patterns catch fragments: "ZIS-30" contains "is3". Exceptions must stand higher in the lists of `sv_vehicle_data.lua`.
- studiomdl rotates the model by 90° by default. `$origin 0 0 0 -90` in the QC cancels this.
- The engine's tracer (`Tracer` in `FireBullets`) starts at the first attachment point of the model, i.e. at the muzzle of the 128 mm cannon, regardless of `Src`. That is why the machine guns have `Tracer = 0` and their own effect.
- `util.IsInWorld` exists only on the server.
- A game window in the background is sometimes limited to about 20 fps. Measure performance with a single running game.
- `EFFECT:Init` runs before the tank moves in the given frame. Read the barrel position in the first `EFFECT:Think`.
- The local names `SERVER` and `CLIENT` shadow the engine's global variables.
- `sv_cheats` and the engine's cvars are blocked for Lua.

## Testing

There are no permanent tests in the project. Last checked on 2026-12-28, separately in a clean game and with the user's Workshop addons (including simfphys): no errors from this addon. The checks used a script in a separate, temporary addon that controlled a real player on `gm_flatgrass` and took screenshots (`gmod.exe -windowed -condebug +maxplayers 2 +map gm_flatgrass`, clean with `-noworkshop`).

Penetration was checked on 2026-12-29 by firing at all of the user's armoured simfphys vehicles (front and side, without the ISU-152 and the RP variants). The ISU-152 from "Soviet tank pack part 5" floods the console with `net.Start` errors by itself.

APDS and the English HUD were checked on 2026-12-29 in a game set to Polish, the firing also on simfphys vehicles.

The armour against foreign shells was checked on 2026-12-29: in a game with the Workshop, 23 simfphys vehicles (their shells with real damage, front, side, rear, top and oblique angles) and one shot fired by the Tiger itself. The ISU-152 hangs such a test with `net.Start` errors. simfphys tanks only fire after the turret is unlocked with the Alt key.

LVS was checked on 2027-01-01 with the framework and the six vehicle packs the user has (158 vehicles, without the RP variants): all of them under fire from the front, side and rear, at the turret, at a separate part, with all three shells and an HE shell landing nearby; their guns against three sides of the KV-128; rockets and bombs of 500 to 50000 damage. Then a player with real keys: shooting a Tiger, IS-2 and Sherman, ramming, changing between an LVS tank and the KV-128 (HUD and camera correct), an attack by the AI of a Tiger and a Sherman, in a clean game and with the whole Workshop. Our explosion hurt NPCs, a player and a crate as much as the old one. Not checked: LVS helicopters, walkers and starfighters with shields, and multiplayer with other people. For a test without the Workshop unpack the `.gma` files and link them into `addons`, because with `-noworkshop` the game does not load `.gma` files. Remove the debris (`prop_physics`) of destroyed vehicles between shots, or it catches the next shell.

The helicopter, the Gunship and the Strider were checked on 2026-12-29 in a clean game and with the Workshop: three shell types, HE and APDS from five directions, a nearby explosion.

After the code was reorganised and commented (2026-12-29), the code without comments was compared with the version before, and the build scripts gave byte-identical files. Checked again in a clean game: spawning, driving, firing, seats, copies, destruction, the crew of three and the armour rules; and with the Workshop: the 128 mm shells against simfphys tanks and simfphys tanks firing at the front of the KV-128 (the oblique shot missed, so that case was not repeated). In such tests remove wrecks before spawning the next tank in the same place, or it stands on them tilted.

The level change was checked on 2026-12-30 from `d1_canals_07` to `d1_canals_08`, with the driver in the tank, a wreck and a flying shell next to it and all times moved 500 s ahead: in a clean game, and with the Workshop once the mark of the RDV library was removed. Driving, all guns of the first two seats, changing the shell and seats, HUD, leaving, entering and removing worked. With the mark the game crashed in the tank and on foot. Loading a saved game was not checked: `load` is blocked for Lua, and with `+load` at the start the game crashes in `vphysics.dll` even without a tank. Such tests must back up `garrysmod\save`, because the game overwrites the user's autosaves.

NPCs attacking the tank were checked on 2026-12-30 in clean games: Combine soldiers with three weapons, Metrocop, floor turret, Hunter, Strider, Gunship, Hunter Chopper, a hostile rebel with an RPG and Antlion Guard hit the tank, friendly citizens and Alyx did not shoot. Also all three seats from three sides, leaving, an empty tank, `notarget`, a copy, the level change and identical traces on server and client. The same NPCs from the driver's seat were repeated with the Workshop. Zombies, headcrabs, ordinary antlions and manhacks notice the crew, but their blows were not seen to reach the tank on `gm_flatgrass`.

Ramming was checked on 2026-12-31 in clean games: 12 kinds of NPCs at about 45, 150 and 350 units/s and backwards, also with kept corpses, a group of 12, turning on the spot, brushing past, a wall behind the victim, a NextBot, a rolling tank without a driver, a standing tank with people next to it. No NPC on foot was ever inside the hull. The check takes about 0.2 ms per tick with 20 NPCs near. Also starting with an NPC right in front, after the level change, and at full speed with the Workshop. Place the victims on the ground, not relative to a tilted tank: one spawned under the ground slowed the tank to 45.

The cage collision was checked on 2026-12-29 in a clean game and with the Workshop, also on the wreck and a copy of the tank.

The Vehicles tab, limit, undo, copy and absence of commands were checked on 2026-12-29 in a clean game and with the Workshop. After the vehicle was renamed this was repeated in a clean single-player game (the limit does not apply to the host there).

The new effects were checked on 2026-12-29 on slow-motion screenshots (`game.SetTimeScale`), in clean multiplayer and single-player games; with the Workshop only the impacts and the ricochet. The heaviest effect adds about 0.6 ms per frame. A night map and ground other than grass were not checked.

The tracers of the three machine guns were checked on 2026-12-29 in clean single-player and multiplayer games and in multiplayer with the Workshop: standing, driving, while turning and while rotating the MG 42. The tracer misses the muzzle by at most 1.3 units.

The new sounds were checked on 2026-12-29: the game loads and plays all of them, the loops have no jump at the join.

The new HUD was checked on 2026-12-29 on screenshots at 1024×768, 1280×720 and 1920×1080 and with the Workshop, at all stations. Drawing takes about 0.8 ms per frame, with the hints about 1.3 ms.

The pause was checked on 2026-12-29 in single player, clean and with the Workshop: short, long, during a turn, with a stuck Alt and in the commander's seat.

The turret was checked on 2026-12-29 in single player with Workshop addons and in clean multiplayer, also with a bot in the crew. After the pause fix the whole test was repeated in clean multiplayer: turning, a foreign hook blocking `StartCommand`, a stuck Alt, changing seats, a copy of the tank, a bot in the crew and the driver's death. The effect of Alt+Tab itself was not reproduced, the stuck key was simulated with the `+walk` command.

The crew of three was checked on 2026-12-29 in multiplayer: a player and two bots (clean and with the Workshop) and three bots (clean). Entering, separate aiming, everyone firing at once while standing and driving, occupied seats, leaving and the death of the crew. `ENT.FireBullets` cannot be replaced on an entity, because the engine's method takes precedence; count shots through `FireMachineGun` or the `EntityFireBullets` hook.

After changes to the physics, weapons or model, check: the turret keeping up with the view (standing, turning, under a ceiling, **after a pause in single player**), the crew of a copied tank, driving, braking and turning, climbing 20° and 35° and no creeping when standing, driving over an obstacle, `KV128.GetMuzzle` matching the points of the model, hitting and destroying another tank, changing seats, the turret cage (walking into it from every side, turning the turret into a standing player), copying with the duplicator, removing and destroying the tank with a player inside, no errors in the console.

## Blender model

Blender 5.3.1 from Steam. Before saving, check that the user does not have it open (`Get-Process blender`).

- **The front is −X**, the right side (`_R`) is +Y, 1 m ≈ 1.3 units, the bottom of the tracks at Z = −2.73. Wheels are numbered from the front.
- Collections: `KV-1 Hull`, `KV-1 Turret`, `KV-1 Running Gear`, `KV-1 Side Skirts`, `KV-1 Turret Cage`, `KV-1 MG42`. Do not delete the collections `KV-1 Track Links` (source links) and `KV-1 Rig Shapes`. The export selects parts by the names of collections and bones.
- The parts are rigidly attached to the bones of the `KV1_Rig` armature (56 bones): `Root` → `Hull` → `Turret_Yaw` → `Gun_Pitch` → `Barrel_Recoil`, as well as `MG42_Yaw` → `MG42_Pitch`, `Turret_Hatch`, `Turret_Rear_MG`, `Hull_MG`, `Suspension_*` → `Wheel_*`, `Roller_*`, `Idler_*`, `Sprocket_*`, `Wheel_Height_*`.
- Driving in Blender is controlled by properties of the `Root` bone: `drive`, `drive_L`, `drive_R`, `auto_roll`. This armature is for animation in Blender, the game has a separate, simpler one.
- One material `KV1_Tank`, one layer `UVMap`. The PNGs are not packed into the `.blend`. **Shared UV areas are intentional** (wheels, links, bolts, wires), so do not bake light or AO onto this UV.
- `KV1_Normal.png` is the OpenGL version for Blender, `KV1_Normal_DirectX.png` is for the game.
- Saving under another path recalculates the image paths, use `relative_remap=False`.

## Known limitations

- The hatch and the rear turret machine gun do not move in the game, because the hatch catches on the MG42 stock.
- At a large upward angle the MG42 slightly catches on roof details in one sector.
- The shell hits the collision of the model. On some vehicles (T-55 DShK, M-30, ZIS-2, TACAM T-60) it is lower than the visible model, so a shot at the turret or gun shield may pass through.
- Armour thicknesses are rounded, and estimated for modern tanks. simfphys has no separate turret armour.
- Level changes: only one was tested (see "Testing"), but nothing in the fix depends on the map. The tank stays behind if it is outside the area the game takes objects from, and it may get stuck in narrow places of HL2 maps. An ordinary map change carries nothing over, so the tank has to be spawned again.
- With the user's Workshop addons the game reports `CSave BLOCK SIZE OVERFLOW` and read errors from `saverestore.lua` at a level change, the read errors also on foot without a tank. Something may therefore arrive incomplete.
- A living NPC wedged under the hull, e.g. standing in a ditch, slows the tank down. The engine does this without the ramming too; now most of them die quickly, but Alyx is protected and a Hunter still brakes the tank for a moment.
- Ammunition is unlimited. The tank cannot be repaired.
- The machine-gun and cannon sounds come from other weapons, because there are no genuine ones under CC0. They were chosen by spectrum and waveform, without listening.
- The effects use particles and sprites built into Garry's Mod. They are not bundled with the addon.
