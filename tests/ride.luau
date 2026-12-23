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
	local crashes, finished = 0, 0
	for seed = 1, 20 do
		local result = rider.ride(track, "clumsy", seed)
		crashes += #result.crashes
		finished += if result.finished then 1 else 0
	end
	print(`   clumsy    finished {finished} of 20, {crashes / 20} crashes each`)
	for _, style in { "expert", "stunts", "beginner", "throttle" } do
		local jumps = {}
		local result = rider.ride(track, style, 1, nil, nil, { jumps = jumps })
		print(string.format("   %-9s %s %.1fs (%d%% in the air), %d crashes, %d flips, %d of %d coins", style, if result.finished then "finished" else "GAVE UP", result.time, math.round(100 * result.air / result.time), #result.crashes, result.flips, result.coins, #track.coins))
		for index, crash in result.crashes do
			if index <= 6 then
				print("      " .. crash)
			end
		end
		if only and (style == "expert" or style == "stunts") then
			for index = 1, math.min(#jumps, 24) do
				local jump = jumps[index]
				print("      jump at " .. jump)
			end
		end
	end
end
