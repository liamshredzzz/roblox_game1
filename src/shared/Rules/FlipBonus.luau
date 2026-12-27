--!strict
-- Every flip that is landed takes time off the clock. The device shows it at once,
-- and the server works it out again from the stunts that it accepts.

local Net = require(script.Parent.Parent.Net)

local SECONDS = 0.5
local MOST_TURNS = 2 -- in one jump: anything more is counted as a double
local MOST_SHARE = 0.4 -- of the ride, so that no claim can wipe out the clock

local FlipBonus = {}

-- For one jump
function FlipBonus.forTurns(turns: number): number
	return SECONDS * math.min(turns, MOST_TURNS)
end

-- For a whole ride that took `time` on the clock
function FlipBonus.forRide(stunts: Net.StuntCounts, time: number): number
	local turns = stunts.frontFlip + stunts.backFlip + stunts.doubleFlip * MOST_TURNS
	return math.min(SECONDS * turns, time * MOST_SHARE)
end

return FlipBonus
