-- Aiming rays and shell flight, shared so the crosshair shows exactly what the server will do.

local Config = KV128.Config
local MAX_AIM_DISTANCE = 32768 -- the longest line that fits into a map

-- A point right at the turning axis would send the turret anywhere.
local MIN_AIM_DISTANCE = 150
-- Used when the view pivot is inside something, like a low ceiling, and the ray cannot see anything.
local BLIND_AIM_DISTANCE = 2000
local BARREL_LENGTH = 210

--- Shell position after a time of flight.
function KV128.GetShellPosition(origin, velocity, time)
	local pos = origin + velocity * time
	pos.z = pos.z - 0.5 * Config.Cannon.ShellGravity * time * time

	return pos
end

--- Entities that rays starting at the tank must ignore: the tank, its seats and its crew.
function KV128.GetTraceFilter(tank)
	local filter = { tank }

	for _, child in ipairs(tank:GetChildren()) do
		filter[#filter + 1] = child

		local occupant = child:IsVehicle() and child:GetDriver()
		if IsValid(occupant) then filter[#filter + 1] = occupant end
	end

	return filter
end

--- Muzzle of the 128 mm gun, or the point in front of a wall the long barrel reaches through.
-- The client can pass its smoothed pose parameters, as for KV128.GetMuzzle.
function KV128.GetClearMuzzle(tank, aim)
	local pos, ang = KV128.GetMuzzle(tank, "cannon", aim)
	local direction = ang:Forward()
	local tr = util.TraceLine({
		start = pos - direction * BARREL_LENGTH,
		endpos = pos,
		filter = KV128.GetTraceFilter(tank),
		mask = MASK_SHOT,
	})

	return tr.Hit and tr.HitPos - direction * 4 or pos, ang
end

--- World point all camera rays of a station pass through.
function KV128.GetViewPivot(tank, station)
	return KV128.ToWorld(tank, station.ViewPivot, station.ViewFrame == "turret")
end

--- Point the player looks at. The camera distance does not matter, because it sits on the same ray.
function KV128.GetAimPoint(tank, station, viewAngles)
	local pivot = KV128.GetViewPivot(tank, station)
	local direction = viewAngles:Forward()
	local tr = util.TraceLine({
		start = pivot,
		endpos = pivot + direction * MAX_AIM_DISTANCE,
		filter = KV128.GetTraceFilter(tank),
		mask = MASK_SHOT,
	})
	local distance = tr.StartSolid and BLIND_AIM_DISTANCE or math.max(tr.Fraction * MAX_AIM_DISTANCE, MIN_AIM_DISTANCE)

	return pivot + direction * distance
end

--- Raises the aim point by the drop of a shell with the given speed on its way there.
function KV128.CompensateDrop(origin, target, speed)
	local time = origin:Distance(target) / speed

	return target + Vector(0, 0, 0.5 * Config.Cannon.ShellGravity * time * time)
end
