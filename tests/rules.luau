-- The server's side: which runs count, and what they earn.
local harness = require("./harness")
local test = harness.test

local services = harness.game:GetService("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Services")
local RunJudge = harness.require(services:FindFirstChild("RunJudge"))
local RewardService = harness.require(services:FindFirstChild("RewardService"))
local GarageService = harness.require(services:FindFirstChild("GarageService"))
local SaveData = harness.require(services:FindFirstChild("SaveData"))
local SaveStore = harness.require(services:FindFirstChild("SaveStore"))
local BikeConfig = harness.shared("Config/BikeConfig")
local Progress = harness.shared("Rules/Progress")
local Settings = harness.shared("Rules/Settings")
local LevelRegistry = harness.shared("Levels/LevelRegistry")
local StarRating = harness.shared("Rules/StarRating")
local WheelieCoins = harness.shared("Rules/WheelieCoins")

local level = LevelRegistry[1]
local NONE = { frontFlip = 0, backFlip = 0, doubleFlip = 0, bigAir = 0 }

local function profile()
	return SaveData.read({})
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

local function claim(time, coins, stunts, wheelieCoins)
	return { time = time, coins = coins or {}, stunts = stunts or NONE, wheelieCoins = wheelieCoins or 0 }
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

test("every landed flip takes half a second off, within reason", function()
	local flips = { frontFlip = 1, backFlip = 2, doubleFlip = 1, bigAir = 2 }
	local verdict = RunJudge.finish(ridden(25), claim(25, {}, flips), 125)
	assert(verdict.time == 22.5, `took {verdict.time}`)
	local cheat = RunJudge.finish(ridden(25), claim(25, {}, { doubleFlip = 900 }), 125)
	assert(cheat.time >= 15 - 1e-6, `flipped the time down to {cheat.time}`)
end)

test("wheelies pay for no more seconds than the ride had", function()
	assert(RunJudge.finish(ridden(25), claim(25, {}, nil, 12), 125).wheelieCoins == 12)
	assert(RunJudge.finish(ridden(25), claim(25, {}, nil, 900), 125).wheelieCoins == 25, "paid for too many")
	for _, count in { 1e9, -4, 0 / 0, 2.5, math.huge, "9", {} } do
		assert(RunJudge.finish(ridden(25), claim(25, {}, nil, count), 125).wheelieCoins == 0, `believed {count}`)
	end
	local without = claim(25)
	without.wheelieCoins = nil
	assert(RunJudge.finish(ridden(25), without, 125).wheelieCoins == 0)
end)

print("Rewards")

local function award(who, time, pickups, stunts, number, wheelieCoins)
	return RewardService.award(
		who,
		LevelRegistry[number or 1],
		{ time = time, pickups = pickups or 0, stunts = stunts or NONE, wheelieCoins = wheelieCoins or 0 }
	)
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
	assert(award(who, 40).reward.total == 30, "one more star and a replay")
	local slower = award(who, 55)
	assert(slower.reward.total == 10 and not slower.newBest and slower.best == 40 and slower.stars == 1)
	assert(who.levels[1].stars == 2, "lost a star")
end)

test("stunt coins stop at 40", function()
	local one = award(profile(), 20, 5, { frontFlip = 1, backFlip = 1, doubleFlip = 0, bigAir = 1 })
	assert(one.reward.stunts == 15 and one.reward.pickups == 5 and one.reward.total == 130)
	local lots = award(profile(), 20, 0, { frontFlip = 0, backFlip = 0, doubleFlip = 9, bigAir = 0 })
	assert(lots.reward.stunts == 40)
end)

test("a wheelie is worth a coin for each whole second, on top of the stunts", function()
	assert(WheelieCoins(0.9) == 0 and WheelieCoins(1) == 1 and WheelieCoins(3.9) == 3)
	local result = award(profile(), 20, 0, { frontFlip = 0, backFlip = 0, doubleFlip = 9, bigAir = 0 }, 1, 7)
	assert(result.reward.stunts == 40 and result.reward.wheelies == 7 and result.reward.total == 157)
end)

test("2x Coins doubles everything a run earns, and not the star times", function()
	local plain, double = profile(), profile()
	double.passes = { "doubleCoins" }
	local stunts = { frontFlip = 1, backFlip = 0, doubleFlip = 0, bigAir = 0 }
	local one, two = award(plain, 20, 5, stunts), award(double, 20, 5, stunts)
	assert(two.reward.total == 2 * one.reward.total and two.reward.double == one.reward.total and double.coins == 2 * plain.coins)
	assert(two.stars == one.stars and two.time == one.time)
end)

print("Unlocking")

test("a skip opens one level, and does not count as finishing it", function()
	local who = profile()
	assert(Progress.skippable(who) == 1)
	who.skipped = { 1 }
	assert(Progress.isOpen(who, 2) and not Progress.isOpen(who, 3) and Progress.skippable(who) == 2)
	for level = 2, 10 do
		who.levels[level] = { best = 30, stars = 1 }
	end
	assert(not Progress.worldFinished(who, 1), "a skipped level finished a world")
	for level = 1, #LevelRegistry do
		who.levels[level] = { best = 30, stars = 1 }
	end
	assert(Progress.skippable(who) == nil)
end)

test("levels open one after another", function()
	local who = profile()
	assert(Progress.isOpen(who, 1) and not Progress.isOpen(who, 2))
	award(who, 60)
	assert(Progress.isOpen(who, 2) and not Progress.isOpen(who, 3))
end)

print("Garage")

test("bikes cost what they should, and only once", function()
	local who = profile()
	who.coins = 300
	assert(not GarageService.buy(who, "limeRacer"), "bought without enough coins")
	assert(GarageService.buy(who, "bluebolt") and who.coins == 50 and who.bike == "bluebolt")
	assert(not GarageService.buy(who, "bluebolt") and who.coins == 50, "charged twice")
end)

