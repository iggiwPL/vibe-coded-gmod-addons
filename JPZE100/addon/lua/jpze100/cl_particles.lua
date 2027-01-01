-- Single particles all effects are made of: smoke, dust, fire, flashes, sparks and debris.
-- Every texture ships with Garry's Mod itself. Bigger groups of them are in cl_blasts.lua.
-- Common parameters: sizes in units at the beginning and end of the lifetime, alpha from 0 to 255.

-- Number of variants of each texture; every particle picks one at random.
local SMOKE_TEXTURES = 9
local FIRE_TEXTURES = 5
local FIREBALL_TEXTURES = 2
local MUZZLE_FLASH_TEXTURES = 4
local EMBER_TEXTURES = 3
local DEBRIS_TEXTURES = 2

-- Accelerations
local SMOKE_LIFT = Vector(9, 4, 25)     -- rises and drifts with a light wind
local DUST_LIFT = Vector(9, 4, -6)
local FALL = Vector(0, 0, -600)
local EMBER_LIFT = Vector(12, 6, 30)

local FIRE_COLOR = Color(255, 195, 120)
local WHITE = Color(255, 255, 255)

local emitter

--- All particles share one emitter. The game may remove it, for example when the map is cleaned up.
local function getEmitter(pos)
	if not IsValid(emitter) then emitter = ParticleEmitter(pos) end
	emitter:SetPos(pos)

	return emitter
end

--- Adds a particle that fades out over its lifetime, or returns nil when the engine has none left.
local function addParticle(texture, pos, velocity, lifetime, startSize, endSize, alpha, color)
	local particle = getEmitter(pos):Add(texture, pos)
	if not particle then return end

	particle:SetVelocity(velocity)
	particle:SetDieTime(lifetime)
	particle:SetStartSize(startSize)
	particle:SetEndSize(endSize)
	particle:SetStartAlpha(alpha)
	particle:SetEndAlpha(0)
	particle:SetColor(color.r, color.g, color.b)
	particle:SetRoll(math.Rand(0, 360))

	return particle
end

-- Smoke and dust ----------------------------------------------------------------------------------

--- Cloud of dust in the given color. It spreads and settles.
function JPZE100.EmitDust(pos, startSize, endSize, color, lifetime, velocity, alpha)
	local texture = "particle/smokesprites_000" .. math.random(SMOKE_TEXTURES)
	local spread = VectorRand() * startSize * 0.6 + Vector(0, 0, startSize)
	local particle = addParticle(texture, pos, (velocity or vector_origin) + spread,
		lifetime * math.Rand(0.8, 1.2), startSize, endSize, alpha or 170, color)
	if not particle then return end

	particle:SetRollDelta(math.Rand(-0.5, 0.5))
	particle:SetAirResistance(90)
	particle:SetGravity(DUST_LIFT)

	return particle
end

--- Rising smoke puff. Shade 0 is black, 255 white.
function JPZE100.EmitSmoke(pos, startSize, endSize, shade, lifetime, velocity, alpha)
	local particle = JPZE100.EmitDust(pos, startSize, endSize, Color(shade, shade, shade), lifetime, velocity, alpha)
	if particle then particle:SetGravity(SMOKE_LIFT) end

	return particle
end

-- Fire and flashes --------------------------------------------------------------------------------

--- Short flame.
function JPZE100.EmitFire(pos, size, velocity, lifetime)
	local texture = "particles/flamelet" .. math.random(FIRE_TEXTURES)
	local particle = addParticle(texture, pos, (velocity or Vector(0, 0, 60)) + VectorRand() * size * 0.5,
		(lifetime or 0.6) * math.Rand(0.7, 1.2), size, size * 0.3, 255, FIRE_COLOR)
	if particle then particle:SetAirResistance(120) end
end

--- Billowing fire of an explosion.
function JPZE100.EmitFireball(pos, startSize, endSize, velocity, lifetime)
	local texture = "effects/fire_cloud" .. math.random(FIREBALL_TEXTURES)
	local particle = addParticle(texture, pos, velocity, lifetime * math.Rand(0.7, 1.2), startSize, endSize, 255, FIRE_COLOR)
	if not particle then return end

	particle:SetRollDelta(math.Rand(-2, 2))
	particle:SetAirResistance(200)
end

--- Burst of burning powder gas. With a length it is drawn out along its velocity.
function JPZE100.EmitMuzzleFlash(pos, startSize, endSize, velocity, lifetime, length)
	local texture = "effects/muzzleflash" .. math.random(MUZZLE_FLASH_TEXTURES)
	local particle = addParticle(texture, pos, velocity, lifetime, startSize, endSize, 255, WHITE)
	if not particle or not length then return end

	particle:SetStartLength(length * 0.5)
	particle:SetEndLength(length)
end

--- Soft glare around a flash.
function JPZE100.EmitGlow(pos, size, lifetime, color)
	addParticle("sprites/light_glow02_add", pos, vector_origin, lifetime, size, size * 0.5, 255, color)
end

-- Splinters and debris ----------------------------------------------------------------------------

--- Glowing splinter that draws a streak and falls to the ground.
function JPZE100.EmitSpark(pos, velocity, lifetime, size, color)
	local particle = addParticle("effects/spark", pos, velocity, lifetime, size, 0, 255, color)
	if not particle then return end

	local length = math.Clamp(velocity:Length() * 0.035, size * 2, 55)
	particle:SetStartLength(length)
	particle:SetEndLength(length * 0.3)
	particle:SetAirResistance(40)
	particle:SetGravity(FALL)
	particle:SetCollide(true)
	particle:SetBounce(0.35)
end

--- Burning flakes carried up by hot air.
function JPZE100.EmitEmbers(pos, size, velocity, lifetime)
	local texture = "effects/fire_embers" .. math.random(EMBER_TEXTURES)
	local particle = addParticle(texture, pos, velocity, lifetime * math.Rand(0.6, 1.2), size, size * 1.6, 255, WHITE)
	if not particle then return end

	particle:SetRollDelta(math.Rand(-1, 1))
	particle:SetAirResistance(60)
	particle:SetGravity(EMBER_LIFT)
end

--- Clod of earth or piece of stone.
function JPZE100.EmitDebris(pos, velocity, size, color)
	local texture = "effects/fleck_cement" .. math.random(DEBRIS_TEXTURES)
	local particle = addParticle(texture, pos, velocity, math.Rand(1.2, 2.4), size, size, 255, color)
	if not particle then return end

	particle:SetRollDelta(math.Rand(-9, 9))
	particle:SetAirResistance(20)
	particle:SetGravity(FALL)
	particle:SetCollide(true)
	particle:SetBounce(0.2)
end

-- Light -------------------------------------------------------------------------------------------

--- Short light on the surroundings. Lights with the same key replace each other.
function JPZE100.EmitLight(key, pos, color, brightness, radius, lifetime)
	local light = DynamicLight(key)
	if not light then return end

	light.pos = pos
	light.r, light.g, light.b = color.r, color.g, color.b
	light.brightness = brightness
	light.size = radius
	light.decay = radius / lifetime
	light.dietime = CurTime() + lifetime
end
