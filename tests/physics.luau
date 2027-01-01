-- Checks that the bike behaves. Run with scripts/test.sh.
local harness = require("./harness")
local bot = require("./bot")
local test = harness.test

local Sim = harness.shared("Physics/MotorcycleSimulation")
local Collision = harness.shared("Physics/CollisionGeometry")
local Stepper = harness.shared("Physics/FixedStepper")
local TrackBuilder = harness.shared("Levels/TrackBuilder")
local LevelValidator = harness.shared("Levels/LevelValidator")
local testTrack = harness.shared("Levels/TestTrack")

local function input(throttle, brake, lean)
	return { throttle = throttle, brake = brake, lean = lean or 0 }
end
local IDLE, GO, BRAKE = input(false, false), input(true, false), input(false, true)

local function newTrack()
	return TrackBuilder.new("t", "t", -200, 0)
end
local function flat()
	return TrackBuilder.createGeometry(newTrack():straight(2000):build())
end

-- Runs for some seconds, calling watch after each tick, and returns the events.
local function run(state, geometry, seconds, control, watch)
	for _ = 1, math.round(seconds * 60) do
		Sim.tick(state, geometry, if type(control) == "function" then control(state) else control)
		assert(state.x == state.x and state.y == state.y and state.angle == state.angle, "position is not a number")
		if watch then
			watch(state)
		end
	end
	return state.events
end

local function crashOf(state)
	for _, event in state.events do
		if event.kind == "crash" then
			return event.reason
		end
	end
	return nil
end

local function count(state, kind)
	local total = 0
	for _, event in state.events do
		if event.kind == kind then
			total += 1
		end
	end
	return total
end

local function near(value, target, tolerance, what)
	assert(math.abs(value - target) <= tolerance, `{what} is {value}, expected {target} +/- {tolerance}`)
end

print("Physics")

test("sits still on flat ground", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 5, IDLE, function(s)
		near(s.y, Sim.REST_HEIGHT, 0.05, "height")
	end)
	near(state.x, 0, 0.25, "x")
	near(state.angle, 0, 0.02, "angle")
end)

test("reaches top speed and keeps to it", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, 0)
	local at60
	run(state, geometry, 5, GO, function(s)
		if not at60 and s.vx > 60 then
			at60 = s.time
		end
		assert(s.rear.grounded and s.front.grounded, "a wheel left flat ground")
	end)
	near(at60, 1.35, 0.25, "time to 60")
	near(state.vx, 88, 3, "top speed")
end)

test("brakes harder than it accelerates, without going over the bars", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 3, GO)
	local speed, from = state.vx, state.time
	while state.vx > 1 do
		run(state, geometry, 1 / 60, BRAKE)
		assert(state.time - from < 3, "did not stop")
	end
	assert(speed / (state.time - from) > 55, "braking is too weak")
	assert(not crashOf(state) and math.abs(state.angle) < 0.4, "tipped over")
end)

test("reverses slowly", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 3, BRAKE)
	near(state.vx, -18, 1.5, "reverse speed")
end)

test("lands from a height without bouncing or sinking", function()
	for _, height in { 3, 10, 25, 45 } do
		local geometry = flat()
		local state = Sim.spawn(geometry, 0, height)
		state.vx = 50
		local landed, highest = false, 0
		run(state, geometry, 4, IDLE, function(s)
			assert(s.y > 1.2, `sank into the ground from {height}`)
			if s.rear.grounded then
				landed = true
			elseif landed then
				highest = math.max(highest, s.y - Sim.REST_HEIGHT)
			end
		end)
		assert(highest < 1.2, `bounced {highest} studs from {height}`)
		assert(not crashOf(state), `crashed from {height}`)
	end
end)

