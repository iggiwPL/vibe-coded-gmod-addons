--[[ Gun geometry. Computed from the exported pivots, so the server never has to set up bones.

	Gun:    where a barrel is. Its joints lead from the hull to the muzzle.
	Mount:  what turns a barrel, and its limits.
	Joint:  a pivot that turns by one of the angles the tank networks.

	All pivots are model-space points with everything at rest. Yaw is positive to the left, pitch positive up.
]]

local Config = JPZE100.Config
local Pivots = JPZE100.Geometry.Pivots
local Points = JPZE100.Geometry.Points

-- Joints, guns and mounts -------------------------------------------------------------------------

--- A joint turns by the value the server aims with, or by the given value of its pose parameter.
local function yawJoint(pivot, getter, parameter)
	return {
		Pivot = pivot,
		GetAngle = function(tank, aim) return Angle(0, aim and aim[parameter] or tank[getter](tank), 0) end,
	}
end

--- The same for pitch. Source pitches down for positive values; the tank stores "up" as positive.
local function pitchJoint(pivot, getter, parameter)
	return {
		Pivot = pivot,
		GetAngle = function(tank, aim) return Angle(-(aim and aim[parameter] or tank[getter](tank)), 0, 0) end,
	}
end

-- For each gun: the joints between hull and muzzle, and how the server aims it.
JPZE100.Guns = {
	cannon = {
		Muzzle = Points.muzzle,
		Joints = {
			yawJoint(Pivots.gun_yaw, "GetGunYaw", "gun_yaw"),
			pitchJoint(Pivots.gun, "GetGunPitch", "gun_pitch"),
		},
	},
	mg = {
		Muzzle = Points.mg,
		Joints = {
			yawJoint(Pivots.mg_yaw, "GetMGYaw", "mg_yaw"),
			pitchJoint(Pivots.mg_pitch, "GetMGPitch", "mg_pitch"),
		},
	},
}

--[[ For each mount: how its angles are read and set on the tank, where it turns, and how fast and far.
	MaxYaw: limit to both sides; without it the mount turns all the way round.
]]
JPZE100.Mounts = {
	cannon = {
		SetYaw = "SetGunYaw", GetYaw = "GetGunYaw", SetPitch = "SetGunPitch", GetPitch = "GetGunPitch",
		YawPivot = Pivots.gun_yaw, PitchPivot = Pivots.gun,
		YawSpeed = Config.Gun.YawSpeed, PitchSpeed = Config.Gun.PitchSpeed,
		MinPitch = Config.Gun.MinPitch, MaxPitch = Config.Gun.MaxPitch, MaxYaw = Config.Gun.MaxYaw,
	},
	mg = {
		SetYaw = "SetMGYaw", GetYaw = "GetMGYaw", SetPitch = "SetMGPitch", GetPitch = "GetMGPitch",
		YawPivot = Pivots.mg_yaw, PitchPivot = Pivots.mg_pitch,
		YawSpeed = 120, PitchSpeed = 90, MinPitch = -4, MaxPitch = 20,
	},
}
--- Effects are sent with the number of the gun in this list.
JPZE100.MachineGunNames = { "mg" }

--- Bits of the flags sent with a machine gun shot.
JPZE100.MachineGunFlags = { Tracer = 1, Hit = 2 }

-- Positions and angles ----------------------------------------------------------------------------

--- Carries a model-space point along a chain of joints. Returns its world position and angles.
-- Every step moves into the coordinates of the next joint; "origin" is the pivot of the previous one.
local function followJoints(tank, joints, point, aim)
	local pos, ang = tank:GetPos(), tank:GetAngles()
	local origin = vector_origin

	for _, joint in ipairs(joints) do
		pos, ang = LocalToWorld(joint.Pivot - origin, joint.GetAngle(tank, aim), pos, ang)
		origin = joint.Pivot
	end

	return LocalToWorld(point - origin, angle_zero, pos, ang)
end

--- World position and angles of a gun's muzzle.
-- The client can pass its smoothed pose parameters (tank.Aim) to get the muzzle as drawn.
function JPZE100.GetMuzzle(tank, gunName, aim)
	local gun = JPZE100.Guns[gunName]

	return followJoints(tank, gun.Joints, gun.Muzzle, aim)
end

--- Yaw and pitch (up positive) a mount needs to point at a world position, within its limits.
function JPZE100.SolveMountAngles(tank, mount, target)
	local pivot = mount.YawPivot
	local offset = tank:WorldToLocal(target)

	-- The gun trunnion sits in front of the turning axis, which shortens the way to the target.
	local reach = mount.PitchPivot.x - pivot.x
	local distance = math.max(math.sqrt((offset.x - pivot.x) ^ 2 + (offset.y - pivot.y) ^ 2) - reach, 1)

	local yaw = math.deg(math.atan2(offset.y - pivot.y, offset.x - pivot.x))
	local pitch = math.deg(math.atan2(offset.z - mount.PitchPivot.z, distance))

	if mount.MaxYaw then yaw = math.Clamp(yaw, -mount.MaxYaw, mount.MaxYaw) end

	return yaw, math.Clamp(pitch, mount.MinPitch, mount.MaxPitch)
end
