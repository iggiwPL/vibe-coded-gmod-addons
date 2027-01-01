-- Crosshair, gun sight and the marker that shows where the gun really points.

local HUD = JPZE100.HUD
local Colors = HUD.Colors

local MARKER_STEPS = 24 -- straight pieces the flight of the shell is traced with
local MACHINE_GUN_RANGE = 16000

-- Triangles of the sight, as on German tank sights: distance from the middle and size, in HUD units.
local SIGHT_MARKS = { { 0, 2.4 }, { 8, 1.4 }, { 16, 1.4 }, { 24, 1.4 } }

--- Where a shell or bullet fired now would land.
local function getImpactPoint(tank, gunName)
	local pos, ang = JPZE100.GetMuzzle(tank, gunName)
	local direction = ang:Forward()
	local filter = JPZE100.GetTraceFilter(tank)

	if gunName ~= "cannon" then
		return util.TraceLine({ start = pos, endpos = pos + direction * MACHINE_GUN_RANGE, filter = filter, mask = MASK_SHOT }).HitPos
	end

	local cannon = JPZE100.Config.Cannon
	local velocity = direction * tank:GetShell().Speed
	local from = pos

	for step = 1, MARKER_STEPS do
		-- Short steps first: the flight is steep only in relation to near targets.
		local time = cannon.ShellLifetime * (step / MARKER_STEPS) ^ 2
		local to = JPZE100.GetShellPosition(pos, velocity, time)
		local tr = util.TraceLine({ start = from, endpos = to, filter = filter, mask = MASK_SHOT })
		if tr.Hit then return tr.HitPos end
		from = to
	end

	return from
end

--- Bright bar with a dark border, visible on any background.
local function drawLine(x, y, w, h)
	surface.SetDrawColor(Colors.Shadow)
	surface.DrawRect(x - 1, y - 1, w + 2, h + 2)
	surface.SetDrawColor(Colors.Text)
	surface.DrawRect(x, y, w, h)
end

--- Small open cross in the middle of the screen.
local function drawCrosshair(x, y, unit)
	local gap, length = math.Round(unit * 0.7), math.Round(unit * 1.3)

	drawLine(x - gap - length, y, length, 1)
	drawLine(x + gap + 1, y, length, 1)
	drawLine(x, y + gap + 1, 1, length)
	drawLine(x, y, 1, 1)
end

--- Triangle with its tip at the given point.
local function drawTriangle(x, y, size, color)
	HUD.Shape(x, y, { { 0, 0 }, { size * 0.6, size }, { -size * 0.6, size } }, 0, color)
end

--- Triangles pointing at the aiming line; the tip of the big one is the middle of the screen.
local function drawSight(x, y, unit)
	for _, mark in ipairs(SIGHT_MARKS) do
		local offset, size = mark[1] * unit, mark[2] * unit

		for side = offset > 0 and -1 or 1, 1, 2 do
			drawTriangle(x + offset * side, y - 1, size + 3, Colors.Shadow)
			drawTriangle(x + offset * side, y + 1, size, Colors.Text)
		end
	end

	local inner, outer = math.Round(unit * 28), math.Round(unit * 40)
	drawLine(x - outer, y, outer - inner, 1)
	drawLine(x + inner, y, outer - inner, 1)
end

--- Ring at the point of impact. It fills up while the gun is being loaded.
local function drawGunMarker(tank, gunName, unit, loaded)
	local screen = getImpactPoint(tank, gunName):ToScreen()
	if not screen.visible then return end

	local radius, thickness = unit * 1.9, math.max(unit * 0.35, 2)
	surface.DrawCircle(screen.x, screen.y, radius + 1, Colors.Shadow)
	surface.DrawCircle(screen.x, screen.y, radius - thickness - 1, Colors.Shadow)
	HUD.Ring(screen.x, screen.y, radius, thickness, loaded, loaded >= 1 and Colors.Ready or Colors.Wait)
end

--- Arrow towards the side the hull has to turn to, when the player looks past the reach of the gun.
local function drawTurnHint(tank, gunName, x, y, unit)
	local maxYaw = JPZE100.Mounts[gunName].MaxYaw
	local yaw = tank:WorldToLocalAngles(EyeAngles()).y
	if not maxYaw or math.abs(yaw) <= maxYaw or JPZE100.IsFreeLookActive() then return end

	local side, size = yaw > 0 and -1 or 1, unit * 1.3
	for i = 0, 1 do
		local arrowX = x + side * (unit * 4 + i * size * 1.1)
		HUD.Shape(arrowX, y, { { 0, -size }, { size, 0 }, { 0, size } }, side > 0 and 0 or 180, Colors.Wait)
	end
end

--- Draws everything in the middle of the screen. Called by cl_hud.lua.
-- Loaded: progress of loading the gun, 0 to 1.
function HUD.DrawReticle(tank, gunName, unit, loaded)
	local x, y = math.Round(ScrW() / 2), math.Round(ScrH() / 2)

	drawGunMarker(tank, gunName, unit, loaded)
	drawTurnHint(tank, gunName, x, y, unit)
	if JPZE100.IsSightActive() then drawSight(x, y, unit) else drawCrosshair(x, y, unit) end
end
