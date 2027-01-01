--!strict
-- Works out what a finished run earns and updates the player's profile.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local EconomyConfig = require(ReplicatedStorage.Shared.Config.EconomyConfig)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)
local RunJudge = require(script.Parent.RunJudge)
local StarRating = require(ReplicatedStorage.Shared.Rules.StarRating)

local RewardService = {}

local function stuntCoins(stunts: Net.StuntCounts): number
	local worth = EconomyConfig.stunts
	local total = stunts.frontFlip * worth.frontFlip
		+ stunts.backFlip * worth.backFlip
		+ stunts.doubleFlip * worth.doubleFlip
		+ stunts.bigAir * worth.bigAir
	return math.min(total, EconomyConfig.stuntCap)
end

-- Changes the profile and describes what happened.
function RewardService.award(profile: Net.Profile, level: LevelRegistry.Level, verdict: RunJudge.Verdict): Net.RunResult
	local record = profile.levels[level.number]
	local stars = StarRating(level.threeStars, level.twoStars, verdict.time)
	local first = record.best == 0
	local newBest = first or verdict.time < record.best
	local worldBefore = Progress.worldFinished(profile, level.world)

	local reward: Net.Reward = {
		finish = if first then EconomyConfig.firstFinish else EconomyConfig.replay,
		stars = math.max(0, stars - record.stars) * EconomyConfig.perNewStar,
		pickups = verdict.pickups * EconomyConfig.pickup,
		stunts = stuntCoins(verdict.stunts),
		wheelies = verdict.wheelieCoins,
		world = 0,
		double = 0,
		total = 0,
	}

	record.stars = math.max(record.stars, stars)
	if newBest then
		record.best = verdict.time
	end
	if not worldBefore and Progress.worldFinished(profile, level.world) then
		reward.world = EconomyConfig.worldComplete
	end
	local earned = reward.finish + reward.stars + reward.pickups + reward.stunts + reward.wheelies + reward.world
	reward.double = if Progress.ownsItem(profile, "doubleCoins") then earned else 0
	reward.total = earned + reward.double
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
