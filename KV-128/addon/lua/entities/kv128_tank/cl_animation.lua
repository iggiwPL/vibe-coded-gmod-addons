-- Moves wheels, tracks, turret and guns through the pose parameters of the model.

local Geometry = KV128.Geometry
local Config = KV128.Config

local SUSPENSION_DISTANCE = 4000    -- wheels of tanks farther away stay still
local AIM_SMOOTHING = 18
local WHEEL_SMOOTHING = 14
local MAX_STEP = 250                -- larger jumps between frames are teleports
local TRACE_UP = Config.Suspension.TraceUp

-- Room for the barrel at every turret angle. The model's own bounds only fit it pointing forward.
local RENDER_MIN, RENDER_MAX = Vector(-260, -280, -10), Vector(310, 280, 200)

-- Pose parameter of the model = function of the tank that returns the networked angle
local AIM_PARAMETERS = {
	turret_yaw = "GetTurretYaw",
	gun_pitch = "GetGunPitch",
	mg42_yaw = "GetMG42Yaw",
	mg42_pitch = "GetMG42Pitch",
	hullmg_yaw = "GetHullMGYaw",
	hullmg_pitch = "GetHullMGPitch",
}

-- Pose parameter of each wheel = its lowest point in model space
local WHEELS = {}
for side, centers in pairs({ l = Geometry.WheelsL, r = Geometry.WheelsR }) do
	for i, center in ipairs(centers) do
		WHEELS["susp_" .. side .. i] = Vector(center.x, center.y, 0)
	end
end

--- Sets the values the other functions update every frame:
-- Aim: smoothed gun angles, also used for muzzle effects. WheelHeights: height of each wheel above rest.
-- TrackTravelL/R: distance each track has run. VisualSpeed, TurnSpeed: for sounds, dust and the HUD.
function ENT:InitializeAnimation()
	self:SetRenderBounds(RENDER_MIN, RENDER_MAX)
	self.TrackTravelL, self.TrackTravelR = 0, 0
	self.VisualSpeed = 0
	self.LastPos, self.LastYaw = self:GetPos(), self:GetAngles().y

	self.Aim, self.WheelHeights = {}, {}
	for name, getter in pairs(AIM_PARAMETERS) do self.Aim[name] = self[getter](self) end
	for name in pairs(WHEELS) do self.WheelHeights[name] = 0 end
end

--- Share of the way to a target covered in one frame, independent of the frame rate.
local function smoothing(rate, dt)
	return 1 - math.exp(-rate * dt)
end

--- Moves tracks and guns on by one frame.
-- Track travel follows from how the hull really moved, so nothing has to be networked.
function ENT:UpdateMotion(dt)
	local pos, ang = self:GetPos(), self:GetAngles()
	local step = (pos - self.LastPos):Dot(ang:Forward())
	local turn = math.rad(math.AngleDifference(ang.y, self.LastYaw)) * Geometry.TrackGauge / 2
	self.LastPos, self.LastYaw = pos, ang.y

	if math.abs(step) > MAX_STEP then return end

	self.TrackTravelL = self.TrackTravelL + step - turn
	self.TrackTravelR = self.TrackTravelR + step + turn
	self.VisualSpeed = Lerp(smoothing(8, dt), self.VisualSpeed, step / dt)
	self.TurnSpeed = math.abs(turn) / dt

	local aimBlend = smoothing(AIM_SMOOTHING, dt)
	for name, getter in pairs(AIM_PARAMETERS) do
		self.Aim[name] = math.NormalizeAngle(LerpAngle(aimBlend, Angle(0, self.Aim[name], 0), Angle(0, self[getter](self), 0)).y)
	end
end

--- Lets every wheel follow the ground under it. Only for show: the server has its own suspension.
function ENT:UpdateSuspension(dt)
	if not KV128.IsNearPlayer(self, SUSPENSION_DISTANCE) then return end

	local up = self:GetUp()
	local travel = Geometry.WheelTravel
	local blend = smoothing(WHEEL_SMOOTHING, dt)
	local trace = {}
	local query = { filter = self:GetGroundFilter(), mask = MASK_SOLID, output = trace }

	for name, wheel in pairs(WHEELS) do
		local rest = self:LocalToWorld(wheel)
		query.start = rest + up * TRACE_UP
		query.endpos = rest - up * travel
		util.TraceLine(query)

		local height = trace.StartSolid and 0 or TRACE_UP - trace.Fraction * (TRACE_UP + travel)
		self.WheelHeights[name] = Lerp(blend, self.WheelHeights[name], math.Clamp(height, -travel, travel))
	end
end

--- Barrel position after a shot: 1 is fully back.
function ENT:GetRecoil()
	local elapsed = (CurTime() - self:GetLastShotTime()) / Config.Cannon.RecoilTime
	if self:GetLastShotTime() == 0 or elapsed < 0 or elapsed > 1 then return 0 end

	local snap = 0.08 -- share of the time the barrel needs to jump back

	return elapsed < snap and elapsed / snap or 1 - math.ease.InOutSine((elapsed - snap) / (1 - snap))
end

--- Passes everything on to the model.
function ENT:ApplyPose()
	local radius = Geometry.WheelRadius

	for name, value in pairs(self.Aim) do self:SetPoseParameter(name, value) end
	for name, value in pairs(self.WheelHeights) do self:SetPoseParameter(name, value) end

	self:SetPoseParameter("wheels_l", math.deg(self.TrackTravelL / radius) % 360)
	self:SetPoseParameter("wheels_r", math.deg(self.TrackTravelR / radius) % 360)
	self:SetPoseParameter("gun_recoil", self:GetRecoil())
	self:InvalidateBoneCache()
end
