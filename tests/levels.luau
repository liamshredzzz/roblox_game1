-- Rides every level in the game with three kinds of rider.
local harness = require("./harness")
local rider = require("./rider")
local test = harness.test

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

	test("a good rider gets three stars and every coin", function()
		local result = rider.ride(track, "expert", 1)
		assert(result.finished and #result.crashes == 0, `crashed: {table.concat(result.crashes, "; ")}`)
		assert(StarRating(level.threeStars, level.twoStars, result.time) == 3, `took {result.time}`)
		assert(result.coins == #track.coins, `{result.coins} of {#track.coins} coins`)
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

harness.finish()
