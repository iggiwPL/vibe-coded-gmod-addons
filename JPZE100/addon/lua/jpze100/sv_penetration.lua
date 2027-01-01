-- Decides what a 170 mm shell does to the armour it hits.

local Penetration = JPZE100.Config.Penetration
local UNITS_PER_METER = 39.37
local LVS_PLATE_CLASS = "lvs_armor"
local MIN_COSINE = 0.05 -- keeps the resistance of a grazed plate finite

--- Thickness in mm a shell pierces straight on after flying the given number of units.
function JPZE100.GetPenetration(shell, distance)
	local meters = distance / UNITS_PER_METER
	local points = shell.Penetration
	local previous = points[1]

	for _, point in ipairs(points) do
		if meters <= point[1] then
			return math.Remap(meters, previous[1], math.max(point[1], previous[1] + 1), previous[2], point[2])
		end

		previous = point
	end

	return previous[2]
end

--- Share of full health a piercing hit takes. The bigger the surplus, the worse the damage.
local function getHealthShare(shell, penetration, resistance)
	local surplus = math.Clamp(penetration / resistance, 1, shell.FullDamageRatio)

	return math.Remap(surplus, 1, shell.FullDamageRatio, Penetration.MinHealthShare, 1)
end

--- Tests a shell against the plate it hits on a target from JPZE100.GetArmoredTarget.
-- Returns "pierced", "bounced" or "stopped", and the mm of armour in the way.
function JPZE100.TestPlate(target, shell, penetration, tr, direction)
	local thickness, cosine = JPZE100.GetPlate(target, tr, direction)
	local resistance = thickness / cosine
	local angle = math.deg(math.acos(math.min(cosine, 1)))

	-- A shell much wider than the plate is thick breaks it instead of glancing off.
	local overmatch = shell.Caliber > thickness * Penetration.OvermatchRatio

	if shell.CanBounce and angle > Penetration.BounceAngle and not overmatch then return "bounced", resistance end

	return penetration < resistance and "stopped" or "pierced", resistance
end

--- Works out a hit of a 170 mm shell. Returns the result and, if it pierced, the damage to deal.
function JPZE100.ResolveHit(target, shell, penetration, tr, direction)
	local result, resistance = JPZE100.TestPlate(target, shell, penetration, tr, direction)
	if result ~= "pierced" then return result end

	local health = math.min(target.MaxHealth, Penetration.MaxCountedHealth)

	return result, math.max(shell.Damage, health * getHealthShare(shell, penetration, resistance))
end

--- Deals a hit of a 170 mm shell to an LVS vehicle, or to the part of it that was struck.
--[[ LVS finds the plate itself and decides whether the shell pierces it. Then it scales the damage down by the
	health of the plate, so a big surplus would be worth nothing. That is why each plate of the vehicle raises the
	damage of this one hit to the share of health a simfphys vehicle would lose.
]]
function JPZE100.DamageLVSVehicle(vehicle, part, shell, penetration, tr, damage)
	local cosine = math.max(math.abs(tr.HitNormal:Dot(damage:GetDamageForce():GetNormalized())), MIN_COSINE)
	local originals = {}

	for _, plate in ipairs(ents.FindByClass(LVS_PLATE_CLASS)) do
		if plate:GetBase() ~= vehicle then continue end

		local takeDamage = plate.TakeTransmittedDamage
		originals[plate] = takeDamage

		plate.TakeTransmittedDamage = function(self, dmginfo)
			local pierced = takeDamage(self, dmginfo)
			if not pierced then return pierced end

			local resistance = self:GetIgnoreForce() / Penetration.LvsForcePerMm / cosine
			local health = vehicle:GetMaxHP()
			-- Undoes the scaling that follows. The extra point makes up for rounding, which would leave a sliver of health.
			local wanted = (health * getHealthShare(shell, penetration, resistance) + 1) * (health + self:GetMaxHP()) / health
			dmginfo:SetDamage(math.max(dmginfo:GetDamage(), wanted))

			return pierced
		end
	end

	part:TakeDamageInfo(damage)

	for plate, takeDamage in pairs(originals) do
		if IsValid(plate) then plate.TakeTransmittedDamage = takeDamage end
	end
end
