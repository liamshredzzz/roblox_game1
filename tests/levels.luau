-- Rides every level in the game with three kinds of rider.
local harness = require("./harness")
local rider = require("./rider")
local bot = require("./bot")
local test = harness.test

local Sim = harness.shared("Physics/MotorcycleSimulation")
local TrackBuilder = harness.shared("Levels/TrackBuilder")
local LevelRegistry = harness.shared("Levels/LevelRegistry")
local LevelValidator = harness.shared("Levels/LevelValidator")
local StarRating = harness.shared("Rules/StarRating")

local BEGINNERS = 6

for number, level in LevelRegistry do
	local track = level.track
	print(`Level {number}: {level.name}`)

	test("has valid data", function()
		local problems = LevelValidator.check(track)
		assert(#problems == 0, table.concat(problems, "; "))
		assert(level.number == number, "wrong number")
		assert(level.threeStars < level.twoStars, "star times are the wrong way round")
		assert(#track.checkpoints >= 2, "needs checkpoints")
	end)

	test("a good rider gets three stars", function()
		local result = rider.ride(track, "expert", 1)
		assert(result.finished and #result.crashes == 0, `crashed: {table.concat(result.crashes, "; ")}`)
		assert(StarRating(level.threeStars, level.twoStars, result.time) == 3, `took {result.time}`)
	end)

	test("flipping every jump works, and wins speed", function()
		local plain = rider.ride(track, "expert", 1)
		local result = rider.ride(track, "stunts", 1)
		assert(result.finished and #result.crashes == 0, `crashed: {table.concat(result.crashes, "; ")}`)
		assert(result.flips >= 3, `only {result.flips} flips`)
		assert(result.time < plain.time, `{result.time} with flips, {plain.time} without`)
		local coins = math.max(plain.coins, result.coins)
		assert(coins == #track.coins, `{coins} of {#track.coins} coins`)
	end)

	test("is not boring: lots of air, and holding GO alone crashes", function()
		local result = rider.ride(track, "expert", 1)
		assert(result.air / result.time > 0.33, `in the air for {math.round(100 * result.air / result.time)}% of it`)
		assert(#rider.ride(track, "throttle", 1).crashes > 0, "holding GO is enough")
	end)

	test("can be finished from every checkpoint", function()
		for index, checkpoint in track.checkpoints do
			local result = rider.ride(track, "expert", 1, checkpoint)
			assert(result.finished and #result.crashes == 0, `checkpoint {index}: {table.concat(result.crashes, "; ")}`)
		end
	end)

	test("a clumsy beginner can finish it", function()
		for seed = 1, BEGINNERS do
			local result = rider.ride(track, "beginner", seed)
			assert(result.finished, `rider {seed} gave up: {table.concat(result.crashes, "; ")}`)
		end
	end)
end

print("Flip School")

-- Flips once at every sign that asks for it, and rides normally in between.
test("every flip it asks for can be landed", function()
	local track = LevelRegistry[4].track
	local geometry = TrackBuilder.createGeometry(track)
	local asked = 0
	for _, sign in track.signs do
		local lean = if sign.text:find("BACKFLIP") then -1 elseif sign.text:find("FRONT") then 1 else 0
		if lean == 0 then
			continue
		end
		asked += 1
		local from = track.start
		for _, checkpoint in track.checkpoints do
			if checkpoint.x < sign.x then
				from = checkpoint
			end
		end
		local state = Sim.spawn(geometry, from.x, from.y)
		local turned, flips = 0, 0
		for _ = 1, 60 * 12 do
			local control = bot.input(track, state, {})
			if state.x > sign.x and state.airTime > 0 and flips == 0 then
				turned += state.spin / 60
				if math.abs(turned) < 4.9 then
					control.lean = lean
				end
			elseif state.airTime == 0 then
				turned = 0
			end
			Sim.tick(state, geometry, control)
			for _, event in state.events do
				assert(event.kind ~= "crash", `crashed after "{sign.text}" at x = {state.x}`)
				if event.kind == "flip" then
					flips += 1
				end
			end
			table.clear(state.events)
			if flips > 0 then
				break
			end
		end
		assert(flips == 1, `no flip after "{sign.text}"`)
	end
	assert(asked >= 2, "no signs found")
end)

harness.finish()
