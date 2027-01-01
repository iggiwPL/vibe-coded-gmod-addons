-- Status panel and key hints of the crew. Always in English, whatever the game language.
-- Colours and shapes are in cl_hud_style.lua, the crosshair in cl_hud_reticle.lua. Sizes are in HUD units.

local HUD = JPZE100.HUD
local Colors = HUD.Colors
local Config = JPZE100.Config

local HINT_TIME = 14 -- the key hints disappear after this time
local HINT_FADE = 1
local UNITS_TO_KMH = 0.0254 * 3.6 -- one unit is one inch at the scale of the model

-- Layout of the panel, in HUD units
local PANEL_MARGIN = 3
local PADDING = 1.6
local COMPASS_WIDTH = 15
local SPEED_WIDTH = 16
local ROW_HEIGHT = 2.6
local SLOT_HEIGHT = 6
local HULL_SEGMENTS = 10

-- { keys, action }, for the seat with the cannon and for all others
local HINTS = {
	cannon = {
		{ { "W", "A", "S", "D" }, "Drive" },
		{ { "A", "D" }, "Turn hull to aim" },
		{ { "SPACE" }, "Brake" },
		{ { "LMB" }, "170 mm gun" },
		{ { "R" }, "Change shell" },
		{ { "F" }, "Headlight" },
		{ { "SHIFT" }, "Gun sight" },
		{ { "ALT" }, "Look around" },
		{ { "1", "2" }, "Change seat" },
		{ { "E" }, "Leave" },
	},
	default = {
		{ { "LMB" }, "Machine gun" },
		{ { "SHIFT" }, "Gun sight" },
		{ { "WHEEL" }, "Camera distance" },
		{ { "ALT" }, "Look around" },
		{ { "1", "2" }, "Change seat" },
		{ { "E" }, "Leave" },
	},
}

-- Seen from above, front up, in shares of half the length of the hull
local SKIRT_SHAPE = { { -0.42, -1 }, { 0.42, -1 }, { 0.54, -0.85 }, { 0.54, 1 }, { -0.54, 1 }, { -0.54, -0.85 } }
local HULL_SHAPE = { { -0.38, -1 }, { 0.38, -1 }, { 0.38, 1 }, { -0.38, 1 } }
local CASEMATE_SHAPE = { { -0.38, -0.09 }, { 0.38, -0.09 }, { 0.38, 1 }, { -0.38, 1 } }
local ROOF_SHAPE = { { -0.25, 0.12 }, { 0.25, 0.12 }, { 0.25, 0.96 }, { -0.25, 0.96 } }
local GUN_SHAPE = { { -0.07, -1.75 }, { 0.07, -1.75 }, { 0.07, 0 }, { -0.07, 0 } }
local GUN_OUTLINE = { { -0.14, -1.8 }, { 0.14, -1.8 }, { 0.14, 0 }, { -0.14, 0 } }
local VIEW_SHAPE = { { 0, 0 }, { -0.6, -1.75 }, { 0.6, -1.75 } }
-- Where the guns turn, in the same shares: to the right and to the rear of the middle
local GUN_PIVOT, MG_PIVOT = { 0, 0.06 }, { -0.11, 0.8 }

-- Parts of the game's own HUD that are switched off inside the tank
local HIDDEN = {
	CHudCrosshair = true, CHudWeaponSelection = true, CHudAmmo = true, CHudSecondaryAmmo = true,
	-- The crew cannot be hurt inside the tank.
	CHudHealth = true, CHudBattery = true,
}

local hintStation, hintsUntil -- station the hints are shown for, and until when

-- Status panel ------------------------------------------------------------------------------------

--- Splits "Pzgr. 43 (APHE)" into the designation and the type.
local function splitShellName(name)
	local designation, kind = name:match("^(.-)%s*%((.-)%)$")

	return designation or name, kind or ""
end

--- Green, orange or red, depending on the health left.
local function getHullColor(tank)
	local health = tank:GetHealthFraction()
	if health <= Config.Armor.CriticalHealth then return Colors.Danger end

	return health <= 0.65 and Colors.Wait or Colors.Ready
end

--- Copy of a shape in another size.
local function scaled(shape, scale)
	local points = {}
	for i, point in ipairs(shape) do points[i] = { point[1] * scale, point[2] * scale } end

	return points
end

