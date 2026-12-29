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
	self:SetShellType(1)

	self.NextShot = {}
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

	self:NextThink(now)

	return true
end

--- Copies made by the duplicator or a save start with a cold engine and a loaded gun.
-- Their Lua fields still hold the seats, keys and times of the original.
function ENT:PostEntityPaste()
	self:CollectSeats()
	self.DriveInput = { Throttle = 0, Steer = 0, Brake = true }
	self.GroundFilter = nil
	self.LastThinkTime = nil
	self.NextSupportCheck = nil
	self.NextShot = {}
	self.ReloadSoundPlayed = nil

	self:SetEngineOn(false)
	self:SetThrottle(0)
	self:SetLastShotTime(0)
	self:SetReadyTime(0)
end
