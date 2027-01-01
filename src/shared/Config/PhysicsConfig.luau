--!strict
-- Every number that changes how the bike feels. Units are studs, seconds and
-- radians, and the bike has a mass of 1, so forces and accelerations are the
-- same number. See docs/PHYSICS_TUNING.md for what each one does to the ride.

-- How big the bike and rider are. Every length below is multiplied by this, and
-- so is every part they are drawn from.
local SIZE = 1.4

return table.freeze({
	size = SIZE,

	-- Simulation rate. A tick is what input is sampled on; each tick is split
	-- into substeps so that fast wheels cannot skip through thin ground.
	ticksPerSecond = 60,
	-- How fast time runs in the simulation. Below 1, jumps hang in the air and
	-- there is more time to steer, yet every jump still goes exactly as far, so no
	-- track needs changing. Speeds and times below are all in simulation seconds.
	pace = 0.8,
	substepsPerTick = 4,

	gravity = 76,
	maxFallSpeed = 170,

	-- Engine and brakes
	maxSpeed = 89,
	acceleration = 52,
	overspeedDrag = 9, -- slows the bike back to top speed after a boost
	reverseSpeed = 18,
	reverseAcceleration = 30,
	brakeDeceleration = 82,
	frontBrakeShare = 0.55,
	rollingResistance = 2.5,
	hillAssist = 0.5, -- share of gravity cancelled while accelerating uphill
	tireGrip = 1.95, -- multiplied by the grip of the surface

	-- Body
	inertia = 4.6 * SIZE * SIZE,
	wheelRadius = 1.05 * SIZE,
	wheelX = 2.4 * SIZE, -- half the wheelbase
	wheelY = -1.1 * SIZE, -- axle height below the centre of mass, suspension extended

	-- Suspension, per wheel
	suspensionTravel = 1.2, -- long and soft, so that the shocks can be seen working
	springStiffness = 160,
	springRise = 2.5, -- how much stiffer a spring gets toward the end of its travel
	compressionDamping = 7, -- higher absorbs landings but costs speed on curves
	reboundDamping = 28,

	-- Leaning
	airSpinSpeed = 6.2, -- a full turn in about a second
	airSpinAcceleration = 22, -- a flip starts gently and builds up
	airSpinDamping = 14, -- slows the spin when no lean is held
	throttleLift = 0.9, -- how fast the nose comes up in the air on GO alone
	throttleLiftDelay = 0.3, -- not in little hops
	groundLeanTorque = 185 * SIZE,
	groundLeanSpeed = 3,
	standingLeanShare = 0.45, -- strength of a lean when standing still
	fullLeanSpeed = 28, -- the speed at which leaning has its full strength
	groundSpinDamping = 3,
	whipDamping = 14, -- calms the bike after landing on one wheel

	-- Crashes
	helmetCrashSpeed = 11, -- a gentler knock lets the rider slide on it and maybe recover
	bodyCrashSpeed = 26,
	stuckSeconds = 0.7, -- lying on the rider this long counts as a crash
	strandedSeconds = 1.8, -- so does holding GO this long without getting anywhere

	-- Solid parts of the bike and rider, as circles relative to the centre of mass
	colliders = {
		{ name = "helmet", x = -0.46 * SIZE, y = 3.35 * SIZE, radius = 0.68 * SIZE, rider = true },
		{ name = "back", x = -1.3 * SIZE, y = 1.95 * SIZE, radius = 0.38 * SIZE, rider = true },
		{ name = "engine", x = -0.2 * SIZE, y = -0.05 * SIZE, radius = 0.45 * SIZE, rider = false },
		{ name = "handlebars", x = 0.8 * SIZE, y = 1.9 * SIZE, radius = 0.26 * SIZE, rider = false },
		{ name = "tail", x = -2.7 * SIZE, y = 1.3 * SIZE, radius = 0.24 * SIZE, rider = false },
	},
	bodyFriction = 0.45,
	-- The middle of the rider, on a bike of size 1
	riderX = -0.95,
	riderY = 2.1,

	-- Stunts
	flipTolerance = math.rad(110), -- how far short of a full turn still counts: a
	-- backflip off a steep ramp on to a downhill needs much less than a full turn
	stuntSettleSeconds = 0.18, -- a stunt counts after riding this long
	flipBoost = 15, -- speed gained for each full turn landed
	boostedSpeed = 102, -- a boost never takes the bike past this
	bigAirSeconds = 1.4,
	wheelieSeconds = 0.3, -- anything shorter is only a bump
	wheelieSpeed = 12,
	wheelieHopSeconds = 0.2, -- the back wheel can leave the ground this long and carry on
})
