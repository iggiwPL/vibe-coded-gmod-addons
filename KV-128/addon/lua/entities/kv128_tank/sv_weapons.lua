-- Aiming and firing of all guns. ENT:UpdateWeapons is the starting point and runs every tick.
-- Where the barrels are and how far they turn is defined in kv128/sh_kinematics.lua.

local Config = KV128.Config
local Cannon = Config.Cannon

-- Aiming ------------------------------------------------------------------------------------------

--- Turns a mount towards a world position as fast as it can.
local function aimMount(tank, mount, target, dt)
	local yaw, pitch = KV128.SolveMountAngles(tank, mount, target)
	-- The hull turns faster than the turret, so its rotation has to be made up for.
	local yawSpeed = mount.YawSpeed + tank:GetYawRate()

	tank[mount.SetYaw](tank, math.NormalizeAngle(math.ApproachAngle(tank[mount.GetYaw](tank), yaw, yawSpeed * dt)))
	tank[mount.SetPitch](tank, math.Approach(tank[mount.GetPitch](tank), pitch, mount.PitchSpeed * dt))
end

--- Stores where a crew member looks, as world angles: the aim stays steady while the hull turns.
-- Read from the player and not in a StartCommand hook, which other addons can keep from running.
local function updateAim(ply)
	if ply:KeyDown(IN_WALK) and ply.KV128AimAngles then return end -- free look keeps the guns still

	ply.KV128AimAngles = ply:LocalEyeAngles()
end

--- How fast the hull turns, in degrees per second.
function ENT:GetYawRate()
	local phys = self:GetPhysicsObject()

	return IsValid(phys) and math.abs(phys:GetAngleVelocity().z) or 0
end

--- Turns the gun of a station towards the point its crew member looks at.
function ENT:AimStation(station, ply, dt)
	local target = KV128.GetAimPoint(self, station, ply.KV128AimAngles)

	if station.PrimaryGun == "cannon" then
		target = KV128.CompensateDrop(self:LocalToWorld(KV128.Geometry.Pivots.gun), target, self:GetShell().Speed)
	end

	aimMount(self, KV128.Mounts[KV128.GunMounts[station.PrimaryGun]], target, dt)
end

-- Control -----------------------------------------------------------------------------------------

--- Lets every crew member aim and fire.
function ENT:UpdateWeapons(dt)
	for index, station in ipairs(Config.Stations) do
		local ply = self:GetCrewMember(index)

		if ply then
			updateAim(ply)
			self:AimStation(station, ply, dt)

			if ply:KeyDown(IN_ATTACK) then self:FireGun(station.PrimaryGun, ply) end
			if station.SecondaryGun and ply:KeyDown(IN_ATTACK2) then self:FireGun(station.SecondaryGun, ply) end
		end
	end

	self:UpdateReloadSound()
end

--- Called for as long as the key is held; each gun keeps its own rate of fire.
function ENT:FireGun(name, ply)
	if name == "cannon" then
		self:FireCannon(ply)
	else
		self:FireMachineGun(name, ply)
	end
end

-- 128 mm gun --------------------------------------------------------------------------------------

--- Fires if the gun is loaded.
function ENT:FireCannon(ply)
	local now = CurTime()
	if now < self:GetReadyTime() then return end

	local pos, ang = KV128.GetClearMuzzle(self)
	local direction = ang:Forward()

	local shell = ents.Create("kv128_shell")
	shell:SetPos(pos)
	shell:SetAngles(ang)
	shell:Launch(self, ply, self:GetShellType(), direction * self:GetShell().Speed)

	self:SetLastShotTime(now) -- also makes the clients show the flash
	self:SetReadyTime(now + Cannon.ReloadTime)
	self.ReloadSoundPlayed = false
	self:EmitSound("KV128.Cannon")
	self:PushBack(direction)
	util.ScreenShake(pos, 9, 40, 0.7, 1400)
end

--- Recoil on the hull.
function ENT:PushBack(direction)
	local phys = self:GetPhysicsObject()
	if not IsValid(phys) or not phys:IsMotionEnabled() then return end

	phys:Wake()
	phys:AddVelocity(direction * -Cannon.RecoilPush)

	-- Rocks the hull away from the shot, whichever way the turret points.
	local side = self:WorldToLocalAngles(direction:Angle()):Forward()
	phys:AddAngleVelocity(Vector(side.y, -side.x, 0) * Cannon.RecoilPitch)
end

--- Plays the reload sound once, so that it ends when the gun is ready.
function ENT:UpdateReloadSound()
	if self.ReloadSoundPlayed or CurTime() < self:GetReadyTime() - Cannon.ReloadSoundLead then return end

	self.ReloadSoundPlayed = true
	if self:GetReadyTime() > CurTime() then self:EmitSound("KV128.Reload") end
end

--- Loads the next shell type. The gun has to be reloaded for that.
function ENT:CycleShellType()
	self:SetShellType(self:GetShellType() % #Config.Shells + 1)
	self:SetReadyTime(CurTime() + Cannon.ReloadTime)
	self.ReloadSoundPlayed = false
	self:EmitSound("KV128.Switch")
end

-- Machine guns ------------------------------------------------------------------------------------

--- Fires one round if the gun is ready for it. The hit is instant.
function ENT:FireMachineGun(name, ply)
	local now = CurTime()
	local gun = Config.MachineGuns[name]
	local nextShot = self.NextShot[name] or 0
	if now < nextShot then return end

	-- Carrying over the rest of the tick keeps the rate of fire independent of the tick rate.
	self.NextShot[name] = math.max(nextShot, now - engine.TickInterval()) + gun.Interval

	local pos, ang = KV128.GetMuzzle(self, name)
	local hit

	-- The engine would start its tracers at the first attachment of the model, the 128 mm muzzle.
	self:FireBullets({
		Attacker = ply,
		Inflictor = self,
		Src = pos,
		Dir = ang:Forward(),
		Spread = Vector(gun.Spread, gun.Spread, 0),
		Num = 1,
		Damage = gun.Damage,
		Force = 6,
		Tracer = 0,
		AmmoType = "AR2",
		IgnoreEntity = self,
		Callback = function(_, tr) hit = hit or tr end,
	})
	self:EmitSound(gun.Sound)
	self:ShowMachineGunShot(name, pos, hit)
end

--- Flash, tracer and hit travel in one effect, so they always fit together.
-- hit is nil when another addon has blocked the bullet.
function ENT:ShowMachineGunShot(name, pos, hit)
	local count = (self.ShotCount[name] or 0) + 1
	self.ShotCount[name] = count
	local flags = 0
	if hit and count % Config.MachineGuns[name].TracerEvery == 0 then flags = flags + KV128.MachineGunFlags.Tracer end
	if hit and hit.Hit and not hit.HitSky then flags = flags + KV128.MachineGunFlags.Hit end

	local effect = EffectData()
	effect:SetEntity(self)
	effect:SetAttachment(table.KeyFromValue(KV128.MachineGunNames, name))
	effect:SetOrigin(pos)
	effect:SetStart(hit and hit.HitPos or pos)
	effect:SetNormal(hit and hit.HitNormal or vector_up)
	effect:SetFlags(flags)
	util.Effect("kv128_mg_shot", effect, true, true)
end
