-- Look of the HUD: colours, fonts and the shapes everything else is drawn with.

local HUD = {}
JPZE100.HUD = HUD

HUD.Colors = {
	Panel = Color(20, 22, 18, 205),
	Inset = Color(0, 0, 0, 110),     -- empty bars and unselected slots
	Line = Color(255, 250, 225, 28),
	Shadow = Color(0, 0, 0, 170),
	Text = Color(236, 230, 210),
	Muted = Color(166, 162, 145),
	Dark = Color(24, 25, 20),
	Steel = Color(98, 97, 86),
	Ready = Color(158, 208, 112),
	Wait = Color(242, 174, 74),
	Danger = Color(230, 82, 60),
}

local CIRCLE_STEPS = 40 -- straight pieces a full circle is drawn with
local QUAD = { {}, {}, {}, {} } -- reused for every piece of a ring, which is drawn many times per frame

--- Font sizes depend on the resolution, so the fonts are created again whenever it changes.
local function createFonts()
	local function add(name, size, weight)
		surface.CreateFont("JPZE100." .. name, { font = "Roboto", size = ScreenScaleH(size), weight = weight, extended = true })
	end

	add("Huge", 20, 700)
	add("Large", 10, 700)
	add("Small", 7.5, 500)
end

createFonts()
hook.Add("OnScreenSizeChanged", "JPZE100.Fonts", createFonts)

-- Units and colours -------------------------------------------------------------------------------

--- All sizes are multiples of this many pixels, so the HUD looks the same at every resolution.
function HUD.GetUnit()
	return ScreenScaleH(4)
end

--- Copy of a colour with its opacity multiplied.
function HUD.Fade(color, share)
	return ColorAlpha(color, color.a * share)
end

-- Text and boxes ----------------------------------------------------------------------------------

--- Text in one of the fonts above ("Huge", "Large", "Small"), centred on y unless told otherwise.
function HUD.Text(text, font, x, y, color, alignX, alignY)
	draw.SimpleText(text, "JPZE100." .. font, x, y, color, alignX or TEXT_ALIGN_LEFT, alignY or TEXT_ALIGN_CENTER)
end

--- Rounded box, moved to whole pixels to keep its edges sharp.
function HUD.Box(x, y, w, h, color)
	draw.RoundedBox(4, math.Round(x), math.Round(y), math.Round(w), math.Round(h), color)
end

--- Thin vertical line between two parts of a panel.
function HUD.Separator(x, y, h)
	surface.SetDrawColor(HUD.Colors.Line)
	surface.DrawRect(math.Round(x), math.Round(y), 1, math.Round(h))
end

--- Horizontal bar, optionally cut into equal segments.
function HUD.Bar(x, y, w, h, fraction, color, segments)
	x, y, w, h = math.Round(x), math.Round(y), math.Round(w), math.max(math.Round(h), 2)

	surface.SetDrawColor(HUD.Colors.Inset)
	surface.DrawRect(x, y, w, h)
	surface.SetDrawColor(color)
	surface.DrawRect(x, y, math.Round(w * math.Clamp(fraction, 0, 1)), h)

	surface.SetDrawColor(HUD.Colors.Dark)
	for i = 1, (segments or 1) - 1 do
		surface.DrawRect(x + math.Round(w * i / segments), y, 1, h)
	end
end

-- Shapes ------------------------------------------------------------------------------------------

--- Convex shape from { x, y } points around a centre, turned clockwise by an angle in degrees.
function HUD.Shape(x, y, points, angle, color)
	local sin, cos = math.sin(math.rad(angle)), math.cos(math.rad(angle))
	local vertices = {}

	for i, point in ipairs(points) do
		vertices[i] = { x = x + point[1] * cos - point[2] * sin, y = y + point[1] * sin + point[2] * cos }
	end

	draw.NoTexture()
	surface.SetDrawColor(color)
	surface.DrawPoly(vertices)
end

--- Filled circle.
function HUD.Disc(x, y, radius, color)
	local points = {}
	for i = 1, CIRCLE_STEPS do
		local angle = math.rad(i / CIRCLE_STEPS * 360)
		points[i] = { math.cos(angle) * radius, math.sin(angle) * radius }
	end

	HUD.Shape(x, y, points, 0, color)
end

--- Part of a ring, clockwise from the top. Fraction 1 is the full circle.
function HUD.Ring(x, y, radius, thickness, fraction, color)
	local inner = radius - thickness
	local innerFrom, outerFrom, outerTo, innerTo = QUAD[1], QUAD[2], QUAD[3], QUAD[4]
	local sin, cos = 0, 1

	draw.NoTexture()
	surface.SetDrawColor(color)

	for step = 1, math.ceil(CIRCLE_STEPS * math.min(fraction, 1)) do
		innerFrom.x, innerFrom.y = x + sin * inner, y - cos * inner
		outerFrom.x, outerFrom.y = x + sin * radius, y - cos * radius

		local angle = math.min(step / CIRCLE_STEPS, fraction) * 2 * math.pi
		sin, cos = math.sin(angle), math.cos(angle)

		outerTo.x, outerTo.y = x + sin * radius, y - cos * radius
		innerTo.x, innerTo.y = x + sin * inner, y - cos * inner
		surface.DrawPoly(QUAD)
	end
end

-- Key hints ---------------------------------------------------------------------------------------

--- Keyboard key. Returns its width.
function HUD.Key(text, x, y, height, opacity)
	surface.SetFont("JPZE100.Small")
	local width = math.max(surface.GetTextSize(text) + height * 0.6, height)

	HUD.Box(x, y - height / 2, width, height, HUD.Fade(HUD.Colors.Muted, opacity))
	HUD.Box(x + 1, y - height / 2 + 1, width - 2, height - 3, HUD.Fade(HUD.Colors.Dark, opacity))
	HUD.Text(text, "Small", x + width / 2, y - 1, HUD.Fade(HUD.Colors.Text, opacity), TEXT_ALIGN_CENTER)

	return width
end
