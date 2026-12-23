--!strict
-- Everything the server and players' devices say to each other. The server makes
-- the remotes when it starts.

export type StuntCounts = {
	frontFlip: number,
	backFlip: number,
	doubleFlip: number,
	wheelie: number,
	bigAir: number,
}

-- What a device says about a finished run. The server checks all of it.
export type FinishClaim = {
	time: number,
	coins: { number }, -- which coins on the track were collected
	stunts: StuntCounts,
}

export type LevelRecord = { stars: number, best: number } -- best is 0 until finished

export type Profile = {
	coins: number,
	levels: { LevelRecord }, -- one for every level, in order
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
	-- "pause", "resume", "finish" (FinishClaim)
	run = "Run",
	-- Server to device
	profile = "Profile",
	result = "Result",
})
