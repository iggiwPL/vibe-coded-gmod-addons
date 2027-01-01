-- Keys that are single presses. Held keys (driving, firing, free look) are read by the server from the
-- player's input, see sv_drive.lua and sv_weapons.lua of the tank.

local ZOOM_STEP = 40 -- units per notch of the mouse wheel

--- Sends a request to the server, which handles it in sv_crew.lua.
local function send(action, parameter)
	net.Start("JPZE100.Action")
	net.WriteUInt(action, 2)
	net.WriteUInt(parameter or 0, 4)
	net.SendToServer()
end

-- By the game's own binds, so keys the player has changed work too.
-- Every handler gets the station and returns true when it used the key.
local BINDS = {
	["+reload"] = function(station)
		if station.PrimaryGun ~= "cannon" then return end
		send(JPZE100.ACTION_SHELL)

		return true
	end,
	["impulse 100"] = function(station)
		if station.PrimaryGun ~= "cannon" then return end
		send(JPZE100.ACTION_LIGHTS)

		return true
	end,
	["+speed"] = function()
		JPZE100.ToggleSight()

		return true
	end,
	["invprev"] = function()
		JPZE100.ChangeViewDistance(-ZOOM_STEP)

		return true
	end,
	["invnext"] = function()
		JPZE100.ChangeViewDistance(ZOOM_STEP)

		return true
	end,
}

-- The number keys change seats.
for index in ipairs(JPZE100.Config.Stations) do
	BINDS["slot" .. index] = function()
		send(JPZE100.ACTION_SEAT, index)

		return true
	end
end

-- Returning true keeps the game from acting on the key as well.
hook.Add("PlayerBindPress", "JPZE100.Input", function(ply, bind, pressed)
	if not pressed then return end

	local handler = BINDS[string.lower(bind)]
	if not handler then return end

	local tank, index = JPZE100.GetCrewInfo(ply)
	if tank then return handler(JPZE100.Config.Stations[index]) end
end)
