--[[ Explosions of the addon: shells, and the ammunition of a destroyed tank.

	The game itself hurts everything around. Two kinds of vehicles get their share separately:
		The Hunter-Chopper of Half-Life 2 ignores ordinary blasts.
		An LVS vehicle would feel one blast several times, because its turret, tracks and wheels are entities of
		their own and each of them passes the damage on to the hull.
]]

-- LVS vehicles ignore DMG_SONIC and use it for the same purpose themselves.
local BLAST_WITHOUT_LVS = bit.bor(DMG_BLAST, DMG_SONIC)

-- About what the game gives its own explosions. LVS ignores weak hits and looks for the plate along the force.
local LVS_BLAST_FORCE = 30000

--- Damage info for one victim of a blast from JPZE100.DealBlast.
local function createDamage(blast, amount, damageType)
	local damage = DamageInfo()
	damage:SetAttacker(blast.Attacker)
	damage:SetInflictor(blast.Inflictor)
	damage:SetDamageType(damageType)
	damage:SetDamage(amount)
	damage:SetDamagePosition(blast.Center)

	return damage
end

--- Point of an LVS vehicle that faces the blast. Its hit boxes are smaller than the box around the model.
local function getFacingPoint(vehicle, center)
	local tr = util.TraceLine({
		start = center,
		endpos = vehicle:WorldSpaceCenter(),
		filter = { vehicle },
		whitelist = true,
		ignoreworld = true,
	})

	return tr.Hit and tr.HitPos or vehicle:NearestPoint(center)
end

--- Deals the whole blast to an LVS vehicle that was struck by the shell, where the shell struck it.
local function hurtStruckVehicle(blast, vehicle)
	local damage = createDamage(blast, blast.Damage, DMG_BLAST)
	damage:SetDamagePosition(blast.Hit.HitPos)
	damage:SetDamageForce(blast.Direction * LVS_BLAST_FORCE)

	JPZE100.GetLVSPart(blast.Hit.Entity, vehicle):TakeDamageInfo(damage)
end

--- Deals the blast to a vehicle nearby: less with the distance, nothing behind a wall.
local function hurtNearbyVehicle(blast, vehicle, isHelicopter)
	local point = isHelicopter and vehicle:NearestPoint(blast.Center) or getFacingPoint(vehicle, blast.Center)
	local falloff = 1 - math.min(point:Distance(blast.Center) / blast.Radius, 1)
	local wall = util.TraceLine({ start = blast.Center, endpos = point, mask = MASK_SOLID_BRUSHONLY })
	if falloff == 0 or wall.Hit then return end

	local damage = createDamage(blast, blast.Damage * falloff, isHelicopter and DMG_AIRBOAT or DMG_BLAST)
	damage:SetDamagePosition(point)
	if not isHelicopter then
		damage:SetDamageForce((vehicle:WorldSpaceCenter() - blast.Center):GetNormalized() * LVS_BLAST_FORCE)
	end

	vehicle:TakeDamageInfo(damage)
end

--- Hurts everything around a point.
--[[ Fields of the blast:
	Center, Radius, Damage: the damage is that in the middle and drops to nothing at the radius.
	Attacker, Inflictor: who gets the credit.
	Hit, Direction: trace result and direction of flight of a shell that exploded on something. Optional.
]]
function JPZE100.DealBlast(blast)
	local struck = blast.Hit and JPZE100.FindLVSVehicle(blast.Hit.Entity)
	local damageType = DMG_BLAST
	local helicopters, vehicles = {}, {}

	for _, ent in ipairs(ents.FindInSphere(blast.Center, blast.Radius)) do
		local vehicle = JPZE100.FindLVSVehicle(ent)

		if vehicle then
			damageType = BLAST_WITHOUT_LVS
			if vehicle ~= struck then vehicles[vehicle] = true end
		elseif JPZE100.IsHelicopter(ent) then
			helicopters[#helicopters + 1] = ent
		end
	end

	util.BlastDamageInfo(createDamage(blast, blast.Damage, damageType), blast.Center, blast.Radius)

	if IsValid(struck) then hurtStruckVehicle(blast, struck) end

	for vehicle in pairs(vehicles) do
		if IsValid(vehicle) then hurtNearbyVehicle(blast, vehicle, false) end
	end

	for _, helicopter in ipairs(helicopters) do
		if IsValid(helicopter) then hurtNearbyVehicle(blast, helicopter, true) end
	end
end