test("bikes that are not for coins cannot be bought or ridden", function()
	local who = profile()
	who.coins = 1e6
	for _, id in { "frost", "goldenChampion", "galaxy", "royalFlame", "ghost", "nothing", 7, {}, 0 / 0 } do
		assert(not GarageService.buy(who, id) and not GarageService.equip(who, id), `got {id}`)
	end
	assert(not GarageService.equip(who, "bluebolt"), "rode a bike that is not theirs")
	assert(who.coins == 1e6 and who.bike == "rookie")
	assert(not GarageService.buy(who, "rookie") and GarageService.equip(who, "rookie"))
end)

test("every bike has its own name and a way to get it", function()
	local seen = {}
	for _, bike in BikeConfig do
		assert(not seen[bike.id], `{bike.id} is there twice`)
		seen[bike.id] = true
		assert(bike.price or bike.world or bike.level or bike.shop, `{bike.id} cannot be had`)
	end
	assert(#BikeConfig == 16)
end)

print("Settings")

test("odd settings are put right", function()
	local settings = Settings.clean({ music = 2, effects = 0 / 0, engine = 0.2, controls = 9, shake = "yes", hints = false })
	local usual = Settings.defaults()
	assert(settings.music == usual.music and settings.effects == usual.effects and settings.engine == 0.2)
	assert(settings.controls == 2 and settings.shake == true and settings.hints == false)
	assert(Settings.clean("nonsense").music == usual.music)
end)

print("Saving")

-- Stands in for a DataStore, with an optional number of failures first.
local function newStore(failures)
	local store = { saves = {}, failures = failures or 0, calls = 0 }
	local function copy(value)
		if type(value) ~= "table" then
			return value
		end
		local result = {}
		for key, item in value do
			result[key] = copy(item)
		end
		return result
	end
	function store:UpdateAsync(key, change)
		self.calls += 1
		if self.failures > 0 then
			self.failures -= 1
			error("not now")
		end
		local value = change(copy(self.saves[key]))
		if value ~= nil then
			self.saves[key] = copy(value)
		end
	end
	return store
end

local clock = 1000
SaveStore.now = function()
	return clock
end
SaveStore.wait = function(seconds)
	clock += seconds
end

test("progress comes back on the next visit", function()
	local store = newStore()
	local who = SaveStore.load(store, 5, "a")
	assert(who.coins == 0 and who.bike == "rookie")
	award(who, 20)
	who.coins += 500
	GarageService.buy(who, "limeRacer")
	who.settings.music = 0.1
	assert(SaveStore.save(store, 5, "a", who, true))
	local again = SaveStore.load(store, 5, "b")
	assert(again.coins == 110 and again.bike == "limeRacer" and again.levels[1].best == 20 and again.levels[1].stars == 3)
	assert(again.settings.music == 0.1 and again.levels[2].best == 0)
	assert(SaveStore.load(store, 6, "c").coins == 0, "mixed up two players")
end)

test("a second server waits for the first to finish", function()
	local store = newStore()
	local first = SaveStore.load(store, 5, "a")
	first.coins = 77
	local usual = SaveStore.wait
	local waits = 0
	SaveStore.wait = function(seconds)
		usual(seconds)
		waits += 1
		if waits == 2 then
			SaveStore.save(store, 5, "a", first, true)
		end
	end
	local second = SaveStore.load(store, 5, "b")
	SaveStore.wait = usual
	assert(second and second.coins == 77, "did not wait for the newest save")
	first.coins = 1
	assert(not SaveStore.save(store, 5, "a", first, false), "an old visit wrote over a new one")
	assert(store.saves.player_5.coins == 77)
end)

test("a server that died does not lock a player out", function()
	local store = newStore()
	SaveStore.load(store, 5, "dead")
	assert(SaveStore.load(store, 5, "soon") == nil, "took a save that is in use")
	clock += 200
	assert(SaveStore.load(store, 5, "later"), "still locked")
end)

test("short failures are retried, and long ones never look like a new player", function()
	assert(SaveStore.load(newStore(3), 5, "a"), "gave up too soon")
	local store = newStore()
	local who = SaveStore.load(store, 5, "a")
	who.coins = 40
	store.failures = 2
	assert(SaveStore.save(store, 5, "a", who, true), "lost a save")
	store.failures = 100
	assert(SaveStore.load(store, 5, "b") == nil, "made up a profile")
	assert(store.saves.player_5.coins == 40)
end)

test("a save from a newer version is left alone", function()
	local store = newStore()
	store.saves.player_5 = { version = SaveData.version + 1, coins = 9 }
	assert(SaveStore.load(store, 5, "a") == nil)
	assert(store.saves.player_5.lock == nil and store.saves.player_5.coins == 9)
end)

test("damaged saves are repaired, and unknown parts kept", function()
	local who = SaveData.read({
		version = 1,
		coins = -5,
		levels = { ["1"] = { best = 20, stars = 9 }, ["2"] = "?", ["3"] = { best = -1, stars = 3 } },
		bikes = { "bluebolt", "bluebolt", 4 },
		bike = "galaxy",
		settings = 3,
	})
	assert(who.coins == 0 and who.levels[1].stars == 3 and who.levels[2].best == 0 and who.levels[3].best == 0)
	assert(#who.bikes == 1 and Progress.riding(who).id == "rookie", "rides a bike that is not theirs")
	local stored = { trails = { "spark" }, levels = { ["50"] = { best = 9, stars = 1 } } }
	SaveData.write(stored, who)
	assert(stored.trails[1] == "spark" and stored.levels["50"].best == 9)
end)

harness.finish()
