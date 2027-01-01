-- Client side of the 170 mm shell: tracer, light, smoke trail, and the effects of ricochet and impact.

include("shared.lua")

local TRACER_COLOR = Color(255, 150, 60)
local TRACER_TIME = 0.035     -- length of the streak, as time of flight
local TRACER_WIDTH = 12
local LIGHT_RADIUS = 560

-- Sent by ENT:Explode in init.lua. The fields have to be read in the order they are written there.
net.Receive("JPZE100.ShellImpact", function()
	local impact = EffectData()
	impact:SetOrigin(net.ReadVector())
	impact:SetNormal(net.ReadNormal())
	impact:SetAttachment(net.ReadUInt(4))
	impact:SetFlags(net.ReadBool() and 1 or 0)
	util.Effect("jpze100_shell_impact", impact)
end)

--- The streak is drawn far from the entity's own position, so the shell must never be culled.
function ENT:Initialize()
	local reach = Vector(32768, 32768, 32768)
	self:SetRenderBoundsWS(-reach, reach)
end

--- Time since the shell left the gun or last glanced off.
function ENT:GetFlightTime()
	return CurTime() - self:GetLaunchTime()
end

--- Notices new paths and lets the shell light up its surroundings.
function ENT:Think()
	local launchTime = self:GetLaunchTime()
	if launchTime == 0 or self:GetFlightTime() < 0 then return end

	if self.ShownLaunchTime ~= launchTime then
		self:StartPath(self.ShownLaunchTime ~= nil)
		self.ShownLaunchTime = launchTime
	end

	local pos = JPZE100.GetShellPosition(self:GetOrigin(), self:GetLaunchVelocity(), self:GetFlightTime())
	JPZE100.EmitLight(self:EntIndex(), pos, TRACER_COLOR, 3, LIGHT_RADIUS, 0.1)
end

--- A new launch time means the shell has just been fired or has glanced off.
function ENT:StartPath(isRicochet)
	local trail = EffectData()
	trail:SetEntity(self)
	util.Effect("jpze100_shell_trail", trail)

	if not isRicochet then return end

	local ricochet = EffectData()
	ricochet:SetOrigin(self:GetOrigin())
	ricochet:SetNormal(self:GetLaunchVelocity():GetNormalized())
	util.Effect("jpze100_ricochet", ricochet)
end

--- The shell has no model, only the streak of its tracer.
function ENT:Draw()
	local time = self:GetFlightTime()
	if time < 0 then return end

	local origin, velocity = self:GetOrigin(), self:GetLaunchVelocity()
	local front = JPZE100.GetShellPosition(origin, velocity, time)
	local rear = JPZE100.GetShellPosition(origin, velocity, math.max(time - TRACER_TIME, 0))

	JPZE100.DrawTracer(rear, front, TRACER_WIDTH, TRACER_COLOR)
end
