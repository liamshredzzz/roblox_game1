--!strict
-- Everything the server and players' devices say to each other. The server makes
-- the remotes when it starts.

local Settings = require(script.Parent.Rules.Settings)

export type StuntCounts = {
	frontFlip: number,
	backFlip: number,
	doubleFlip: number,
	wheelie: number,
	bigAir: number,
}

-- What a device says about a finished run. The server checks all of it.
export type FinishClaim = {
	time: number, -- by the clock, before anything is taken off for flips
	coins: { number }, -- which coins on the track were collected
	stunts: StuntCounts,
}

export type LevelRecord = { stars: number, best: number } -- best is 0 until finished

export type Profile = {
	coins: number,
	levels: { LevelRecord }, -- one for every level, in order
	bikes: { string }, -- bought
	bike: string, -- being ridden
	settings: Settings.Settings,
	saving: boolean, -- false when this visit cannot be saved
}

export type Reward = {
	finish: number,
	stars: number,
	pickups: number,
	stunts: number,
	world: number,
	total: number,
}

export type RunResult = {
	accepted: boolean,
	level: number,
	time: number,
	stars: number,
	best: number,
	newBest: boolean,
	reward: Reward,
	profile: Profile,
}

return table.freeze({
	folder = "Remotes",
	-- Device to server: "hello", "start" (level), "go", "checkpoint" (number),
	-- "pause", "resume", "finish" (FinishClaim), "buy" (bike), "equip" (bike),
	-- "settings" (Settings)
	run = "Run",
	-- Server to device
	profile = "Profile",
	result = "Result",
})
