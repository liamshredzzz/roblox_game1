-- The server's side: which runs count, and what they earn.
local harness = require("./harness")
local test = harness.test

local services = harness.game:GetService("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Services")
local RunJudge = harness.require(services:FindFirstChild("RunJudge"))
local RewardService = harness.require(services:FindFirstChild("RewardService"))
local LevelRegistry = harness.shared("Levels/LevelRegistry")
local StarRating = harness.shared("Rules/StarRating")

local level = LevelRegistry[1]
local NONE = { frontFlip = 0, backFlip = 0, doubleFlip = 0, wheelie = 0, bigAir = 0 }

local function profile()
	local levels = {}
	for index = 1, #LevelRegistry do
		levels[index] = { stars = 0, best = 0 }
	end
	return { coins = 0, levels = levels }
end

-- A run that took a believable time, with everything but the finish done.
local function ridden(seconds)
	local run = RunJudge.new(level)
	RunJudge.go(run, 100)
	for number, checkpoint in level.track.checkpoints do
		local share = (checkpoint.x - level.track.start.x) / (level.track.finish.x - level.track.start.x)
		assert(RunJudge.checkpoint(run, number, 100 + seconds * share), `checkpoint {number} refused`)
	end
	return run
end

local function claim(time, coins, stunts)
	return { time = time, coins = coins or {}, stunts = stunts or NONE }
end

print("Judging runs")

test("star times", function()
	assert(StarRating(28, 42, 28) == 3 and StarRating(28, 42, 28.1) == 2 and StarRating(28, 42, 42.1) == 1)
end)

test("an honest run counts, with the device's own time", function()
	local verdict = RunJudge.finish(ridden(25), claim(24.8, { 1, 2, 3 }), 125)
	assert(verdict and verdict.time == 24.8 and verdict.pickups == 3)
end)

test("a made-up time is replaced by the server's", function()
	for _, time in { 1, -5, 0 / 0, math.huge, 999, "fast" } do
		local verdict = RunJudge.finish(ridden(25), claim(time), 125)
		assert(verdict and verdict.time == 25, `believed {time}`)
	end
end)

test("impossible runs do not count", function()
	assert(not RunJudge.finish(RunJudge.new(level), claim(25), 125), "never started")
	local quick = RunJudge.new(level)
	RunJudge.go(quick, 100)
	assert(not RunJudge.checkpoint(quick, 1, 100.1), "teleported to a checkpoint")
	assert(not RunJudge.finish(quick, claim(25), 125), "skipped the checkpoints")
	assert(not RunJudge.finish(ridden(25), "finished", 125), "accepted text")
	local paused = ridden(25)
	RunJudge.pause(paused, 120)
	assert(not RunJudge.finish(paused, claim(25), 125), "finished while paused")
end)

test("pausing does not use up time, or make it", function()
	local run = ridden(20)
	RunJudge.pause(run, 121)
	RunJudge.pause(run, 150)
	RunJudge.resume(run, 221)
	RunJudge.resume(run, 230)
	local verdict = RunJudge.finish(run, claim(25), 225)
	assert(verdict and verdict.time == 25, "wrong time")
end)

test("one finish for each start", function()
	local run = ridden(25)
	assert(RunJudge.finish(run, claim(25), 125) and not RunJudge.finish(run, claim(25), 126))
end)

test("coins count once, and only real ones", function()
	local verdict = RunJudge.finish(ridden(25), claim(25, { 1, 1, 1, 2, 0, -1, 1.5, 9999, "3", 0 / 0 }), 125)
	assert(verdict.pickups == 2, `counted {verdict.pickups}`)
	assert(RunJudge.finish(ridden(25), claim(25, 7), 125).pickups == 0)
end)

test("silly stunt counts are cut down", function()
	for _, count in { 1e9, -4, 0 / 0, 2.5, math.huge } do
		local verdict = RunJudge.finish(ridden(25), claim(25, {}, { frontFlip = count }), 125)
		assert(verdict.stunts.frontFlip == 0, `believed {count}`)
	end
	local many = RunJudge.finish(ridden(25), claim(25, {}, { frontFlip = 900, bigAir = 900 }), 125).stunts
	assert(many.frontFlip + many.bigAir <= 28, "more stunts than fit in the ride")
end)

print("Rewards")

local function award(who, time, pickups, stunts, number)
	return RewardService.award(who, LevelRegistry[number or 1], { time = time, pickups = pickups or 0, stunts = stunts or NONE })
end

test("a first finish with three stars earns 110 coins", function()
	local who = profile()
	local result = award(who, 20)
	assert(result.reward.total == 110 and who.coins == 110 and result.stars == 3 and result.newBest)
	assert(who.levels[1].best == 20 and who.levels[1].stars == 3)
end)

test("a replay earns 10, and stars only once", function()
	local who = profile()
	award(who, 60)
	assert(who.coins == 70, "one star")
	assert(award(who, 30).reward.total == 30, "one more star and a replay")
	local slower = award(who, 50)
	assert(slower.reward.total == 10 and not slower.newBest and slower.best == 30 and slower.stars == 1)
	assert(who.levels[1].stars == 2, "lost a star")
end)

test("stunt coins stop at 40", function()
	local one = award(profile(), 20, 5, { frontFlip = 1, backFlip = 1, doubleFlip = 0, wheelie = 1, bigAir = 1 })
	assert(one.reward.stunts == 18 and one.reward.pickups == 5 and one.reward.total == 133)
	local lots = award(profile(), 20, 0, { frontFlip = 0, backFlip = 0, doubleFlip = 9, wheelie = 0, bigAir = 0 })
	assert(lots.reward.stunts == 40)
end)

harness.finish()
