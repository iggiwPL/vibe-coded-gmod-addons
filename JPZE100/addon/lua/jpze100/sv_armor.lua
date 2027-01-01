--[[ Finds out what a shell has hit: which vehicle, which plate of it, and how thick that is.

	JPZE100.GetArmoredTarget(entity) describes the vehicle, JPZE100.GetPlate(target, ...) the plate.
	simfphys vehicles only know health points themselves; their armour is listed in sv_vehicle_data.lua.
	A profile is a table with the thickness in mm: Front, Side, Rear, Top. The one of the JPZE100 is in sh_config.lua
	and has a list of plates by height instead of each number.
]]

local OWN_ARMOR = JPZE100.Config.Armor.Plates

-- Used when the name says nothing.
local UNKNOWN_TANK = { Front = 90, Side = 50, Rear = 45, Top = 20 }
local LIGHT_ARMOR = { Front = 15, Side = 10, Rear = 10, Top = 8 }
local NO_ARMOR = { Front = 2, Side = 2, Rear = 2, Top = 2 }
local UNKNOWN_TANK_HEALTH = 7000

-- The Hunter-Chopper of Half-Life 2 ignores every damage type but the one of the airboat gun.
local HELICOPTER_CLASS = "npc_helicopter"
-- Big Combine machines and the damage type each of them accepts.
local COMBINE_DAMAGE_TYPES = {
	[HELICOPTER_CLASS] = DMG_AIRBOAT,
	npc_combinegunship = DMG_BLAST,
	npc_strider = DMG_BLAST,
}
local SIMFPHYS_CLASS = "gmod_sent_vehicle_fphysics_base"
local LVS_PREFIX = "lvs_" -- of all entity classes of LVS

-- A plate counts as roof (or floor) when its normal points up or down by at least this much, as a cosine.
-- The front plate of a modern tank lies almost flat, so it is only a roof when hit from above or below.
local FLAT_NORMAL = 0.985
local ROOF_NORMAL = 0.8
local PLUNGING_SHOT = 0.5 -- how steeply the shell has to come in for that
local MIN_COSINE = 0.05 -- keeps the resistance of a grazed plate finite

-- Recognising vehicles by name --------------------------------------------------------------------

--- Lower case letters and digits only, as the patterns are written: "KV-85 (1943)" becomes "kv851943".
local function simplify(name)
	return (string.lower(name):gsub("[^%w]", ""))
end

--- First entry with a pattern that occurs in the simplified name, or nil.
local function findByName(entries, name)
	for _, entry in ipairs(entries) do
		for _, pattern in ipairs(entry.Names) do
			if string.find(name, pattern, 1, true) then return entry end
		end
	end
end

--- Finds the first entry of a list from sv_vehicle_data.lua that fits the name of a simfphys vehicle.
-- The name in the spawn menu says more than the internal one, so it is tried first.
function JPZE100.FindBySimfphysName(entries, vehicle)
	local spawnName = vehicle:GetSpawn_List()
	local listed = list.Get("simfphys_vehicles")[spawnName]

	return listed and findByName(entries, simplify(listed.Name or "")) or findByName(entries, simplify(spawnName))
end

--- Armour of a simfphys vehicle: by name, or guessed from its health when the name says nothing.
local function getSimfphysProfile(vehicle)
	if not vehicle.IsArmored then return NO_ARMOR end

	local profile = JPZE100.FindBySimfphysName(JPZE100.ArmorProfiles, vehicle)
	if profile then return profile end

	return vehicle:GetMaxHealth() >= UNKNOWN_TANK_HEALTH and UNKNOWN_TANK or LIGHT_ARMOR
end

--- World direction of the front. The models of simfphys vehicles do not all face the same way.
local function getSimfphysForward(vehicle)
	local data = vehicle.VehicleData
	local angle = data and data.LocalAngForward or angle_zero

	return vehicle:LocalToWorldAngles(angle):Forward()
end

-- Finding the vehicle -----------------------------------------------------------------------------

--- What an entity is attached to. Turrets and other parts are usually parented to their vehicle.
-- LVS holds its turrets, tracks and wheels with constraints instead. They know the vehicle as their base.
local function getHolder(ent)
	local parent = ent:GetParent()
	local isLVSPart = string.StartWith(ent:GetClass(), LVS_PREFIX) and isfunction(ent.GetBase)

	return not IsValid(parent) and isLVSPart and ent:GetBase() or parent
end

--- Vehicle an entity is or belongs to, or nil.
local function findVehicle(ent)
	while IsValid(ent) do
		local class = ent:GetClass()
		if class == JPZE100.TankClass or class == SIMFPHYS_CLASS or COMBINE_DAMAGE_TYPES[class] or ent.LVS then return ent end

		ent = getHolder(ent)
	end
