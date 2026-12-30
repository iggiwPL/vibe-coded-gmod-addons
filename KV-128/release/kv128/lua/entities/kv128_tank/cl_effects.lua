-- Exhaust, dust, smoke of the fired gun, damage smoke and the headlight.
-- The particles themselves are defined in kv128/cl_particles.lua.

local Points = KV128.Geometry.Points
local Geometry = KV128.Geometry

local EFFECT_DISTANCE = 6000   -- tanks farther away only show their flash and headlight
local DUST_SPEED = 60          -- slower tanks raise no dust
local FULL_DUST_SPEED = KV128.Config.Drive.MaxForwardSpeed
local MAX_FLASH_DELAY = 0.5    -- older shots are not shown any more
local BARREL_SMOKE_TIME = 3.5 -- the barrel keeps smoking for a while after a shot
local GLOW = Material("sprites/light_glow02_add")
local LIGHT_COLOR = Color(255, 236, 200)

--- Next...: when the next puff of each kind is due.
function ENT:InitializeEffects()
	self.NextExhaust, self.NextDust, self.NextDamageSmoke, self.NextBarrelSmoke = 0, 0, 0, 0
	self.ShownShotTime = self:GetLastShotTime()
end

--- Runs every frame and starts whatever is due.
function ENT:UpdateEffects()
	self:UpdateHeadlight()
	self:UpdateCannonFlash()
	if not KV128.IsNearPlayer(self, EFFECT_DISTANCE) then return end

	local now = CurTime()
	if self:GetEngineOn() and now > self.NextExhaust then
		self.NextExhaust = now + Lerp(self.EngineLoad, 0.22, 0.07)
		self:EmitExhaust()
	end

	if now > self.NextDust and math.abs(self.VisualSpeed) > DUST_SPEED then
		self.NextDust = now + 0.08
		self:EmitDust()
	end

	if now > self.NextDamageSmoke and self:GetHealthFraction() < KV128.Config.Armor.CriticalHealth then
		self.NextDamageSmoke = now + 0.1
		self:EmitDamageSmoke()
	end

	self:UpdateBarrelSmoke(now)
end

-- 128 mm gun --------------------------------------------------------------------------------------

--- Started here and not by the server, whose effects arrive after the shell has already left.
function ENT:UpdateCannonFlash()
	local shotTime = self:GetLastShotTime()
	if shotTime == self.ShownShotTime then return end
	self.ShownShotTime = shotTime

	-- A tank coming into view may have fired long ago, or never (0).
	if shotTime == 0 or CurTime() - shotTime > MAX_FLASH_DELAY then return end

	local flash = EffectData()
	flash:SetEntity(self)
	util.Effect("kv128_cannon_flash", flash)
end

--- Thin powder smoke drifting out of the muzzle after a shot.
function ENT:UpdateBarrelSmoke(now)
	local elapsed = now - self:GetLastShotTime()
	if self:GetLastShotTime() == 0 or elapsed > BARREL_SMOKE_TIME or now < self.NextBarrelSmoke then return end
	self.NextBarrelSmoke = now + 0.06

	local pos, ang = KV128.GetMuzzle(self, "cannon", self.Aim)
	local alpha = 85 * (1 - elapsed / BARREL_SMOKE_TIME)
	KV128.EmitSmoke(pos, 3, 20, 200, 1.3, ang:Forward() * 25, alpha)
end

-- Engine, tracks and damage -----------------------------------------------------------------------

--- Smoke of the engine: thicker and darker under load.
function ENT:EmitExhaust()
	local velocity = self:GetVelocity() * 0.4 - self:GetForward() * 60
	local shade = Lerp(self.EngineLoad, 130, 45)

	for _, point in ipairs({ Points.exhaust_l, Points.exhaust_r }) do
		KV128.EmitSmoke(self:LocalToWorld(point), 4, 24 + self.EngineLoad * 20, shade, 1.1, velocity, 60 + self.EngineLoad * 70)
	end
end

--- Dust and clods from the rear end of the tracks, more of them the faster the tank drives.
function ENT:EmitDust()
	local strength = math.min(math.abs(self.VisualSpeed) / FULL_DUST_SPEED, 1)
	local direction = self.VisualSpeed > 0 and -1 or 1

	for side = -1, 1, 2 do
		local pos = self:LocalToWorld(Vector(direction * 115, side * Geometry.TrackGauge / 2, 8))
		local ground = util.TraceLine({ start = pos, endpos = pos - Vector(0, 0, 40), mask = MASK_SOLID_BRUSHONLY })

		local surface = KV128.GetSurface(ground.MatType)

		if ground.Hit and surface.IsLoose then
			local back = self:GetForward() * direction * 260 * strength
			KV128.EmitDust(ground.HitPos, 12, 60 + 60 * strength, surface.Dust, 1.6 + strength, back * 0.3, 45 + 55 * strength)

			if math.random() < strength then
				local velocity = back + vector_up * math.Rand(60, 170) + VectorRand() * 50
				KV128.EmitDebris(pos, velocity, math.Rand(1, 2.6), surface.Debris)
			end
		end
	end
end

--- Smoke and flames above the engine of a badly damaged tank.
function ENT:EmitDamageSmoke()
	local pos = self:LocalToWorld(Vector(-80, math.Rand(-25, 25), 62))

	KV128.EmitSmoke(pos, 14, 85, 25, 3, vector_up * 40, 180)
	KV128.EmitFire(pos, 11, self:GetVelocity() * 0.5 + vector_up * 50, 0.4)
end

-- Headlight ---------------------------------------------------------------------------------------

--- Creates, moves or removes the light that falls on the surroundings.
function ENT:UpdateHeadlight()
	if not self:GetLightsOn() then
		self:RemoveHeadlight()

		return
	end

	if not IsValid(self.Headlight) then
		self.Headlight = ProjectedTexture()
		self.Headlight:SetTexture("effects/flashlight001")
		self.Headlight:SetFOV(70)
		self.Headlight:SetFarZ(1800)
		self.Headlight:SetNearZ(8)
		self.Headlight:SetBrightness(3)
		self.Headlight:SetColor(LIGHT_COLOR)
	end

	self.Headlight:SetPos(self:LocalToWorld(Points.headlight + Vector(6, 0, 0)))
	self.Headlight:SetAngles(self:LocalToWorldAngles(Angle(6, 0, 0)))
	self.Headlight:Update()
end

--- Safe to call when there is no light.
function ENT:RemoveHeadlight()
	if IsValid(self.Headlight) then self.Headlight:Remove() end
	self.Headlight = nil
end

--- Glow of the lamp itself.
function ENT:DrawTranslucent()
	if not self:GetLightsOn() then return end

	render.SetMaterial(GLOW)
	render.DrawSprite(self:LocalToWorld(Points.headlight + Vector(2, 0, 0)), 34, 34, LIGHT_COLOR)
end
