--[[ What makes LVS vehicles different from every other target of the KV-128.

	LVS keeps its own list of armour plates and decides what a shell pierces. Two things need help:
		1. A pierced LVS plate swallows most of the damage, so a Tiger would survive three clean hits.
		   KV128.GetLVSHealthShare tells how much health a hit should have taken by our own rules.
		2. An LVS vehicle is made of many entities that all pass damage on to the hull, so an ordinary
		   explosion would hurt it a dozen times. KV128.BlastDamage hurts it once.

	Nothing here needs LVS to be installed.
]]

local PLATE_CLASS = "lvs_armor"
local TRACK_CLASS = "lvs_wheeldrive_trackphysics"

local LVS_STRAIGHT_HIT = 0.9 -- cosine of the impact angle from which LVS ignores the slope
local TRACK_REACH = 100      -- units behind the track in which the hull has to be
local BLAST_FORCE = 60000    -- only gives the blast a direction, as explosions ignore the thickness

-- entity.m_takedamage of the engine: whether anything can hurt the entity
local TAKE_DAMAGE = "m_takedamage"
local DAMAGE_NO = 0

-- Direct hits -------------------------------------------------------------------------------------

--- Health of every armour plate of an LVS vehicle, with the plates as keys.
function KV128.GetLVSPlates(vehicle)
	local plates = {}

	for _, plate in ipairs(ents.FindByClass(PLATE_CLASS)) do
		if plate:GetBase() == vehicle then plates[plate] = plate:GetHP() end
	end

	return plates
end

--- The plate that has lost health since KV128.GetLVSPlates, or nil if the shell met none.
local function findPiercedPlate(platesBefore)
	for plate, health in pairs(platesBefore) do
		if IsValid(plate) and plate:GetHP() < health then return plate end
	end
end

--- Normal of the armour behind the point that was hit, or nil if the shell only tore through a track.
local function getArmorNormal(vehicle, tr, direction)
	if tr.Entity:GetClass() ~= TRACK_CLASS then return tr.HitNormal end

	local hull = util.TraceLine({
		start = tr.HitPos,
		endpos = tr.HitPos + direction * TRACK_REACH,
		filter = vehicle,
		whitelist = true,
		ignoreworld = true,
	})

	return hull.Hit and hull.HitNormal or nil
end

--- Share of full health that a shell which LVS let through takes, by the rules for all other vehicles.
-- platesBefore is the result of KV128.GetLVSPlates from just before the hit.
function KV128.GetLVSHealthShare(vehicle, platesBefore, shell, penetration, tr, direction)
	local normal = getArmorNormal(vehicle, tr, direction)
	if not normal then return 0 end

	local plate = findPiercedPlate(platesBefore)
	if not plate then return 1 end

	local cosine = math.abs(normal:Dot(direction))
	local thickness = math.max(plate:GetIgnoreForce() / KV128.Config.Penetration.LvsForcePerMm, 1)
	local resistance = cosine > LVS_STRAIGHT_HIT and thickness or thickness / math.max(cosine, 0.05)

	return KV128.GetHealthShare(shell, penetration, resistance)
end

-- Explosions --------------------------------------------------------------------------------------

--- Hurts one LVS vehicle with an explosion. Walls of the map protect it.
local function blastVehicle(vehicle, inflictor, attacker, center, radius, amount)
	local nearest = vehicle:NearestPoint(center)
	local falloff = 1 - math.min(nearest:Distance(center) / radius, 1)
	if falloff == 0 or util.TraceLine({ start = center, endpos = nearest, mask = MASK_SOLID_BRUSHONLY }).Hit then return end

	-- LVS looks for the plate right behind the damage position, so it has to lie on the vehicle itself.
	local middle = vehicle:WorldSpaceCenter()
	local surface = util.TraceLine({ start = center, endpos = middle, filter = vehicle, whitelist = true, ignoreworld = true })

	local damage = DamageInfo()
	damage:SetInflictor(inflictor)
	damage:SetAttacker(attacker)
	damage:SetDamageType(DMG_BLAST)
	damage:SetDamage(amount * falloff)
	damage:SetDamagePosition(surface.Hit and surface.HitPos or nearest)
	damage:SetDamageForce((middle - center):GetNormalized() * BLAST_FORCE)
	vehicle:TakeDamageInfo(damage)
end

--- Like util.BlastDamage, but an LVS vehicle feels the explosion once and not once for each of its parts.
function KV128.BlastDamage(inflictor, attacker, center, radius, amount)
	local vehicles, parts = {}, {}

	for _, ent in ipairs(ents.FindInSphere(center, radius)) do
		local vehicle = KV128.FindLVSVehicle(ent)

		if vehicle and not ent:IsPlayer() then
			vehicles[vehicle] = true
			parts[ent] = ent:GetInternalVariable(TAKE_DAMAGE)
			ent:SetSaveValue(TAKE_DAMAGE, DAMAGE_NO)
		end
	end

	local damage = DamageInfo()
	damage:SetInflictor(inflictor)
	damage:SetAttacker(attacker)
	damage:SetDamageType(DMG_BLAST)
	damage:SetDamage(amount)
	damage:SetDamagePosition(center)
	util.BlastDamageInfo(damage, center, radius)

	for ent, previous in pairs(parts) do
		if IsValid(ent) then ent:SetSaveValue(TAKE_DAMAGE, previous) end
	end

	for vehicle in pairs(vehicles) do
		if IsValid(vehicle) then blastVehicle(vehicle, inflictor, attacker, center, radius, amount) end
	end
end
