-- Armour, health and destruction.
-- Shells of other vehicles first meet the armour in OnTraceAttack; what gets through reaches OnTakeDamage.

local Armor = JPZE100.Config.Armor
local AmmoExplosion = JPZE100.Config.AmmoExplosion

local SMALL_ARMS = bit.bor(DMG_BULLET, DMG_BUCKSHOT, DMG_CLUB, DMG_SLASH) -- only harmful if strong enough
local HARMLESS = bit.bor(DMG_CRUSH, DMG_FALL, DMG_DROWN, DMG_POISON, DMG_NERVEGAS, DMG_RADIATION)

-- Hits --------------------------------------------------------------------------------------------

--- Share of an explosion of a simfphys or LVS vehicle that gets through the armour.
-- LVS deals one explosion twice in the same tick, as a blast and as fragments. Only the stronger of them counts.
function ENT:GetVehicleBlastDamage(dmginfo)
	local damage = dmginfo:GetDamage()
	if damage < Armor.VehicleBlastThreshold then return 0 end

	damage = damage * Armor.VehicleBlastShare

	local now, source, last = CurTime(), dmginfo:GetInflictor(), self.LastBlast
	local counted = last and last.Time == now and last.Source == source and last.Damage or 0
	self.LastBlast = { Time = now, Source = source, Damage = math.max(damage, counted) }

	return math.max(damage - counted, 0)
end

--- Damage that is left after the armour.
function ENT:GetEffectiveDamage(dmginfo)
	local damage = dmginfo:GetDamage()

	if dmginfo:IsDamageType(HARMLESS) then return 0 end
	if dmginfo:IsDamageType(SMALL_ARMS) and damage < Armor.BulletThreshold then return 0 end

	if JPZE100.IsVehicleBlast(dmginfo) then return self:GetVehicleBlastDamage(dmginfo) end

	return damage
end

--- Runs before OnTakeDamage for everything that hits like a bullet, which includes simfphys and LVS shells.
-- The 170 mm shells deal with the armour themselves and do not come through here.
function ENT:OnTraceAttack(dmginfo, direction, tr)
	local penetration = JPZE100.GetIncomingPenetration(dmginfo)

	if penetration and JPZE100.StopsShell(self, penetration, tr, direction) then dmginfo:SetDamage(0) end
end

--- Called by the game for all damage. The tank keeps its health in HullHealth.
function ENT:OnTakeDamage(dmginfo)
	if self.IsDestroyed then return end

	local damage = self:GetEffectiveDamage(dmginfo)
	if damage <= 0 then return end

	self:TakePhysicsDamage(dmginfo)
	self:SetHullHealth(math.max(math.Round(self:GetHullHealth() - damage), 0))
	self:UpdateEngineHealth()

	if self:GetHullHealth() == 0 then self:Destroy(dmginfo:GetAttacker(), dmginfo:GetInflictor()) end
end

-- Destruction -------------------------------------------------------------------------------------

--- Blows the tank up, kills its crew and leaves a burning wreck.
function ENT:Destroy(attacker, inflictor)
	self.IsDestroyed = true

	if not IsValid(attacker) then attacker = self end
	if not IsValid(inflictor) then inflictor = self end

	local pos = self:LocalToWorld(Vector(0, 0, 60))
	self:KillCrew(attacker, inflictor)

	util.ScreenShake(pos, 14, 40, 1.5, 2200)
	JPZE100.DealBlast({
		Center = pos,
		Radius = AmmoExplosion.Radius,
		Damage = AmmoExplosion.Damage,
		Attacker = attacker,
		Inflictor = self,
	})

	self:SpawnWreck()
	self:Remove()
end

--- Takes everybody out of the tank first, because the crew is protected inside.
function ENT:KillCrew(attacker, inflictor)
	for index in ipairs(self.Seats) do
		local ply = self:GetCrewMember(index)

		if ply then
			ply:ExitVehicle()

			local damage = DamageInfo()
			damage:SetAttacker(attacker)
			damage:SetInflictor(inflictor)
			damage:SetDamageType(DMG_BLAST)
			damage:SetDamage(ply:Health() + ply:Armor() + 1000)
			ply:TakeDamageInfo(damage)
		end
	end
end

--- Puts the wreck in place of the tank, with the same gun angle and movement.
function ENT:SpawnWreck()
	local wreck = ents.Create("jpze100_wreck")
	if not IsValid(wreck) then return end

	wreck:SetPos(self:GetPos())
	wreck:SetAngles(self:GetAngles())
	wreck:SetGunYaw(self:GetGunYaw())
	wreck:Spawn()

	-- Undo and cleanup of the tank also remove the wreck.
	undo.ReplaceEntity(self, wreck)
	cleanup.ReplaceEntity(self, wreck)

	local from, to = self:GetPhysicsObject(), wreck:GetPhysicsObject()
	if IsValid(from) and IsValid(to) then
		to:SetVelocity(from:GetVelocity())
		to:AddAngleVelocity(from:GetAngleVelocity())
	end
end
