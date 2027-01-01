--!strict
-- Everything the server and players' devices say to each other. The server makes
-- the remotes when it starts.

local Settings = require(script.Parent.Rules.Settings)

export type StuntCounts = {
	frontFlip: number,
	backFlip: number,
	doubleFlip: number,
	bigAir: number,
}

-- What a device says about a finished run. The server checks all of it.
export type FinishClaim = {
	time: number, -- by the clock, before anything is taken off for flips
	coins: { number }, -- which coins on the track were collected
	stunts: StuntCounts,
	wheelieCoins: number, -- for the seconds spent in wheelies
}

export type LevelRecord = { stars: number, best: number } -- best is 0 until finished

-- The numbers of two colours in ShopConfig.palette
export type Colors = { body: number, trim: number }

export type Profile = {
	coins: number,
	levels: { LevelRecord }, -- one for every level, in order
	bikes: { string }, -- bought
	bike: string, -- being ridden
	settings: Settings.Settings,
	-- The shop. Roblox knows who owns which pass, so that is asked on every visit
	-- and never saved.
	passes: { string },
	checked: boolean, -- whether Roblox has been asked about the passes yet
	worn: { [string]: string }, -- what is on in each slot; may include things not owned
	colors: Colors,
	skips: number, -- level skips bought and not used yet
	skipped: { number }, -- levels skipped
	granted: { string }, -- passes whose one-time coins have been given
	receipts: { string }, -- purchases dealt with, newest last
	saving: boolean, -- false when this visit cannot be saved
}

export type Reward = {
	finish: number,
	stars: number,
	pickups: number,
	stunts: number,
	wheelies: number,
	world: number,
	double: number, -- the same again, with 2x Coins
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
	-- Device to server: "wear" (shop entry), "remove" (shop entry), "colors" (Colors),
	-- "skip" (level). Buying is between the device and Roblox, which tells the server.
	shop = "Shop",
})
