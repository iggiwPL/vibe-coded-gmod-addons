-- Looping sounds of engine, tracks and the drive that lays the gun. Single sounds are played by the server.

local FULL_SPEED = JPZE100.Config.Drive.MaxForwardSpeed
local TRAVERSE_HOLD = 0.15 -- keeps the traverse sound from flickering

--- Loops: sounds playing now, by name. EngineLoad: 0 idling, 1 full load.
function ENT:InitializeSounds()
	self.Loops = {}
	self.EngineLoad = 0
	self.LastGunYaw = self:GetGunYaw()
	self.TraverseSoundUntil = 0
end

--- Starts, updates or fades a loop depending on its volume.
function ENT:SetLoop(name, volume, pitch)
	local loop = self.Loops[name]

	if volume <= 0.01 then
		if loop then
			loop:Stop()
			self.Loops[name] = nil
		end

		return
	end

	if not loop then
		loop = CreateSound(self, "JPZE100." .. name)
		loop:PlayEx(volume, pitch)
		self.Loops[name] = loop
	else
		loop:ChangeVolume(volume, 0.05)
		loop:ChangePitch(pitch, 0.05)
	end
end

--- Fades between idling and running engine, and follows speed and gun with the other loops.
function ENT:UpdateSounds(dt)
	local movement = math.Clamp((math.abs(self.VisualSpeed) + (self.TurnSpeed or 0)) / FULL_SPEED, 0, 1)
	local load = self:GetEngineOn() and math.max(self:GetThrottle() * 0.55, movement) or 0
	self.EngineLoad = math.Approach(self.EngineLoad, load, dt * 1.2)

	local engine = self:GetEngineOn() and 1 or 0
	self:SetLoop("EngineIdle", engine * (1 - self.EngineLoad) ^ 0.5 * 0.8, 95 + self.EngineLoad * 60)
	self:SetLoop("EngineRun", engine * self.EngineLoad ^ 0.5, 62 + self.EngineLoad * 48)
	self:SetLoop("Tracks", movement, 65 + movement * 55)

	if math.abs(math.AngleDifference(self:GetGunYaw(), self.LastGunYaw)) > 0.02 then
		self.TraverseSoundUntil = CurTime() + TRAVERSE_HOLD
	end
	self.LastGunYaw = self:GetGunYaw()
	self:SetLoop("Traverse", CurTime() < self.TraverseSoundUntil and 0.5 or 0, 100)
end

--- Ends all loops. They start again with the next UpdateSounds.
function ENT:StopSounds()
	for _, loop in pairs(self.Loops or {}) do loop:Stop() end
	self.Loops = {}
end
