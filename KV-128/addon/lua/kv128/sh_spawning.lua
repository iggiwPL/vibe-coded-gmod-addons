-- Puts the tank on the Vehicles tab of the spawn menu.

list.Set("Vehicles", KV128.TankClass, {
	Name = KV128.DisplayName,
	Class = KV128.TankClass,
	Model = KV128.Model,
	Category = "iggiwPL's Fictional Tanks",
	Information = "KV-1 with a 128 mm gun",
	Offset = 12, -- above the ground
})

if CLIENT then return end

-- The game spawns vehicles facing the player, which would put the long barrel right into their face.
hook.Add("PlayerSpawnedVehicle", "KV128.TurnAway", function(_, vehicle)
	-- The name is only set by the spawn menu: copies keep the direction of the original.
	if vehicle:GetClass() ~= KV128.TankClass or vehicle.VehicleName ~= KV128.TankClass then return end

	vehicle:SetAngles(vehicle:GetAngles() + Angle(0, 180, 0))
end)

--- Copies count as vehicles too and need the same permission as new tanks.
local function pasteTank(ply, data)
	local entry = list.Get("Vehicles")[KV128.TankClass]
	if IsValid(ply) and not gamemode.Call("PlayerSpawnVehicle", ply, KV128.Model, KV128.TankClass, entry) then return end

	local tank = ents.Create(KV128.TankClass)
	if not IsValid(tank) then return end

	duplicator.DoGeneric(tank, data)
	tank:Spawn()
	tank:Activate()
	duplicator.DoGenericPhysics(tank, ply, data)

	if IsValid(ply) then gamemode.Call("PlayerSpawnedVehicle", ply, tank) end

	return tank
end

duplicator.RegisterEntityClass(KV128.TankClass, pasteTank, "Data")