test("climbs and descends slopes", function()
	for _, degrees in { 15, 30, 40 } do
		local track = newTrack():straight(250):bend(degrees, 40):straight(50):bend(0, 40):straight(20):bend(-degrees, 40):straight(50):bend(0, 40):straight(100):build()
		local geometry = TrackBuilder.createGeometry(track)
		local state = Sim.spawn(geometry, 0, 0)
		local goal = track.chains[1].top[#track.chains[1].top].x - 60
		while state.x < goal and state.time < 12 do
			run(state, geometry, 1 / 60, bot.input(track, state, { speedLimit = function() return 55 end }))
		end
		assert(state.x >= goal, `stopped at {state.x} on a {degrees} degree hill`)
		assert(not crashOf(state), `crashed on a {degrees} degree hill`)
	end
end)

test("can start moving on a steep slope", function()
	local track = newTrack():straight(200):bend(30, 40):straight(100):build()
	local geometry = TrackBuilder.createGeometry(track)
	local _, y = bot.slopeAt(track, 60)
	local state = Sim.spawn(geometry, 60, y + 1)
	local x = state.x
	run(state, geometry, 2.5, GO)
	assert(state.x > x + 8 and not crashOf(state), `moved {state.x - x}`)
end)

test("wheelies when leaning back, and leaning forward saves it", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 0.5, GO)
	local longest = 0
	run(state, geometry, 4, function(s)
		-- Balance around 35 degrees
		local want = (0.6 - s.angle) * 5 - s.spin
		return input(true, false, if want > 0.3 then -1 elseif want < -0.3 then 1 else 0)
	end, function(s)
		if s.rear.grounded and not s.front.grounded then
			longest += 1 / 60
		end
	end)
	assert(longest > 2 and not crashOf(state), `wheelied for {longest}`)
	run(state, geometry, 1, input(false, false, 1))
	assert(state.front.grounded and not crashOf(state), "front wheel stayed up")
end)

test("throttle alone never flips the bike on the flat", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 4, GO, function(s)
		assert(math.abs(s.angle) < 0.15, `tilted to {s.angle}`)
	end)
end)

test("flips both ways, and only counts a flip once landed", function()
	for _, lean in { -1, 1 } do
		local geometry = flat()
		local state = Sim.spawn(geometry, 0, 45)
		state.vy = 30
		state.vx = 60
		local turned = 0
		run(state, geometry, 4, function(s)
			turned += s.spin / 60
			assert(s.airTime == 0 or count(s, "flip") == 0, "counted in the air")
			return input(true, false, if math.abs(turned) < 5.3 then lean else 0)
		end)
		assert(not crashOf(state), "crashed")
		assert(count(state, "flip") == 1, `counted {count(state, "flip")} flips`)
		for _, event in state.events do
			if event.kind == "flip" then
				assert(event.turns == 1 and event.backward == (lean == -1), "wrong kind of flip")
			end
		end
	end
end)

test("hopping and spinning on the ground earns nothing", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 6, function(s)
		return input(s.time % 1 < 0.5, s.time % 1 >= 0.5, if s.time % 0.6 < 0.3 then -1 else 1)
	end)
	assert(count(state, "flip") == 0 and count(state, "bigAir") == 0, "rewarded a hop")
end)

test("landing on the helmet crashes", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, 12)
	state.angle = math.pi
	run(state, geometry, 2, IDLE)
	assert(crashOf(state) == "helmet", `crash was {crashOf(state)}`)
	assert(count(state, "crash") == 1, "crashed more than once")
end)

test("lying on the rider counts as stuck", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, -1.2)
	state.y = 3.2
	state.angle = math.pi * 0.9
	run(state, geometry, 3, IDLE)
	assert(crashOf(state) ~= nil, "never crashed")
end)

test("a hazard crashes the bike", function()
	local geometry = flat()
	Collision.addOutline(geometry, { { x = 40, y = 0 }, { x = 40, y = 1 }, { x = 42, y = 1 }, { x = 42, y = 0 } }, true, { hazard = true })
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 3, GO)
	assert(crashOf(state) == "hazard", "rode through it")
end)

test("never passes through thin platforms or walls", function()
	for angle = 0, 330, 30 do
		for _, offset in { 0, 0.21, 0.37 } do
			local geometry = Collision.new()
			local top = 0
			Collision.addOutline(geometry, { { x = -300, y = top }, { x = 300, y = top }, { x = 300, y = top - 1 }, { x = -300, y = top - 1 } }, true)
			local state = Sim.spawn(geometry, 0, 20 + offset)
			state.angle = math.rad(angle)
			state.vy, state.vx = -170, 80
			run(state, geometry, 2, IDLE, function(s)
				assert(s.y > 0, `fell through at {angle} degrees`)
			end)
		end
	end
	local geometry = flat()
	Collision.addOutline(geometry, { { x = 60, y = 0 }, { x = 60, y = 30 }, { x = 61.5, y = 30 }, { x = 61.5, y = 0 } }, true)
	for _, speed in { 20, 50, 85, 120 } do
		local state = Sim.spawn(geometry, 0, 0)
		state.vx = speed
		run(state, geometry, 4, GO, function(s)
			assert(s.x < 60.5, `went through a wall at {speed}`)
		end)
	end
end)

