-- All balance and handling values. Distances in Source units (39.37 = 1 m), angles in degrees, time in
-- seconds. Speeds are per second, accelerations per second squared.

JPZE100.DisplayName = "[Fictional] Jagdpanzer E 100 (17 cm)" -- shown to players; addon.json has its own copy
JPZE100.TankClass = "jpze100_tank" -- stored in saves and duplications, so it must never change
JPZE100.Model = "models/jpze100/jpze100_tank.mdl"

JPZE100.Config = {
	-- 252 units per second are 23 km/h, the speed expected of the E 100 with its first engine of 700 hp.
	Drive = {
		MaxForwardSpeed = 252,
		MaxReverseSpeed = 100,
		Acceleration = 70,
		CoastDeceleration = 80,  -- no key held
		BrakeDeceleration = 260,
		SideGrip = 900,          -- keeps the tank from sliding sideways
		TurnRate = 20,           -- standing still; also how fast the gun can be brought onto a target
		TurnRateAtSpeed = 14,    -- at full speed
		TurnAcceleration = 70,
		TurnSlowdown = 0.3,      -- share of speed lost in a full turn
		-- Ground steeper than this gives no grip at all (Z of the surface normal).
		SteepestNormal = 0.60,
		FullGripNormal = 0.75,
	},

	Suspension = {
		Stiffness = 8.3,         -- acceleration per unit of compression, for one wheel
		Damping = 1.15,          -- deceleration per unit of wheel speed
		BumpStopStiffness = 34,  -- beyond the wheel travel
		MaxAcceleration = 450,
		TraceUp = 26,            -- how far above its rest position a wheel looks for ground
	},

	-- Laying and limits of the 170 mm gun. Pitch: positive is up. The model is built for these limits.
	-- The machine gun has its own in JPZE100.Mounts (sh_kinematics.lua).
	Gun = {
		YawSpeed = 9,
		PitchSpeed = 7,
		MaxYaw = 5,              -- to both sides; beyond that the driver has to turn the hull
		MinPitch = -3,
		MaxPitch = 15,
	},

	Cannon = {
		ReloadTime = 12,
		ShellGravity = 300,      -- weaker than in the world (600), because the shells are slower than real ones
		ShellLifetime = 6,       -- a shell that has hit nothing by then disappears
		RecoilTime = 1.4,        -- until the barrel is back in place
		RecoilPush = 35,         -- speed the hull gets away from the shot
		RecoilPitch = 10,        -- degrees per second the hull rocks with
		ReloadSoundLead = 2.3,   -- the reload sound starts this long before the gun is ready
	},

	--[[ Indexed by the networked shell type.
		Name: shown on the HUD, the German designation and the type of shell.
		Speed: in Source units per second, slower than real but in proportion between the armour-piercing shells.
		Caliber: in mm, of the part that hits the armour.
		CanBounce: armour-piercing. Such a shell can ricochet and only explodes outside of vehicles.
		Damage: against targets without armour, and the least a piercing hit takes.
		BlastDamage, BlastRadius: explosion at the point of impact.
		EffectScale: size of the explosion on screen.
		FullDamageRatio: penetration this many times the armour destroys the target in one hit.
		Penetration: { distance in metres, mm of vertical armour }, straight on.

		17 cm Pzgr. 43: 71 kg, 830 m/s, 2.34 kg of explosive. Its one published figure is 255 mm at 1000 m and 30
		degrees, about 294 mm straight on (wwiitanks.co.uk, Wikipedia). The rest of the table follows the way the
		penetration drops with the distance in the calculation of wwiitanks.co.uk.
		17 cm K.Gr. 39: 68 kg, 925 m/s, 7.33 kg of explosive. The 55 mm it breaks
		with its blast are an estimate.
	]]
	Shells = {
		{
			Name = "Pzgr. 43 (APHE)", Speed = 10500, Caliber = 170, CanBounce = true,
			Damage = 2500, FullDamageRatio = 1.5, BlastDamage = 200, BlastRadius = 150, EffectScale = 0.8,
			Penetration = {
				{ 100, 328 }, { 200, 325 }, { 400, 316 }, { 800, 301 },
				{ 1200, 287 }, { 1600, 274 }, { 2000, 260 }, { 2400, 248 },
			},
		},
		{
			Name = "K.Gr. 39 (HE)", Speed = 11700, Caliber = 170, CanBounce = false,
			Damage = 1000, FullDamageRatio = 1.5, BlastDamage = 1500, BlastRadius = 560, EffectScale = 1.8,
			Penetration = { { 0, 55 } },
		},
	},

	Penetration = {
		BounceAngle = 70,          -- degrees from straight on
		OvermatchRatio = 3,        -- plates thinner than caliber / ratio never deflect the shell
		BounceSpeed = 0.5,         -- share of speed kept after a ricochet
		BouncePenetration = 0.4,   -- share of penetration kept after a ricochet
		MinHealthShare = 0.5,      -- of full health, taken by a hit that barely pierces
		MaxCountedHealth = 50000,  -- keeps targets made indestructible by huge health that way
		LvsForcePerMm = 100,       -- LVS stores penetration as bullet force
	},

	-- Interval: 60 / rounds per minute. Spread: as in FireBullets, 0.01 is about 1 unit at a distance of 100.
	-- Every TracerEvery-th round leaves a visible streak. German tracers burnt yellow.
	MachineGuns = {
		mg = {
			Damage = 14, Interval = 60 / 1200, Spread = 0.010, Sound = "JPZE100.MG42",
			TracerEvery = 3, TracerColor = Color(255, 170, 70),
		},
	},

	Armor = {
		Health = 6000,

		--[[ Armour against shells, in mm. Each side lists its plates from the ground up: { height their zone ends at,
			thickness }. The slope of the plate on the model is included, so a glacis counts for more than its 200 mm.
			Plates of the E 100 tank: front 150 to 200, sides 120, rear 150, top 40, turret front 200 and its thinnest
			wall 80 (panzerworld.com, Wikipedia). The skirts are 75 mm (tankhistoria.com, War Thunder). No source gives
			the superstructure of the Jagdpanzer: it has the front of the turret and the sides and rear of the hull.
		]]
		Plates = {
			Front = {
				{ 48, 208 },         -- lower front: 150 mm at 44 degrees
				{ 71, 456 },         -- glacis: 200 mm at 64 degrees
				{ 125, 231 },        -- superstructure and gun housing: 200 mm at 30 degrees
				{ math.huge, 80 },   -- machine gun turret
			},
			Side = {
				{ 38, 120 },         -- hull behind the wheels
				{ 71, 195 },         -- hull with the skirt in front of it: 120 + 75 mm
				{ 125, 129 },        -- superstructure: 120 mm at 21 degrees
				{ math.huge, 80 },
			},
			Rear = {
				{ 71, 165 },         -- hull: 150 mm at about 25 degrees
				{ 125, 151 },        -- superstructure: 150 mm, almost upright
				{ math.huge, 80 },
			},
			Top = { { math.huge, 40 } },
		},

		BulletThreshold = 120,   -- weaker bullets bounce off
		CriticalHealth = 0.35,   -- the engine smokes below this share of health

		-- Explosions of simfphys and LVS shells against the outside of the hull.
		VehicleBlastThreshold = 600,   -- weaker ones do nothing
		VehicleBlastShare = 0.25,      -- of the damage of stronger ones gets through
	},

	-- The ammunition on board going off when the tank is destroyed.
	AmmoExplosion = {
		Damage = 300,
		Radius = 460,            -- from the middle of the hull, which reaches 165 to each end
	},

	-- Running over NPCs.
	Ramming = {
		MinSpeed = 30,           -- a slower tank only pushes them aside
		DamagePerSpeed = 1.5,    -- damage per unit of speed, so 378 at full speed
		Interval = 0.5,          -- between two hits while the tank keeps pushing
	},

	WreckLifetime = 60, -- the burnt-out hull disappears after this time

	--[[ Crew stations. Seat numbers follow this order.
		ViewPivot: model-space point every camera ray of the station passes through.
		ViewDistance: how far behind the pivot the camera starts; the mouse wheel changes it.
		PrimaryGun: name from JPZE100.Guns (sh_kinematics.lua) for the left mouse button.
	]]
	Stations = {
		{
			Name = "Driver and gunner",
			SeatPos = Vector(60, 0, 24),
			ViewPivot = Vector(-20, 0, 158),
			ViewDistance = 430,
			PrimaryGun = "cannon",
		},
		{
			Name = "Commander (MG 42)",
			SeatPos = Vector(-110, 18, 70),
			ViewPivot = Vector(-130, 18.9, 152),
			ViewDistance = 60,
			PrimaryGun = "mg",
		},
	},
}
