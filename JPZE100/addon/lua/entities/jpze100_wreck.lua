-- Burnt-out hull left behind by a destroyed tank. Removes itself after a while.
-- Phases on the client: explosion, jet of fire with popping ammunition, dying fire, smouldering.

AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = JPZE100.DisplayName .. " wreck"
ENT.Spawnable = false

local BURNT_COLOR = Color(70, 65, 61)
local FIRE_TIME = 25 -- after that the wreck only smoulders

-- The propellant of the ammunition burns first, in a tall jet out of the roof hatch.
local JET_TIME = 4
local MAX_EXPLOSION_DELAY = 0.5 -- a wreck coming into view later has already blown up
local POP_TIME = 14           -- single rounds go off for this long
local FIRE_INTERVAL = 0.07    -- between two bursts of particles
local SMOULDER_INTERVAL = 0.25
local LIGHT_COLOR = Color(255, 150, 70)

-- Model-space points the flames come from
local AMMUNITION = Vector(-70, 0, 105)
local HATCH = Vector(-72, -21, 130)
local FIRES = { Vector(49, 31, 76), Vector(49, -31, 76), Vector(-77, 20, 128) } -- cooling fans, loader's hatch

--- BurnUntil tells late clients how far the fire has got.
function ENT:SetupDataTables()
	self:NetworkVar("Float", 0, "GunYaw")
	self:NetworkVar("Float", 1, "BurnUntil")
end

if SERVER then
	--- Position, gun angle and speed are set by ENT:SpawnWreck of the tank.
	function ENT:Initialize()
		self:SetModel(JPZE100.Model)
		self:SetColor(BURNT_COLOR)
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetBurnUntil(CurTime() + FIRE_TIME)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then phys:Wake() end

		SafeRemoveEntityDelayed(self, JPZE100.Config.WreckLifetime)
	end

	--- After a level change or a loaded save the wreck only smoulders: the time of its fire and the timer
	-- that removes it are gone.
	function ENT:OnRestore()
		timer.Simple(0, function()
			if not IsValid(self) then return end

			self:SetBurnUntil(CurTime())
			SafeRemoveEntityDelayed(self, JPZE100.Config.WreckLifetime)
		end)
	end

	return
end

-- Client ------------------------------------------------------------------------------------------

--- NextFire, NextPop: when the next flames and the next exploding round are due.
function ENT:Initialize()
	self.NextFire, self.NextPop = 0, 0
end

--- Chooses the effects for the age of the fire.
function ENT:Think()
	local now = CurTime()
	if now < self.NextFire or self:GetBurnUntil() == 0 then return end

	local hatch = self:LocalToWorld(HATCH)
	local burnTime = now - (self:GetBurnUntil() - FIRE_TIME)

	if not self.HasExploded then
		self.HasExploded = true
		if burnTime < MAX_EXPLOSION_DELAY then self:EmitExplosion() end
	end

	if burnTime > FIRE_TIME then
		self.NextFire = now + SMOULDER_INTERVAL
		JPZE100.EmitSmoke(hatch, 16, 110, 60, 4.5, vector_up * 50, 90)

		return
	end

	self.NextFire = now + FIRE_INTERVAL
	self:EmitFlames(hatch, 1 - burnTime / FIRE_TIME)
	if burnTime < JET_TIME then self:EmitJet(hatch, 1 - burnTime / JET_TIME) end
	if burnTime < POP_TIME then self:EmitPops(hatch, now) end
end

--- Started here and not by the server, so it appears together with the wreck.
function ENT:EmitExplosion()
	local explosion = EffectData()
	explosion:SetOrigin(self:LocalToWorld(AMMUNITION))
	util.Effect("jpze100_tank_explosion", explosion)
end

--- Fire in the hatches and a column of black smoke. Strength goes from 1 down to 0.
function ENT:EmitFlames(hatch, strength)
	local smoke = JPZE100.EmitSmoke(hatch + vector_up * 24, 30, math.Rand(175, 270), math.random(12, 32), 6,
		vector_up * math.Rand(110, 180), 175)
	if smoke then smoke:SetAirResistance(12) end -- keeps rising as a tall column

	JPZE100.EmitFire(hatch, 20 + 22 * strength, vector_up * math.Rand(60, 140), 0.6)

	for _, point in ipairs(FIRES) do
		local pos = self:LocalToWorld(point + VectorRand() * 12)
		JPZE100.EmitFire(pos, 15 + 19 * strength, vector_up * math.Rand(40, 100), 0.55)
	end

	if math.random() < 0.45 then
		JPZE100.EmitEmbers(hatch + VectorRand() * 25, 7, vector_up * math.Rand(80, 220) + VectorRand() * 40, 2.2)
	end

	local flicker = math.Rand(0.7, 1)
	JPZE100.EmitLight(self:EntIndex(), hatch + vector_up * 30, LIGHT_COLOR, 3 * flicker, 400 + 400 * strength, 0.25)
end

--- Tall flame of burning propellant. Strength goes from 1 down to 0.
function ENT:EmitJet(hatch, strength)
	for i = 1, 5 do
		local velocity = vector_up * math.Rand(600, 1250) * strength + VectorRand() * 40
		JPZE100.EmitFireball(hatch + vector_up * i * 10, 17, 33 + 42 * strength, velocity, 0.5)
	end

	JPZE100.EmitSparkShower(hatch, vector_up, 0.3, 3, 900 * strength)
end

--- Ammunition going off inside: short flashes with a spray of sparks.
function ENT:EmitPops(hatch, now)
	if now < self.NextPop then return end
	self.NextPop = now + math.Rand(0.15, 1.6)

	JPZE100.EmitGlow(hatch, 180, 0.08, LIGHT_COLOR)
	JPZE100.EmitSparkShower(hatch, vector_up, 0.7, math.random(6, 18), 800)
end

--- Gun as the tank left it, but sunk to its lowest position.
function ENT:Draw()
	self:SetPoseParameter("gun_yaw", self:GetGunYaw())
	self:SetPoseParameter("gun_pitch", JPZE100.Config.Gun.MinPitch)
	self:InvalidateBoneCache()
	self:DrawModel()
end