--- Barrel with a dark outline on its pivot. Scale: length in relation to the cannon. Yaw is relative to the hull.
local function drawGun(x, y, size, pivot, scale, yaw, color)
	x, y = x + pivot[1] * size, y + pivot[2] * size
	HUD.Shape(x, y, scaled(GUN_OUTLINE, size * scale), -yaw, Colors.Dark)
	HUD.Shape(x, y, scaled(GUN_SHAPE, size * scale), -yaw, color)
end

--- Tank from above with its cannon, the machine gun for its gunner, and the direction of view.
local function drawCompass(tank, gunName, x, y, size)
	local viewYaw = tank:WorldToLocalAngles(EyeAngles()).y

	-- Yaw counts anticlockwise, shapes turn clockwise.
	HUD.Shape(x, y, scaled(VIEW_SHAPE, size), -viewYaw, Colors.Line)
	HUD.Shape(x, y, scaled(SKIRT_SHAPE, size), 0, Colors.Steel)
	HUD.Shape(x, y, scaled(HULL_SHAPE, size), 0, HUD.Fade(getHullColor(tank), 0.75))
	drawGun(x, y, size, GUN_PIVOT, 1, tank.Aim.gun_yaw, Colors.Text)
	HUD.Shape(x, y, scaled(CASEMATE_SHAPE, size), 0, Colors.Dark)
	HUD.Shape(x, y, scaled(ROOF_SHAPE, size), 0, Colors.Text)

	if gunName == "mg" then drawGun(x, y, size, MG_PIVOT, 0.6, tank.Aim.mg_yaw, Colors.Wait) end
end

--- Label, bar and value next to each other.
local function drawRow(label, value, x, y, w, unit, fraction, color, segments)
	local labelWidth, valueWidth = unit * 7, unit * 11

	HUD.Text(label, "Small", x, y, Colors.Muted)
	HUD.Bar(x + labelWidth, y - unit * 0.5, w - labelWidth - valueWidth, unit, fraction, color, segments)
	HUD.Text(value, "Small", x + w, y, color, TEXT_ALIGN_RIGHT)
end

--- One box per shell type, with the loaded one highlighted.
local function drawShellSlots(tank, x, y, w, unit)
	local gap = unit * 0.8
	local count = #Config.Shells
	local slotWidth = (w - gap * (count - 1)) / count

	for i, shell in ipairs(Config.Shells) do
		local designation, kind = splitShellName(shell.Name)
		local selected = i == tank:GetShellType()
		local left = x + (i - 1) * (slotWidth + gap)
		local middle = left + slotWidth / 2

		HUD.Box(left, y, slotWidth, unit * SLOT_HEIGHT, selected and Colors.Text or Colors.Inset)
		HUD.Text(kind, "Large", middle, y + unit * 2, selected and Colors.Dark or Colors.Muted, TEXT_ALIGN_CENTER)
		HUD.Text(designation, "Small", middle, y + unit * 4.4, selected and Colors.Dark or Colors.Muted, TEXT_ALIGN_CENTER)
	end
end

--- Speed as a big number.
local function drawSpeed(tank, x, y, unit)
	local kmh = math.Round(math.abs(tank.VisualSpeed) * UNITS_TO_KMH)

	HUD.Text(kmh, "Huge", x, y - unit * 1.2, Colors.Text, TEXT_ALIGN_CENTER)
	HUD.Text("km/h", "Small", x, y + unit * 2.6, Colors.Muted, TEXT_ALIGN_CENTER)
end

