-- Burnt-out hull left behind by a destroyed tank. Removes itself after a while.
-- Phases on the client: explosion, jet of fire with popping ammunition, dying fire, smouldering.

AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = KV128.DisplayName .. " wreck"
ENT.Spawnable = false

local BURNT_COLOR = Color(70, 65, 61)
local FIRE_TIME = 25 -- after that the wreck only smoulders

-- The propellant of the ammunition burns first, in a tall jet out of the turret hatch.
local JET_TIME = 4
local MAX_EXPLOSION_DELAY = 0.5 -- a wreck coming into view later has already blown up
local POP_TIME = 14           -- single rounds go off for this long
local FIRE_INTERVAL = 0.07    -- between two bursts of particles
local SMOULDER_INTERVAL = 0.25
local LIGHT_COLOR = Color(255, 150, 70)

-- Model-space points the flames come from
local HATCH = KV128.Geometry.Pivots.mg42_yaw
local FIRES = { Vector(-70, 20, 62), Vector(-70, -20, 62), Vector(70, 18, 62) }

--- BurnUntil tells late clients how far the fire has got.
function ENT:SetupDataTables()
	self:NetworkVar("Float", 0, "TurretYaw")
	self:NetworkVar("Float", 1, "BurnUntil")
end

if SERVER then
	--- Position, turret angle and speed are set by ENT:SpawnWreck of the tank.
	function ENT:Initialize()
		self:SetModel(KV128.Model)
		self:SetColor(BURNT_COLOR)
		self:PhysicsInit(SOLID_VPHYSICS)
		self:SetMoveType(MOVETYPE_VPHYSICS)
		self:SetSolid(SOLID_VPHYSICS)
		self:SetBurnUntil(CurTime() + FIRE_TIME)
		KV128.AttachCage(self)

		local phys = self:GetPhysicsObject()
		if IsValid(phys) then phys:Wake() end

		SafeRemoveEntityDelayed(self, KV128.Config.WreckLifetime)
	end

	--- After a level change or a loaded save the wreck only smoulders: the time of its fire and the timer
	-- that removes it are gone.
	function ENT:OnRestore()
		timer.Simple(0, function()
			if not IsValid(self) then return end

			KV128.RestoreCage(self)
			self:SetBurnUntil(CurTime())
			SafeRemoveEntityDelayed(self, KV128.Config.WreckLifetime)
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

	local hatch = KV128.ToWorld(self, HATCH, true)
	local burnTime = now - (self:GetBurnUntil() - FIRE_TIME)

	if not self.HasExploded then
		self.HasExploded = true
		if burnTime < MAX_EXPLOSION_DELAY then self:EmitExplosion() end
	end

	if burnTime > FIRE_TIME then
		self.NextFire = now + SMOULDER_INTERVAL
		KV128.EmitSmoke(hatch, 12, 80, 60, 4, vector_up * 50, 90)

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
	explosion:SetOrigin(self:LocalToWorld(Vector(0, 0, 60)))
	util.Effect("kv128_tank_explosion", explosion)
end

--- Fire in the hatches and a column of black smoke. Strength goes from 1 down to 0.
function ENT:EmitFlames(hatch, strength)
	local smoke = KV128.EmitSmoke(hatch + vector_up * 20, 22, math.Rand(130, 200), math.random(12, 32), 6,
		vector_up * math.Rand(110, 180), 175)
	if smoke then smoke:SetAirResistance(12) end -- keeps rising as a tall column

	KV128.EmitFire(hatch, 14 + 16 * strength, vector_up * math.Rand(60, 140), 0.6)

	for _, point in ipairs(FIRES) do
		local pos = self:LocalToWorld(point + VectorRand() * 9)
		KV128.EmitFire(pos, 10 + 14 * strength, vector_up * math.Rand(40, 100), 0.55)
	end

	if math.random() < 0.35 then
		KV128.EmitEmbers(hatch + VectorRand() * 25, 7, vector_up * math.Rand(80, 220) + VectorRand() * 40, 2.2)
	end

	local flicker = math.Rand(0.7, 1)
	KV128.EmitLight(self:EntIndex(), hatch + vector_up * 30, LIGHT_COLOR, 3 * flicker, 300 + 300 * strength, 0.25)
end

--- Tall flame of burning propellant. Strength goes from 1 down to 0.
function ENT:EmitJet(hatch, strength)
	for i = 1, 5 do
		local velocity = vector_up * math.Rand(500, 1000) * strength + VectorRand() * 40
		KV128.EmitFireball(hatch + vector_up * i * 8, 12, 24 + 30 * strength, velocity, 0.5)
	end

	KV128.EmitSparkShower(hatch, vector_up, 0.3, 3, 900 * strength)
end

--- Ammunition going off inside: short flashes with a spray of sparks.
function ENT:EmitPops(hatch, now)
	if now < self.NextPop then return end
	self.NextPop = now + math.Rand(0.15, 1.6)

	KV128.EmitGlow(hatch, 130, 0.08, LIGHT_COLOR)
	KV128.EmitSparkShower(hatch, vector_up, 0.7, math.random(6, 18), 800)
end

--- Turret as the tank left it, with the gun sunk to its lowest position.
function ENT:Draw()
	self:SetPoseParameter("turret_yaw", self:GetTurretYaw())
	self:SetPoseParameter("gun_pitch", KV128.Config.Turret.MinPitch)
	self:InvalidateBoneCache()
	self:DrawModel()
end
