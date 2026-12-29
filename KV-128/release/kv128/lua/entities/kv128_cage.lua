-- Invisible body of the turret cage. The physics of the tank cannot turn with the turret, so the cage is a
-- part of its own. Its model only stops walking players and NPCs: shots, tools and vehicles pass through.

AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "KV-128 turret cage"
ENT.Spawnable = false
ENT.PhysgunDisabled = true

if CLIENT then
	-- Drawn as part of the tank. SetNoDraw would keep the entity from being networked, and with it the collision.
	function ENT:Draw() end

	return
end

local PUSH_STEP, MAX_PUSH = 2, 48 -- a player is moved this far at a time, and at most
-- Small lifts help on uneven ground.
local PUSH_LIFTS = { 0, 2, 8 }

--- Created and placed by KV128.AttachCage (sv_cage.lua).
function ENT:Initialize()
	self:SetModel(KV128.CageModel)
	self:SetMoveType(MOVETYPE_NONE)
	self:SetSolid(SOLID_VPHYSICS)
	self:DrawShadow(false)
	self:SetUseType(SIMPLE_USE)
end

--- The cage must not keep anybody from getting in.
function ENT:Use(activator, caller, useType, value)
	local tank = self:GetParent()
	if IsValid(tank) then tank:Use(activator, caller, useType, value) end
end

--- Follows the turret of the tank or wreck it belongs to.
function ENT:Think()
	local owner = self:GetParent()
	if not IsValid(owner) then self:Remove() return end

	local yaw = owner:GetTurretYaw()
	if yaw ~= self.Yaw then
		self.Yaw = yaw
		self:SetLocalAngles(Angle(0, yaw, 0))
	end

	self:PushPlayersOut()
	self:NextThink(CurTime())

	return true
end

--- Whether a player standing at a position would touch the cage.
function ENT:IsTouching(ply, pos)
	return util.TraceHull({
		start = pos, endpos = pos, mins = ply:OBBMins(), maxs = ply:OBBMaxs(),
		filter = function(ent) return ent == self end,
		ignoreworld = true, mask = MASK_PLAYERSOLID,
	}).StartSolid
end

--- World direction of the shortest way out of the cage.
function ENT:GetWayOut(pos)
	local offset = self:WorldToLocal(pos)
	local mins, maxs = self:OBBMins(), self:OBBMaxs()
	local ways = {
		{ Depth = maxs.y - offset.y, Direction = self:GetRight() * -1 },
		{ Depth = offset.y - mins.y, Direction = self:GetRight() },
		{ Depth = offset.x - mins.x, Direction = self:GetForward() * -1 },
		{ Depth = maxs.x - offset.x, Direction = self:GetForward() },
		{ Depth = maxs.z - offset.z, Direction = self:GetUp() },
	}
	table.SortByMember(ways, "Depth", true)

	return ways[1].Direction
end

--- Moves a player aside. Does nothing when there is no room.
function ENT:PushOut(ply)
	local pos = ply:GetPos()
	local direction = self:GetWayOut(pos)

	for distance = PUSH_STEP, MAX_PUSH, PUSH_STEP do
		for _, lift in ipairs(PUSH_LIFTS) do
			local target = pos + direction * distance + Vector(0, 0, lift)

			if not self:IsTouching(ply, target) then
				local space = util.TraceHull({
					start = target, endpos = target, mins = ply:OBBMins(), maxs = ply:OBBMaxs(),
					filter = ply, mask = MASK_PLAYERSOLID,
				})
				if not space.StartSolid then ply:SetPos(target) return end
			end
		end
	end
end

--- A turning turret would otherwise leave people next to it stuck inside the cage.
function ENT:PushPlayersOut()
	local center = self:WorldSpaceCenter()
	local reach = self:BoundingRadius() + 80

	for _, ply in ipairs(player.GetAll()) do
		if ply:Alive() and ply:GetMoveType() == MOVETYPE_WALK and not ply:InVehicle()
			and ply:GetPos():DistToSqr(center) < reach * reach and self:IsTouching(ply, ply:GetPos()) then
			self:PushOut(ply)
		end
	end
end
