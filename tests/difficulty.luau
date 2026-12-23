-- Measures how hard the levels are.
local harness = require("./harness")
local rider = require("./rider")
local test = harness.test

local LevelRegistry = harness.shared("Levels/LevelRegistry")

print("Difficulty")

-- How often the same clumsy rider crashes is how hard a level is.
test("each of the first five levels is clearly harder than the last", function()
	local last = 0
	for number = 1, 5 do
		local crashes = 0
		for seed = 1, 24 do
			crashes += #rider.ride(LevelRegistry[number].track, "clumsy", seed, nil, 240).crashes / 24
		end
		print(string.format("        (level %d: %.1f crashes)", number, crashes))
		assert(crashes > last * 1.2, `level {number}: {crashes} crashes, after {last}`)
		last = crashes
	end
end)

harness.finish()
