-- Hit of a 128 mm shell. Armour gives a spray of sparks, the ground a column of earth.
-- Scale is the EffectScale of the shell type in sh_config.lua.

local FLASH_COLOR = Color(255, 205, 135)

--- Flash and fireball of the explosive charge.
local function emitFire(pos, normal, scale)
	KV128.EmitGlow(pos + normal * 20, 420 * scale, 0.12, FLASH_COLOR)

	for _ = 1, 4 do
		KV128.EmitMuzzleFlash(pos + VectorRand() * 14 * scale, 60 * scale, 110 * scale, normal * 200, math.Rand(0.07, 0.12))
	end

	for _ = 1, 14 * scale do
		local velocity = (normal + VectorRand() * 0.9) * math.Rand(150, 750) * scale
		KV128.EmitFireball(pos + normal * 55 * scale, 24 * scale, math.Rand(55, 90) * scale, velocity, 0.28)
	end
end

--- Dark smoke that stays when the fire is gone.
local function emitSmoke(pos, normal, scale)
	for _ = 1, 26 * scale do
		local velocity = (normal + VectorRand() * 0.7) * math.Rand(30, 420) * scale
		KV128.EmitSmoke(pos + normal * 20, 30 * scale, math.Rand(110, 170) * scale, math.random(45, 90), 3.6, velocity, 135)
	end
end

--- Attachment: shell type. Flags: 1 if the shell has hit armour.
function EFFECT:Init(data)
	local pos, normal = data:GetOrigin(), data:GetNormal()
	local shell = KV128.Config.Shells[data:GetAttachment()]
	if not shell then return end

	local scale = shell.EffectScale
	local hitArmor = data:GetFlags() == 1
	local surface = hitArmor and KV128.GetSurface(MAT_METAL) or KV128.FindSurface(pos, normal)

	sound.Play("KV128.Explosion", pos)

	if surface.IsMetal then
		KV128.EmitSparkShower(pos, normal, 0.85, 60 + 60 * scale, 1200)
	else
		KV128.EmitGroundBurst(pos, normal, surface, scale)
		KV128.EmitDustWave(pos + normal * 6, normal, surface, 30 * scale, 800 * scale, math.floor(36 * scale))
	end

	emitSmoke(pos, normal, scale)
	emitFire(pos, normal, scale)
	KV128.EmitLight(0, pos + normal * 40, FLASH_COLOR, 6, 1000 * scale, 0.2)
end

--- Everything is made of particles, so the effect itself is done after Init.
function EFFECT:Think()
	return false
end

function EFFECT:Render() end
