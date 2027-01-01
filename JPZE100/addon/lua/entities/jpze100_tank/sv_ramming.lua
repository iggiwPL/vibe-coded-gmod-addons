-- Running over NPCs. The engine only hurts them at the moment of impact, and those who survive it end up
-- inside the hull. Here they are hurt for as long as the tank pushes them, and moved out of its way.
-- Players and NPCs that are physics objects (manhacks, turrets) are left to the engine, which handles them well.

local Ramming = JPZE100.Config.Ramming

local REACH = 290        -- around the tank; covers the hull and the largest NPC next to it
local LOOK_AHEAD = 0.03  -- seconds; contact is noticed this early, before the physics lets the bodies overlap
local START_GAP = 4      -- units; lets the tank start against somebody who already stands at the hull
local BODY_FORCE = 70    -- throws the body forward, per unit of speed

--- Whether an entity is a living NPC on foot. Striders and aircraft are too big to be pushed.
local function isRammable(ent)
	if ent:Health() <= 0 then return false end
	if ent:IsNextBot() then return true end

	return ent:IsNPC() and ent:GetMoveType() == MOVETYPE_STEP and ent:GetHullType() ~= HULL_LARGE_CENTERED
end

--- Whether an NPC is an important character like Alyx. The game protects them from being run over, because
-- their death can end the campaign, so they are only pushed aside.
local function isVital(ent)
	return ent:IsNPC() and ent:Classify() == CLASS_PLAYER_ALLY_VITAL
end

--- Runs every tick and looks for NPCs in the way of the hull.
function ENT:UpdateRamming()
	local phys = self:GetPhysicsObject()
	if not IsValid(phys) or phys:IsAsleep() then return end

	-- A turning hull also hits with its corners.
	local turnSpeed = math.rad(phys:GetAngleVelocity():Length()) * self:BoundingRadius()
	local isMoving = phys:GetVelocity():Length() + turnSpeed >= Ramming.MinSpeed
	if not isMoving and self.DriveInput.Throttle == 0 then return end

	for _, ent in ipairs(ents.FindInSphere(self:WorldSpaceCenter(), REACH)) do
		if isRammable(ent) then self:Ram(phys, ent) end
	end
end

--- Hurts an NPC touched by the moving hull and pushes it away if it is still alive.
function ENT:Ram(phys, victim)
	local pos = victim:GetPos()
	local velocity = phys:GetVelocityAtPoint(victim:WorldSpaceCenter())
	local lead = velocity * LOOK_AHEAD + self:GetForward() * self.DriveInput.Throttle * START_GAP
	if not JPZE100.IsTouching(self, victim, pos - lead) then return end

	-- Only the speed towards the victim counts, so nobody is hurt by a tank that brushes past.
	local mins, maxs = phys:GetAABB()
	local direction = JPZE100.GetWayOut(self, mins, maxs, pos)
	local speed = velocity:Dot(direction)

	if speed >= Ramming.MinSpeed and not isVital(victim) then self:HurtRammed(victim, velocity, speed) end
	if IsValid(victim) and victim:Health() > 0 then JPZE100.PushOut(self, victim, direction, lead) end
end

--- Deals the damage of a hit, at most once per interval for each victim. The driver gets the credit.
function ENT:HurtRammed(victim, velocity, speed)
	local index = victim:EntIndex()
	if CurTime() < (self.NextRam[index] or 0) then return end
	self.NextRam[index] = CurTime() + Ramming.Interval

	local damage = DamageInfo()
	damage:SetAttacker(self:GetCrewMember(1) or self)
	damage:SetInflictor(self)
	damage:SetDamageType(DMG_CLUB) -- with DMG_VEHICLE a dying Hunter spins the tank around, as in Episode Two
	damage:SetDamage(speed * Ramming.DamagePerSpeed)
	damage:SetDamagePosition(victim:WorldSpaceCenter())
	damage:SetDamageForce(velocity * BODY_FORCE)
	victim:TakeDamageInfo(damage)
end
