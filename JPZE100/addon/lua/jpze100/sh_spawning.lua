-- Puts the tank on the Vehicles tab of the spawn menu.

list.Set("Vehicles", JPZE100.TankClass, {
	Name = JPZE100.DisplayName,
	Class = JPZE100.TankClass,
	Model = JPZE100.Model,
	Category = "iggiwPL's Fictional Tanks",
	Information = "Jagdpanzer E 100 with a 170 mm gun",
	Offset = 12, -- above the ground
})

if CLIENT then return end

-- The game spawns vehicles facing the player, which would put the long barrel right into their face.
hook.Add("PlayerSpawnedVehicle", "JPZE100.TurnAway", function(_, vehicle)
	-- The name is only set by the spawn menu: copies keep the direction of the original.
	if vehicle:GetClass() ~= JPZE100.TankClass or vehicle.VehicleName ~= JPZE100.TankClass then return end

	vehicle:SetAngles(vehicle:GetAngles() + Angle(0, 180, 0))
end)

--- Copies count as vehicles too and need the same permission as new tanks.
local function pasteTank(ply, data)
	local entry = list.Get("Vehicles")[JPZE100.TankClass]
	if IsValid(ply) and not gamemode.Call("PlayerSpawnVehicle", ply, JPZE100.Model, JPZE100.TankClass, entry) then return end

	local tank = ents.Create(JPZE100.TankClass)
	if not IsValid(tank) then return end

	duplicator.DoGeneric(tank, data)
	tank:Spawn()
	tank:Activate()
	duplicator.DoGenericPhysics(tank, ply, data)

	if IsValid(ply) then gamemode.Call("PlayerSpawnedVehicle", ply, tank) end

	return tank
end

duplicator.RegisterEntityClass(JPZE100.TankClass, pasteTank, "Data")
