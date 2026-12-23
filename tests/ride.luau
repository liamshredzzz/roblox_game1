-- Prints a bot's ride along the test track. For tuning, not a test.
local harness = require("./harness")
local bot = require("./bot")
local Sim = harness.shared("Physics/MotorcycleSimulation")
local TrackBuilder = harness.shared("Levels/TrackBuilder")
local track = harness.shared("Levels/TestTrack")
print(#harness.shared("Levels/LevelValidator").check(track), "problems", table.concat(harness.shared("Levels/LevelValidator").check(track), "\n"))
local geometry = TrackBuilder.createGeometry(track)
for _, mode in { "bot", "throttle only" } do
	print("==", mode)
	local state = Sim.spawn(geometry, track.start.x, track.start.y)
	local tries, nextCheck = 0, 1
	local cp = track.start
	local clock = 0
	while clock < 180 and state.x < track.finish.x do
		local input = if mode == "bot" then bot.input(track, state, {}) else { throttle = true, brake = false, lean = 0 }
		Sim.tick(state, geometry, input)
		clock += 1 / 60
		if track.checkpoints[nextCheck] and state.x > track.checkpoints[nextCheck].x and not state.crashed then
			cp = track.checkpoints[nextCheck]
			print(string.format("  %.1fs checkpoint %d v=%.0f", clock, nextCheck, state.vx))
			nextCheck += 1
		end
		if state.y < track.killHeight then Sim.crash(state, "fell") end
		for _, e in state.events do
			if e.kind ~= "land" or e.speed > 25 then
				print(string.format("  %.1fs x=%.0f y=%.0f v=%.0f a=%.0f %s %s", clock, state.x, state.y, state.vx, math.deg(state.angle), e.kind, tostring(e.reason or e.turns or e.speed or e.seconds)))
			end
		end
		table.clear(state.events)
		if state.crashed then
			tries += 1
			if tries > 8 then print("  gave up") break end
			state = Sim.spawn(geometry, cp.x, cp.y)
		end
	end
	print(string.format("  end %.1fs x=%.0f/%.0f crashes=%d", clock, state.x, track.finish.x, tries))
end
