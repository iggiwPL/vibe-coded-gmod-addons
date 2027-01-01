-- Who sits where. Seats are ordinary prisoner pods parented to the tank.

local STATION_KEY = "jpze100_station"

-- Requests a crew member can send to the server ("JPZE100.Action").
JPZE100.ACTION_SEAT = 1
JPZE100.ACTION_SHELL = 2
JPZE100.ACTION_LIGHTS = 3

--- Marks a seat as a crew station of its parent tank.
function JPZE100.SetSeatStation(seat, index)
	seat:SetNWInt(STATION_KEY, index)
end

--- Returns the tank and station index a seat belongs to, or nil for any other entity.
function JPZE100.GetSeatInfo(seat)
	if not IsValid(seat) then return end

	local index = seat:GetNWInt(STATION_KEY, 0)
	if index == 0 then return end

	local tank = seat:GetParent()
	if not IsValid(tank) or tank:GetClass() ~= JPZE100.TankClass then return end

	return tank, index
end

--- Returns the tank and station index of a player, or nil when they are not in a JPZE100.
function JPZE100.GetCrewInfo(ply)
	if not IsValid(ply) or not ply:InVehicle() then return end

	return JPZE100.GetSeatInfo(ply:GetVehicle())
end
