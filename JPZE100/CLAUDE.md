# JPZE100, a Garry's Mod addon: Jagdpanzer E 100 with a 17 cm gun

Project documentation and context for Claude. As of 2027-01-02.

## Origin and names

This project began as a copy of KV-128 (the folder `..\KV-128`, a separate addon that stays as it is). On 2027-01-01 the user had three things done: the code name and the namespace changed to JPZE100, a model of the Jagdpanzer E 100 made and textured, and this model moved into the game in place of the KV-1. The code is still largely that of KV-128.

- **Lua table, hooks, sounds, fonts, network messages, material proxy, player fields:** `JPZE100`.
- **Classes, effects, files and folders:** `jpze100`, always in lower case, because the game needs lower-case paths.
- **Kept on purpose:** patterns such as `kv1` and `kv85` in `sv_vehicle_data.lua`, because they recognise simfphys tanks.
- **Both addons can be installed together,** so nothing global may use the KV-128 names again. They do not know each other: to one, the tank of the other is an unknown vehicle.
- In this file and in the code, "tank" means the Jagdpanzer too, and the class is `jpze100_tank`.
- Dated notes below from before 2027-01-01 (tests, fixes, decisions) were made in KV-128 with the KV-1 and its turret. Only the names in them were changed. The Blender model of the KV-1, its textures and the wood texture were removed from this project at the user's request on 2027-01-01; they are in `..\KV-128`, described in its `CLAUDE.md`.

## Goal and status

The Jagdpanzer E 100, a German tank destroyer that only existed as an idea, with a 17 cm gun. A working, standalone Garry's Mod addon.

