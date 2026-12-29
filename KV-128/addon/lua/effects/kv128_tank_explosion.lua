-- Destruction of a tank: the ammunition goes off and throws burning pieces in all directions.
-- The jet of flame and the column of smoke that follow belong to the wreck.

local FLASH_COLOR = Color(255, 190, 110)
local DEBRIS_COLOR = Color(45, 42, 40)

-- Burning pieces thrown out by the explosion
local PIECES = 8
local PIECE_TIME = 1.6
local PIECE_PUFF_INTERVAL = 0.035
local PIECE_GRAVITY = Vector(0, 0, -600)

--- Fire bursting upwards and to the sides, with sparks and light.
local function emitFireball(pos)
	KV128.EmitGlow(pos, 1000, 0.18, FLASH_COLOR)

	for _ = 1, 34 do
		local direction = VectorRand()
		direction.z = math.abs(direction.z) * 1.4
		KV128.EmitFireball(pos + direction * 40, 55, math.Rand(110, 190), direction * math.Rand(150, 1100), 0.6)
	end

	KV128.EmitSparkShower(pos, vector_up, 1, 90, 1300)
	KV128.EmitLight(0, pos + vector_up * 60, FLASH_COLOR, 7, 1700, 0.5)
end

--- Black smoke and debris.
local function emitSmoke(pos)
	for _ = 1, 30 do
		local direction = VectorRand()
		direction.z = math.abs(direction.z) * 1.6
		KV128.EmitSmoke(pos, 60, math.Rand(200, 300), math.random(18, 50), 5, direction * math.Rand(100, 900), 200)
	end

	for _ = 1, 30 do
		local velocity = (vector_up + VectorRand() * 0.9) * math.Rand(300, 900)
		KV128.EmitDebris(pos, velocity, math.Rand(2, 7), DEBRIS_COLOR)
	end
end

--- Start velocities of the burning pieces.
local function createPieces()
	local pieces = {}
	for i = 1, PIECES do
		pieces[i] = (vector_up * math.Rand(0.6, 1.4) + VectorRand() * 0.9) * math.Rand(350, 700)
	end

	return pieces
end

--- The origin is the middle of the tank.
function EFFECT:Init(data)
	local pos = data:GetOrigin()
	local ground = util.TraceLine({ start = pos, endpos = pos - vector_up * 150, mask = MASK_SOLID_BRUSHONLY })

	sound.Play("KV128.Explosion", pos)
	if ground.Hit then
		local surface = KV128.GetSurface(ground.MatType)
		KV128.EmitDustWave(ground.HitPos, ground.HitNormal, surface, 90, 1300, 34)
	end
	emitSmoke(pos)
	emitFireball(pos)

	self.Center, self.StartTime = pos, CurTime()
	self.PieceVelocities, self.LastPuff = createPieces(), 0
end

--- Position of a piece some time after the explosion.
function EFFECT:GetPiecePosition(velocity, time)
	return self.Center + velocity * time + PIECE_GRAVITY * 0.5 * time * time
end

--- Each piece draws an arc of fire and smoke through the air until it hits something.
function EFFECT:EmitPieceTrails(time, lastTime)
	for i, velocity in pairs(self.PieceVelocities) do
		local pos = self:GetPiecePosition(velocity, time)
		local path = { start = self:GetPiecePosition(velocity, lastTime), endpos = pos, mask = MASK_SOLID_BRUSHONLY }

		if util.TraceLine(path).Hit then
			self.PieceVelocities[i] = nil
		else
			local size = Lerp(time / PIECE_TIME, 14, 4)
			KV128.EmitFire(pos, size, vector_origin, 0.25)
			KV128.EmitSmoke(pos, size * 0.7, size * 3, 45, 1.6, vector_origin, 130)
		end
	end
end

--- Runs until the last piece has burnt out.
function EFFECT:Think()
	local time = CurTime() - self.StartTime

	if time - self.LastPuff >= PIECE_PUFF_INTERVAL then
		self:EmitPieceTrails(time, self.LastPuff)
		self.LastPuff = time
	end

	return time < PIECE_TIME
end

function EFFECT:Render() end
