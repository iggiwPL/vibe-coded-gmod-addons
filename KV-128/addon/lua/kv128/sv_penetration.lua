-- Decides what a 128 mm shell does to the armour it hits.

local Penetration = KV128.Config.Penetration
local UNITS_PER_METER = 39.37

--- Thickness in mm a shell pierces straight on after flying the given number of units.
function KV128.GetPenetration(shell, distance)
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
function KV128.GetHealthShare(shell, penetration, resistance)
	local surplus = math.Clamp(penetration / resistance, 1, shell.FullDamageRatio)

	return math.Remap(surplus, 1, shell.FullDamageRatio, Penetration.MinHealthShare, 1)
end

--- Tests a shell against the plate it hits on a target from KV128.GetArmoredTarget.
-- Returns "pierced", "bounced" or "stopped", and the mm of armour in the way.
function KV128.TestPlate(target, shell, penetration, normal, direction)
	local thickness, cosine = KV128.GetPlate(target, normal, direction)
	local resistance = thickness / cosine
	local angle = math.deg(math.acos(math.min(cosine, 1)))

	-- A shell much wider than the plate is thick breaks it instead of glancing off.
	local overmatch = shell.Caliber > thickness * Penetration.OvermatchRatio

	if shell.CanBounce and angle > Penetration.BounceAngle and not overmatch then return "bounced", resistance end

	return penetration < resistance and "stopped" or "pierced", resistance
end

--- Works out a hit of a 128 mm shell. Returns the result and, if it pierced, the damage to deal.
function KV128.ResolveHit(target, shell, penetration, normal, direction)
	local result, resistance = KV128.TestPlate(target, shell, penetration, normal, direction)
	if result ~= "pierced" then return result end

	local health = math.min(target.MaxHealth, Penetration.MaxCountedHealth)

	return result, math.max(shell.Damage, health * KV128.GetHealthShare(shell, penetration, resistance))
end
