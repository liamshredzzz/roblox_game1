--!strict
-- Every level in the game, in order. To add one: write its track in a World
-- folder, list it here, and run scripts/test.sh, which test-rides it.

local TrackBuilder = require(script.Parent.TrackBuilder)
local World1 = script.Parent.World1

export type Level = {
	number: number,
	name: string,
	world: number,
	difficulty: number, -- 1 is easiest, 5 hardest
	threeStars: number, -- seconds to beat for each rating; finishing is worth one
	twoStars: number,
	track: TrackBuilder.Track,
}

local levels: { Level } = {}

local function add(track: TrackBuilder.Track, world: number, difficulty: number, threeStars: number, twoStars: number)
	table.insert(levels, {
		number = #levels + 1,
		name = track.name,
		world = world,
		difficulty = difficulty,
		threeStars = threeStars,
		twoStars = twoStars,
		track = track,
	})
end

add(require(World1.Level01), 1, 1, 31, 46)
add(require(World1.Level02), 1, 1, 35, 52)
add(require(World1.Level03), 1, 2, 37, 57)
add(require(World1.Level04), 1, 3, 50, 76)
add(require(World1.Level05), 1, 3, 55, 85)

return table.freeze(levels)
