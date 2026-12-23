-- Rides every level in the game with three kinds of rider. Give it the number of
-- a world to ride only that one, or a range of levels: levels.luau 21 23
local process = require("@lune/process")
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
-- From here on, a level may demand full speed, so easing off is no way through.
local FULL_SPEED_FROM = 3

-- The first levels are tuned more finely than the rest: they decide whether anyone
-- plays on.
local FIRST = 5
-- How much of a level is spent in the air, at least
local AIR, AIR_LATER = 0.33, 0.28

local first, last = 1, #LevelRegistry
if #process.args == 1 then
	last = tonumber(process.args[1]) * 10
	first = last - 9
elseif #process.args == 2 then
	first, last = tonumber(process.args[1]), tonumber(process.args[2])
end

for number, level in LevelRegistry do
	if number < first or number > last then
		continue
	end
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
		assert(result.flips >= (if number <= FIRST then 3 else 2), `only {result.flips} flips`)
		-- Waiting for something that moves can cost more than a flip wins
		if number <= FIRST then
			assert(result.time < plain.time, `{result.time} with flips, {plain.time} without`)
		end
		local coins = math.max(plain.coins, result.coins)
		local enough = #track.coins * (if number <= FIRST then 1 else 0.8)
		assert(coins >= enough, `{coins} of {#track.coins} coins`)
	end)

	test("is not boring: lots of air, and holding GO alone crashes", function()
		local result = rider.ride(track, "expert", 1)
		assert(result.air / result.time > (if number <= FIRST then AIR else AIR_LATER), `in the air for {math.round(100 * result.air / result.time)}% of it`)
		assert(#rider.ride(track, "throttle", 1).crashes > 0, "holding GO is enough")
	end)

	test("can be finished from every checkpoint", function()
		for index, checkpoint in track.checkpoints do
			local result = rider.ride(track, "expert", 1, checkpoint)
			assert(result.finished and #result.crashes == 0, `checkpoint {index}: {table.concat(result.crashes, "; ")}`)
		end
	end)

	test("a clumsy beginner can finish it", function()
		if number > FIRST then
			-- Out of a few of them, one has to get there in five minutes
			for seed = 1, 4 do
				if rider.ride(track, "clumsy", seed, nil, 300, { patience = 60 }).finished then
					return
				end
			end
			error("nobody finished")
		end
		for seed = 1, BEGINNERS do
			local style = if number < FULL_SPEED_FROM then "beginner" else "clumsy"
			local result = rider.ride(track, style, seed, nil, 300, { patience = 40 })
			assert(result.finished, `rider {seed} gave up: {table.concat(result.crashes, "; ")}`)
		end
	end)
end

print("Trampolines")

test("trampolines stay rare: at most one in a level, and never two levels running", function()
	local before = false
	for number, level in LevelRegistry do
		local springs = 0
		for _, obstacle in level.track.obstacles do
			springs += if obstacle.look == "spring" then 1 else 0
		end
		assert(springs <= 1, `level {number} has {springs}`)
		assert(not (before and springs > 0), `levels {number - 1} and {number} both have one`)
		before = springs > 0
	end
end)

if first > 4 or last < 4 then
	harness.finish()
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
		local turned, flips, done = 0, 0, false
		for _ = 1, 60 * 12 do
			local control = bot.input(track, state, {})
			if state.x > sign.x and state.airTime > 0 and not done then
				turned += state.spin / 60
				done = math.abs(turned) >= 4.9 -- one flip, not one more off the next bump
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