end

--- Returns the simfphys vehicle an entity is or belongs to, or nil.
function JPZE100.FindSimfphysVehicle(ent)
	local vehicle = findVehicle(ent)

	return vehicle and vehicle:GetClass() == SIMFPHYS_CLASS and vehicle or nil
end

--- Returns the LVS vehicle an entity is or belongs to, or nil.
function JPZE100.FindLVSVehicle(ent)
	local vehicle = findVehicle(ent)

	return vehicle and vehicle.LVS and vehicle or nil
end

--- The entity that has to take the damage of a hit on an LVS vehicle.
-- A turret, track or wheel passes it on to the hull itself, in the way LVS wants it for this part.
function JPZE100.GetLVSPart(ent, vehicle)
	return isfunction(ent.GetBase) and ent or vehicle
end

--- Whether only DMG_AIRBOAT can hurt the entity.
function JPZE100.IsHelicopter(ent)
	return ent:GetClass() == HELICOPTER_CLASS
end

--- Describes the vehicle that owns the entity, or returns nil if it is not a known vehicle.
--[[ Fields of the result:
	Entity: the vehicle, which is not always the entity that was hit.
	IsLVS: set for LVS vehicles, which have no other fields, because they check their armour themselves.
	Profile, Forward: thickness of the plates and the direction the front one faces.
	MaxHealth, DamageType: for the damage of a piercing hit.
	HasFixedLoss: the game ignores the amount of damage, see ENT:DamageTarget of the shell.
]]
function JPZE100.GetArmoredTarget(ent)
	local vehicle = findVehicle(ent)
	if not vehicle then return end

	if vehicle.LVS then return { Entity = vehicle, IsLVS = true } end

	if vehicle:GetClass() == JPZE100.TankClass then
		return {
			Entity = vehicle,
			Profile = OWN_ARMOR,
			Forward = vehicle:GetForward(),
			MaxHealth = vehicle:GetMaxHullHealth(),
			DamageType = DMG_DIRECT,
		}
	end

	local combineDamageType = COMBINE_DAMAGE_TYPES[vehicle:GetClass()]
	if combineDamageType then
		return {
			Entity = vehicle,
			Profile = NO_ARMOR,
			Forward = vehicle:GetForward(),
			MaxHealth = vehicle:GetMaxHealth(),
			DamageType = combineDamageType,
			-- The game takes a set share of health per hit from the others, however strong the hit is.
			HasFixedLoss = not JPZE100.IsHelicopter(vehicle),
		}
	end

	return {
		Entity = vehicle,
		Profile = getSimfphysProfile(vehicle),
		Forward = getSimfphysForward(vehicle),
		MaxHealth = vehicle:GetMaxHealth(),
		DamageType = DMG_DIRECT,
	}
end

-- Finding the plate -------------------------------------------------------------------------------

--- Thickness in one entry of a profile: a number, or plates above each other on the JPZE100.
local function getThickness(target, entry, position)
	if isnumber(entry) then return entry end

	local height = target.Entity:WorldToLocal(position).z
	for _, plate in ipairs(entry) do
		if height <= plate[1] then return plate[2] end
	end
end

--- Thickness of the plate that was hit and the cosine of the impact angle (1 = straight on).
-- Takes the trace result of the hit, or a table with its HitPos and HitNormal.
function JPZE100.GetPlate(target, tr, direction)
	local profile, normal = target.Profile, tr.HitNormal
	-- Sheet metal stops nothing, however flat the shell comes in.
	if profile == NO_ARMOR then return NO_ARMOR.Side, 1 end

	local up = target.Entity:GetUp()
	local steepness = normal:Dot(up)

	if math.abs(steepness) > FLAT_NORMAL
		or math.abs(steepness) > ROOF_NORMAL and math.abs(direction:Dot(up)) > PLUNGING_SHOT then
		return getThickness(target, profile.Top, tr.HitPos), math.max(math.abs(normal:Dot(direction)), MIN_COSINE)
	end

	-- The slope is part of the profile, so only the horizontal angle counts here.
	local flatNormal = (normal - up * steepness):GetNormalized()
	local flatDirection = (direction - up * direction:Dot(up)):GetNormalized()
	local facing = flatNormal:Dot(target.Forward)
	local entry = profile.Side

	if facing > 0.7 then
		entry = profile.Front
	elseif facing < -0.7 then
		entry = profile.Rear
	end

	return getThickness(target, entry, tr.HitPos), math.max(math.abs(flatNormal:Dot(flatDirection)), MIN_COSINE)
end