--- Panel at the bottom of the screen. The seat with the cannon also gets shells, loading time and speed.
local function drawPanel(tank, station, unit, loaded)
	local hasCannon = station.PrimaryGun == "cannon"
	local padding = unit * PADDING
	local rowsHeight = unit * ROW_HEIGHT * (hasCannon and 2 or 1)
	local contentWidth = unit * (hasCannon and 56 or 42)
	local width = unit * (COMPASS_WIDTH + (hasCannon and SPEED_WIDTH or 0)) + contentWidth + padding * 2
	local height = unit * (SLOT_HEIGHT + 0.6) + rowsHeight + padding * 2
	local x, y = (ScrW() - width) / 2, ScrH() - unit * PANEL_MARGIN - height
	local contentX = x + unit * COMPASS_WIDTH + padding
	local rowY = y + height - padding - unit * ROW_HEIGHT / 2

	HUD.Box(x, y, width, height, Colors.Panel)
	HUD.Separator(contentX - padding, y + padding, height - padding * 2)
	drawCompass(tank, station.PrimaryGun, x + unit * COMPASS_WIDTH / 2, y + height / 2, height * 0.25)

	drawRow("HULL", string.format("%d / %d", tank:GetHullHealth(), tank:GetMaxHullHealth()),
		contentX, rowY, contentWidth, unit, tank:GetHealthFraction(), getHullColor(tank), HULL_SEGMENTS)

	if not hasCannon then
		HUD.Text(station.Name, "Large", contentX, y + padding + unit * SLOT_HEIGHT / 2, Colors.Text)

		return
	end

	local wait = tank:GetReadyTime() - CurTime()
	drawShellSlots(tank, contentX, y + padding, contentWidth, unit)
	drawRow("GUN", wait > 0 and string.format("%.1f s", wait) or "READY",
		contentX, rowY - unit * ROW_HEIGHT, contentWidth, unit, loaded, wait > 0 and Colors.Wait or Colors.Ready)

	local speedX = contentX + contentWidth + padding
	HUD.Separator(speedX, y + padding, height - padding * 2)
	drawSpeed(tank, speedX + unit * SPEED_WIDTH / 2, y + height / 2, unit)
end

-- Messages and key hints --------------------------------------------------------------------------

--- Explains why the guns do not follow the view.
local function drawFreeLook(unit)
	if not JPZE100.IsFreeLookActive() then return end

	local width, height = unit * 38, unit * 4.5
	local x, y = ScrW() / 2, ScrH() / 2 + unit * 9
	HUD.Box(x - width / 2, y - height / 2, width, height, Colors.Panel)
	HUD.Text("FREE LOOK - GUNS LOCKED", "Large", x, y, Colors.Wait, TEXT_ALIGN_CENTER)
end

--- Lists the keys of the station for a while after the player has sat down there.
local function drawHints(index, station, unit)
	if hintStation ~= index then hintStation, hintsUntil = index, RealTime() + HINT_TIME end

	local opacity = math.Clamp((hintsUntil - RealTime()) / HINT_FADE, 0, 1)
	if opacity == 0 then return end

	local hints = HINTS[station.PrimaryGun] or HINTS.default
	local rowHeight, titleHeight, padding = unit * 3.7, unit * 5, unit * PADDING
	local width, height = unit * 37, titleHeight + rowHeight * #hints + padding * 1.5
	local x, y = unit * PANEL_MARGIN, (ScrH() - height) * 0.42

	HUD.Box(x, y, width, height, HUD.Fade(Colors.Panel, opacity))
	HUD.Text(station.Name, "Large", x + padding, y + padding + unit * 1.3, HUD.Fade(Colors.Text, opacity))
	surface.SetDrawColor(HUD.Fade(Colors.Line, opacity))
	surface.DrawRect(x + padding, y + titleHeight, width - padding * 2, 1)

	for i, hint in ipairs(hints) do
		local rowY = y + titleHeight + padding * 0.5 + rowHeight * (i - 0.5)
		local keyX = x + padding
		for _, key in ipairs(hint[1]) do keyX = keyX + HUD.Key(key, keyX, rowY, unit * 2.9, opacity) + unit * 0.4 end

		HUD.Text(hint[2], "Small", x + width - padding, rowY, HUD.Fade(Colors.Text, opacity), TEXT_ALIGN_RIGHT)
	end
end

-- Hooks -------------------------------------------------------------------------------------------

hook.Add("HUDPaint", "JPZE100.HUD", function()
	local tank, index = JPZE100.GetCrewInfo(LocalPlayer())
	if not tank or not tank.Aim then
		hintStation = nil

		return
	end

	local station = Config.Stations[index]
	local unit = HUD.GetUnit()
	local loaded = 1
	if station.PrimaryGun == "cannon" then
		loaded = math.Clamp(1 - (tank:GetReadyTime() - CurTime()) / Config.Cannon.ReloadTime, 0, 1)
	end

	HUD.DrawReticle(tank, station.PrimaryGun, unit, loaded)
	drawPanel(tank, station, unit, loaded)
	drawFreeLook(unit)
	drawHints(index, station, unit)
end)

hook.Add("HUDShouldDraw", "JPZE100.HideDefaultHUD", function(name)
	if HIDDEN[name] and JPZE100.GetCrewInfo(LocalPlayer()) then return false end
end)
