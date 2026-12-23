--!strict
-- Every number that changes how the bike feels. Units are studs, seconds and
-- radians, and the bike has a mass of 1, so forces and accelerations are the
-- same number. See docs/PHYSICS_TUNING.md for what each one does to the ride.

return table.freeze({
	-- Simulation rate. A tick is what input is sampled on; each tick is split
	-- into substeps so that fast wheels cannot skip through thin ground.
	ticksPerSecond = 60,
	substepsPerTick = 4,

	gravity = 88,
	maxFallSpeed = 170,

	-- Engine and brakes
	maxSpeed = 85,
	acceleration = 48,
	reverseSpeed = 18,
	reverseAcceleration = 30,
	brakeDeceleration = 78,
	frontBrakeShare = 0.55,
	rollingResistance = 2.5,
	hillAssist = 0.5, -- share of gravity cancelled while accelerating uphill
	tireGrip = 1.7, -- multiplied by the grip of the surface

	-- Body
	inertia = 4,
	wheelRadius = 1.25,
	wheelX = 2.05, -- half the wheelbase
	wheelY = -1.1, -- axle height below the centre of mass, suspension extended

	-- Suspension, per wheel
	suspensionTravel = 0.75,
	springStiffness = 270,
	compressionDamping = 7, -- higher absorbs landings but costs speed on curves
	reboundDamping = 28,

	-- Leaning
	airSpinSpeed = 5.2, -- about 300 degrees per second
	airSpinAcceleration = 32,
	airSpinDamping = 12, -- slows the spin when no lean is held
	groundLeanTorque = 185,
	groundLeanSpeed = 3,
	standingLeanShare = 0.45, -- strength of a lean when standing still
	fullLeanSpeed = 28, -- the speed at which leaning has its full strength
	groundSpinDamping = 3,
	whipDamping = 14, -- calms the bike after landing on one wheel

	-- Crashes
	helmetCrashSpeed = 9,
	bodyCrashSpeed = 26,
	stuckSeconds = 0.55, -- lying on the rider this long counts as a crash

	-- Solid parts of the bike and rider, as circles relative to the centre of mass
	colliders = {
		{ name = "helmet", x = 0.35, y = 3.0, radius = 0.62, rider = true },
		{ name = "back", x = -0.65, y = 1.75, radius = 0.5, rider = true },
		{ name = "engine", x = 0, y = -0.3, radius = 0.5, rider = false },
		{ name = "handlebars", x = 1.15, y = 1.25, radius = 0.3, rider = false },
		{ name = "tail", x = -2.0, y = 0.7, radius = 0.3, rider = false },
	},
	bodyFriction = 0.45,

	-- Stunts
	flipTolerance = math.rad(75), -- how far short of a full turn still counts
	stuntSettleSeconds = 0.18, -- a stunt counts after riding this long
	bigAirSeconds = 1.4,
	wheelieSeconds = 1.2,
	wheelieSpeed = 12,
})
