--[[ Turret and gun geometry. Computed from the exported pivots, so the server never has to set up bones.

	Gun:    where a barrel is. Its joints lead from the hull to the muzzle.
	Mount:  what turns a barrel. The cannon and the coaxial machine gun share the turret as their mount.
	Joint:  a pivot that turns by one of the angles the tank networks.

	All pivots are model-space points with everything at rest. Yaw is positive to the left, pitch positive up.
]]

local Config = KV128.Config
local Pivots = KV128.Geometry.Pivots
local Points = KV128.Geometry.Points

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

local TURRET = yawJoint(Pivots.turret, "GetTurretYaw", "turret_yaw")
local GUN = pitchJoint(Pivots.gun, "GetGunPitch", "gun_pitch")

-- For each gun: the joints between hull and muzzle, and how the server aims it.
KV128.Guns = {
	cannon = {
		Muzzle = Points.muzzle,
		Joints = { TURRET, GUN },
	},
	coax = {
		Muzzle = Points.coax,
		Joints = { TURRET, GUN },
	},
	mg42 = {
		Muzzle = Points.mg42,
		Joints = {
			TURRET,
			yawJoint(Pivots.mg42_yaw, "GetMG42Yaw", "mg42_yaw"),
			pitchJoint(Pivots.mg42_pitch, "GetMG42Pitch", "mg42_pitch"),
		},
	},
	hullmg = {
		Muzzle = Points.hullmg,
		Joints = {
			yawJoint(Pivots.hullmg_yaw, "GetHullMGYaw", "hullmg_yaw"),
			pitchJoint(Pivots.hullmg_yaw, "GetHullMGPitch", "hullmg_pitch"),
		},
	},
}

--[[ For each mount: how its angles are read and set on the tank, where it turns, and how fast and far.
	OnTurret: its base turns with the turret, so its own yaw is relative to the turret.
	MaxYaw: limit to both sides; without it the mount turns all the way round.
]]
KV128.Mounts = {
	turret = {
		SetYaw = "SetTurretYaw", GetYaw = "GetTurretYaw", SetPitch = "SetGunPitch", GetPitch = "GetGunPitch",
		YawPivot = Pivots.turret, PitchPivot = Pivots.gun,
		YawSpeed = Config.Turret.YawSpeed, PitchSpeed = Config.Turret.PitchSpeed,
		MinPitch = Config.Turret.MinPitch, MaxPitch = Config.Turret.MaxPitch,
	},
	mg42 = {
		SetYaw = "SetMG42Yaw", GetYaw = "GetMG42Yaw", SetPitch = "SetMG42Pitch", GetPitch = "GetMG42Pitch",
		YawPivot = Pivots.mg42_yaw, PitchPivot = Pivots.mg42_pitch, OnTurret = true,
		YawSpeed = 240, PitchSpeed = 160, MinPitch = -10, MaxPitch = 30,
	},
	hullmg = {
		SetYaw = "SetHullMGYaw", GetYaw = "GetHullMGYaw", SetPitch = "SetHullMGPitch", GetPitch = "GetHullMGPitch",
		YawPivot = Pivots.hullmg_yaw, PitchPivot = Pivots.hullmg_yaw,
		YawSpeed = 120, PitchSpeed = 120, MinPitch = -12, MaxPitch = 12, MaxYaw = 12,
	},
}

--- Which mount each gun is fixed to.
KV128.GunMounts = { cannon = "turret", coax = "turret", mg42 = "mg42", hullmg = "hullmg" }

--- Effects are sent with the number of the gun in this list.
KV128.MachineGunNames = { "coax", "mg42", "hullmg" }

--- Bits of the flags sent with a machine gun shot.
KV128.MachineGunFlags = { Tracer = 1, Hit = 2 }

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
function KV128.GetMuzzle(tank, gunName, aim)
	local gun = KV128.Guns[gunName]

	return followJoints(tank, gun.Joints, gun.Muzzle, aim)
end

--- Converts a model-space point (turret at rest) to world space, turning it with the turret if asked.
function KV128.ToWorld(tank, point, onTurret)
	if not onTurret then return tank:LocalToWorld(point) end

	return (followJoints(tank, { TURRET }, point))
end

--- Yaw and pitch (up positive) a mount needs to point at a world position, within its limits.
function KV128.SolveMountAngles(tank, mount, target)
	local pivot = mount.YawPivot
	local offset = tank:WorldToLocal(target)

	if mount.OnTurret then
		offset = WorldToLocal(offset, angle_zero, Pivots.turret, Angle(0, tank:GetTurretYaw(), 0))
		offset:Add(Pivots.turret)
	end

	-- The gun trunnion sits in front of the turning axis, which shortens the way to the target.
	local reach = mount.PitchPivot.x - pivot.x
	local distance = math.max(math.sqrt((offset.x - pivot.x) ^ 2 + (offset.y - pivot.y) ^ 2) - reach, 1)

	local yaw = math.deg(math.atan2(offset.y - pivot.y, offset.x - pivot.x))
	local pitch = math.deg(math.atan2(offset.z - mount.PitchPivot.z, distance))

	if mount.MaxYaw then yaw = math.Clamp(yaw, -mount.MaxYaw, mount.MaxYaw) end

	return yaw, math.Clamp(pitch, mount.MinPitch, mount.MaxPitch)
end