test("rides loops at speed, and falls off slow ones", function()
	for _, radius in { 10, 11, 13 } do
		for _, speed in { 72, 85 } do
			local track = newTrack():straight(260):loop(radius):straight(150):build()
			local geometry = TrackBuilder.createGeometry(track)
			local state = Sim.spawn(geometry, 20, 0)
			state.vx = speed
			run(state, geometry, 3, GO)
			assert(state.x > 100 and not crashOf(state), `radius {radius} at {speed}: x {state.x} {crashOf(state)}`)
			near(state.angle, 2 * math.pi, 0.1, "turn")
			assert(count(state, "flip") == 0, "a loop is not a flip")
		end
	end
	local track = newTrack():straight(260):loop(11):straight(150):build()
	local geometry = TrackBuilder.createGeometry(track)
	local state = Sim.spawn(geometry, 40, 0)
	state.vx = 30
	run(state, geometry, 4, IDLE)
	assert(state.x < 75, "coasted through")
end)

local BOX = { { x = -20, y = 0 }, { x = 20, y = 0 }, { x = 20, y = -2 }, { x = -20, y = -2 } }

test("standing still, a lean rocks the bike but does not tip it over", function()
	for _, lean in { -1, 1 } do
		local geometry = flat()
		local state = Sim.spawn(geometry, 0, 0)
		run(state, geometry, 3, input(false, false, lean), function(s)
			assert(math.abs(s.angle) < 0.15, `tipped to {math.deg(s.angle)} degrees`)
		end)
	end
end)

test("rides a sliding platform", function()
	local geometry = Collision.new()
	Collision.addMover(geometry, 0, 0, BOX, { kind = "slide", dx = 12, dy = 8, period = 5 })
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 10, IDLE, function(s)
		local along = (1 - math.cos(2 * math.pi * s.time / 5)) / 2
		near(s.x, 12 * along, 6, "place on platform")
		near(s.y - 8 * along, Sim.REST_HEIGHT, 0.4, "height on platform")
	end)
end)

test("a swinging bumper knocks the bike, and a spinning hazard crashes it", function()
	local geometry = flat()
	local pad = { { x = -2, y = -10 }, { x = 2, y = -10 }, { x = 2, y = -14 }, { x = -2, y = -14 } }
	Collision.addMover(geometry, 6, 16, pad, { kind = "swing", degrees = 50, period = 3 })
	local state = Sim.spawn(geometry, 0, 0)
	local moved = 0
	run(state, geometry, 4, IDLE, function(s)
		moved = math.max(moved, math.abs(s.x))
	end)
	assert(moved > 3, "was not pushed")

	geometry = flat()
	Collision.addMover(geometry, 5, 4, { { x = -9, y = 0.5 }, { x = 9, y = 0.5 }, { x = 9, y = -0.5 }, { x = -9, y = -0.5 } }, { kind = "spin", period = 4 }, { hazard = true })
	state = Sim.spawn(geometry, -10, 0)
	run(state, geometry, 4, GO)
	assert(crashOf(state) == "hazard", "missed the blade")
end)

test("a plank collapses only after it is ridden on, and a restart mends it", function()
	local geometry = Collision.new()
	Collision.addMover(geometry, 0, 0, BOX, { kind = "collapse", delay = 0.4 })
	Collision.addMover(geometry, 60, 0, BOX, { kind = "collapse", delay = 0.4 })
	for _ = 1, 2 do
		local state = Sim.spawn(geometry, 0, 0)
		run(state, geometry, 0.35, IDLE)
		near(state.y, Sim.REST_HEIGHT, 0.1, "height before it falls")
		run(state, geometry, 1.5, IDLE)
		assert(state.y < -10, "did not fall")
		assert(state.touched[1] and not state.touched[2], "the wrong plank fell")
	end
end)

