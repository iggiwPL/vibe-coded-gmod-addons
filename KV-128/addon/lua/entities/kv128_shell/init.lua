-- Server side of the 128 mm shell: flight, hits, damage, ricochets and explosion.
-- What a hit does to armour is decided in kv128/sv_penetration.lua and kv128/sv_armor.lua.

AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")

include("shared.lua")

local Config = KV128.Config
local WHEEL_CLASS = "gmod_sent_vehicle_fphysics_wheel"
local IMPACT_FORCE = 60000
local IMPACT_MESSAGE = "KV128.ShellImpact" -- received in cl_init.lua

util.AddNetworkString(IMPACT_MESSAGE)

-- Flight ------------------------------------------------------------------------------------------

function ENT:Initialize()
	self:SetMoveType(MOVETYPE_NONE)
	self:SetSolid(SOLID_NONE)
	self:DrawShadow(false)
end

--- Sets the shell up and spawns it. Called by the tank instead of Spawn(), with the shell at the muzzle.
function ENT:Launch(tank, gunner, shellType, velocity)
	self.Tank = tank
	self.Gunner = gunner
	self.TraceFilter = KV128.GetTraceFilter(tank)
	self.TraceFilter[#self.TraceFilter + 1] = self
	-- simfphys tanks roll on invisible car wheels, which must not shield the hull.
	self.TraceFilter[#self.TraceFilter + 1] = WHEEL_CLASS
	self.PenetrationScale = 1 -- drops with every ricochet
	self.DistanceFlown = 0    -- on the paths before the current one
	self.Position = self:GetPos()

	self:SetOrigin(self:GetPos())
	self:SetLaunchVelocity(velocity)
	self:SetLaunchTime(CurTime())
	self:SetShellType(shellType)
	self:Spawn()
end

--- Moves the shell on by one tick and looks for something in the way.
function ENT:Think()
	-- A shell without launch data did not come from a gun.
	if not self.Position then self:Remove() return end

	-- The time is negative when a level change has caught the shell in flight.
	local time = CurTime() - self:GetLaunchTime()
	if time < 0 or time > Config.Cannon.ShellLifetime then self:Remove() return end

	local target = KV128.GetShellPosition(self:GetOrigin(), self:GetLaunchVelocity(), time)
	local tr = util.TraceLine({ start = self.Position, endpos = target, filter = self.TraceFilter, mask = MASK_SHOT })

	if tr.Hit then
		if not self:Impact(tr) then self:Remove() return end

		self:NextThink(CurTime())

		return true
	end

	self.Position = target
	self:SetPos(target)
	self:NextThink(CurTime())

	return true
end

--- Direction of flight at this moment, with the drop included.
function ENT:GetFlightDirection()
	local velocity = self:GetLaunchVelocity()
	velocity.z = velocity.z - Config.Cannon.ShellGravity * (CurTime() - self:GetLaunchTime())

	return velocity:GetNormalized()
end

-- Hits --------------------------------------------------------------------------------------------

--- Handles a hit. Returns true if the shell glanced off and flies on.
function ENT:Impact(tr)
	if tr.HitSky then return false end

	local shell = Config.Shells[self:GetShellType()]
	local target = KV128.GetArmoredTarget(tr.Entity)
	local isArmorPiercing = shell.CanBounce

	if target and target.IsLVS then
		self:HitLVS(target.Entity, shell, tr)
	elseif target and target.Profile then
		local result, amount = self:ResolveHit(target, shell, tr)
		if result == "bounced" then return self:Ricochet(target, tr) end

		if result == "pierced" then
			self:DamageTarget(target, self:CreateDamage(amount, target.DamageType, tr, IMPACT_FORCE))
		end
	elseif IsValid(tr.Entity) then
		tr.Entity:TakeDamageInfo(self:CreateDamage(shell.Damage, DMG_BLAST, tr, IMPACT_FORCE))
	end

	if IsValid(tr.Entity) then sound.Play("KV128.ArmorHit", tr.HitPos) end

	-- The small charge of an armour-piercing shell goes off inside the vehicle or not at all.
	self:Explode(shell, tr, target ~= nil, not (target and isArmorPiercing))

	return false
end

--- Armour in mm the shell still pierces after the way it has come, ricochets included.
function ENT:GetCurrentPenetration(shell, tr)
	local distance = self.DistanceFlown + self:GetOrigin():Distance(tr.HitPos)

	return KV128.GetPenetration(shell, distance) * self.PenetrationScale
end

--- Returns "pierced", "bounced" or "stopped", and the damage of a piercing hit.
function ENT:ResolveHit(target, shell, tr)
	local direction = self:GetFlightDirection()

	return KV128.ResolveHit(target, shell, self:GetCurrentPenetration(shell, tr), tr.HitNormal, direction)
end

--- Sends the shell off the plate as a new, slower shot. Always returns true.
function ENT:Ricochet(target, tr)
	local direction = self:GetFlightDirection()
	local speed = self:GetLaunchVelocity():Length() * Config.Penetration.BounceSpeed
	local reflected = direction - tr.HitNormal * 2 * direction:Dot(tr.HitNormal)
	local start = tr.HitPos + tr.HitNormal * 2

	self.DistanceFlown = self.DistanceFlown + self:GetOrigin():Distance(tr.HitPos)
	self.PenetrationScale = self.PenetrationScale * Config.Penetration.BouncePenetration
	self.TraceFilter[#self.TraceFilter + 1] = target.Entity
	self.Position = start

	self:SetPos(start)
	self:SetOrigin(start)
	self:SetLaunchVelocity(reflected * speed)
	self:SetLaunchTime(CurTime())
	sound.Play("KV128.Ricochet", tr.HitPos)

	return true
end

-- Damage ------------------------------------------------------------------------------------------

--- Damage info credited to the gunner and the tank, or to whatever of them still exists.
function ENT:CreateDamage(amount, damageType, tr, force)
	local damage = DamageInfo()
	local inflictor = IsValid(self.Tank) and self.Tank or self

	damage:SetInflictor(inflictor)
	damage:SetAttacker(IsValid(self.Gunner) and self.Gunner or inflictor)
	damage:SetDamageType(damageType)
	damage:SetDamage(amount)
	damage:SetDamagePosition(tr.HitPos)
	damage:SetDamageForce(self:GetFlightDirection() * force)

	return damage
end

--- Deals the damage of a piercing hit to a target from KV128.GetArmoredTarget.
function ENT:DamageTarget(target, damage)
	local ent = target.Entity

	if target.HasFixedLoss then
		-- Striders only feel blasts with a maximum damage, which is otherwise set for area damage alone.
		damage:SetMaxDamage(damage:GetDamage())
		-- Leaves a sliver of health, so the game itself ends it with the usual death and kill credit.
		if ent:Health() > 1 and damage:GetDamage() >= ent:Health() then ent:SetHealth(1) end
	end

	ent:TakeDamageInfo(damage)
end

--- LVS compares the damage force with its own armour plates. What they swallow of a piercing hit is added afterwards.
function ENT:HitLVS(vehicle, shell, tr)
	local penetration = self:GetCurrentPenetration(shell, tr)
	local direction = self:GetFlightDirection()
	local plates, health = KV128.GetLVSPlates(vehicle), vehicle:GetHP()

	-- Wheels, tracks and turrets pass the damage on and break on their own.
	local receiver = isfunction(tr.Entity.GetBase) and tr.Entity or vehicle
	receiver:TakeDamageInfo(self:CreateDamage(shell.Damage, DMG_AIRBOAT, tr, penetration * Config.Penetration.LvsForcePerMm))

	if not IsValid(vehicle) or vehicle:IsDestroyed() then return end

	local lost = health - vehicle:GetHP()
	if lost <= 0 then return end

	local share = KV128.GetLVSHealthShare(vehicle, plates, shell, penetration, tr, direction)
	local missing = vehicle:GetMaxHP() * share - lost
	-- Fire inside the vehicle is the one damage that LVS does not hold against the plates again.
	if missing > 0 then vehicle:TakeDamageInfo(self:CreateDamage(missing, DMG_BURN, tr, 0)) end
end

-- Explosion ---------------------------------------------------------------------------------------

--- Helicopters ignore ordinary blasts, so those near the explosion are hurt separately.
function ENT:BlastHelicopters(shell, tr, center)
	for _, ent in ipairs(ents.FindInSphere(center, shell.BlastRadius)) do
		if KV128.IsHelicopter(ent) then
			local point = ent:NearestPoint(center)
			local falloff = 1 - math.min(point:Distance(center) / shell.BlastRadius, 1)
			local wall = util.TraceLine({ start = center, endpos = point, mask = MASK_SOLID_BRUSHONLY })

			if not wall.Hit then
				ent:TakeDamageInfo(self:CreateDamage(shell.BlastDamage * falloff, DMG_AIRBOAT, tr, 0))
			end
		end
	end
end

--- Ends the flight: area damage if hasBlast is set, scorch mark, shake and the effect on all clients nearby.
function ENT:Explode(shell, tr, hitArmor, hasBlast)
	if hasBlast then
		local center = tr.HitPos + tr.HitNormal * 8
		local inflictor = IsValid(self.Tank) and self.Tank or self
		KV128.BlastDamage(inflictor, IsValid(self.Gunner) and self.Gunner or inflictor, center, shell.BlastRadius, shell.BlastDamage)
		self:BlastHelicopters(shell, tr, center)
	end

	util.Decal("Scorch", tr.HitPos + tr.HitNormal, tr.HitPos - tr.HitNormal)
	util.ScreenShake(tr.HitPos, 8, 40, 0.8, shell.BlastRadius * 3)

	-- Effects sent with util.Effect wait for the interpolation delay and would trail the shell.
	net.Start(IMPACT_MESSAGE)
	net.WriteVector(tr.HitPos)
	net.WriteNormal(tr.HitNormal)
	net.WriteUInt(self:GetShellType(), 4)
	net.WriteBool(hitArmor)
	net.SendPVS(tr.HitPos)
end
