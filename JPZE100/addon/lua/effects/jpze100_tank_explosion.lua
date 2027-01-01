-- Destruction of a tank: the ammunition goes off and throws burning pieces in all directions.
-- The jet of flame and the column of smoke that follow belong to the wreck.

local FLASH_COLOR = Color(255, 190, 110)
local DEBRIS_COLOR = Color(45, 42, 40)

-- Burning pieces thrown out by the explosion
local PIECES = 10
local PIECE_TIME = 1.6
local PIECE_PUFF_INTERVAL = 0.035
local PIECE_GRAVITY = Vector(0, 0, -600)

--- Fire bursting upwards and to the sides, with sparks and light.
local function emitFireball(pos)
	JPZE100.EmitGlow(pos, 1350, 0.2, FLASH_COLOR)

	for _ = 1, 44 do
		local direction = VectorRand()
		direction.z = math.abs(direction.z) * 1.4
		JPZE100.EmitFireball(pos + direction * 55, 72, math.Rand(145, 250), direction * math.Rand(200, 1300), 0.65)
	end

	JPZE100.EmitSparkShower(pos, vector_up, 1, 120, 1500)
	JPZE100.EmitLight(0, pos + vector_up * 60, FLASH_COLOR, 7, 2200, 0.55)
end

--- Black smoke and debris.
local function emitSmoke(pos)
	for _ = 1, 38 do
		local direction = VectorRand()
		direction.z = math.abs(direction.z) * 1.6
		JPZE100.EmitSmoke(pos, 78, math.Rand(260, 390), math.random(18, 50), 5.5, direction * math.Rand(120, 1050), 200)
	end

	for _ = 1, 40 do
		local velocity = (vector_up + VectorRand() * 0.9) * math.Rand(300, 900)
		JPZE100.EmitDebris(pos, velocity, math.Rand(2.5, 9), DEBRIS_COLOR)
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

--- The origin is the ammunition in the superstructure.
function EFFECT:Init(data)
	local pos = data:GetOrigin()
	local ground = util.TraceLine({ start = pos, endpos = pos - vector_up * 200, mask = MASK_SOLID_BRUSHONLY })

	sound.Play("JPZE100.Explosion", pos)
	if ground.Hit then
		local surface = JPZE100.GetSurface(ground.MatType)
		JPZE100.EmitDustWave(ground.HitPos, ground.HitNormal, surface, 125, 1500, 44)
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
			local size = Lerp(time / PIECE_TIME, 18, 5)
			JPZE100.EmitFire(pos, size, vector_origin, 0.25)
			JPZE100.EmitSmoke(pos, size * 0.7, size * 3, 45, 1.6, vector_origin, 130)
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
