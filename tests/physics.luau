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
	near(state.vx, 82, 4, "top speed")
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
	assert(speed / (state.time - from) > 60, "braking is too weak")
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

test("rides a moving platform", function()
	local geometry = Collision.new()
	local box = { { x = -20, y = 0 }, { x = 20, y = 0 }, { x = 20, y = -2 }, { x = -20, y = -2 } }
	Collision.addMover(geometry, box, function(time)
		return 10 * math.sin(time * 0.8), 5 * math.sin(time * 1.3)
	end)
	local state = Sim.spawn(geometry, 0, 0)
	run(state, geometry, 10, IDLE, function(s)
		near(s.x, 10 * math.sin(s.time * 0.8), 6, "place on platform")
		near(s.y - 5 * math.sin(s.time * 1.3), Sim.REST_HEIGHT, 0.4, "height on platform")
	end)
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
	run(state, geometry, 45, function(s)
		return if s.x > testTrack.finish.x then BRAKE else bot.input(testTrack, s, options)
	end, function(s)
		assert(s.y > testTrack.killHeight or s.x > testTrack.finish.x, `fell at x = {s.x}`)
		assert(not s.crashed or s.x > testTrack.finish.x, `crashed ({crashOf(s)}) at x = {s.x}`)
	end)
	assert(state.x > testTrack.finish.x - 5, `only reached x = {state.x}`)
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
			jumping = s.x > sign.x + 30 and s.x < sign.x + 160 and s.airTime > 0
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
