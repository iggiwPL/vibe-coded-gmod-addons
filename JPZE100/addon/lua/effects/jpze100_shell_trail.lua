-- Thin smoke a shell leaves along its path. It outlives the shell, so it is an effect of its own.

local FADE_TIME = 1.3         -- the smoke is gone this long after the shell has passed
local POINTS = 24             -- the curve is drawn with this many points
local START_WIDTH, END_WIDTH = 4, 30
local ALPHA = 105
local TEXTURE_LENGTH = 400    -- units covered by one repeat of the texture
local MIN_ALPHA_TIME = 0.03   -- the smoke starts just behind the shell
local SMOKE = Material("trails/smoke")
local REACH = Vector(32768, 32768, 32768)

--- Copies the path of the shell, because the trail has to outlive it.
function EFFECT:Init(data)
	local shell = data:GetEntity()
	self.Shell = shell
	self.LaunchPos = shell:GetOrigin()
	self.LaunchVelocity = shell:GetLaunchVelocity()
	self.LaunchTime = shell:GetLaunchTime()
	self.FlightTime = 0
	self:SetRenderBoundsWS(-REACH, REACH)
end

--- FlightTime grows until the shell hits something; then the rest of the trail fades out.
function EFFECT:Think()
	local time = CurTime() - self.LaunchTime
	local shell = self.Shell

	-- A shell that glanced off is on a new path, with a trail of its own.
	if IsValid(shell) and shell:GetLaunchTime() == self.LaunchTime then self.FlightTime = time end

	return time - self.FlightTime < FADE_TIME
end

--- Draws the part of the path that is not older than FADE_TIME, thinner and denser towards the shell.
function EFFECT:Render()
	local now = CurTime() - self.LaunchTime
	local first, last = math.max(now - FADE_TIME, 0), math.min(self.FlightTime, now)
	if last <= first then return end

	local speed = self.LaunchVelocity:Length()
	local color = Color(200, 196, 190)

	render.SetMaterial(SMOKE)
	render.StartBeam(POINTS)
	for i = 0, POINTS - 1 do
		local time = Lerp(i / (POINTS - 1), first, last)
		local age = math.Clamp((now - time) / FADE_TIME, 0, 1)
		color.a = ALPHA * (1 - age) * math.min((now - time) / MIN_ALPHA_TIME, 1)

		local pos = JPZE100.GetShellPosition(self.LaunchPos, self.LaunchVelocity, time)
		render.AddBeam(pos, Lerp(age, START_WIDTH, END_WIDTH), time * speed / TEXTURE_LENGTH, color)
	end
	render.EndBeam()
end
