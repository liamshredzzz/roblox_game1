--!strict
-- Catches mistakes in a level's data before anyone tries to ride it.
-- Returns a list of problems in plain words; an empty list means none.

local TrackBuilder = require(script.Parent.TrackBuilder)

local STEEPEST_JOIN = math.rad(35) -- a sharper kink than this stops the bike dead
local WIDEST_GAP = 120

local LevelValidator = {}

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
			local gap = chain.top[1].x - previousEnd
			if gap < 0 then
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
	return problems
end

return LevelValidator