- **Done:** Blender model, game model with animations and collision, VTF textures, sounds, Lua code, two shell types, icon.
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
- **No `jpze100_*` console commands or variables** and no settings panel (the user's wish: the vehicle must not be modifiable). Balance is only in `sh_config.lua`. The tank is on the Vehicles tab, not under Entities.
- Change only what the user asks for. Make a copy before any larger change to `Jagdpanzer E 100.blend`, and once the change is accepted ask whether to delete the copy.

## Files

| Path | Contents |
|---|---|
| `Jagdpanzer E 100.blend` | Source of the game model, with its own armature |
| `jpze100.png` | Drawing of the Jagdpanzer E 100 (front, rear, left side), the template of the model. **The user found it on the internet; author and licence are unknown.** Keep it out of `addon/` |
| `baked_texture/` | Baked 4096×4096 PNGs: `JPZE100_Hull_*`, `JPZE100_Top_*`, used by the Blender file and the export |
| `metal_texture/` | Source texture Metal055A (name from ambientCG, CC0 licence), from which the textures were baked |
| `JPZE100 icon 512x512.png` | Copy of the spawn menu icon |
| `sound_sources/` | Source recordings of the sounds, CC0 (listed in "Sound sources") |
| `addon/` | **The addon. Only this directory goes into the game** |
| `tools/` | Scripts that build the contents of `addon/` |
| `jpze100.gma` | `addon/` packed for the Workshop. Not updated by itself: after a change run `gmad.exe create -folder addon -out jpze100.gma` (`gmad.exe` is in `GarrysMod\bin`) |
| `description.txt` | Steam Workshop description in Steam's BBCode, at most 8000 characters. Not part of the addon. Keep it in step with controls, shells and tests. Rewritten for the Jagdpanzer on 2027-01-01. It links to the public repository with the code of KV-128 and says so: https://github.com/iggiwPL/vibe-coded-gmod-addons/tree/main/KV-128. The warning at the top (made entirely by AI, vibe coded, with Claude) and the joke below it are the user's wish; here both say that the 3D model is based on a drawing found on the internet. The user does not want to be in the credits. The idea for the addon came from another Steam user, credited with a link to the profile (https://steamcommunity.com/profiles/76561199781088573) at the user's wish; the name shown is the one of 2027-01-01 and can change |

The user published JPZE100 on the Steam Workshop on 2027-01-01 as item **3868199713**. That version does not have the LVS fixes of 2027-01-02 until the user uploads the new `jpze100.gma`. **The Workshop item 3866111558 is KV-128: never update it with `jpze100.gma`.** To try the addon in the game, make a junction `GarrysMod\garrysmod\addons\jpze100` → `addon\` (there is none now). Removing a junction does not remove the project, as long as only the junction itself is removed.

## Building

```powershell
powershell -ExecutionPolicy Bypass -File tools\build.ps1
```

Takes about a minute. `-Stage model` or `-Stage textures` builds only one part. Intermediate files go to `%TEMP%\jpze100_build`, nothing is written to the game folder.

| Script | What it does |
|---|---|
| `build.ps1` | Blender → studiomdl and vtex → `addon/models`, `addon/materials`; prints the number of vertices |
| `export_model.py` | SMD, QC, collision, LODs, animations, track texture, `lua/jpze100/sh_geometry.lua` |
| `build_sounds.py` | Cuts the sounds out of the recordings in `sound_sources/` and makes the loops |
| `render_icon.py` | Spawn menu icon |

The last two are run with Blender, the command is in the header of each. The `.vmt` files are written by hand.

## Game model

- `models/jpze100/jpze100_tank.mdl`, front +X, left side +Y, bottom of the tracks at Z = 0, middle of the hull at X = 0. Scale: 1 Blender unit = 1 m = 39.37 units.
- 58 bones with zero rest rotation, 23 pose parameters (**the engine limit is 24**): `gun_yaw`, `gun_pitch`, `gun_recoil`, `mg_yaw`, `mg_pitch`, `wheels_l/r`, `susp_l1`–`susp_r8`.
- Each parameter is a delta sequence with autoplay. An "up" angle is positive, although Source counts the other way round.
- **The vertex total of all LODs must be below 65536** (it is 64463, so there is almost no reserve). Above that the game draws no bullet marks on the model. Identical vertices shared by two LODs count once, so LOD 1 only leaves parts out instead of simplifying them.
- **The game model is lighter than the Blender file** (47 thousand triangles without the tracks instead of 129), all done by `export_model.py` without touching the `.blend`: chamfers only on the large armour parts (`CHAMFERED`), Decimate on wheels, bolts, suspension and muzzle brake (`DECIMATION`), faces nobody can see removed (`remove_hidden_faces`).
- In the LODs, armour plates must not be simplified with the Decimate modifier, because it tears the texture. Only small parts disappear, and Decimate applies to the running gear.
- **Collision:** 6 convex pieces (hull, superstructure, gun housing, machine-gun turret, two sides with track and skirt). **The barrel has no collision.** The underside rises at 40° in front of the first and behind the last wheel (`APPROACH_ANGLE`), otherwise the nose stops the tank at the foot of a slope of 30°.
- **The centre of mass** is set above the middle of the wheels (`$masscenter`). Left to the engine it follows the superstructure to the rear, and the tank stands 1.3° nose up.
- The tracks are a closed band with a scrolling `jpze100_track` texture, not separate links. The `JPZE100Track` material proxy moves it, computed separately for each tank.
- Textures: `jpze100_hull` and `jpze100_top` (colour 4096, normal map with gloss 2048), `jpze100_track` baked from two links.

## Lua code (`addon/lua`)

Everything shared is in the global `JPZE100` table. Names of classes, hooks, sounds, effects and network messages have the prefix `jpze100_` / `JPZE100.`.

| File | Role |
|---|---|
| `autorun/jpze100_init.lua` | Loads the modules in a fixed order |
| `jpze100/sh_config.lua` | **Balance, handling, crew stations** |
| `jpze100/sh_geometry.lua` | Generated by the export, do not edit by hand |
| `jpze100/sh_crew.lua` | Who sits in which seat |
| `jpze100/sh_kinematics.lua` | Gun positions and aiming angles, without the model bones |
| `jpze100/sh_ballistics.lua` | Shell trajectory, aiming ray |
| `jpze100/sh_sounds.lua` | Sound definitions |
| `jpze100/sh_spawning.lua` | Vehicles tab, orientation after spawning, duplicator copies |
| `jpze100/sv_crew.lua` | Entering, leaving, key actions, crew protection |
| `jpze100/sv_vehicle_data.lua` | **Tables of armour and guns of simfphys vehicles (mm)**; a new tank is added here |
| `jpze100/sv_armor.lua` | Recognising the vehicle and the plate that was hit |
| `jpze100/sv_penetration.lua` | Penetration, ricochet, amount of damage |
| `jpze100/sv_incoming.lua` | simfphys and LVS shells hitting the JPZE100 |
| `jpze100/sv_blast.lua` | Explosions of our shells and of a destroyed tank |
| `jpze100/sv_push.lua` | Moves people out of solid parts; used by ramming |
| `jpze100/cl_hud.lua` | HUD: status panel, key hints |
| `jpze100/cl_hud_reticle.lua` | Crosshair, gun sight, circle at the point of impact |
| `jpze100/cl_hud_style.lua` | HUD **colours, fonts** and shapes |
| `jpze100/cl_particles.lua` | Single particles: smoke, dust, fire, flash, spark, debris |
| `jpze100/cl_blasts.lua` | Groups of particles: thrown-up earth, dust wave, spark shower; **ground colours** |
| `jpze100/cl_tracers.lua` | Drawing the tracers of the shell and the machine guns |
| other `jpze100/cl_*.lua` | Keys, camera, track proxy |
| `entities/jpze100_tank/` | The tank: `sv_drive`, `sv_seats`, `sv_weapons`, `sv_damage`, `sv_targeting` (NPCs attack the crew), `sv_ramming` (running over NPCs), `cl_animation`, `cl_sounds`, `cl_effects` |
| `entities/jpze100_shell/` | 170 mm shell: `init` (flight, hits, damage), `cl_init` (tracer, impact message) |
| `entities/jpze100_wreck.lua` | Burning wreck, disappears after 60 s |
| `effects/jpze100_*.lua` | Cannon and machine-gun shot, impact, ricochet, shell smoke trail, tank explosion |

**Comments** (the user's wish, 2026-12-29): every file starts with what it does and where it fits in, every function has a `---` line above it, long files are divided by `-- Section ---` banners. Comments say why and in which units, not what the line does. Keep new code the same way. `jpze100_init.lua` holds the overview of the addon.

### How it works

- **Driving:** one physics body. In `PhysicsSimulate` the server traces the ground under 16 wheels and computes the springs and track forces as accelerations, so the mass (50 t, the most the engine allows) only matters in collisions. Top speed 252 units/s = 23 km/h, turning 20°/s standing and about 16°/s on the move.
- **Aiming:** mouse angles are treated as world angles, so the camera does not turn with the hull. The camera lies on a ray through `ViewPivot`, so the server does not need to know its distance. The server reads the view direction from the player (`LocalEyeAngles`) and adds the hull's turning speed to the speed of the gun.
- **No turret:** the gun only moves 5° to each side and −3° to +15° up (`Gun` in `sh_config.lua`; the model is built for these limits). Beyond that the driver turns the hull with A and D. The gun does not turn the hull by itself. Two orange arrows next to the crosshair show which way to turn.
- **Networking:** the server sends the angles of both guns, the throttle and the shot times. The client computes the movement of wheels, tracks and suspension itself.
- **Machine-gun tracers:** the server computes the hit and sends one `jpze100_mg_shot` effect per shot (tank, machine-gun number, hit point). The client works out the muzzle itself from what is visible on screen (`JPZE100.GetMuzzle(tank, gun, tank.Aim)`), so the flash and the tracer always start at the barrel, also on the move. Every third round is a tracer (`TracerEvery`).
- **Seats:** invisible `prop_vehicle_prisoner_pod` entities attached to the tank. The crew is hidden and invulnerable as long as the tank exists, and dies with it.

### NPCs attack the tank

The user's wish, 2026-12-30. Before, only the Hunter Chopper noticed the tank, because the hull hid the crew sitting inside it. `sv_targeting.lua` solves this with two things, and both are needed:

- `EFL_DONTBLOCKLOS` on the tank while anybody is inside: the sight of NPCs passes through the hull. An empty tank blocks it as usual. Side effect: people behind an occupied tank can be seen through it too, but shots still hit the hull.
- Engine health (`SetHealth`) that follows `HullHealth`: soldiers only fire at something in front of their enemy if it has health. `HullHealth` still decides about the tank.

The enemy is the player, not the tank, so friendly NPCs, `notarget` and `ai_ignoreplayers` work as on foot. Armour is unchanged: bullets do nothing, RPGs and other explosions do damage.

Tried and rejected: a tank with `FL_OBJECT` (NPCs do not react), an `npc_bullseye` on the roof (RPGs miss the tank), `ENT:TestCollision` with `EnableCustomCollisions` (see the pitfalls).

### Ramming

The user's wish, 2026-12-31. The engine only hurts an NPC at the moment of impact: at half speed a Combine soldier lost 10 of 50 health and then stood inside the hull. `sv_ramming.lua` checks every tick which NPCs the moving hull is about to touch.

- Damage = 1.5 × speed towards the victim (378 at full speed), again every 0.5 s while the tank keeps pushing; nothing below 30 units/s. Values: `Ramming` in `sh_config.lua`. A tank that brushes past hurts nobody.
- Whoever survives is pushed out of the way, so nobody passes through the tank. `START_GAP` does the same at a standstill; without it somebody standing right at the hull (Antlion Guard) kept the tank from starting.
- Friendly NPCs are hurt too, but important characters (`CLASS_PLAYER_ALLY_VITAL`: Alyx and others) are only pushed, because their death can end the campaign and the game protected them from this before.
- The driver gets the credit, without a driver the tank.
- Left to the engine as before: players, NPCs that are physics objects (manhack, floor turret), and the Strider and aircraft. A Strider stops the tank.

### HUD

- All sizes are multiples of `HUD.GetUnit()` (1/120 of the screen height), so the layout is the same at every resolution.
- **Panel at the bottom:** the tank from above (hull colour = condition, light barrel = cannon, orange = machine gun for the commander, grey wedge = view direction), two shells with the selected one highlighted, reloading, hull, speed. The commander has a shorter version.
- **Arrows next to the crosshair:** the view is outside the 5° of the gun, turn the hull this way.
- The shell type and name in the boxes come from `Shells[].Name`, written as "name (TYPE)".
- **Condition colours:** green, orange from 65%, red from `Armor.CriticalHealth` (the tank then smokes too).
- **The circle** shows where the shot will land and fills up while reloading. The gun sight has triangles like German sights.
- In the tank the player's own health and armour are hidden too, because the crew is invulnerable inside.

### Effects

Rebuilt at the user's request on 2026-12-29: they should be spectacular, close to realism and without dependencies.

- **Only textures built into Garry's Mod** (the `garrysmod` and `hl2` archives, without CS:S and the Episodes). Textures with the `Spritecard` shader are invisible in a Lua emitter, do not use them.
- **Adapted to the Jagdpanzer on 2027-01-01** at the user's request: everything is about a third bigger than in KV-128, except the machine gun. Positions follow the model.
- **Cannon:** fire from the barrel and, as a ring of eight jets, out of the muzzle brake, which has holes all around it. Smoke, dust under the barrel and in two rings around the long hull, then 3.5 s of smoke from the barrel.
- **170 mm shell:** an orange tracer, light on the ground and a smoke trail that disperses after 1.3 s.
- **Impact:** a column of earth and a dust wave in the colour of the ground when hitting the ground, a spark shower when hitting armour. The size is `EffectScale` in `Shells`.
- **Machine gun:** yellow-orange tracers (`TracerColor`; colour from general knowledge, not checked in sources). Some ricochet, which is only decoration. The cases stay inside the closed turret.
- **Wreck:** a fireball out of the superstructure, where the ammunition is (`AMMUNITION` in `jpze100_wreck.lua`), and burning debris, 4 s of a fire jet from the roof hatch, fire from the cooling fans, ammunition going off, 25 s of fire with black smoke, then smouldering.
- **Synchronisation:** in multiplayer, a `util.Effect` sent from the server waits for the interpolation delay (about 0.1 s) and lags behind the shell. That is why the client triggers the cannon flash itself when `LastShotTime` changes and the ricochet when `LaunchTime` changes, the wreck starts the tank explosion, and the impact is sent as the `JPZE100.ShellImpact` message. The machine gun stayed with `util.Effect`.

### Armour penetration

- **The shells** are in `sh_config.lua` (`Shells`): each has its own speed, calibre, damage and penetration table. Add a new one at the end, because the shell number goes into saved games.
- **Pzgr. 43 (APHE)** of the 17 cm K 18: 71 kg, 830 m/s, 328 mm at 100 m, 301 at 800 m, 260 at 2000 m, vertical plate. **Partly an estimate:** the only published figure is 255 mm at 1000 m and 30° ([wwiitanks.co.uk](https://www.wwiitanks.co.uk/FORM-Gun_Data.php?I=367), [Wikipedia](https://en.wikipedia.org/wiki/17_cm_Kanone_18)), which is about 294 mm straight on. The rest follows the calculated table of wwiitanks.co.uk, multiplied by 1.504 to go through this point; the raw table of the site (218 mm at 100 m) contradicts the figure it quotes itself.
- **K.Gr. 39 (HE)**: 68 kg, 925 m/s, 7.33 kg of explosive, breaks 55 mm with its blast (our estimate), explosion 1500 damage within 560 units, falling with the distance. About twice the 128 mm shell of KV-128, like the explosive charge.
- **The ammunition of a destroyed JPZE100** explodes with 300 damage within 460 units (`AmmoExplosion` in `sh_config.lua`).
- There is no APDS, because none was made for this gun. The code for the sabot of KV-128 is gone.
- **Plate resistance** = thickness / cos of the impact angle. Above 70° it ricochets: the shell flies on with half the speed and 40% of the penetration. Plates thinner than 1/3 of the shell's calibre do not deflect it.
- **Penetration** with a margin of at least 1.5 times (`FullDamageRatio`) destroys the target with one shot, e.g. an IS-2 from the front (the user's wish). A smaller margin takes 50–100% of full health, no less than 2500 (`MinHealthShare`; 35% in KV-128, raised for the bigger shell). **APHE that does not penetrate** deals no damage. HE then only acts through its blast.
- **simfphys** has no armour thickness. `sv_armor.lua` recognises the tank by its name in the vehicle list. The thicknesses already include the slope of the plates, so for the sides only the horizontal angle counts. An unknown vehicle with `IsArmored` gets the armour of a medium tank (from 7000 health) or a light one. A new tank is one line in `JPZE100.ArmorProfiles` (`sv_vehicle_data.lua`); the order matters.
- Damage for simfphys is `DMG_DIRECT`, because `DMG_BLAST` is multiplied by 10 there. The shell skips simfphys wheels, because the tanks drive on invisible ones.
- **LVS** checks its own plates. It gets `DMG_AIRBOAT` with a force of 100 per 1 mm, APHE and HE alike. The scale was confirmed in their code and by comparing with their own bullets.
  - The turret, tracks and wheels of LVS are separate entities without a parent. They know the vehicle through `GetBase()` (`findVehicle` in `sv_armor.lua`). The part that was hit must get the damage, it passes it on to the hull (`JPZE100.GetLVSPart`).
  - Each of these parts also passes blasts on, so one explosion counted up to 8 times (fixed 2027-01-02). `JPZE100.DealBlast` adds `DMG_SONIC` to the area damage when LVS is near, because LVS ignores it, and then hurts each vehicle once.
  - **The rule "1.5 times the plate destroys with one shot" holds for LVS too** (the user's wish, 2027-01-02). LVS still finds the plate and decides whether it is pierced, but then it scales the damage down by the health of the plate. `JPZE100.DamageLVSVehicle` (`sv_penetration.lua`) therefore replaces `TakeTransmittedDamage` of the plates of this vehicle for the moment of one hit and raises the damage to our share of health. Our gun is thus stronger than an LVS gun of the same force. Unchanged: hits without a plate, hits on a track that do not reach the hull (LVS gives them 5%), and HE that does not pierce.
- **The Hunter Chopper** (`npc_helicopter`) only accepts `DMG_AIRBOAT` and ignores ordinary explosions. We treat it as an unarmoured vehicle: every 170 mm shell shoots it down with one hit, and a close explosion hurts it separately (`BlastHelicopters`). The machine gun does nothing to it, as in HL2.
- A target without armour (`NO_ARMOR`) does not stop a shell at any angle. Previously HE hitting at a sharp angle was "stopped" by sheet metal.
- **The Gunship and the Strider** also die from one direct hit by any 170 mm shell (the user's wish). The engine takes a fixed portion of their health whatever the force, so `ENT:DamageTarget` leaves 1 health point and finishes them off with a normal hit, which gives a normal death and a credited kill. The Strider only counts explosions with `SetMaxDamage` set. A nearby explosion works as before. The Dropship is indestructible and is to stay that way.
- **The JPZE100** follows the same rules, but its armour is a list of plates by height (`Armor.Plates` in `sh_config.lua`), because the front hull of the E 100 slopes very differently from the superstructure. The slope is included, and only the horizontal angle is added:

| Zone (height in units) | Front | Side | Rear |
|---|---|---|---|
| Lower hull | 208 (to 48) | 120 (to 38, behind the wheels) | 165 (to 71) |
| Upper hull | 456 (to 71, glacis) | 195 (to 71, with the skirt) | 165 |
| Superstructure (to 125) | 231 | 129 | 151 |
| Machine-gun turret | 80 | 80 | 80 |

- Roof and deck are 40 mm. Sources for the plates of the E 100 tank: front 150–200, sides 120, rear 150, top 40, turret front 200, turret sides 80 ([panzerworld](https://panzerworld.com/e-100), [Wikipedia](https://en.wikipedia.org/wiki/Panzerkampfwagen_E-100)); skirts 75 mm ([Tank Historia](https://tankhistoria.com/experimental/e100/), [War Thunder Wiki](https://old-wiki.warthunder.com/E-100)). **Our choices, because no source gives them:** the armour of the superstructure and the machine-gun turret, and 150 mm for the lower front. The slopes come from the model.
- The APHE of another JPZE100 stops at the glacis, takes about 90% of the health through the superstructure front, and destroys it with one shot through the lower front, sides, rear, roof and machine-gun turret.

### JPZE100 armour against simfphys and LVS

Rules approved by the user on 2026-12-29:

- A shell penetrates when it has more mm than plate / cos of the angle. Above 70° it always bounces off. Without penetration there is no damage, after penetration it takes as much as it has in its own addon.
- A simfphys or LVS vehicle explosion below 600 damage does nothing, a stronger one takes 25% (`VehicleBlastThreshold`, `VehicleBlastShare`).
- Howitzers, mortars, bombs and rockets of LVS are entities of their own (`lvsProjectile`) and count as vehicle explosions too. LVS deals one explosion twice in the same tick, as a blast and as fragments; only the stronger counts (`ENT:GetVehicleBlastDamage`).
- Unchanged: 170 mm shells, RPG, grenades and hand weapons. Fire of LVS flamethrowers is not a shell and does its full, small damage.
- **simfphys** only provides the damage, so we recognise the gun by the vehicle name (`JPZE100.VehicleGuns`), and unknown ones and secondary weapons by the damage (`PENETRATION_BY_DAMAGE`). Distance does not count. A shell whose blast is greater than its damage is treated as HE (10 mm).
- The millimetres in `JPZE100.VehicleGuns` come from wwiitanks.co.uk (100 m, vertical plate). The F-34 was calculated from Wikipedia data, the 122 and 152 mm howitzers with the de Marre formula, and the 8.8 cm KwK 43 and post-war tanks are estimates.
- **LVS** gives the penetration as the force of the shell (100 = 1 mm) and reduces it with distance itself.
- The check is in `ENT:OnTraceAttack`, because only there is the hit plate known. The engine also passes explosions through it, so `GetIncomingPenetration` skips them.

### Controls

| Key | Action |
|---|---|
| E | enter (first free seat) and leave |
| W S A D, space | drive, brake |
| A D | also bring the gun onto the target |
| left mouse button | 170 mm gun (commander: MG 42) |
| R | change shell APHE ↔ HE (requires reloading) |
| Shift | gun sight |
| mouse wheel | camera distance |
| Alt | look around without moving the guns |
| F | headlight |
| 1 2 | driver and gunner, commander (MG 42) |

### Spawning

Q menu → Vehicles → section "iggiwPL's Fictional Tanks" → "[Fictional] Jagdpanzer E 100 (17 cm)" (`sh_spawning.lua`, the `Vehicles` list). The user gave the name of the section; the name of the vehicle was made by analogy with the one the user gave to the KV-1, and has not been confirmed. It is in `JPZE100.DisplayName` in `sh_config.lua`, and the identical addon title separately in `addon.json`. Once the addon is published, do not change the class `jpze100_tank`, because saved games and copies would stop working. The label is longer than the icon, so the game crops it and scrolls it with the cursor, and shows the whole name in the tooltip. The tank counts towards the `sbox_maxvehicles` limit, also as a copy. The game places vehicles facing the player, so the `PlayerSpawnedVehicle` hook turns it with the barrel away from the player. `ENT.Spawnable = false` removes it from Entities, so the duplicator has its own function (`pasteTank`), otherwise an ordinary player could not paste a copy. An administrator can still use the game's general command `gm_spawnsent`.

Fixed values: health 6000 (`Armor.Health`), reloading 12 s (`Cannon.ReloadTime`), gun sight sensitivity 0.35 (`cl_camera.lua`).

## Sound sources

All sounds are recordings from Freesound under the **Creative Commons 0** licence (public domain, https://creativecommons.org/publicdomain/zero/1.0/). The licence of each was checked on its page on 2026-12-29. Crediting the authors is not required.

| File in `addon/sound/jpze100/` | Recording and author | What it is |
|---|---|---|
| `engine_start`, `engine_idle_loop` | [FORD LTL 9000 engine start and idle](https://freesound.org/s/435656/), YellowJacketStudios | Start and idling of a truck with a diesel engine |
| `engine_stop` | [FORD LTL 9000 back up and engine shutdown](https://freesound.org/s/435667/), YellowJacketStudios | Shutting down the same engine |
| `engine_run_loop` | [tank_engine](https://freesound.org/s/572294/), monosfera | Tank engine under load (type not stated) |
| `tracks_loop` | [tracked vehicle](https://freesound.org/s/121531/), cognito perceptu | Tracked construction machine on the move |
| `traverse_loop` (laying the gun) | [SFX Electric Actuator Under Load 1](https://freesound.org/s/683806/), mpuffenbarger | Electric actuator under load |
| `cannon_fire` | [Tank Shots](https://freesound.org/s/239135/), qubodup | Tank shots from a US government agency film (type not stated); played lower than recorded |
| `explosion` | [Explosion](https://freesound.org/s/182429/), qubodup | Explosion from a US government agency film |
| `mg42_fire` | [M240 Machine Gun Single Shot](https://freesound.org/s/854641/), qubodup | M240 machine gun, US Army film |
| `cannon_reload` | [Opening and closing a small metal hatch](https://freesound.org/s/488221/), Irolan | Opening the breech: a metal hatch |
| `cannon_reload` | [Mortar Shell Loading Slide 3](https://freesound.org/s/854481/), qubodup | Inserting the shell: a round in the barrel of an M120 mortar, US Army film |
| `cannon_reload` | [Metal_Hatch_Small_Open_03](https://freesound.org/s/718445/), Rudmer_Rotteveel | Closing the breech: a metal hatch |
| `armor_hit` | [2lb sledge on anvil](https://freesound.org/s/554012/), itinerantmonk108 | Hammer on an anvil |
| `armor_hit` | [Duct impacts](https://freesound.org/s/178835/), j1987 | Blow on a large metal box |
| `switch` | [toggle switch 1](https://freesound.org/s/795663/), TheTechTinkerer | Old switch |

- No genuine CC0 recordings of the MG 42 or a 17 cm gun were found, hence the substitutes. The M240 has a similar calibre to the MG 42.
- **Do not use** "MG42 SFX" (387508) and "M1919" (387692): they are marked CC0, but according to their descriptions they contain sounds from the game Day of Infamy.
- The files in `sound_sources/` are public OGG previews from Freesound (the originals require logging in). The name is the recording number and the author.
- `build_sounds.py` only cuts, filters, evens out the volume and layers the recordings. The ricochet is `armor_hit` played at a higher pitch.

## Pitfalls already encountered

- A trace mask without `CONTENTS_MONSTER` also skips props. That is why the wheels use `MASK_SOLID` and the filter `ENT:GetGroundFilter()`.
- Other addons may return a value from `EntityTakeDamage` and block our hook. That is why crew protection is also in `PlayerShouldTakeDamage`.
- Lua fields of an entity hide its methods: a test that stored a table in `tank.Ram` broke the method `ENT:Ram`.
- The same happens with `StartCommand`, so aiming does not use that hook.
- The jamming turret (fixed 2026-12-29) had several causes: an aiming point right next to the axis of rotation when something touched the tank above the turret; the hull turning faster than the turret; Alt "held down" after Alt+Tab. A message on the HUD now shows when Alt is locking the guns.
- **Turret standing still after a pause** (fixed 2026-12-29): on the client, `ENT:Think` must call `SetNextClientThink` and return `true` on every call, also while paused (`FrameTime()` = 0). One early `return` and the engine never calls `Think` again. The server then kept turning the turret, but on screen the turret, wheels, sounds and smoke stood still.
- The duplicator copies the Lua fields of an entity, so a copy had the original's seats in `Seats`. `ENT:PostEntityPaste` clears this; new state fields must be added there.
- **Level changes in a campaign (HL2) and loaded saves** (fixed 2026-12-30): the engine keeps the tank, seats, cage, crew, Lua fields and NetworkVars, but not `SetNWInt` values, `DeleteOnRemove` links, timers and the motion controller, and `CurTime()` starts again at zero. `ENT:OnRestore` → `FinishRestore` repairs this; new state with points in time belongs in `ENT:ResetState`. Before the fix the driver had no HUD, camera or gun control on the new map.
- **The crash at a level change is not ours** (found 2026-12-30): "[RDV] Library (v2)" (Workshop 2696785946) marks the player in `ply.RDVReadyForNetworking`, the game carries the mark to the next map, and the library then calls `ply:Kick()`. `kickid` on the only player of a single-player game crashes `engine.dll`. It happens on foot too. The remedy is to disable the library while playing a campaign; "[RDV] NPC Relationship Manager" (2904126839) uses it. A small separate addon that clears the mark was offered to the user, but not made. It does not belong in the tank.
- Killing a Hunter with `DMG_VEHICLE` makes the game spin the vehicle by 180° (its reaction to cars in Episode Two). That is why ramming uses `DMG_CLUB`. `DMG_CRUSH` is refused by Alyx, vortigaunts and the Antlion Guard when it comes from the player.
- `EnableCustomCollisions` on the tank makes every trace of the **client** miss it (aiming, physgun, context menu, prediction), even if `ENT:TestCollision` returns `true`. `EnableCustomCollisions(false)` does not undo it, so compare with a tank that never had it.
- Blender writes the full path of the `.blend`, with the Windows user name, into the PNG from `render_icon.py`. Remove the text chunks of the PNG before publishing (done for the present icon).
- `SetNoDraw` on an entity with collision turns off sending it to the client, and the player then "jumps" at the wall. Use an empty `ENT:Draw` instead.
- `EyePos()` outside of rendering returns a wrong point. In `Think` use `JPZE100.IsNearPlayer()`.
- A standing tank crept down a slope by one step of gravity. The fix is in `ENT:SimulateTracks`.
- The almost flat front of a modern tank (T-72) looked like a roof. The roof only counts for a shot from above or an almost horizontal plate.
- Name patterns catch fragments: "ZIS-30" contains "is3". Exceptions must stand higher in the lists of `sv_vehicle_data.lua`.
- studiomdl rotates the model by 90° by default. `$origin 0 0 0 -90` in the QC cancels this.
- The engine's tracer (`Tracer` in `FireBullets`) starts at the first attachment point of the model, i.e. at the muzzle of the cannon, regardless of `Src`. That is why the machine gun has `Tracer = 0` and its own effect.
- `util.IsInWorld` exists only on the server.
- A game window in the background is sometimes limited to about 20 fps. Measure performance with a single running game.
- `EFFECT:Init` runs before the tank moves in the given frame. Read the barrel position in the first `EFFECT:Think`.
- The local names `SERVER` and `CLIENT` shadow the engine's global variables.
- `sv_cheats` and the engine's cvars are blocked for Lua.

## Testing

**The Jagdpanzer was checked on 2027-01-01** with temporary test addons on `gm_flatgrass`: in clean multiplayer (alone on the server), also with KV-128 installed next to it, and in single player with the Workshop at 1920×1080. No Lua errors from this addon.

- Working: the Vehicles tab, undo, copy, removing the tank with the player inside, entering, leaving, both seats, gun limits, both shells, machine gun, HUD, headlight, smoke, wreck, ramming, soldiers attacking the crew, the gun after a pause, muzzles matching the model within 0.02 units.
- Measured: level at rest, 23 km/h after 5 s, 57° of turning in 3 s standing, slopes of 20, 25, 30 and 35° climbed and held without creeping, steps of 14 units crossed, a fall from the start building survived.
- One side hit by the APHE destroys another JPZE100. From the front it destroyed the OT-34, IS-2 and ZIS-30 of simfphys with one shot, badly damaged the Sturmtiger and did nothing to the T-72.
- **Not repeated with the new model:** level changes, more than one person in the crew, simfphys tanks firing their own guns at the new armour, Gunship and Strider, other resolutions of the HUD. That code is the one of KV-128 apart from the numbers.
- Damage, measured on the same day with the Workshop, one shot from 1400 units at the front: the APHE destroys the OT-34, IS-2, Panther and Pz III, leaves the Sturmtiger with 1% and another JPZE100 with 9% (superstructure), and does nothing to the T-72. The HE takes 1400-1500 from tanks it does not pierce and about 90% from the Pz III. On open ground it kills a soldier up to about 540 units away. The rule of simfphys that multiplies explosions by 10 did not show in these hits.
- Armour zones, measured on the same day with the Workshop: 17 points on the tank each gave the thickness of the table, and our APHE fired at them did what is described in "Armour penetration". Hits with the penetration of the Tiger E, OT-34-85, IS-2 and T-72 at three heights of the front and the side followed the table in all 24 cases (sent as bullets by the simfphys vehicle, not fired from its gun).
- Adapted effects, on slow-motion screenshots on the same day, clean and with the Workshop: shot, ricochet, HE on the ground, explosion, wreck, damage smoke; track dust and exhaust only clean. Drawing a whole frame took at most 1 ms more than without effects. Not looked at: the view through the gun sight right after a shot. An unmanned tank in a test only drives if `WakePhysics` is called, and its dust is not drawn farther than 6000 units from the player.
- **LVS, with the real addons, on 2027-01-02** (framework 2912816023 version 354, 30 vehicles of six packs, `gm_flatgrass`, single test sessions with one player):
  - Their guns follow the armour table. From the front only the IS-2, IS-3, both Tiger II, E 100 and Mausekönig pierce the superstructure. No gun shell destroys the tank with one hit (at most 3500 of 6000), the Sturmtiger mortar does. An HE shell takes about 190-250, ML-20 1235, Wespe 500.
  - Before the 1.5 rule was added, our APHE did the same to hull, turret, tracks and wheels as an LVS bullet of 328 mm and 2500 damage; 4 of 113 points differed, at the edge of two parts or after earlier hits had moved the target.
  - With the rule: one APHE from the front destroys the Tiger, IS-2, IS-3, KV-1, ISU-152, Churchill, Panther, Pz IV and TOG II, and through the side also the Tiger II, E 100 and Mausekönig. The Tiger II loses about 80% from the front, the E 100 55% through the hull. The turret fronts of the E 100, Mausekönig and Sturmtiger hold. Checked again with the Workshop and in a clean game.
  - Also working: firing from the seat, LVS AI attacking, flamethrower (about 600 health in 10 s), crew unharmed, changing between our tank and an LVS Tiger, destruction. The HE blast on soldiers, Hunter Chopper, simfphys and JPZE100 was checked with and without LVS, also in a clean game.
  - Not checked: a mine, LVS helicopters, multiplayer, and the B-4 howitzer (its shell never hit in the test).
- **An installed copy hides the project:** of two folders in `addons` with the same files the game uses the first in the alphabet. gmpublisher unpacks `jpze100.gma` into `addons\fictional_jagdpanzer_e_100_17_cm_1000`, and it stays old after a change (gone since the addon is on the Workshop, which is a copy of its own). In tests, name the junction so that it comes first (`aaa_jpze100`) and check a changed value from inside the game.
- After the run with the Workshop only the floor of the collision model and blank lines in the config were changed; the clean physics test was repeated.
- Such tests: `gmod.exe` only starts `gmod_win64.exe` and ends, so look for the game by its command line. Do not change Lua files while the game runs, it loads them again. The spawn point can be on the roof of the start building, so the tank may drive off the edge.

Everything below was checked with the KV-1.

The change of names was checked on 2027-01-01 in a clean game with JPZE100 and KV-128 installed together: both tanks, all sounds, materials and the icon, HUD, entering, changing seats, cannon and machine guns, cage, copy, wreck, no Lua errors. Apart from the names the code is identical to KV-128, and the rebuilt model differs only in names and checksum. Not repeated: the Workshop addons, NPCs, level changes and a second player.

There are no permanent tests in the project. Last checked on 2026-12-28, separately in a clean game and with the user's Workshop addons (including simfphys): no errors from this addon. LVS was not installed. The checks used a script in a separate, temporary addon that controlled a real player on `gm_flatgrass` and took screenshots (`gmod.exe -windowed -condebug +maxplayers 2 +map gm_flatgrass`, clean with `-noworkshop`).

Penetration was checked on 2026-12-29 by firing at all of the user's armoured simfphys vehicles (front and side, without the ISU-152 and the RP variants). LVS was only checked with a stand-in that confirms the type and force of the damage. The ISU-152 from "Soviet tank pack part 5" floods the console with `net.Start` errors by itself.

APDS and the English HUD were checked on 2026-12-29 in a game set to Polish, the firing also on simfphys vehicles. The APDS shell was not checked with LVS.

The armour against foreign shells was checked on 2026-12-29: in a game with the Workshop, 23 simfphys vehicles (their shells with real damage, front, side, rear, top and oblique angles) and one shot fired by the Tiger itself. LVS was checked with a stand-in using the forces from the LVS code. The ISU-152 hangs such a test with `net.Start` errors. simfphys tanks only fire after the turret is unlocked with the Alt key.

The helicopter, the Gunship and the Strider were checked on 2026-12-29 in a clean game and with the Workshop: three shell types, HE and APDS from five directions, a nearby explosion.

After the code was reorganised and commented (2026-12-29), the code without comments was compared with the version before, and the build scripts gave byte-identical files. Checked again in a clean game: spawning, driving, firing, seats, copies, destruction, the crew of three and the armour rules; and with the Workshop: the 128 mm shells against simfphys tanks and simfphys tanks firing at the front of the JPZE100 (the oblique shot missed, so that case was not repeated). In such tests remove wrecks before spawning the next tank in the same place, or it stands on them tilted.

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

After changes to the physics, weapons or model, check: the gun keeping up with the view within its limits (standing, turning, **after a pause in single player**), the crew of a copied tank, driving, braking and turning, standing level, climbing 20° and 35° and no creeping when standing, driving over an obstacle, `JPZE100.GetMuzzle` matching the points of the model, hitting and destroying another tank, changing seats, copying with the duplicator, removing and destroying the tank with a player inside, no errors in the console.

## Jagdpanzer E 100 model

The source of the game model. `Jagdpanzer E 100.blend`, made on 2027-01-01 at the user's request from `jpze100.png` and the specification below. Blender 5.3.1 from Steam. Before saving, check that the user does not have it open (`Get-Process blender`).

- **1 unit = 1 m, the front is −X**, the right side (`_R`) is +Y, the ground at Z = 0, X = 0 in the middle of the hull. The export selects parts by the names of objects and bones.
- **The drawing has 160 px per metre.** The outlines and most details were measured from it. It has no view from above: the sideways position of parts on the roof and the deck comes from the front and rear views.
- **Collections** `JPZE100 *`: `Hull`, `Side Skirts`, `Superstructure`, `Gun`, `Machine Gun`, `Running Gear`, `Fine Details` (only the small bolts of the wheels), `Track Links` (source links, do not delete).
- **Armature** `JPZE100_Rig`: `Root` → `Hull` → `Gun_Yaw` → `Gun_Pitch` → `Barrel_Recoil`; `MG_Yaw` → `MG_Pitch`; `Suspension_{R,L}_1`–`8` → `Wheel_*`, `Wheel_Height_*`, `Sprocket_*`, `Idler_*`. Driving in Blender is controlled by `drive`, `drive_L`, `drive_R`, `auto_roll` on `Root`. The track follows the raised wheels.
- **Limits set on the bones:** gun ±5° sideways, −3° to +15° up, recoil 0.9 m, machine gun −4° to +20° and all round, wheels ±12 cm. The gun limits are our choice, because no source gives any; the same numbers are in `Gun` in `sh_config.lua`. Higher than 12.5 cm the inner wheels enter the hull.
- **Two materials, one layer `UVMap`:** `JPZE100_Hull` (hull, side skirts, deck, towing gear) and `JPZE100_Top` (superstructure, gun, machine gun, running gear, tracks). The chamfers are live Bevel modifiers; they take the worn edge from the texture of the plate next to them.
- **129 thousand triangles** without the tracks (about 70 thousand without chamfers and wheel bolts), 58 links per track. The export makes a lighter version for the game (see "Game model").
- When the gun moves, the mantlet slides into its housing (up to 7.5 cm). This is not visible from outside. The machine gun at −4° touches a part of the roof at about 150°.

### Textures

Baked on 2027-01-01 at the user's request from `metal_texture/` (Metal055A: colour, roughness, metalness and height).

- Per material five 4096×4096 PNGs in `baked_texture/`: `Color`, `Roughness`, `Metallic`, `Normal` (OpenGL, for Blender), `Normal_DirectX` (for the game). They are not packed into the `.blend`.
- The metal is darkened to about the tone of the KV-1 (mean sRGB 0.37) and laid at two sizes, so that the tiling does not show. On top of it: bare metal on edges, dirt and rust in corners, rain marks, dust on the low parts, brown tracks, rough castings. A first version with more contrast looked like camouflage and was rejected.
- About 350–380 pixels per metre on visible surfaces, less on hidden ones.
- **Identical parts share one place in the texture on purpose** (wheels, links, bolts, hooks, left and right skirt). Do not bake light onto this UV. Dirt in corners is already in the colour.
- The top plate of the hull has an extra cut under the superstructure, which gives the hidden part few pixels.
- The scripts that made the UV and the textures are not in the project, and the `.blend` has no procedural materials any more. Changing the shades means editing the PNGs or baking again.

### Specification

The Jagdpanzer E 100 was **never built and no document shows what it looked like**. In May 1944 drawings by Krupp with a 15 cm L/63 or a 17 cm L/53 gun were discussed, and in mid 1944 the work ended. The known look with the superstructure at the rear comes from World of Tanks, and our drawing, found on the internet, matches it. Sources read on 2027-01-01: [panzerworld.com](https://panzerworld.com/e-100), [Wikipedia](https://en.wikipedia.org/wiki/Panzerkampfwagen_E-100), [wot-cone](https://wot-cone.blogspot.com/2015/09/lets-take-look-jagdpanzer-e-100.html) (citing Panzer Tracts 6-3).

| | E 100 in the sources | Model |
|---|---|---|
| Width | 4.48 m | 4.48 m |
| Hull length without the gun | 8.73 m | 8.76 m with the shackles |
| Length with the gun | 11.07 m (tank, 12.8 cm gun) | 11.56 m (17 cm gun) |
| Height | 3.38 m (tank) | 3.45 m to the top of the machine-gun turret |
| Ground clearance | 0.50 m | 0.46 m (from the drawing) |
| Road wheels | 8 per side, 900 mm | the same |
| Gun | 17 cm | calibre 170 mm |

Behind the balance: 123.5–140 t, crew of 6, 600–700 hp (1200 hp planned), 23 km/h (40 planned), hull armour front 150–200, sides 120, rear 150, top 40 mm. The 17 cm K 18 for comparison: a 62.8 or 68 kg shell at 925 m/s. No source gives the armour of the superstructure.

### Checks

Checked on 2027-01-01: the drawing laid over the front, rear and side renders, closed meshes, the limit poses of the gun, machine gun and wheels, driving, paths of the textures. After texturing: no overlapping faces in the UV, size, rest pose and driving unchanged, renders from ten sides. Not checked: the file opened in the Blender window (everything ran without it). For the game see "Testing".

## Known limitations

- The hatches do not move in the game.
- Vehicles with locked wheels stop the tank after a few metres, both LVS and simfphys (measured 2027-01-02): the tracks push with a limited force, and a small car standing across can wedge under the nose. Vehicles that roll are pushed along at full speed.
- At −4° the machine gun touches a part of the roof at about 150°.
- On steep ground edges the lower front of the track dips into the ground, because the collision leaves room there (`APPROACH_ANGLE`).
- The shell hits the collision of the model. On some vehicles (T-55 DShK, M-30, ZIS-2, TACAM T-60) it is lower than the visible model, so a shot at the turret or gun shield may pass through.
- Armour thicknesses are rounded, and estimated for modern tanks. simfphys has no separate turret armour.
- Level changes: only one was tested (see "Testing"), but nothing in the fix depends on the map. The tank stays behind if it is outside the area the game takes objects from, and it may get stuck in narrow places of HL2 maps. An ordinary map change carries nothing over, so the tank has to be spawned again.
- With the user's Workshop addons the game reports `CSave BLOCK SIZE OVERFLOW` and read errors from `saverestore.lua` at a level change, the read errors also on foot without a tank. Something may therefore arrive incomplete.
- A living NPC wedged under the hull, e.g. standing in a ditch, slows the tank down. The engine does this without the ramming too; now most of them die quickly, but Alyx is protected and a Hunter still brakes the tank for a moment.
- Ammunition is unlimited. The tank cannot be repaired.
- The machine-gun and gun sounds come from other weapons, because there are no genuine ones under CC0. They were chosen by spectrum and waveform, without listening.
- The effects use particles and sprites built into Garry's Mod. They are not bundled with the addon.
