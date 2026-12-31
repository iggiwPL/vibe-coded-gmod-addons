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

--- A turning turret would otherwise leave people next to it stuck inside the cage.
function ENT:PushPlayersOut()
	local center = self:WorldSpaceCenter()
	local reach = self:BoundingRadius() + 80

	for _, ply in ipairs(player.GetAll()) do
		if ply:Alive() and ply:GetMoveType() == MOVETYPE_WALK and not ply:InVehicle()
			and ply:GetPos():DistToSqr(center) < reach * reach and KV128.IsTouching(self, ply, ply:GetPos()) then
			KV128.PushOut(self, ply, KV128.GetWayOut(self, self:OBBMins(), self:OBBMaxs(), ply:GetPos()))
		end
	end
end
