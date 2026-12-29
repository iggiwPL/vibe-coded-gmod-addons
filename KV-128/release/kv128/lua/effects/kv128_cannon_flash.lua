-- Shot of the 128 mm gun: flash, jets through the muzzle brake, powder smoke, dust off the ground.

local BRAKE_OFFSET = 14       -- the side windows of the brake lie this far behind the muzzle
local BRAKE_SWEEP = 0.35      -- how much the brake turns the gas backwards
local DUST_HEIGHT = 220       -- the pressure wave reaches ground this far below the muzzle
local HULL_RADIUS = 105
local FLASH_COLOR = Color(255, 196, 120)
local SABOT_COLOR = Color(120, 118, 112)

--- Fire out of the muzzle and, in two jets, out of the sides of the brake.
local function emitFlash(pos, forward, right)
	KV128.EmitGlow(pos + forward * 45, 460, 0.1, FLASH_COLOR)

	for i = 0, 6 do
		KV128.EmitMuzzleFlash(pos + forward * (14 + i * 27), 80 - i * 7, 120 - i * 11, forward * 500, math.Rand(0.07, 0.13))
	end

	for _ = 1, 14 do
		KV128.EmitFireball(pos + forward * math.Rand(10, 150), 26, math.Rand(55, 95), forward * math.Rand(200, 1000), 0.22)
	end

	for side = -1, 1, 2 do
		local jet = right * side - forward * BRAKE_SWEEP
		for i = 1, 4 do
			KV128.EmitMuzzleFlash(pos - forward * BRAKE_OFFSET + jet * i * 16, 30, 54, jet * 700, math.Rand(0.07, 0.12), 90)
		end
		KV128.EmitFireball(pos - forward * BRAKE_OFFSET + jet * 34, 20, 62, jet * 600, 0.18)
	end

	KV128.EmitSparkShower(pos, forward, 0.22, 22, 1500)
	KV128.EmitLight(0, pos + forward * 40, FLASH_COLOR, 6, 1100, 0.16)
end

--- Powder smoke, thrown out the same three ways.
local function emitSmoke(pos, forward, right)
	for _ = 1, 40 do
		local velocity = forward * (60 + 1100 * math.random() ^ 1.6) + VectorRand() * 70
		KV128.EmitSmoke(pos + forward * math.Rand(0, 60), 32, math.Rand(110, 170), math.random(165, 200), 2.3, velocity, 70)
	end

	for side = -1, 1, 2 do
		local jet = right * side - forward * BRAKE_SWEEP
		for _ = 1, 15 do
			local velocity = jet * (40 + 700 * math.random() ^ 1.5) + VectorRand() * 40
			KV128.EmitSmoke(pos - forward * BRAKE_OFFSET, 24, math.Rand(85, 135), 185, 2, velocity, 70)
		end
	end
end

--- The pressure wave raises dust below the muzzle, and the jolt shakes it off the ground around the hull.
local function emitGroundDust(pos, tank)
	local below = util.TraceLine({ start = pos, endpos = pos - vector_up * DUST_HEIGHT, mask = MASK_SOLID_BRUSHONLY })
	if below.Hit then
		KV128.EmitDustWave(below.HitPos, below.HitNormal, KV128.GetSurface(below.MatType), 30, 620, 22)
	end

	local center = tank:GetPos() + vector_up * 20
	local hull = util.TraceLine({ start = center, endpos = center - vector_up * 60, mask = MASK_SOLID_BRUSHONLY })
	if hull.Hit then
		KV128.EmitDustWave(hull.HitPos, hull.HitNormal, KV128.GetSurface(hull.MatType), HULL_RADIUS, 160, 14)
	end
end

--- The sabot of the APDS shell breaks up in front of the muzzle.
local function emitSabot(pos, forward)
	for _ = 1, 5 do
		local velocity = forward * math.Rand(900, 1500) + VectorRand() * 260
		KV128.EmitDebris(pos + forward * 60, velocity, math.Rand(3, 5), SABOT_COLOR)
	end
end

--- Started by the tank itself, once it stands where it is drawn in this frame.
function EFFECT:Init(data)
	local tank = data:GetEntity()
	local pos, ang = KV128.GetClearMuzzle(tank, tank.Aim)
	local forward, right = ang:Forward(), ang:Right()

	emitGroundDust(pos, tank)
	emitSmoke(pos, forward, right)
	emitFlash(pos, forward, right)
	if tank:GetShell().HasSabot then emitSabot(pos, forward) end
end

--- Everything is made of particles, so the effect itself is done after Init.
function EFFECT:Think()
	return false
end

function EFFECT:Render() end
