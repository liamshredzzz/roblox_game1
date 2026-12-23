-- A simple rider: accelerates, and levels the bike for the landing while in the
-- air. If it can finish a track, a person can.
local bot = {}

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
	for _ = 1, 150 do
		x += state.vx / 60
		vy -= 98 / 60
		y += vy / 60
		local slope, height = slopeAt(track, x)
		if y <= height then
			return slope
		end
	end
	return 0
end

-- options.flips: aim for this many extra turns in long jumps
-- options.speedLimit(x): slow down above this speed
function bot.input(track, state, options)
	local limit = options.speedLimit and options.speedLimit(state.x) or 999
	local input = { throttle = state.vx < limit, brake = state.vx > limit + 8, lean = 0 }
	if state.airTime > 0.05 then
		local target = landingSlope(track, state)
		local error = (target - state.angle + math.pi) % (2 * math.pi) - math.pi
		local want = error * 6 - state.spin
		if want > 0.6 then
			input.lean = -1
		elseif want < -0.6 then
			input.lean = 1
		end
	elseif state.rear.grounded and not state.front.grounded then
		if (state.angle - slopeAt(track, state.x) + math.pi) % (2 * math.pi) - math.pi > 0.35 then
			input.lean = 1
		end
	end
	return input
end

return bot
