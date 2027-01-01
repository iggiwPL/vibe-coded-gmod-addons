-- Sound scripts. The files are cut from CC0 recordings by tools/build_sounds.py, sources in CLAUDE.md.

--- Registers "JPZE100.<name>". Level is the loudness in dB and sets how far the sound carries.
-- Pitch is in percent, or { lowest, highest } to vary it. The ")" makes the sound stereo-positioned in the world.
local function add(name, file, channel, level, volume, pitch)
	sound.Add({
		name = "JPZE100." .. name,
		sound = ")jpze100/" .. file .. ".wav",
		channel = channel,
		level = level,
		volume = volume or 1,
		pitch = pitch or 100,
	})
end

add("EngineIdle", "engine_idle_loop", CHAN_STATIC, 80, 0.8)
add("EngineRun", "engine_run_loop", CHAN_STATIC, 88, 0.9)
add("EngineStart", "engine_start", CHAN_AUTO, 82)
add("EngineStop", "engine_stop", CHAN_AUTO, 80)
add("Tracks", "tracks_loop", CHAN_STATIC, 82, 0.8)
add("Traverse", "traverse_loop", CHAN_STATIC, 68, 0.5)
add("Cannon", "cannon_fire", CHAN_WEAPON, 140, 1, { 84, 91 }) -- lower than recorded, for the bigger gun
add("Reload", "cannon_reload", CHAN_AUTO, 72)
add("MG42", "mg42_fire", CHAN_AUTO, 105, 0.9, { 97, 103 })
add("Explosion", "explosion", CHAN_AUTO, 130, 1, { 92, 106 })
add("ArmorHit", "armor_hit", CHAN_AUTO, 110, 1, { 92, 108 })
add("Ricochet", "armor_hit", CHAN_AUTO, 110, 0.8, { 135, 150 })
add("Switch", "switch", CHAN_AUTO, 65, 0.7)
