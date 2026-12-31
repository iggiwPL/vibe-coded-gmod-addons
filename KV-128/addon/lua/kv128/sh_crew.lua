-- Who sits where. Seats are ordinary prisoner pods parented to the tank.

local STATION_KEY = "kv128_station"

-- Requests a crew member can send to the server ("KV128.Action").
KV128.ACTION_SEAT = 1
KV128.ACTION_SHELL = 2
KV128.ACTION_LIGHTS = 3

--- Marks a seat as a crew station of its parent tank.
function KV128.SetSeatStation(seat, index)
	seat:SetNWInt(STATION_KEY, index)
end

--- Returns the tank and station index a seat belongs to, or nil for any other entity.
function KV128.GetSeatInfo(seat)
	if not IsValid(seat) then return end

	local index = seat:GetNWInt(STATION_KEY, 0)
	if index == 0 then return end

	local tank = seat:GetParent()
	if not IsValid(tank) or tank:GetClass() ~= KV128.TankClass then return end

	return tank, index
end

--- Returns the tank and station index of a player, or nil when they are not in a KV-128.
function KV128.GetCrewInfo(ply)
	if not IsValid(ply) or not ply:InVehicle() then return end

	return KV128.GetSeatInfo(ply:GetVehicle())
end
