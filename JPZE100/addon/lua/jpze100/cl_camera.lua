-- Camera of the crew stations. It looks along the mouse direction through the station's view pivot,
-- so the middle of the screen is always the point the guns are laid on.

local SIGHT_FOV = 22
local SIGHT_SENSITIVITY = 0.35
local MAX_DISTANCE = 750             -- of the camera behind the view pivot
local CAMERA_HULL = Vector(6, 6, 6)  -- keeps the camera this far away from walls

-- State of the local player's camera
local view = {
	Station = nil,      -- index the distance belongs to
	Distance = 0,
	Sight = false,
	FreeLook = false,   -- the player looks around while the guns stay still
	Angles = Angle(),
}

-- State -------------------------------------------------------------------------------------------

--- Switches between the camera behind the tank and the magnifying gun sight.
function JPZE100.ToggleSight()
	view.Sight = not view.Sight
end

--- Whether the player looks through the gun sight.
function JPZE100.IsSightActive()
	return view.Sight
end

--- Whether the player looks around while the guns stay still.
function JPZE100.IsFreeLookActive()
	return view.FreeLook
end

--- Moves the camera closer (negative step) or farther away.
function JPZE100.ChangeViewDistance(step)
	view.Distance = math.Clamp(view.Distance + step, 0, MAX_DISTANCE)
end

--- Whether an entity is close enough to the local player to be worth animating.
-- EyePos() is only valid while rendering, so it cannot be used in Think.
function JPZE100.IsNearPlayer(ent, distance)
	return ent:GetPos():DistToSqr(LocalPlayer():GetPos()) < distance * distance
end

--- Resets the camera for a new station, or for nil when the player has left the tank.
local function enterStation(index)
	view.Station = index
	view.Sight = false
	view.Distance = index and JPZE100.Config.Stations[index].ViewDistance or 0
end

-- Input -------------------------------------------------------------------------------------------

--- Lets go of the free look key when it is not really held. Switching to another window with Alt+Tab
-- can leave it pressed for the game, which would lock the guns.
local function releaseStuckFreeLook(cmd)
	if not cmd:KeyDown(IN_WALK) then return end

	local key = input.LookupBinding("+walk")
	local code = key and input.GetKeyCode(key)
	if code and code > 0 and not input.IsButtonDown(code) then cmd:RemoveKey(IN_WALK) end
end

-- Runs every frame, also between ticks, which keeps the camera smooth.
hook.Add("CreateMove", "JPZE100.Camera", function(cmd)
	local tank, index = JPZE100.GetCrewInfo(LocalPlayer())
	if index ~= view.Station then enterStation(index) end
	if not tank then return end

	view.Angles = cmd:GetViewAngles()
	releaseStuckFreeLook(cmd)
	view.FreeLook = cmd:KeyDown(IN_WALK)
end)

-- View --------------------------------------------------------------------------------------------

-- Places the camera behind the view pivot, or right at it when looking through the sight.
hook.Add("CalcView", "JPZE100.Camera", function(ply, _, _, fov)
	local tank, index = JPZE100.GetCrewInfo(ply)
	if not tank or ply:GetViewEntity() ~= ply then return end

	local station = JPZE100.Config.Stations[index]
	local pivot = JPZE100.GetViewPivot(tank, station)
	local origin = pivot

	if not view.Sight and view.Distance > 0 then
		origin = util.TraceHull({
			start = pivot,
			endpos = pivot - view.Angles:Forward() * view.Distance,
			mins = -CAMERA_HULL, maxs = CAMERA_HULL,
			filter = JPZE100.GetTraceFilter(tank),
			mask = MASK_SOLID_BRUSHONLY,
		}).HitPos
	end

	return {
		origin = origin,
		angles = view.Angles,
		fov = view.Sight and SIGHT_FOV or fov,
		znear = 2,
		drawviewer = false,
	}
end)

-- The sight magnifies, so the mouse has to turn the view more slowly.
hook.Add("AdjustMouseSensitivity", "JPZE100.Camera", function()
	if view.Sight and JPZE100.GetCrewInfo(LocalPlayer()) then return SIGHT_SENSITIVITY end
end)

-- The crew sits inside.
hook.Add("PrePlayerDraw", "JPZE100.HideCrew", function(ply)
	if JPZE100.GetCrewInfo(ply) then return true end
end)
