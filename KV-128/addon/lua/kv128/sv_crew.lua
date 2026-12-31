-- Crew input, seat changes and protection of the people inside.

local ACTION_LIMIT_INTERVAL = 0.1
local EXIT_HULL_MIN, EXIT_HULL_MAX = Vector(-17, -17, 0), Vector(17, 17, 73)

-- Local positions tried one after another when somebody leaves the tank.
local EXIT_POINTS = {
	Vector(0, 125, 10), Vector(0, -125, 10), Vector(-80, 125, 10), Vector(-80, -125, 10),
	Vector(-175, 0, 10), Vector(175, 45, 10), Vector(-70, 0, 75), Vector(0, 0, 145),
}

util.AddNetworkString("KV128.Action")

-- Requests of the crew ----------------------------------------------------------------------------

-- Requests sent by cl_input.lua. Each handler gets (tank, player, station index, parameter).
local ACTIONS = {
	[KV128.ACTION_SEAT] = function(tank, ply, _, parameter)
		tank:SwitchSeat(ply, parameter)
	end,
	[KV128.ACTION_SHELL] = function(tank, _, station)
		if KV128.Config.Stations[station].PrimaryGun == "cannon" then tank:CycleShellType() end
	end,
	[KV128.ACTION_LIGHTS] = function(tank, _, station)
		if station == 1 then tank:ToggleLights() end
	end,
}

net.Receive("KV128.Action", function(_, ply)
	local action, parameter = net.ReadUInt(2), net.ReadUInt(4)

	-- A longer wait is left over from the clock of the previous map.
	local wait = (ply.KV128NextAction or 0) - CurTime()
	if wait > 0 and wait <= ACTION_LIMIT_INTERVAL then return end
	ply.KV128NextAction = CurTime() + ACTION_LIMIT_INTERVAL

	local tank, station = KV128.GetCrewInfo(ply)
	local handler = ACTIONS[action]
	if tank and handler then handler(tank, ply, station, parameter) end
end)

-- Entering and leaving ----------------------------------------------------------------------------

-- Sets the view of a new crew member and starts the engine for a driver.
hook.Add("PlayerEnteredVehicle", "KV128.EnterTank", function(ply, seat)
	local tank, station = KV128.GetSeatInfo(seat)
	if not tank then return end

	-- Looking where the gun already points keeps the turret from swinging around on its own.
	local gun = KV128.Config.Stations[station].PrimaryGun
	local yaw = gun == "hullmg" and 0 or tank:GetTurretYaw()
	local view = Angle(0, tank:LocalToWorldAngles(Angle(0, yaw, 0)).y, 0)

	ply:SetEyeAngles(view)
	ply.KV128AimAngles = view
	tank:OnCrewChanged()
end)

--- Everything of the tank but its cage, which may be turned towards an exit.
local function getExitFilter(filter)
	local result = {}
	for _, ent in ipairs(filter) do
		if ent:GetClass() ~= KV128.CageClass then result[#result + 1] = ent end
	end

	return result
end

--- World position with room for a player next to or on top of the tank. The last point is the emergency exit.
local function findExit(tank)
	local filter = KV128.GetTraceFilter(tank)
	local exitFilter = getExitFilter(filter)
	local center = tank:LocalToWorld(Vector(0, 0, 60))

	for _, point in ipairs(EXIT_POINTS) do
		local pos = tank:LocalToWorld(point)
		local space = util.TraceHull({
			start = pos, endpos = pos, mins = EXIT_HULL_MIN, maxs = EXIT_HULL_MAX,
			filter = exitFilter, mask = MASK_PLAYERSOLID,
		})
		-- A free spot behind a wall is no exit.
		local way = util.TraceLine({ start = center, endpos = pos + Vector(0, 0, 40), filter = filter, mask = MASK_PLAYERSOLID })

		if not space.StartSolid and not way.Hit then return pos end
	end

	return tank:LocalToWorld(EXIT_POINTS[#EXIT_POINTS])
end

-- Puts the player next to the tank, unless they are only changing seats.
hook.Add("PlayerLeaveVehicle", "KV128.LeaveTank", function(ply, seat)
	local tank = KV128.GetSeatInfo(seat)
	if not tank then return end

	ply.KV128AimAngles = nil
	tank:OnCrewChanged(ply)
	if tank.IsSwitchingSeat then return end

	ply:SetPos(findExit(tank))
	ply:SetVelocity(tank:GetVelocity() - ply:GetVelocity())
	ply:SetEyeAngles(Angle(0, ply:EyeAngles().y, 0))
end)

-- Protection --------------------------------------------------------------------------------------

-- The crew only gets hurt when the tank is destroyed. Two hooks, because an addon that returns a value
-- from one of them keeps the later callbacks of that hook from running.
hook.Add("EntityTakeDamage", "KV128.ProtectCrew", function(target)
	if target:IsPlayer() and KV128.GetCrewInfo(target) then return true end
end)

hook.Add("PlayerShouldTakeDamage", "KV128.ProtectCrew", function(ply)
	if KV128.GetCrewInfo(ply) then return false end
end)
