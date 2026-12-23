-- Rides the levels and prints what happened. For tuning, not a test.
-- Usage: lune run tests/ride.luau [level number]
local harness = require("./harness")
local bot = require("./bot")
local rider = require("./rider")
local only = tonumber(require("@lune/process").args[1])
local levels = harness.shared("Levels/LevelRegistry")

for _, level in levels do
	if only and level.number ~= only then
		continue
	end
	local track = level.track
	local top = track.chains[#track.chains].top
	print(`== {level.number} {level.name}: {math.round(track.finish.x)} studs, {#track.obstacles} obstacles, {#track.coins} coins`)
	for _, problem in harness.shared("Levels/LevelValidator").check(track) do
		print("   problem:", problem)
	end
	for _, style in { "expert", "beginner", "throttle" } do
		local jumps = {}
		local result = rider.ride(track, style, 1, nil, nil, { jumps = jumps })
		print(string.format("   %-9s %s %.1fs, %d crashes, %d flips, %d of %d coins", style, if result.finished then "finished" else "GAVE UP", result.time, #result.crashes, result.flips, result.coins, #track.coins))
		for _, crash in result.crashes do
			print("      " .. crash)
		end
		if only and style == "expert" then
			for _, jump in jumps do
				print("      jump at " .. jump)
			end
		end
	end
end
