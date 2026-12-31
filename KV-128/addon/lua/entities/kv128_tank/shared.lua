-- The KV-128 itself: what server and client have in common. The other files of this folder:
--   init.lua          server: setup, tick, copies      cl_init.lua       client: setup, frame, drawing
--   sv_drive.lua      suspension, tracks, driver       cl_animation.lua  turret, wheels, tracks, recoil
--   sv_seats.lua      seats, entering, engine          cl_sounds.lua     engine, tracks, turret drive
--   sv_weapons.lua    aiming and firing                cl_effects.lua    flash, smoke, dust, headlight
--   sv_damage.lua     armour, health, destruction      sv_targeting.lua  makes NPCs see the crew
--   sv_ramming.lua    running over NPCs

ENT.Type = "anim"
ENT.Base = "base_anim"

ENT.PrintName = KV128.DisplayName
ENT.Spawnable = false -- on the Vehicles tab instead of Entities, see sh_spawning.lua
ENT.AutomaticFrameAdvance = false
ENT.RenderGroup = RENDERGROUP_BOTH -- the headlight glow is translucent

--- State the server sends to all clients. Everything else the clients work out themselves.
-- Angles are in degrees, relative to the hull (MG 42: to the turret); pitch is positive upwards.
function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "EngineOn")
	self:NetworkVar("Bool", 1, "LightsOn")

	self:NetworkVar("Int", 0, "ShellType") -- index in KV128.Config.Shells
	self:NetworkVar("Int", 1, "HullHealth")
	self:NetworkVar("Int", 2, "MaxHullHealth")

	self:NetworkVar("Float", 0, "TurretYaw")
	self:NetworkVar("Float", 1, "GunPitch")
	self:NetworkVar("Float", 2, "MG42Yaw")
	self:NetworkVar("Float", 3, "MG42Pitch")
	self:NetworkVar("Float", 4, "HullMGYaw")
	self:NetworkVar("Float", 5, "HullMGPitch")
	self:NetworkVar("Float", 6, "Throttle") -- effort of the engine, 0 to 1, for its sound
	self:NetworkVar("Float", 7, "LastShotTime")
	self:NetworkVar("Float", 8, "ReadyTime") -- when the gun is loaded again
end

--- Trace filter for the road wheels: props and vehicles carry the tank, living things do not.
-- A mask without CONTENTS_MONSTER is no alternative, because it also skips props.
function ENT:GetGroundFilter()
	if not self.GroundFilter then
		self.GroundFilter = function(ent)
			return ent ~= self and not (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot())
		end
	end

	return self.GroundFilter
end

--- Config entry of the shell in the gun.
function ENT:GetShell()
	return KV128.Config.Shells[self:GetShellType()]
end

--- Share of health left, 0 to 1.
function ENT:GetHealthFraction()
	return math.Clamp(self:GetHullHealth() / math.max(self:GetMaxHullHealth(), 1), 0, 1)
end
