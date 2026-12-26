--!strict
-- Catches mistakes in a level's data before anyone tries to ride it.
-- Returns a list of problems in plain words; an empty list means none.

local TrackBuilder = require(script.Parent.TrackBuilder)

local STEEPEST_JOIN = math.rad(35) -- a sharper kink than this stops the bike dead
local WIDEST_GAP = 260

local RIDEABLE: { [TrackBuilder.Look]: boolean } =
	{ plank = true, platform = true, cart = true, lift = true, carriage = true, gear = true, piston = true, seesaw = true, boat = true }

local LevelValidator = {}

-- The longest stretch between two pieces of ground with nothing to ride on.
local function widestHole(track: TrackBuilder.Track, from: number, to: number): number
	local spans: { { left: number, right: number } } = {}
	for _, obstacle in track.obstacles do
		if RIDEABLE[obstacle.look] then
			local left, right = math.huge, -math.huge
			for _, point in obstacle.points do
				left = math.min(left, obstacle.x + point.x)
				right = math.max(right, obstacle.x + point.x)
			end
			if obstacle.motion.kind == "slide" then
				left = math.min(left, left + obstacle.motion.dx)
				right = math.max(right, right + obstacle.motion.dx)
			elseif obstacle.motion.kind == "run" then
				right += obstacle.motion.distance
			end
			if right > from and left < to then
				table.insert(spans, { left = left, right = right })
			end
		end
	end
	table.sort(spans, function(a: { left: number, right: number }, b: { left: number, right: number })
		return a.left < b.left
	end)
	local widest, reached = 0, from
	for _, span in spans do
		widest = math.max(widest, span.left - reached)
		reached = math.max(reached, span.right)
	end
	return math.max(widest, to - reached)
end

function LevelValidator.check(track: TrackBuilder.Track): { string }
	local problems: { string } = {}
	local function report(text: string)
		table.insert(problems, `{track.name}: {text}`)
	end

	local previousEnd: number? = nil
	for number, chain in track.chains do
		if #chain.top < 2 then
			report(`piece {number} has no length`)
			continue
		end
		local lastAngle: number? = nil
		for index = 2, #chain.top do
			local a, b = chain.top[index - 1], chain.top[index]
			if a.x ~= a.x or a.y ~= a.y or b.x ~= b.x or b.y ~= b.y then
				report(`piece {number} has a point that is not a number`)
				break
			end
			if b.x <= a.x then
				report(`piece {number} turns back on itself at x = {math.round(b.x)}`)
				break
			end
			local angle = math.atan2(b.y - a.y, b.x - a.x)
			if lastAngle and math.abs(angle - lastAngle) > STEEPEST_JOIN then
				report(`piece {number} has a sharp corner at x = {math.round(a.x)}`)
			end
			lastAngle = angle
		end
		if previousEnd then
			local gap = widestHole(track, previousEnd, chain.top[1].x)
			if chain.top[1].x < previousEnd then
				report(`piece {number} overlaps the one before it`)
			elseif gap > WIDEST_GAP then
				report(`the gap before piece {number} is too wide to jump`)
			end
		end
		previousEnd = chain.top[#chain.top].x
	end

	local function onTrack(label: string, x: number)
		for _, chain in track.chains do
			if x >= chain.top[1].x + 3 and x <= chain.top[#chain.top].x - 3 then
				return
			end
		end
		report(`the {label} at x = {math.round(x)} is not on solid track`)
	end

	onTrack("start", track.start.x)
	local lastX = track.start.x
	for index, checkpoint in track.checkpoints do
		onTrack(`checkpoint {index}`, checkpoint.x)
		if checkpoint.x <= lastX then
			report(`checkpoint {index} comes before the one ahead of it`)
		end
		lastX = checkpoint.x
	end
	if not track.finish then
		report("there is no finish line")
	else
		onTrack("finish line", track.finish.x)
		if track.finish.x <= lastX then
			report("the finish line comes before the last checkpoint")
		end
	end
	for index, chase in track.chases do
		if chase.from <= track.start.x then
			report(`chase {index} begins behind the start`)
		end
		-- Coming back to a checkpoint in the middle of one leaves no time to get going.
		for number, checkpoint in track.checkpoints do
			if checkpoint.x > chase.from and checkpoint.x < chase.to - 30 then
				report(`checkpoint {number} is in the middle of chase {index}`)
			end
		end
	end
	return problems
end

return LevelValidator
