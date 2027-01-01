--!strict
-- Decides whether a run happened the way a player's device says it did.
--
-- The server times the run itself and knows how far apart the checkpoints are,
-- so nobody can finish faster than a bike can travel or skip part of a level.
-- It does not replay the ride, so a cheat could still shave a little off a
-- believable time. That is fine for a personal best. A public leaderboard needs
-- more: see DEVELOPMENT.md.
--
-- No Roblox instances here, so that it can be tested anywhere.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FlipBonus = require(ReplicatedStorage.Shared.Rules.FlipBonus)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)
local WheelieCoins = require(ReplicatedStorage.Shared.Rules.WheelieCoins)

-- Faster than any bike goes, including down the steepest hill
local FASTEST = PhysicsConfig.maxSpeed * 1.25
-- Messages take time to arrive, unevenly. Within this, believe the device.
local EARLY = 0.4
local LATE = 1.5
local QUICKEST_STUNT = 0.9

export type Run = {
	level: LevelRegistry.Level,
	startedAt: number?,
	pausedAt: number?,
	paused: number, -- seconds spent paused
	checkpoint: number,
	over: boolean,
}

export type Verdict = {
	time: number, -- with the time won by flips taken off
	pickups: number,
	stunts: Net.StuntCounts,
	wheelieCoins: number,
}

local RunJudge = {}

function RunJudge.new(level: LevelRegistry.Level): Run
	return { level = level, startedAt = nil, pausedAt = nil, paused = 0, checkpoint = 0, over = false }
end

function RunJudge.go(run: Run, now: number)
	if not run.startedAt then
		run.startedAt = now
	end
end

function RunJudge.pause(run: Run, now: number)
	if run.startedAt and not run.pausedAt then
		run.pausedAt = now
	end
end

function RunJudge.resume(run: Run, now: number)
	if run.pausedAt then
		run.paused += now - run.pausedAt
		run.pausedAt = nil
	end
end

-- Riding time so far. The clock stands still while the run is paused.
local function elapsed(run: Run, now: number): number
	local startedAt = run.startedAt
	if not startedAt then
		return 0
	end
	return (run.pausedAt or now) - startedAt - run.paused
end

local function reachable(run: Run, x: number, now: number): boolean
	return elapsed(run, now) + EARLY >= (x - run.level.track.start.x) / FASTEST
end

function RunJudge.checkpoint(run: Run, number: number, now: number): boolean
	local marker = run.level.track.checkpoints[number]
	if run.over or not marker or number <= run.checkpoint or not reachable(run, marker.x, now) then
		return false
	end
	run.checkpoint = number
	return true
end

local function isCount(value: unknown): boolean
	return type(value) == "number" and value == value and value >= 0 and value < 1000 and value % 1 == 0
end

local function countPickups(run: Run, claimed: unknown): number
	if type(claimed) ~= "table" then
		return 0
	end
	local available = #run.level.track.coins
	local seen: { [number]: boolean } = {}
	local count = 0
	-- By number, so that an oversized or oddly keyed list costs nothing to read.
	for index = 1, available do
		local coin: unknown = (claimed :: any)[index]
		if type(coin) == "number" and coin % 1 == 0 and coin >= 1 and coin <= available and not seen[coin] then
			seen[coin] = true
			count += 1
		end
	end
	return count
end

local STUNTS = { "frontFlip", "backFlip", "doubleFlip", "bigAir" }

local function countStunts(claimed: unknown, time: number): Net.StuntCounts
	local counts: { [string]: number } = {}
	local left = math.floor(time / QUICKEST_STUNT)
	for _, name in STUNTS do
		local count: unknown = if type(claimed) == "table" then (claimed :: any)[name] else 0
		local allowed = if isCount(count) then math.min(count :: number, left) else 0
		counts[name] = allowed
		left -= allowed
	end
	return counts :: any
end

-- Returns what the run was worth, or nil if it cannot have happened.
function RunJudge.finish(run: Run, claim: unknown, now: number): Verdict?
	if run.over or not run.startedAt or run.pausedAt or type(claim) ~= "table" then
		return nil
	end
	run.over = true -- one finish for each start, whatever the answer

	local track = run.level.track
	local finish = track.finish
	if not finish or run.checkpoint < #track.checkpoints or not reachable(run, finish.x, now) then
		return nil
	end

	local measured = elapsed(run, now)
	local claimed: unknown = (claim :: any).time
	local time = measured
	if type(claimed) == "number" and claimed == claimed and claimed > 0 then
		local behind = measured - claimed
		if behind >= -EARLY and behind <= LATE then
			time = claimed
		end
	end
	time = math.max(time, (finish.x - track.start.x) / FASTEST)

	local wheelieCoins: unknown = (claim :: any).wheelieCoins
	local stunts = countStunts((claim :: any).stunts, time)
	return {
		time = time - FlipBonus.forRide(stunts, time),
		pickups = countPickups(run, (claim :: any).coins),
		stunts = stunts,
		wheelieCoins = if isCount(wheelieCoins) then math.min(wheelieCoins :: number, WheelieCoins(time)) else 0,
	}
end

return RunJudge
