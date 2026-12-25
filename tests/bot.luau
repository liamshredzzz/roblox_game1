-- A simple rider: accelerates, and levels the bike for the landing while in the
-- air. If it can finish a track, a person can.
--
-- Where things move, it also looks a few seconds ahead, as a person who knows the
-- level would, and slows down or waits if going on now would end in a crash.
local bot = {}
local harness = require("./harness")
local config = harness.shared("Config/PhysicsConfig")
local Motion = harness.shared("Physics/ObstacleMotion")
local Sim = harness.shared("Physics/MotorcycleSimulation")
local TrackBuilder = harness.shared("Levels/TrackBuilder")

local CELL = 16
local RIDEABLE = { plank = true, platform = true, cart = true, lift = true, carriage = true, gear = true, piston = true, seesaw = true, boat = true }

-- Pieces of track and things to ride on, sorted by place, for each track once.
local maps = {}
local function mapOf(track)
	local map = maps[track]
	if map then
		return map
	end
	map = { pieces = {}, movers = {} }
	maps[track] = map
	local function add(list, from, to, item)
		for cell = math.floor(from / CELL), math.floor(to / CELL) do
			list[cell] = list[cell] or {}
			table.insert(list[cell], item)
		end
	end
	for _, chain in track.chains do
		for index = 2, #chain.top do
			local a, b = chain.top[index - 1], chain.top[index]
			add(map.pieces, a.x, b.x, { a = a, b = b, slope = math.atan2(b.y - a.y, b.x - a.x) })
		end
	end
	for number, obstacle in track.obstacles do
		if RIDEABLE[obstacle.look] and not (obstacle.surface and obstacle.surface.hazard) then
			local left, right = math.huge, -math.huge
			for _, point in obstacle.points do
				left, right = math.min(left, point.x), math.max(right, point.x)
			end
			local motion = obstacle.motion
			if motion.kind == "slide" then
				left += math.min(0, motion.dx)
				right += math.max(0, motion.dx)
			elseif motion.kind == "run" then
				right += motion.distance
			end
			add(map.movers, obstacle.x + left, obstacle.x + right, { number = number, obstacle = obstacle })
		end
	end
	return map
end

-- The slope and height of whatever there is to land on at x: the highest thing
-- that is not above `below`.
local function slopeAt(track, x, time, touched, below)
	local map = mapOf(track)
	local cell = math.floor(x / CELL)
	local slope, height = 0, -math.huge
	for _, piece in map.pieces[cell] or {} do
		if x >= piece.a.x and x < piece.b.x then
			slope, height = piece.slope, piece.a.y + (piece.b.y - piece.a.y) * (x - piece.a.x) / (piece.b.x - piece.a.x)
			break
		end
	end
	if time then
		for _, item in map.movers[cell] or {} do
			local obstacle = item.obstacle
			local dx, dy, turn = Motion.pose(obstacle.motion, time, touched[item.number])
			local localX = x - obstacle.x - dx
			local points = obstacle.points
			if obstacle.look == "gear" then
				local radius = points[1].y
				if math.abs(localX) < radius * 0.62 then
					local top = obstacle.y + math.sqrt(radius * radius - localX * localX)
					if top > height and (not below or top <= below) then
						slope, height = -math.asin(localX / radius), top
					end
				end
				continue
			end
			local cos, sin = math.cos(turn), math.sin(turn)
			for index = 1, #points - 1 do
				local a, b = points[index], points[index + 1]
				if turn ~= 0 then
					a = { x = a.x * cos - a.y * sin, y = a.x * sin + a.y * cos }
					b = { x = b.x * cos - b.y * sin, y = b.x * sin + b.y * cos }
				end
				if b.x <= a.x then
					break -- the outline is clockwise, so the top comes first
				end
				if localX >= a.x and localX < b.x then
					local top = obstacle.y + dy + a.y + (b.y - a.y) * (localX - a.x) / (b.x - a.x)
					if top > height and (not below or top <= below) then
						slope, height = math.atan2(b.y - a.y, b.x - a.x), top
					end
				end
			end
		end
	end
	return slope, height
end
bot.slopeAt = slopeAt

local function landingSlope(track, state)
	local x, y, vy = state.x, state.y - Sim.REST_HEIGHT, state.vy
	local moving = next(mapOf(track).movers) ~= nil
	for tick = 1, 240 do
		x += state.vx / 60
		vy -= config.gravity / 60
		local before = y
		y += vy / 60
		if vy < 0 then
			local slope, height = slopeAt(track, x, if moving then state.time + tick / 60 else nil, state.touched, before + 1.5)
			if y <= height then
				return slope, tick / 60
			end
		end
	end
	return 0, 0
end

