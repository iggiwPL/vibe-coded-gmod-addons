-- All balance and handling values. Distances in Source units (39.37 = 1 m), angles in degrees, time in
-- seconds. Speeds are per second, accelerations per second squared.

KV128.DisplayName = "[Fictional] KV-1 Pak 44 (12.8 cm)" -- shown to players; addon.json has its own copy
KV128.TankClass = "kv128_tank" -- stored in saves and duplications, so it must never change
KV128.Model = "models/kv128/kv128_tank.mdl"
KV128.CageClass = "kv128_cage"
KV128.CageModel = "models/kv128/kv128_cage.mdl"

KV128.Config = {
	Drive = {
		MaxForwardSpeed = 380,
		MaxReverseSpeed = 150,
		Acceleration = 130,
		CoastDeceleration = 110, -- no key held
		BrakeDeceleration = 420,
		SideGrip = 900,          -- keeps the tank from sliding sideways
		TurnRate = 38,           -- standing still
		TurnRateAtSpeed = 26,    -- at full speed
		TurnAcceleration = 130,
		TurnSlowdown = 0.25,     -- share of speed lost in a full turn
		-- Ground steeper than this gives no grip at all (Z of the surface normal).
		SteepestNormal = 0.60,
		FullGripNormal = 0.75,
	},

	Suspension = {
		Stiffness = 11,          -- acceleration per unit of compression, for one wheel
		Damping = 1.5,           -- deceleration per unit of wheel speed
		BumpStopStiffness = 45,  -- beyond the wheel travel
		MaxAcceleration = 600,
		TraceUp = 26,            -- how far above its rest position a wheel looks for ground
	},

	-- Drive and limits of the turret with the 128 mm gun. Pitch: positive is up.
	-- The machine gun mounts have theirs in KV128.Mounts (sh_kinematics.lua).
	Turret = {
		YawSpeed = 32,
		PitchSpeed = 14,
		MinPitch = -4,
		MaxPitch = 20,
	},

	Cannon = {
		ReloadTime = 7,
		ShellGravity = 300,      -- weaker than in the world (600), because the shells are slower than real ones
		ShellLifetime = 6,       -- a shell that has hit nothing by then disappears
		RecoilTime = 0.9,        -- until the barrel is back in place
		RecoilPush = 45,         -- speed the hull gets away from the shot
		RecoilPitch = 14,        -- degrees per second the hull rocks with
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
		HasSabot: throws off a sabot in front of the muzzle.
		FullDamageRatio: penetration this many times the armour destroys the target in one hit.
		Penetration: { distance in metres, mm of vertical armour }, straight on.

		12.8 cm Pzgr. 43: 28.3 kg, 950 m/s, a small explosive charge. Table as calculated by wwiitanks.co.uk.
		12.8/8.8 cm Pzgr. TS: an 8.8 cm shell in a discarding sabot, about 1230 m/s. No table of the period
		was found, so this one is the Pzgr. 43 table scaled by the ratio of the two shells in War Thunder.
	]]
	Shells = {
		{
			Name = "Pzgr. 43 (APHE)", Speed = 12000, Caliber = 128, CanBounce = true,
			Damage = 1500, FullDamageRatio = 1.5, BlastDamage = 120, BlastRadius = 110, EffectScale = 0.6,
			Penetration = {
				{ 100, 238 }, { 200, 234 }, { 400, 228 }, { 800, 215 },
				{ 1200, 203 }, { 1600, 192 }, { 2000, 182 }, { 2400, 172 },
			},
		},
		{
			Name = "Sprgr. L/5,0 (HE)", Speed = 12000, Caliber = 128, CanBounce = false,
			Damage = 500, FullDamageRatio = 1.5, BlastDamage = 700, BlastRadius = 420, EffectScale = 1.4,
			Penetration = { { 0, 10 } },
		},
		{
			Name = "Pzgr. TS (APDS)", Speed = 15500, Caliber = 88, CanBounce = true,
			Damage = 1200, FullDamageRatio = 1.6, BlastDamage = 40, BlastRadius = 60, EffectScale = 0.4, HasSabot = true,
			Penetration = {
				{ 100, 272 }, { 200, 266 }, { 400, 256 }, { 800, 238 },
				{ 1200, 221 }, { 1600, 205 }, { 2000, 191 }, { 2400, 177 },
			},
		},
	},

	Penetration = {
		BounceAngle = 70,          -- degrees from straight on
		OvermatchRatio = 3,        -- plates thinner than caliber / ratio never deflect the shell
		BounceSpeed = 0.5,         -- share of speed kept after a ricochet
		BouncePenetration = 0.4,   -- share of penetration kept after a ricochet
		MinHealthShare = 0.35,     -- of full health, taken by a hit that barely pierces
		MaxCountedHealth = 50000,  -- keeps targets made indestructible by huge health that way
		LvsForcePerMm = 100,       -- LVS stores penetration as bullet force
	},

	-- Interval: 60 / rounds per minute. Spread: as in FireBullets, 0.01 is about 1 unit at a distance of 100.
	-- Every TracerEvery-th round leaves a visible streak. Soviet 7.62 mm tracers burnt green, German ones yellow.
	MachineGuns = {
		coax = {
			Damage = 14, Interval = 60 / 600, Spread = 0.006, Sound = "KV128.DT",
			TracerEvery = 3, TracerColor = Color(120, 255, 110),
		},
		mg42 = {
			Damage = 14, Interval = 60 / 1200, Spread = 0.014, Sound = "KV128.MG42",
			TracerEvery = 3, TracerColor = Color(255, 170, 70),
		},
		hullmg = {
			Damage = 14, Interval = 60 / 600, Spread = 0.010, Sound = "KV128.DT",
			TracerEvery = 3, TracerColor = Color(120, 255, 110),
		},
	},

	Armor = {
		Health = 4000,
		BulletThreshold = 120,   -- weaker bullets bounce off
		CriticalHealth = 0.35,   -- the engine smokes below this share of health

		-- Explosions of simfphys and LVS shells against the outside of the hull.
		VehicleBlastThreshold = 600,   -- weaker ones do nothing
		VehicleBlastShare = 0.25,      -- of the damage of stronger ones gets through
	},

	-- Running over NPCs.
	Ramming = {
		MinSpeed = 30,           -- a slower tank only pushes them aside
		DamagePerSpeed = 1,      -- damage per unit of speed, so 380 at full speed
		Interval = 0.5,          -- between two hits while the tank keeps pushing
	},

	WreckLifetime = 60, -- the burnt-out hull disappears after this time

	--[[ Crew stations. Seat numbers follow this order.
		ViewPivot: model-space point every camera ray of the station passes through.
		ViewFrame: "turret" when that point turns with the turret.
		ViewDistance: how far behind the pivot the camera starts; the mouse wheel changes it.
		PrimaryGun, SecondaryGun: names from KV128.Guns (sh_kinematics.lua) for the left and right mouse button.
	]]
	Stations = {
		{
			Name = "Driver and gunner",
			SeatPos = Vector(45, 0, 22),
			ViewPivot = Vector(23.7, 0, 142),
			ViewDistance = 330,
			PrimaryGun = "cannon",
			SecondaryGun = "coax",
		},
		{
			Name = "Commander (MG 42)",
			SeatPos = Vector(0, 0, 40),
			ViewPivot = Vector(15.1, -6.7, 140),
			ViewFrame = "turret",
			ViewDistance = 28,
			PrimaryGun = "mg42",
		},
		{
			Name = "Radio operator (hull MG)",
			SeatPos = Vector(60, 25, 22),
			ViewPivot = Vector(106, 25.7, 66),
			ViewDistance = 0,
			PrimaryGun = "hullmg",
		},
	},
}
