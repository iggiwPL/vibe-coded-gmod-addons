-- Crew seats: creation, entering and changing places. self.Seats[index] belongs to Config.Stations[index].
-- What happens to the player on entering and leaving is in jpze100/sv_crew.lua.

local SEAT_MODEL = "models/nova/airboat_seat.mdl"

-- Seats -------------------------------------------------------------------------------------------

--- Creates one invisible seat per crew station.
function ENT:CreateSeats()
	self.Seats = {}

	for index, station in ipairs(JPZE100.Config.Stations) do
		local seat = ents.Create("prop_vehicle_prisoner_pod")
		seat:SetModel(SEAT_MODEL)
		seat:SetKeyValue("vehiclescript", "scripts/vehicles/prisoner_pod.txt")
		seat:SetKeyValue("limitview", "0")
		seat:SetPos(self:LocalToWorld(station.SeatPos))
		seat:SetAngles(self:LocalToWorldAngles(Angle(0, -90, 0)))
		seat:SetParent(self)
		seat:Spawn()
		seat:Activate()

		-- Only reachable through the tank: invisible, not solid and never copied on its own.
		seat:SetNotSolid(true)
		seat:SetNoDraw(true)
		seat:DrawShadow(false)
		seat.DoNotDuplicate = true

		JPZE100.SetSeatStation(seat, index)
		self:DeleteOnRemove(seat)
		self.Seats[index] = seat
	end
end

--- Finds the seats of this very tank. The duplicator copies the list with the seats of the original in it.
function ENT:CollectSeats()
	self.Seats = {}

	for _, child in ipairs(self:GetChildren()) do
		local tank, index = JPZE100.GetSeatInfo(child)
		if tank == self then self.Seats[index] = child end
	end
end

--- Repairs the seats after a level change: the engine keeps the entities, but not their station numbers.
function ENT:RestoreSeats()
	for index, seat in pairs(self.Seats) do
		if IsValid(seat) then
			JPZE100.SetSeatStation(seat, index)
			self:DeleteOnRemove(seat)
		end
	end
end

--- Player at a station, or nil.
function ENT:GetCrewMember(index)
	local seat = self.Seats[index]
	local ply = IsValid(seat) and seat:GetDriver()

	return IsValid(ply) and ply or nil
end

--- First seat without a player, in the order of the stations, or nil.
function ENT:GetFreeSeat()
	for index, seat in ipairs(self.Seats) do
		if IsValid(seat) and not self:GetCrewMember(index) then return seat end
	end
end

-- Entering and changing places --------------------------------------------------------------------

--- Called by the game when a player presses the use key at the tank.
function ENT:Use(activator)
	if not activator:IsPlayer() or activator:InVehicle() then return end

	local seat = self:GetFreeSeat()
	if seat then activator:EnterVehicle(seat) end
end

--- Moves a crew member to another free seat. IsSwitchingSeat keeps sv_crew.lua from putting them outside.
function ENT:SwitchSeat(ply, index)
	local seat = self.Seats[index]
	if not IsValid(seat) or self:GetCrewMember(index) then return end
	if hook.Run("CanPlayerEnterVehicle", ply, seat, 0) == false then return end

	self.IsSwitchingSeat = true
	ply:ExitVehicle()
	ply:EnterVehicle(seat)
	self.IsSwitchingSeat = false
end

-- Engine and lights -------------------------------------------------------------------------------

--- Called when somebody enters, or with the player who is just leaving.
function ENT:OnCrewChanged(leaving)
	local driver = self:GetCrewMember(1)
	local occupied = driver ~= nil and driver ~= leaving

	self:UpdateVisibility(leaving)
	if occupied == self:GetEngineOn() then return end

	self:SetEngineOn(occupied)
	self:EmitSound(occupied and "JPZE100.EngineStart" or "JPZE100.EngineStop")
	self:WakePhysics()
end

--- Switches the headlight, which the clients draw in cl_effects.lua.
function ENT:ToggleLights()
	self:SetLightsOn(not self:GetLightsOn())
	self:EmitSound("JPZE100.Switch")
end