test("a spring throws the bike the same height every time", function()
	local heights = {}
	for _, speed in { 20, 45, 70 } do
		local geometry = flat()
		Collision.addOutline(geometry, { { x = 20, y = 0 }, { x = 20.6, y = 0.6 }, { x = 25, y = 0.6 }, { x = 25.6, y = 0 } }, false, { launchY = 62 })
		local state = Sim.spawn(geometry, 0, 0)
		state.vx = speed
		local highest = 0
		run(state, geometry, 3, IDLE, function(s)
			highest = math.max(highest, s.y)
		end)
		assert(count(state, "launch") == 1, `{count(state, "launch")} launches at {speed}`)
		assert(not crashOf(state), `crashed at {speed}`)
		table.insert(heights, highest)
	end
	assert(math.max(table.unpack(heights)) - math.min(table.unpack(heights)) < 4, `heights {table.concat(heights, ", ")}`)
end)

test("a conveyor carries the bike, and ice is slippery", function()
	local geometry = Collision.new()
	local belt = { { x = -200, y = 0 }, { x = 400, y = 0 }, { x = 400, y = -5 }, { x = -200, y = -5 } }
	Collision.addOutline(geometry, belt, true, { flow = 20 })
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 10, IDLE)
	assert(state.vx > 12, `carried at {state.vx}`)

	local function stopping(grip)
		local ground = Collision.new()
		Collision.addOutline(ground, belt, true, { grip = grip })
		local bike = Sim.spawn(ground, -100, 0)
		bike.vx = 50
		while bike.vx > 2 and bike.time < 9 do
			run(bike, ground, 1 / 60, BRAKE)
		end
		return bike.time
	end
	assert(stopping(0.2) > stopping(1) * 1.8, "stopped as fast on ice")
end)

test("a booster shoots the bike forward, and off the lip of a ramp", function()
	local track = newTrack():straight(200):booster(100):straight(400):build()
	local geometry = TrackBuilder.createGeometry(track)
	local state = Sim.spawn(geometry, -40, 0)
	local fastest = 0
	run(state, geometry, 3, GO, function(s)
		fastest = math.max(fastest, s.vx)
	end)
	assert(fastest > 90, `only reached {fastest}`)
end)

test("a press only hurts while it is down", function()
	local track = newTrack():straight(200):crusher(3):straight(400):build()
	local geometry = TrackBuilder.createGeometry(track)
	local crashes, passes = 0, 0
	for wait = 0, 11 do
		local state = Sim.spawn(geometry, -60, 0)
		run(state, geometry, wait / 4, BRAKE)
		run(state, geometry, 3, GO)
		if crashOf(state) then
			crashes += 1
		elseif state.x > 0 then
			passes += 1
		end
	end
	assert(crashes > 0 and passes > 0, `{crashes} crashes, {passes} passes`)
end)

test("a boulder catches a bike that stops, and not one that rides on", function()
	local track = newTrack():straight(100):chase("boulder", 500, 44, 40):straight(1200):build()
	local geometry = TrackBuilder.createGeometry(track)
	local slow = Sim.spawn(geometry, -120, 0)
	run(slow, geometry, 8, function(s)
		return if s.x < 0 then GO else BRAKE
	end)
	assert(crashOf(slow), "it never came")
	local fast = Sim.spawn(geometry, -120, 0)
	run(fast, geometry, 10, GO)
	assert(not crashOf(fast) and fast.x > 300, `{crashOf(fast)} at {fast.x}`)
end)

test("dynamite goes off once the bike has come near", function()
	local track = newTrack():straight(400):tnt(60, 1):straight(400):build()
	local geometry = TrackBuilder.createGeometry(track)
	local waiting = Sim.spawn(geometry, 0, 0)
	run(waiting, geometry, 6, BRAKE)
	assert(not crashOf(waiting), "went off by itself")
	local lingering = Sim.spawn(geometry, 0, 0)
	run(lingering, geometry, 12, function(s)
		return if s.x < 165 then GO else BRAKE
	end)
	assert(crashOf(lingering), "did nothing to a bike beside it")
end)

test("rewards a wheelie once it is ridden out", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 0.5, GO)
	run(state, geometry, 3, function(s)
		local want = (0.6 - s.angle) * 5 - s.spin
		return input(true, false, if want > 0.3 then -1 elseif want < -0.3 then 1 else 0)
	end)
	assert(count(state, "wheelie") == 0, "rewarded too soon")
	run(state, geometry, 1.5, input(false, false, 1))
	assert(count(state, "wheelie") == 1, `{count(state, "wheelie")} wheelies`)
