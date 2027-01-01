-- Movement: sixteen sprung road wheels carry the hull, the tracks push, brake and turn it.
-- Everything is computed as acceleration, so the mass only matters in collisions.
-- Every physics step the engine calls ENT:PhysicsSimulate at the end of this file, which adds up the
-- springs of the wheels (SimulateSuspension) and the forces of the tracks (SimulateTracks).

local Drive = JPZE100.Config.Drive
local Suspension = JPZE100.Config.Suspension
local Geometry = JPZE100.Geometry

-- Squared radii of gyration of a box the size of the hull (roll, pitch, yaw).
local GYRATION = Vector(3600, 10000, 11700)
local WHEEL_MIN, WHEEL_MAX = Vector(-5, -9, 0), Vector(5, 9, 1) -- box traced for each wheel

-- Share of a velocity error corrected in one physics step. Below 1 to stay stable.
local CORRECTION = 0.4

-- Lowest point of each wheel, in model space
local WHEELS = {}
for _, side in ipairs({ Geometry.WheelsL, Geometry.WheelsR }) do
	for _, center in ipairs(side) do WHEELS[#WHEELS + 1] = Vector(center.x, center.y, 0) end
end

-- Setup -------------------------------------------------------------------------------------------

--- Hands the physics object over to PhysicsSimulate.
function ENT:InitializeDrive()
	self.DriveInput = { Throttle = 0, Steer = 0, Brake = true }

	local phys = self:GetPhysicsObject()
	if not IsValid(phys) then
		ErrorNoHalt("[JPZE100] The tank model has no physics. Is the addon installed completely?\n")
		self:Remove()

		return
	end

	phys:EnableDrag(false)
	self:StartMotionController()
	phys:Wake()
end

--- A sleeping physics object is not simulated and would ignore the driver.
function ENT:WakePhysics()
	local phys = self:GetPhysicsObject()
	if IsValid(phys) then phys:Wake() end
end

--- Lets a sleeping tank fall when the ground under it is gone: springs, unlike contacts, do not wake it.
function ENT:CheckSupport()
	if CurTime() < (self.NextSupportCheck or 0) then return end
	self.NextSupportCheck = CurTime() + 1

	local phys = self:GetPhysicsObject()
	if not IsValid(phys) or not phys:IsAsleep() then return end

	local _, _, contact = self:SimulateSuspension(phys)
	if contact == 0 then phys:Wake() end
end

-- Driver ------------------------------------------------------------------------------------------

--- Two opposite keys as one value: 1, 0 or -1.
local function axis(ply, positive, negative)
	return (ply:KeyDown(positive) and 1 or 0) - (ply:KeyDown(negative) and 1 or 0)
end

--- Reads the driver's keys.
function ENT:UpdateDriver()
	local input = self.DriveInput
	local driver = self:GetCrewMember(1)

	if driver then
		input.Throttle = axis(driver, IN_FORWARD, IN_BACK)
		input.Steer = axis(driver, IN_MOVELEFT, IN_MOVERIGHT)
		input.Brake = driver:KeyDown(IN_JUMP)
		self:SetPhysicsAttacker(driver, 1) -- credit for running somebody over
	else
		input.Throttle, input.Steer, input.Brake = 0, 0, true
	end

	local effort = math.max(math.abs(input.Throttle), math.abs(input.Steer) * 0.7)
	self:SetThrottle(math.Approach(self:GetThrottle(), effort, FrameTime() * 2))

	if effort > 0 then self:WakePhysics() end
end

-- Physics -----------------------------------------------------------------------------------------

--- Springs of all wheels. Returns linear and angular acceleration, ground contact (0-1) and normal.
function ENT:SimulateSuspension(phys)
	local up = self:GetUp()
	local massCenter = phys:GetMassCenter()
	local linear, angular, normal = Vector(), Vector(), Vector()
	local contacts = 0

	local staticLoad = -physenv.GetGravity().z / #WHEELS
	local trace = {}
	local query = {
		filter = self:GetGroundFilter(), mask = MASK_SOLID, output = trace,
		mins = WHEEL_MIN, maxs = WHEEL_MAX,
	}

	for _, wheel in ipairs(WHEELS) do
		local rest = self:LocalToWorld(wheel)
		query.start = rest + up * Suspension.TraceUp
		query.endpos = rest - up * Geometry.WheelTravel
		util.TraceHull(query)

		-- Compression is 0 at rest height, positive above it. The static load alone carries the resting tank.
		if trace.Hit and not trace.StartSolid then
			local compression = Suspension.TraceUp - trace.Fraction * (Suspension.TraceUp + Geometry.WheelTravel)
			local speed = phys:GetVelocityAtPoint(rest):Dot(up)

			local push = staticLoad + compression * Suspension.Stiffness - speed * Suspension.Damping
			push = push + math.max(compression - Geometry.WheelTravel, 0) * Suspension.BumpStopStiffness
			push = math.Clamp(push, 0, Suspension.MaxAcceleration)

			linear:Add(up * push)
			angular.x = angular.x + (wheel.y - massCenter.y) * push
			angular.y = angular.y - (wheel.x - massCenter.x) * push
			normal:Add(trace.HitNormal)
			contacts = contacts + 1
		end
	end

	normal:Normalize()
	angular.x = math.deg(angular.x / GYRATION.x)
	angular.y = math.deg(angular.y / GYRATION.y)

	return linear, angular, contacts / #WHEELS, normal
end

--- Acceleration that closes a velocity error without exceeding a limit.
local function correct(errorValue, limit, dt)
	return math.Clamp(errorValue * CORRECTION / dt, -limit, limit)
end

--- Track forces along the ground. Returns linear acceleration and yaw acceleration.
function ENT:SimulateTracks(phys, dt, contact, normal)
	local input = self.DriveInput
	local grip = contact * math.Clamp(math.Remap(normal.z, Drive.SteepestNormal, Drive.FullGripNormal, 0, 1), 0, 1)
	if grip == 0 then return Vector(), 0 end

	local right = self:GetForward():Cross(normal):GetNormalized()
	local forward = normal:Cross(right)
	local gravity = physenv.GetGravity()
	local downhill = gravity - normal * gravity:Dot(normal)

	-- The hull moves before this step's push takes effect, so a standing tank would creep by one step
	-- of gravity. Counting that step in advance keeps it in place.
	local velocity = phys:GetVelocity() - downhill * dt
	local speed = velocity:Dot(forward)

	-- What the driver wants, and how hard the tracks may push for it
	local topSpeed = input.Throttle < 0 and Drive.MaxReverseSpeed or Drive.MaxForwardSpeed
	local wantedSpeed = input.Brake and 0 or input.Throttle * topSpeed * (1 - math.abs(input.Steer) * Drive.TurnSlowdown)

	local limit = Drive.Acceleration
	if input.Brake or wantedSpeed * speed < 0 then
		limit = Drive.BrakeDeceleration
	elseif input.Throttle == 0 then
		limit = Drive.CoastDeceleration
	end

	local push = forward * correct(wantedSpeed - speed, limit, dt)
		+ right * correct(-velocity:Dot(right), Drive.SideGrip, dt)
	push:Sub(downhill) -- the tracks carry the tank's weight on a slope

	-- Like in a car, steering is mirrored while backing up.
	local steer = input.Throttle < 0 and -input.Steer or input.Steer
	local turnRate = Lerp(math.abs(speed) / Drive.MaxForwardSpeed, Drive.TurnRate, Drive.TurnRateAtSpeed)
	local yaw = correct(steer * turnRate - phys:GetAngleVelocity().z, Drive.TurnAcceleration, dt)

	return push * grip, yaw * grip
end

--- Called by the engine for every physics step. Returns angular and linear acceleration.
function ENT:PhysicsSimulate(phys, dt)
	local linear, angular, contact, normal = self:SimulateSuspension(phys)

	if contact > 0 then
		local push, yaw = self:SimulateTracks(phys, dt, contact, normal)
		linear:Add(push)
		angular.z = yaw
	end

	return angular, linear, SIM_GLOBAL_ACCELERATION
end
