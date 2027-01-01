-- Shot of the 170 mm gun: flash, jets through the muzzle brake, powder smoke, dust off the ground.

-- The brake is a sleeve with four rows of holes all around it, so the gas leaves it as a ring.
local BRAKE_OFFSET = 13       -- the middle of the holes lies this far behind the muzzle
local BRAKE_SWEEP = 0.2       -- how much the brake turns the gas backwards
local BRAKE_JETS = 8          -- one for each line of holes
local DUST_HEIGHT = 260       -- the pressure wave reaches ground this far below the muzzle

-- Two rings of dust, under the front and the rear half, follow the long hull better than a single one.
local HULL_RING_OFFSET = 80
local HULL_RING_RADIUS = 100

local FLASH_COLOR = Color(255, 196, 120)

--- Directions in which the gas leaves the holes of the brake.
local function getBrakeJets(ang)
	local jets, right, up, back = {}, ang:Right(), ang:Up(), ang:Forward() * -BRAKE_SWEEP
	for i = 1, BRAKE_JETS do
		local turn = math.rad(i / BRAKE_JETS * 360)
		jets[i] = right * math.cos(turn) + up * math.sin(turn) + back
	end

	return jets
end

--- Fire out of the muzzle and, in a ring, out of the holes of the brake.
local function emitFlash(pos, forward, jets)
	JPZE100.EmitGlow(pos + forward * 55, 620, 0.11, FLASH_COLOR)

	for i = 0, 6 do
		JPZE100.EmitMuzzleFlash(pos + forward * (16 + i * 34), 104 - i * 9, 156 - i * 14, forward * 500, math.Rand(0.07, 0.13))
	end

	for _ = 1, 14 do
		JPZE100.EmitFireball(pos + forward * math.Rand(10, 190), 34, math.Rand(72, 124), forward * math.Rand(250, 1250), 0.25)
	end

	local brake = pos - forward * BRAKE_OFFSET
	for _, jet in ipairs(jets) do
		for i = 1, 3 do
			JPZE100.EmitMuzzleFlash(brake + jet * i * 17, 26, 48, jet * 700, math.Rand(0.07, 0.12), 75)
		end
		JPZE100.EmitFireball(brake + jet * 32, 18, 58, jet * 600, 0.2)
	end

	JPZE100.EmitSparkShower(pos, forward, 0.22, 30, 1700)
	JPZE100.EmitLight(0, pos + forward * 40, FLASH_COLOR, 7, 1400, 0.18)
end

--- Powder smoke, thrown out the same ways.
local function emitSmoke(pos, forward, jets)
	for _ = 1, 40 do
		local velocity = forward * (60 + 1100 * math.random() ^ 1.6) + VectorRand() * 70
		JPZE100.EmitSmoke(pos + forward * math.Rand(0, 60), 40, math.Rand(140, 215), math.random(165, 200), 2.7, velocity, 70)
	end

	for _, jet in ipairs(jets) do
		for _ = 1, 5 do
			local velocity = jet * (40 + 560 * math.random() ^ 1.5) + VectorRand() * 40
			JPZE100.EmitSmoke(pos - forward * BRAKE_OFFSET, 24, math.Rand(90, 150), 185, 2.2, velocity, 60)
		end
	end
end

--- The pressure wave raises dust below the muzzle, and the jolt shakes it off the ground around the hull.
local function emitGroundDust(pos, tank)
	local below = util.TraceLine({ start = pos, endpos = pos - vector_up * DUST_HEIGHT, mask = MASK_SOLID_BRUSHONLY })
	if below.Hit then
		JPZE100.EmitDustWave(below.HitPos, below.HitNormal, JPZE100.GetSurface(below.MatType), 40, 760, 26)
	end

	for side = -1, 1, 2 do
		local center = tank:LocalToWorld(Vector(side * HULL_RING_OFFSET, 0, 20))
		local hull = util.TraceLine({ start = center, endpos = center - vector_up * 60, mask = MASK_SOLID_BRUSHONLY })
		if hull.Hit then
			JPZE100.EmitDustWave(hull.HitPos, hull.HitNormal, JPZE100.GetSurface(hull.MatType), HULL_RING_RADIUS, 180, 10)
		end
	end
end

--- Started by the tank itself, once it stands where it is drawn in this frame.
function EFFECT:Init(data)
	local tank = data:GetEntity()
	local pos, ang = JPZE100.GetClearMuzzle(tank, tank.Aim)
	local forward, jets = ang:Forward(), getBrakeJets(ang)

	emitGroundDust(pos, tank)
	emitSmoke(pos, forward, jets)
	emitFlash(pos, forward, jets)
end

--- Everything is made of particles, so the effect itself is done after Init.
function EFFECT:Think()
	return false
end

function EFFECT:Render() end