-- options.flips: turn over in every jump with time for it, at most this often
-- options.speedLimit(x): slow down above this speed
function bot.input(track, state, options)
	local limit = options.speedLimit and options.speedLimit(state.x) or 999
	local input = { throttle = state.vx < limit, brake = state.vx > limit + 8, lean = 0 }
	if state.airTime > 0.05 then
		local target, left = landingSlope(track, state)
		local error = (target - state.angle + math.pi) % (2 * math.pi) - math.pi
		if options.flips then
			if not state.plan then
				-- Backward turns that fit, with time to spare for the landing
				local fit = math.floor(((left - 0.25 - config.airSpinSpeed / config.airSpinAcceleration) * config.airSpinSpeed - error) / (2 * math.pi))
				state.plan = math.clamp(fit, 0, options.flips)
				state.goal = state.angle + error + 2 * math.pi * state.plan
			end
			if state.plan > 0 then
				error = state.goal - state.angle
			end
		end
		-- As fast as can still be stopped in time
		local most = math.sqrt(1.5 * config.airSpinAcceleration * math.abs(error))
		local want = math.clamp(error * 6, -most, most) - state.spin
		if want > 0.6 then
			input.lean = -1
		elseif want < -0.6 then
			input.lean = 1
		end
	else
		state.plan = nil
	end
	if state.airTime > 0.05 then
		return input
	elseif state.rear.grounded and not state.front.grounded then
		local slope = slopeAt(track, state.x, state.time, state.touched, state.y + 1)
		if (state.angle - slope + math.pi) % (2 * math.pi) - math.pi > 0.35 then
			input.lean = 1
		end
	end
	return input
end

-- Looking ahead ----------------------------------------------------------------

local STEP = config.pace / 60
local LOOK = 3.2 -- simulation seconds, like every time here
local AGAIN = 0.8 -- seconds until a clear way ahead is checked again
local RETRY = 0.1

-- Whether there is anything on this track that waiting could help with.
function bot.needsPlan(track)
	for _, obstacle in track.obstacles do
		local kind = obstacle.motion.kind
		if kind ~= "still" and kind ~= "collapse" and kind ~= "tip" and obstacle.look ~= "charge" then
			return true
		end
	end
	return #track.chases > 0
end

local function copyState(state)
	local copy = table.clone(state)
	copy.rear, copy.front = table.clone(state.rear), table.clone(state.front)
	copy.touched, copy.chases = table.clone(state.touched), table.clone(state.chases)
	copy.loopSides, copy.events = table.clone(state.loopSides), {}
	return copy
end

local function pedal(input, state, choice)
	if choice == "coast" then
		input.throttle, input.brake = false, false
	elseif choice == "brake" then
		-- To a stop, without rolling backward
		input.throttle, input.brake = false, state.vx > 2
	end
	return input
end

-- How long a rider lasts who does `choice` for a moment and then goes on. The
-- last value says whether the bike is still getting somewhere.
local function lasts(track, geometry, state, options, choice, seconds)
	local copy = copyState(state)
	for tick = 1, LOOK / STEP do
		local input = bot.input(track, copy, options)
		if tick * STEP <= seconds then
			pedal(input, copy, choice)
		end
		Sim.tick(copy, geometry, input)
		table.clear(copy.events)
		if copy.crashed or copy.y < TrackBuilder.fallHeight(track, copy.x) then
			return tick * STEP
		end
		if track.finish and copy.x > track.finish.x then
			break
		end
	end
	return LOOK
end

local CHOICES = {
	{ "coast", 0.35 }, { "brake", 0.35 }, { "coast", 0.9 }, { "brake", 0.8 }, { "brake", 1.5 }, { "brake", 2.4 },
}

-- As bot.input, but takes the moving obstacles into account.
function bot.careful(track, geometry, state, options)
	local memory = options.memory
	if state.time < (memory.time or 0) then
		memory.next, memory.furthest, memory.commit = nil, nil, nil
	end
	memory.time = state.time
	-- After a crash, set off at another moment, as a person who has just learnt how
	-- the obstacle moves would.
	if state.time < (memory.tries or 0) * 0.37 % 1.5 then
		return { throttle = false, brake = false, lean = 0 }
	end
	-- Waiting for ever is no use, for want of a run-up. Go, and hope.
	if state.x > (memory.furthest or -math.huge) + 1 then
		memory.furthest, memory.since = state.x, state.time
	elseif state.time > memory.since + 6 then
		memory.commit, memory.since = state.time + 8, state.time
	end
	if memory.commit and state.time < memory.commit then
		return bot.input(track, state, options)
	end
	if state.time >= (memory.next or 0) then
		local best, longest, hold = "go", lasts(track, geometry, state, options, "go", 0), 0
		if longest < LOOK then
			for _, choice in CHOICES do
				local time = lasts(track, geometry, state, options, choice[1], choice[2])
				if time > longest + 0.05 then
					best, longest, hold = choice[1], time, choice[2]
				end
				if longest >= LOOK then
					break
				end
			end
		end
		memory.choice = best
		memory.next = state.time + if best == "go" and longest >= LOOK then AGAIN else math.max(RETRY, hold)
	end
	return pedal(bot.input(track, state, options), state, memory.choice)
end

return bot
