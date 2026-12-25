--!strict
-- Every level in the game, in order. To add one: write its track in a World
-- folder, list it here, and run scripts/test.sh, which test-rides it.

local TrackBuilder = require(script.Parent.TrackBuilder)
local World1 = script.Parent.World1
local World2 = script.Parent.World2
local World3 = script.Parent.World3
local World4 = script.Parent.World4
local World5 = script.Parent.World5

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

add(require(World1.Level01), 1, 1, 27, 41)
add(require(World1.Level02), 1, 1, 28, 42)
add(require(World1.Level03), 1, 2, 33, 50)
add(require(World1.Level04), 1, 3, 45, 68)
add(require(World1.Level05), 1, 3, 47, 72)
add(require(World1.Level06), 1, 3, 62, 93)
add(require(World1.Level07), 1, 4, 61, 92)
add(require(World1.Level08), 1, 3, 53, 80)
add(require(World1.Level09), 1, 4, 52, 78)
add(require(World1.Level10), 1, 4, 67, 100)
add(require(World2.Level11), 2, 3, 64, 96)
add(require(World2.Level12), 2, 3, 63, 94)
add(require(World2.Level13), 2, 5, 62, 93)
add(require(World2.Level14), 2, 4, 52, 78)
add(require(World2.Level15), 2, 3, 51, 76)
add(require(World2.Level16), 2, 3, 68, 102)
add(require(World2.Level17), 2, 4, 54, 81)
add(require(World2.Level18), 2, 4, 53, 80)
add(require(World2.Level19), 2, 5, 63, 94)
add(require(World2.Level20), 2, 5, 72, 108)
add(require(World3.Level21), 3, 4, 55, 82)
add(require(World3.Level22), 3, 3, 51, 76)
add(require(World3.Level23), 3, 3, 53, 80)
add(require(World3.Level24), 3, 5, 70, 105)
add(require(World3.Level25), 3, 3, 63, 94)
add(require(World3.Level26), 3, 4, 55, 82)
add(require(World3.Level27), 3, 3, 52, 78)
add(require(World3.Level28), 3, 4, 51, 76)
add(require(World3.Level29), 3, 3, 64, 96)
add(require(World3.Level30), 3, 5, 68, 102)
add(require(World4.Level31), 4, 4, 57, 86)
add(require(World4.Level32), 4, 4, 54, 81)
add(require(World4.Level33), 4, 5, 57, 86)
add(require(World4.Level34), 4, 4, 56, 84)
add(require(World4.Level35), 4, 4, 65, 98)
add(require(World4.Level36), 4, 4, 59, 88)
add(require(World4.Level37), 4, 4, 57, 86)
add(require(World4.Level38), 4, 4, 55, 82)
add(require(World4.Level39), 4, 5, 57, 86)
add(require(World4.Level40), 4, 5, 65, 98)
add(require(World5.Level41), 5, 5, 68, 102)
add(require(World5.Level42), 5, 4, 60, 90)
add(require(World5.Level43), 5, 4, 58, 87)
add(require(World5.Level44), 5, 5, 57, 86)
add(require(World5.Level45), 5, 5, 59, 88)
add(require(World5.Level46), 5, 4, 75, 112)
add(require(World5.Level47), 5, 5, 78, 117)
add(require(World5.Level48), 5, 4, 60, 90)
add(require(World5.Level49), 5, 5, 88, 132)
add(require(World5.Level50), 5, 5, 98, 147)

return table.freeze(levels)
