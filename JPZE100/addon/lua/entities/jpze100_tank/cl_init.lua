-- Client side of the tank: setup, frame and drawing. The parts are in the other cl_ files.

include("shared.lua")
include("cl_animation.lua")
include("cl_sounds.lua")
include("cl_effects.lua")

--- Runs when the tank is created on this client.
function ENT:Initialize()
	self:InitializeAnimation()
	self:InitializeSounds()
	self:InitializeEffects()
end

--- Runs every frame while the tank is in the range of the server's updates.
function ENT:Think()
	local dt = FrameTime()

	-- No time passes while the game is paused.
	if dt > 0 then
		self:UpdateMotion(dt)
		self:UpdateSuspension(dt)
		self:UpdateSounds(dt)
		self:UpdateEffects()
	end

	-- Has to be asked for on every call, also during a pause: the engine never calls Think again otherwise,
	-- which would leave the guns, wheels and sounds of the tank frozen.
	self:SetNextClientThink(CurTime())

	return true
end

--- The pose is set right before drawing, so it always fits the frame.
function ENT:Draw()
	self:ApplyPose()
	self:DrawModel()
end

--- Sounds and lights do not belong to the entity and would stay behind.
function ENT:OnRemove()
	self:StopSounds()
	self:RemoveHeadlight()
end

-- Out of sight of the server's updates, Think no longer runs, so nothing may be left playing.
hook.Add("NotifyShouldTransmit", "JPZE100.Dormancy", function(ent, shouldTransmit)
	if shouldTransmit or ent:GetClass() ~= JPZE100.TankClass then return end

	ent:StopSounds()
	ent:RemoveHeadlight()
end)