end)

test("a wheelie is timed while it lasts, and a crash loses it", function()
	local geometry = flat()
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 0.5, GO)
	assert(state.wheelieTime == 0, "counted without a wheelie")
	local longest = 0
	run(state, geometry, 6, input(true, false, -1), function(s)
		longest = math.max(longest, s.wheelieTime)
	end)
	assert(longest > 0.3 and crashOf(state), `did not tip over after {longest}`)
	assert(count(state, "wheelie") == 0 and state.wheelieTime == 0, "a crash was rewarded")
end)

test("the same inputs always give the same ride", function()
	local geometry = TrackBuilder.createGeometry(testTrack)
	local function ride()
		local state = Sim.spawn(geometry, testTrack.start.x, testTrack.start.y)
		run(state, geometry, 15, function(s)
			return bot.input(testTrack, s, {})
		end)
		return state
	end
	local a, b = ride(), ride()
	assert(a.x == b.x and a.y == b.y and a.angle == b.angle, "rides differ")
end)

test("frame rate does not change the ride", function()
	local geometry = TrackBuilder.createGeometry(testTrack)
	local results = {}
	for _, fps in { 20, 30, 60, 144, 240 } do
		local state = Sim.spawn(geometry, testTrack.start.x, testTrack.start.y)
		local stepper = Stepper.new(state)
		while state.time < 6 - 1e-6 do
			Stepper.advance(stepper, state, geometry, GO, 1 / fps)
		end
		-- Everyone runs whole ticks, so compare at the same simulated moment.
		results[fps] = { x = state.x, time = state.time }
	end
	for fps, result in results do
		near(result.x - (result.time - results[60].time) * 80, results[60].x, 1, `x at {fps} fps`)
	end
end)

print("Test track")

test("has valid data", function()
	local problems = LevelValidator.check(testTrack)
	assert(#problems == 0, table.concat(problems, "; "))
end)

test("the validator notices mistakes", function()
	assert(#LevelValidator.check(newTrack():straight(50):build()) > 0, "missed a missing finish")
	assert(#LevelValidator.check(newTrack():straight(20):finish():straight(20):gap(200, 0):straight(9):build()) > 0, "missed an impossible gap")
	assert(#LevelValidator.check(newTrack():straight(20):gap(20, 0):checkpoint():straight(30):finish():straight(9):build()) > 0, "missed a checkpoint on an edge")
end)

local function rideFrom(point, options)
	local geometry = TrackBuilder.createGeometry(testTrack)
	local state = Sim.spawn(geometry, point.x, point.y)
	local done = false
	run(state, geometry, 45, function(s)
		-- To a stop past the line, however far the bike rolls back
		done = done or s.x > testTrack.finish.x
		if done then
			return { throttle = false, brake = s.vx > 2, lean = 0 }
		end
		return bot.input(testTrack, s, options)
	end, function(s)
		assert(s.y > TrackBuilder.fallHeight(testTrack, s.x) or done, `fell at x = {s.x}`)
		assert(not s.crashed or done, `crashed ({crashOf(s)}) at x = {s.x}`)
	end)
	assert(done, `only reached x = {state.x}`)
end

test("can be finished without crashing", function()
	rideFrom(testTrack.start, {})
end)

test("can be finished from every checkpoint", function()
	for _, checkpoint in testTrack.checkpoints do
		rideFrom(checkpoint, {})
	end
end)

test("the flip ramp has room for a flip", function()
	local geometry = TrackBuilder.createGeometry(testTrack)
	for _, lean in { -1, 1 } do
		local state = Sim.spawn(geometry, testTrack.checkpoints[1].x, testTrack.checkpoints[1].y)
		local turned, jumping = 0, false
		run(state, geometry, 8, function(s)
			local control = bot.input(testTrack, s, {})
			local sign = testTrack.signs[5]
			jumping = s.x > sign.x + 30 and s.x < sign.x + 230 and s.airTime > 0
			turned = if jumping then turned + s.spin / 60 else 0
			if jumping and math.abs(turned) < 4.9 then
				control.lean = lean
			end
			return control
		end)
		assert(count(state, "flip") == 1, `lean {lean}: {count(state, "flip")} flips, crash {crashOf(state)}`)
	end
end)

harness.finish()
