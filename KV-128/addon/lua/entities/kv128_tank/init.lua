-- Server side of the tank: setup, tick and copies. The parts are in the sv_ files.

AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
AddCSLuaFile("cl_animation.lua")
AddCSLuaFile("cl_sounds.lua")
AddCSLuaFile("cl_effects.lua")

include("shared.lua")
include("sv_drive.lua")
include("sv_seats.lua")
include("sv_weapons.lua")
include("sv_damage.lua")
include("sv_targeting.lua")
include("sv_ramming.lua")

--- Order matters: the cage needs the finished tank, and the drive removes it if the model has no physics.
function ENT:Initialize()
	self:SetModel(KV128.Model)
	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_VPHYSICS)
	self:SetSolid(SOLID_VPHYSICS)
	self:SetUseType(SIMPLE_USE)

	local health = KV128.Config.Armor.Health
	self:SetMaxHullHealth(health)
	self:SetHullHealth(health)
	self:UpdateEngineHealth()
	self:SetShellType(1)

	self.NextShot = {}
	self.NextRam = {} -- when each NPC can be hurt by the hull again, by entity index
	self.ShotCount = {} -- like NextShot, one value per machine gun; every few rounds one is a tracer
	self:CreateSeats()
	KV128.AttachCage(self)
	self:InitializeDrive()
end

--- Runs every tick. Driving itself happens in ENT:PhysicsSimulate.
function ENT:Think()
	local now = CurTime()
	local dt = now - (self.LastThinkTime or now)
	self.LastThinkTime = now

	self:UpdateDriver()
	self:CheckSupport()
	self:UpdateWeapons(dt)
	self:UpdateRamming()

	self:NextThink(now)

	return true
end

-- Copies and saved games --------------------------------------------------------------------------

--- Forgets keys and points in time that belong to another tank or another map. The gun is loaded again.
function ENT:ResetState()
	self.DriveInput = { Throttle = 0, Steer = 0, Brake = true }
	self.GroundFilter = nil
	self.LastThinkTime = nil
	self.NextSupportCheck = nil
	self.NextShot = {}
	self.NextRam = {}
	self.ReloadSoundPlayed = nil

	self:SetEngineOn(false)
	self:SetThrottle(0)
	self:SetLastShotTime(0)
	self:SetReadyTime(0)
end

--- Copies made by the duplicator or a save start with a cold engine and a loaded gun.
-- Their Lua fields still hold the seats, keys and times of the original.
function ENT:PostEntityPaste()
	self:CollectSeats()
	self:ResetState()
	self:UpdateEngineHealth()
end

--- Called by the engine after a level change of a campaign (Half-Life 2) or when a saved game is loaded.
-- Waits for the next tick, because the seats and the crew may be restored after the tank.
function ENT:OnRestore()
	timer.Simple(0, function()
		if IsValid(self) then self:FinishRestore() end
	end)
end

--- Brings back what the engine does not save: seat numbers, links between the parts and the drive.
-- The clock of a new map starts at zero, so the old times would block the guns for minutes.
function ENT:FinishRestore()
	self:RestoreSeats()
	KV128.RestoreCage(self)
	self:ResetState()
	self:InitializeDrive()
	self:OnCrewChanged() -- starts the engine if a driver came along
end
