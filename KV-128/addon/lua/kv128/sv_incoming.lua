--[[ Shells of simfphys and LVS vehicles against the armour of the KV-128.

	Used by entities/kv128_tank/sv_damage.lua. The way of a hit:
		1. KV128.GetIncomingPenetration tells how much armour the shell pierces.
		2. KV128.StopsShell compares that with the plate, by the same rules as for the 128 mm shells.
		3. Explosions have no penetration. KV128.IsVehicleBlast marks them, so the tank can weaken them.
]]

-- Weaker shells of a listed vehicle come from its secondary weapons.
local MAIN_GUN_DAMAGE = 1000

-- { damage, mm }, for unknown vehicles and secondary weapons. Follows what the listed guns do in simfphys.
local PENETRATION_BY_DAMAGE = {
	{ 0, 0 }, { 100, 20 }, { 200, 37 }, { 1500, 50 }, { 1900, 59 }, { 2700, 77 },
	{ 3000, 100 }, { 3500, 133 }, { 5000, 191 }, { 10000, 400 },
}

local HIGH_EXPLOSIVE_PENETRATION = 10

local BLAST = bit.bor(DMG_BLAST, DMG_SONIC) -- LVS sends most of its explosions as DMG_SONIC

-- Small enough never to break a plate instead of glancing off.
local INCOMING_SHELL = { Caliber = 0, CanBounce = true }

-- Penetration of the shell ------------------------------------------------------------------------

--- Reads the table above, with a straight line between its points.
local function getPenetrationByDamage(damage)
	local previous = PENETRATION_BY_DAMAGE[1]

	for _, point in ipairs(PENETRATION_BY_DAMAGE) do
		if damage <= point[1] then
			return math.Remap(damage, previous[1], math.max(point[1], previous[1] + 1), previous[2], point[2])
		end

		previous = point
	end

	return previous[2]
end

--- Penetration in mm. The vehicle is nil when it no longer exists, and the damage has to do.
local function getSimfphysPenetration(vehicle, damage, blastDamage)
	if blastDamage > damage then return HIGH_EXPLOSIVE_PENETRATION end

	local gun = vehicle and damage >= MAIN_GUN_DAMAGE and KV128.FindBySimfphysName(KV128.VehicleGuns, vehicle)

	return gun and gun.Penetration or getPenetrationByDamage(damage)
end

--- Whether the damage is an explosion and not a direct hit.
local function isBlast(dmginfo)
	return bit.band(dmginfo:GetDamageType(), BLAST) ~= 0
end

--- Armour in mm that a hit from a simfphys or LVS vehicle pierces, or nil if it comes from anything else.
function KV128.GetIncomingPenetration(dmginfo)
	-- The engine deals explosions as traces too, but they have no penetration.
	if isBlast(dmginfo) then return end

	local inflictor = dmginfo:GetInflictor()
	if not IsValid(inflictor) then return end

	-- LVS stores the penetration as bullet force and lowers it with the distance on its own.
	if KV128.FindLVSVehicle(inflictor) then
		return dmginfo:GetDamageForce():Length() / KV128.Config.Penetration.LvsForcePerMm
	end

	-- A flying simfphys shell knows the vehicle that fired it. Its machine guns fire straight from the vehicle.
	local isShell = isentity(inflictor.AttackingEnt) and isnumber(inflictor.BlastDamage)
	local vehicle = KV128.FindSimfphysVehicle(isShell and inflictor.AttackingEnt or inflictor)
	if not isShell and not vehicle then return end

	return getSimfphysPenetration(vehicle, dmginfo:GetDamage(), isShell and inflictor.BlastDamage or 0)
end

-- Effect on the tank ------------------------------------------------------------------------------

--- Whether the damage is an explosion caused by a simfphys or LVS vehicle.
function KV128.IsVehicleBlast(dmginfo)
	if not isBlast(dmginfo) then return false end

	local inflictor = dmginfo:GetInflictor()
	if not IsValid(inflictor) then return false end

	-- Howitzer shells, rockets and bombs of LVS are entities of their own and explode in their own name.
	if inflictor.lvsProjectile then return true end

	return (KV128.FindSimfphysVehicle(inflictor) or KV128.FindLVSVehicle(inflictor)) ~= nil
end

--- Whether the armour of a KV-128 keeps out a shell of another vehicle.
function KV128.StopsShell(tank, penetration, normal, direction)
	local target = KV128.GetArmoredTarget(tank)

	return KV128.TestPlate(target, INCOMING_SHELL, penetration, normal, direction) ~= "pierced"
end
