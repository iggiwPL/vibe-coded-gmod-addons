-- Glowing streak of a tracer, drawn alike for the 170 mm shell and the machine guns.

local HALO = Material("effects/laser_tracer")
local CORE = Material("effects/spark")
local GLOW = Material("sprites/light_glow02_add")
local CORE_COLOR = Color(255, 250, 235)

local MIN_VIEW_WIDTH = 0.0017 -- share of the distance to the eye; keeps far tracers from vanishing
local GLOW_SIZE = 9           -- in widths of the streak

--- Uses the texture from one end to its brightest part, so the streak does not fade out at its head.
local function drawFadingBeam(rear, front, width, color, brightest)
	render.StartBeam(2)
	render.AddBeam(rear, width * 0.4, 0, Color(color.r, color.g, color.b, 0))
	render.AddBeam(front, width, brightest, color)
	render.EndBeam()
end

--- White-hot head with a colored tail that fades towards the rear.
function JPZE100.DrawTracer(rear, front, width, color)
	width = math.max(width, EyePos():Distance(front) * MIN_VIEW_WIDTH)

	render.SetMaterial(HALO)
	drawFadingBeam(rear, front, width * 2.6, color, 0.5)
	render.SetMaterial(CORE)
	drawFadingBeam(LerpVector(0.45, rear, front), front, width, CORE_COLOR, 0.7)

	local glow = width * GLOW_SIZE * math.Rand(0.85, 1.15) -- burns unevenly
	render.SetMaterial(GLOW)
	render.DrawSprite(front, glow, glow, color)
end
