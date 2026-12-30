-- One machine gun shot: muzzle flash, spent case, the streak of a tracer round and the hit.
-- Everything starts at the gun as drawn on this screen, which trails the server's gun while tank or turret move.
-- Order of events: Init stores the data, Fire shows the flash, the streak flies, EmitHit, StartBounce.

local SPEED = 14000           -- the hit itself is instant, so the streak must not take long
local LENGTH = 700
local WIDTH = 3.4
local FLASH_COLOR = Color(255, 190, 110)
local RECEIVER_OFFSET = 27    -- the MG 42 throws its cases out this far behind the muzzle

-- Tracer rounds glance off now and then and burn on for a moment.
local BOUNCE_CHANCE = 0.4
local BOUNCE_SPEED = 3200
local BOUNCE_LENGTH = 70
local BOUNCE_TIME = 0.9
local BOUNCE_GRAVITY = Vector(0, 0, -900)

-- Shot --------------------------------------------------------------------------------------------

--- Reads what ENT:ShowMachineGunShot (sv_weapons.lua) has sent.
function EFFECT:Init(data)
	self.Tank = data:GetEntity()
	self.Gun = KV128.MachineGunNames[data:GetAttachment()]
	self.HitPos = data:GetStart()
	self.HitNormal = data:GetNormal()

	local flags = data:GetFlags()
	self.HasTracer = bit.band(flags, KV128.MachineGunFlags.Tracer) ~= 0
	self.HasHit = bit.band(flags, KV128.MachineGunFlags.Hit) ~= 0
end

--- Small flash with a wisp of smoke. It moves along with the tank.
local function emitFlash(tank, pos, forward)
	local velocity = tank:GetVelocity()

	KV128.EmitGlow(pos + forward * 5, 20, 0.06, FLASH_COLOR)
	for i = 0, 2 do
		KV128.EmitMuzzleFlash(pos + forward * (3 + i * 6), 9 - i * 2, 14 - i * 3, velocity + forward * 120, 0.06)
	end

	KV128.EmitSmoke(pos, 2, 12, 190, 0.7, velocity + forward * math.Rand(40, 140), 40)
	KV128.EmitLight(tank:EntIndex(), pos + forward * 12, FLASH_COLOR, 2, 190, 0.06)
end

--- Only the MG 42 stands in the open; the other guns drop their cases inside the tank.
local function ejectCase(pos, ang)
	local case = EffectData()
	case:SetOrigin(pos - ang:Forward() * RECEIVER_OFFSET)
	case:SetAngles((ang:Right() - ang:Up() * 0.5):Angle())
	util.Effect("RifleShellEject", case)
end

--- Fires on the first Think and not in Init, which runs before the tank has moved for this frame.
function EFFECT:Fire()
	local tank = self.Tank
	if not IsValid(tank) or not tank.Aim or not self.Gun then return false end

	local pos, ang = KV128.GetMuzzle(tank, self.Gun, tank.Aim)
	emitFlash(tank, pos, ang:Forward())
	if self.Gun == "mg42" then ejectCase(pos, ang) end

	self.Color = KV128.Config.MachineGuns[self.Gun].TracerColor
	self.Muzzle, self.FireTime = pos, CurTime()
	self.Direction = self.HitPos - pos
	self.Distance = self.Direction:Length()
	self.Direction:Normalize()
	self:SetRenderBoundsWS(pos, self.HitPos)

	return self.HasTracer or self.HasHit
end

-- Hit ---------------------------------------------------------------------------------------------

--- Earth or stone kicked up by the bullet, sparks on metal.
function EFFECT:EmitHit()
	local pos, normal = self.HitPos, self.HitNormal
	local surface = KV128.FindSurface(pos, normal)

	if surface.IsMetal then
		KV128.EmitSparkShower(pos, normal, 0.8, 5, 420)

		return
	end

	KV128.EmitDust(pos, 3, 20, surface.Dust, 0.8, normal * math.Rand(60, 190), 130)
	for _ = 1, 2 do
		KV128.EmitDebris(pos, (normal + VectorRand() * 0.5) * math.Rand(100, 260), math.Rand(0.6, 1.5), surface.Debris)
	end
end

--- Sends the burning tracer off the surface. Returns false if it stuck.
function EFFECT:StartBounce()
	if not self.HasTracer or math.random() > BOUNCE_CHANCE then return false end

	local normal = self.HitNormal
	local reflected = self.Direction - normal * 2 * self.Direction:Dot(normal)
	local start = self.HitPos + normal * 2

	self.BounceVelocity = (reflected + VectorRand() * 0.25):GetNormalized() * BOUNCE_SPEED * math.Rand(0.4, 1)
	local reach = self.BounceVelocity * BOUNCE_TIME
	local tr = util.TraceLine({ start = start, endpos = start + reach, mask = MASK_SOLID_BRUSHONLY })

	self.BounceTime = CurTime()
	self.BounceEnd = CurTime() + BOUNCE_TIME * tr.Fraction * math.Rand(0.5, 1)
	self:SetRenderBoundsWS(start, start + reach, Vector(1, 1, 1) * 400)

	return true
end

-- Flight ------------------------------------------------------------------------------------------

--- How far the rear end of the streak has come.
function EFFECT:GetTravel()
	return (CurTime() - self.FireTime) * SPEED
end

--- Returning false ends the effect.
function EFFECT:Think()
	if not self.FireTime then return self:Fire() end
	if self.BounceEnd then return CurTime() < self.BounceEnd end

	local travel = self:GetTravel()
	if self.HasHit and travel + LENGTH >= self.Distance then
		self.HasHit = false
		self:EmitHit()
		if self:StartBounce() then return true end
	end

	return travel < self.Distance
end

--- Position of a tracer that has glanced off, some time after the hit.
function EFFECT:GetBouncePosition(time)
	return self.HitPos + self.BounceVelocity * time + BOUNCE_GRAVITY * 0.5 * time * time
end

--- Draws the tracer, either on its way to the target or after glancing off.
function EFFECT:Render()
	if not self.FireTime or not self.HasTracer then return end

	if self.BounceTime then
		local time = CurTime() - self.BounceTime
		local rear = self:GetBouncePosition(math.max(time - BOUNCE_LENGTH / BOUNCE_SPEED, 0))
		KV128.DrawTracer(rear, self:GetBouncePosition(time), WIDTH * 0.6, self.Color)

		return
	end

	local travel = self:GetTravel()
	if travel >= self.Distance then return end

	local rear = self.Muzzle + self.Direction * travel
	local front = self.Muzzle + self.Direction * math.min(travel + LENGTH, self.Distance)
	KV128.DrawTracer(rear, front, WIDTH, self.Color)
end
