-- Rides a whole level the way the game runs it, checkpoints and restarts
-- included, in one of five styles:
--   expert    full throttle, corrects the bike at once
--   stunts    as expert, but flips in every jump that is long enough
--   beginner  slower, reacts late and sometimes leans the wrong way
--   clumsy    as beginner, but always at full speed
--   throttle  holds GO and nothing else
local bot = require("./bot")
local harness = require("./harness")

local Sim = harness.shared("Physics/MotorcycleSimulation")
local TrackBuilder = harness.shared("Levels/TrackBuilder")

local size = harness.shared("Config/PhysicsConfig").size

local rider = {}

function rider.ride(track, style, seed, from, limit, options)
	local geometry = TrackBuilder.createGeometry(track)
	local point = from or track.start
	local state = Sim.spawn(geometry, point.x, point.y)
	local result = { finished = false, time = 0, crashes = {}, flips = 0, coins = 0, air = 0 }
	local passed = 0
	local queue = {}
	local random = seed
	local function chance()
		random = (random * 1103515245 + 12345) % 2147483648
		return random / 2147483648
	end
	local mistake = 0
	local taken = {}
	local plan = bot.needsPlan(track)
	local memory = { tries = seed - 1 }
	local function steer(settings)
		if plan then
			settings.memory = memory
			return bot.careful(track, geometry, state, settings)
		end
		return bot.input(track, state, settings)
	end

	while result.time < (limit or 150) and #result.crashes < (if options and options.patience then options.patience else 25) do
		local input
		if style == "throttle" then
			input = { throttle = true, brake = false, lean = 0 }
		elseif style == "stunts" then
			input = steer({ flips = 2 })
		elseif style == "expert" then
			input = steer({})
		else
			-- Sees the world 0.2 seconds late, eases off above 62, and every couple
			-- of seconds leans at random for a moment.
			table.insert(queue, steer({ speedLimit = function() return if style == "clumsy" then 999 else 62 end }))
			input = if #queue > 12 then table.remove(queue, 1) else { throttle = true, brake = false, lean = 0 }
			mistake -= 1 / 60
			if mistake < -1.5 - chance() then
				mistake = 0.25
			end
			if mistake > 0 then
				input = { throttle = true, brake = false, lean = if seed % 2 == 0 then -1 else 1 }
			end
		end
		Sim.tick(state, geometry, input)
		result.time += 1 / 60
		if state.airTime > 0.1 then
			result.air += 1 / 60
		end

		if options and options.jumps then
			if state.airTime > 0 and not result.takeoff then
				result.takeoff = { x = state.x, speed = math.sqrt(state.vx ^ 2 + state.vy ^ 2), angle = math.deg(math.atan2(state.vy, state.vx)), time = result.time }
			elseif state.airTime == 0 and result.takeoff then
				local jump = result.takeoff
				if result.time - jump.time > 0.35 then
					table.insert(options.jumps, string.format("x %.0f: %.0f studs/s at %.0f degrees, %.2fs in the air, %.0f across", jump.x, jump.speed, jump.angle, result.time - jump.time, state.x - jump.x))
				end
				result.takeoff = nil
			end
		end
		for index = passed + 1, #track.checkpoints do
			if not state.crashed and state.x >= track.checkpoints[index].x then
				passed = index
			end
		end
		for index, coin in track.coins do
			if not taken[index] and (coin.x - state.x) ^ 2 + (coin.y - state.y - 0.6 * size) ^ 2 < (3.4 * size) ^ 2 then
				taken[index] = true
				result.coins += 1
			end
		end
		if state.y < TrackBuilder.fallHeight(track, state.x) then
			Sim.crash(state, "fell")
		end
		for _, event in state.events do
			if event.kind == "flip" then
				result.flips += event.turns
			elseif event.kind == "crash" then
				table.insert(result.crashes, string.format("%s at x = %.0f, y = %.0f, going %.0f", event.reason, state.x, state.y, state.vx))
			end
		end
		table.clear(state.events)
		if state.crashed then
			result.time += 1
			local again = if passed > 0 then track.checkpoints[passed] else track.start
			state = Sim.spawn(geometry, again.x, again.y)
			table.clear(queue)
			memory.tries += 1
		elseif state.x >= track.finish.x then
			result.finished = true
			break
		end
	end
	result.x, result.y = state.x, state.y
	result.missed = {}
	for index, coin in track.coins do
		if not taken[index] then
			table.insert(result.missed, math.round(coin.x))
		end
	end
	return result
end

return rider
