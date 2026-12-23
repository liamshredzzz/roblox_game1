--!strict
-- Works out what a finished run earns and updates the player's profile.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local RunJudge = require(script.Parent.RunJudge)
local StarRating = require(ReplicatedStorage.Shared.Rules.StarRating)

local RewardService = {}

local function finishedInWorld(profile: Net.Profile, world: number): number
	local count = 0
	for index, level in LevelRegistry do
		if level.world == world and profile.levels[index].best > 0 then
			count += 1
		end
	end
	return count
end

local function stuntCoins(stunts: Net.StuntCounts): number
	local worth = EconomyConfig.stunts
	local total = stunts.frontFlip * worth.frontFlip
		+ stunts.backFlip * worth.backFlip
		+ stunts.doubleFlip * worth.doubleFlip
		+ stunts.wheelie * worth.wheelie
		+ stunts.bigAir * worth.bigAir
	return math.min(total, EconomyConfig.stuntCap)
end

-- Changes the profile and describes what happened.
function RewardService.award(profile: Net.Profile, level: LevelRegistry.Level, verdict: RunJudge.Verdict): Net.RunResult
	local record = profile.levels[level.number]
	local stars = StarRating(level.threeStars, level.twoStars, verdict.time)
	local first = record.best == 0
	local newBest = first or verdict.time < record.best
	local worldBefore = finishedInWorld(profile, level.world)

	local reward: Net.Reward = {
		finish = if first then EconomyConfig.firstFinish else EconomyConfig.replay,
		stars = math.max(0, stars - record.stars) * EconomyConfig.perNewStar,
		pickups = verdict.pickups * EconomyConfig.pickup,
		stunts = stuntCoins(verdict.stunts),
		world = 0,
		total = 0,
	}

	record.stars = math.max(record.stars, stars)
	if newBest then
		record.best = verdict.time
	end
	if first and worldBefore + 1 == EconomyConfig.levelsPerWorld then
		reward.world = EconomyConfig.worldComplete
	end
	reward.total = reward.finish + reward.stars + reward.pickups + reward.stunts + reward.world
	profile.coins += reward.total

	return {
		accepted = true,
		level = level.number,
		time = verdict.time,
		stars = stars,
		best = record.best,
		newBest = newBest,
		reward = reward,
		profile = profile,
	}
end

return RewardService
