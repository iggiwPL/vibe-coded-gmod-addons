-- Groups of particles shared by the effects: thrown up ground, dust waves, spark showers.

-- IsLoose: ground that tracks and shells can throw up. IsMetal: gives sparks instead.
local EARTH = { Dust = Color(122, 108, 88), Debris = Color(74, 60, 45), IsLoose = true }
local SAND = { Dust = Color(178, 160, 126), Debris = Color(150, 130, 96), IsLoose = true }
local SNOW = { Dust = Color(225, 230, 236), Debris = Color(215, 220, 226), IsLoose = true }
local STONE = { Dust = Color(152, 147, 140), Debris = Color(140, 136, 130) }
local METAL = { Dust = Color(96, 94, 92), Debris = Color(60, 58, 56), IsMetal = true }

local SURFACES = {
	[MAT_DIRT] = EARTH, [MAT_GRASS] = EARTH, [MAT_FOLIAGE] = EARTH,
	[MAT_SAND] = SAND, [MAT_SNOW] = SNOW,
	[MAT_METAL] = METAL, [MAT_VENT] = METAL, [MAT_GRATE] = METAL, [MAT_COMPUTER] = METAL,
}

local SPARK_COLORS = { Color(255, 240, 200), Color(255, 205, 120), Color(255, 160, 70) }

--- What a surface throws up when something hits it: colors, and whether it is loose ground or metal.
function JPZE100.GetSurface(materialType)
	return SURFACES[materialType] or STONE
end

--- Looks for the surface next to a point of impact.
function JPZE100.FindSurface(pos, normal)
	local tr = util.TraceLine({ start = pos + normal * 8, endpos = pos - normal * 16, mask = MASK_SHOT })

	return JPZE100.GetSurface(tr.MatType)
end

--- Dust pushed outwards along the ground by a pressure wave.
function JPZE100.EmitDustWave(pos, normal, surface, radius, speed, count)
	local angles = normal:Angle()
	local right, up = angles:Right(), angles:Up()

	for i = 1, count do
		local turn = math.rad(i / count * 360 + math.Rand(-12, 12))
		local direction = right * math.cos(turn) + up * math.sin(turn)
		local velocity = direction * speed * math.Rand(0.35, 1.1) + normal * speed * 0.08

		JPZE100.EmitDust(pos + direction * radius, 20, math.Rand(70, 120), surface.Dust, 1.9, velocity, 150)
	end
end

--- Column of earth thrown up by a shell, with clods falling back down.
function JPZE100.EmitGroundBurst(pos, normal, surface, scale)
	for _ = 1, 56 * scale do
		local height = math.random() ^ 1.4 -- most of the earth stays low
		local velocity = (normal * height + VectorRand() * 0.2 * (1.3 - height)) * 1100 * math.sqrt(scale)
		local color = math.random() < 0.65 and surface.Debris or surface.Dust

		local particle = JPZE100.EmitDust(pos, 20 * scale, math.Rand(55, 95) * scale, color, 1.9, velocity, 250)
		if particle then
			particle:SetAirResistance(120)
			particle:SetGravity(Vector(0, 0, -260))
		end
	end

	for _ = 1, 34 * scale do
		local velocity = (normal + VectorRand() * 0.55) * math.Rand(250, 850) * math.sqrt(scale)
		JPZE100.EmitDebris(pos + normal * 4, velocity, math.Rand(1.5, 6) * scale, surface.Debris)
	end
end

--- Glowing splinters spraying around a direction. Spread 0 is a narrow jet, 1 a half sphere.
function JPZE100.EmitSparkShower(pos, direction, spread, count, speed)
	for _ = 1, count do
		local velocity = (direction + VectorRand() * spread) * speed * math.Rand(0.25, 1)
		JPZE100.EmitSpark(pos, velocity, math.Rand(0.3, 1.1), math.Rand(1.4, 3.4), SPARK_COLORS[math.random(#SPARK_COLORS)])
	end
end
