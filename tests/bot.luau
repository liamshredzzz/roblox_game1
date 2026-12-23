-- A simple rider: accelerates, and levels the bike for the landing while in the
-- air. If it can finish a track, a person can.
local bot = {}
local harness = require("./harness")
local config = harness.shared("Config/PhysicsConfig")

local function slopeAt(track, x)
	for _, chain in track.chains do
		for index = 2, #chain.top do
			local a, b = chain.top[index - 1], chain.top[index]
			if x >= a.x and x < b.x then
				return math.atan2(b.y - a.y, b.x - a.x), a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x)
			end
		end
	end
	return 0, -math.huge
end
bot.slopeAt = slopeAt

local function landingSlope(track, state)
	local x, y, vy = state.x, state.y - 2, state.vy
	for tick = 1, 240 do
		x += state.vx / 60
		vy -= config.gravity / 60
		y += vy / 60
		local slope, height = slopeAt(track, x)
		if vy < 0 and y <= height then
			return slope, tick / 60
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
				local fit = math.floor(((left - 0.35) * config.airSpinSpeed - error) / (2 * math.pi))
				state.plan = math.clamp(fit, 0, options.flips)
				state.goal = state.angle + error + 2 * math.pi * state.plan
			end
			if state.plan > 0 then
				error = state.goal - state.angle
			end
		end
		local want = error * 6 - state.spin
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
		if (state.angle - slopeAt(track, state.x) + math.pi) % (2 * math.pi) - math.pi > 0.35 then
			input.lean = 1
		end
	end
	return input
end

return bot
