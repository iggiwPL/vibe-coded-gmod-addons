-- Crew input, seat changes and protection of the people inside.

local ACTION_LIMIT_INTERVAL = 0.1
local EXIT_HULL_MIN, EXIT_HULL_MAX = Vector(-17, -17, 0), Vector(17, 17, 73)

-- Local positions tried one after another when somebody leaves the tank.
local EXIT_POINTS = {
	Vector(0, 125, 10), Vector(0, -125, 10), Vector(-110, 125, 10), Vector(-110, -125, 10),
	Vector(-210, 0, 10), Vector(210, 50, 10), Vector(70, 48, 85), Vector(-60, 0, 145),
}

util.AddNetworkString("JPZE100.Action")

-- Requests of the crew ----------------------------------------------------------------------------

-- Requests sent by cl_input.lua. Each handler gets (tank, player, station index, parameter).
local ACTIONS = {
	[JPZE100.ACTION_SEAT] = function(tank, ply, _, parameter)
		tank:SwitchSeat(ply, parameter)
	end,
	[JPZE100.ACTION_SHELL] = function(tank, _, station)
		if JPZE100.Config.Stations[station].PrimaryGun == "cannon" then tank:CycleShellType() end
	end,
	[JPZE100.ACTION_LIGHTS] = function(tank, _, station)
		if station == 1 then tank:ToggleLights() end
	end,
}

net.Receive("JPZE100.Action", function(_, ply)
	local action, parameter = net.ReadUInt(2), net.ReadUInt(4)

	-- A longer wait is left over from the clock of the previous map.
	local wait = (ply.JPZE100NextAction or 0) - CurTime()
	if wait > 0 and wait <= ACTION_LIMIT_INTERVAL then return end
	ply.JPZE100NextAction = CurTime() + ACTION_LIMIT_INTERVAL

	local tank, station = JPZE100.GetCrewInfo(ply)
	local handler = ACTIONS[action]
	if tank and handler then handler(tank, ply, station, parameter) end
end)

-- Entering and leaving ----------------------------------------------------------------------------

-- Sets the view of a new crew member and starts the engine for a driver.
hook.Add("PlayerEnteredVehicle", "JPZE100.EnterTank", function(ply, seat)
	local tank, station = JPZE100.GetSeatInfo(seat)
	if not tank then return end

	-- Looking where the gun already points keeps it from swinging around on its own.
	local mount = JPZE100.Mounts[JPZE100.Config.Stations[station].PrimaryGun]
	local yaw = tank[mount.GetYaw](tank)
	local view = Angle(0, tank:LocalToWorldAngles(Angle(0, yaw, 0)).y, 0)

	ply:SetEyeAngles(view)
	ply.JPZE100AimAngles = view
	tank:OnCrewChanged()
end)

--- World position with room for a player next to or on top of the tank. The last point is the emergency exit.
local function findExit(tank)
	local filter = JPZE100.GetTraceFilter(tank)
	local center = tank:LocalToWorld(Vector(0, 0, 60))

	for _, point in ipairs(EXIT_POINTS) do
		local pos = tank:LocalToWorld(point)
		local space = util.TraceHull({
			start = pos, endpos = pos, mins = EXIT_HULL_MIN, maxs = EXIT_HULL_MAX,
			filter = filter, mask = MASK_PLAYERSOLID,
		})
		-- A free spot behind a wall is no exit.
		local way = util.TraceLine({ start = center, endpos = pos + Vector(0, 0, 40), filter = filter, mask = MASK_PLAYERSOLID })

		if not space.StartSolid and not way.Hit then return pos end
	end

	return tank:LocalToWorld(EXIT_POINTS[#EXIT_POINTS])
end

-- Puts the player next to the tank, unless they are only changing seats.
hook.Add("PlayerLeaveVehicle", "JPZE100.LeaveTank", function(ply, seat)
	local tank = JPZE100.GetSeatInfo(seat)
	if not tank then return end

	ply.JPZE100AimAngles = nil
	tank:OnCrewChanged(ply)
	if tank.IsSwitchingSeat then return end

	ply:SetPos(findExit(tank))
	ply:SetVelocity(tank:GetVelocity() - ply:GetVelocity())
	ply:SetEyeAngles(Angle(0, ply:EyeAngles().y, 0))
end)

-- Protection --------------------------------------------------------------------------------------

-- The crew only gets hurt when the tank is destroyed. Two hooks, because an addon that returns a value
-- from one of them keeps the later callbacks of that hook from running.
hook.Add("EntityTakeDamage", "JPZE100.ProtectCrew", function(target)
	if target:IsPlayer() and JPZE100.GetCrewInfo(target) then return true end
end)

hook.Add("PlayerShouldTakeDamage", "JPZE100.ProtectCrew", function(ply)
	if JPZE100.GetCrewInfo(ply) then return false end
end)
