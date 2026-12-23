-- Starts the whole client in a stand-in for Roblox and plays it with keys and
-- touches. It cannot show how things look or feel; it catches code that errors.
local fake = require("./fakeRoblox")
local harness = require("./harness")
local test = harness.test

local game = harness.game
local client = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"):FindFirstChild("Client")
local UserInputService = game:GetService("UserInputService")

print("Client")

test("server and client start without errors", function()
	harness.run(game:GetService("ServerScriptService"):FindFirstChild("Server"))
	harness.run(client)
end)

local workspace = game:GetService("Workspace")
local controllers = client:FindFirstChild("Controllers")
local ride = harness.require(controllers:FindFirstChild("RideController")).ride
local input = harness.require(controllers:FindFirstChild("InputController"))
local session = harness.require(controllers:FindFirstChild("SessionController"))
local LevelRegistry = harness.shared("Levels/LevelRegistry")
local hud = fake.playerGui:FindFirstChild("HUD")
local pads = fake.playerGui:FindFirstChild("TouchControls")
local function sheet(gui, name)
	return fake.playerGui:FindFirstChild(gui):FindFirstChild(name)
end
local pausePanel = sheet("PauseScreen", "Pause")
local results = sheet("Results", "Results")
local levels = sheet("Levels", "Levels")
local worlds = sheet("Levels", "Worlds")
local menu = fake.playerGui:FindFirstChild("MainMenu")

local function frames(seconds, fps)
	for _ = 1, seconds * (fps or 60) do
		fake.frame(1 / (fps or 60))
	end
end

local function press(key)
	fake.signalOf(UserInputService, "InputBegan"):Fire({ KeyCode = { Name = key } })
end

local function touch(name)
	local finger = { UserInputType = require("@lune/roblox").Enum.UserInputType.Touch, KeyCode = false }
	fake.signalOf(pads:FindFirstChild(name), "InputBegan"):Fire(finger)
	return function()
		fake.signalOf(UserInputService, "InputEnded"):Fire(finger)
	end
end

-- Taps a button on whichever panel is open.
local function button(text)
	for _, panel in { menu, pausePanel, results, worlds, levels } do
		if (if panel == menu then panel.Enabled else panel.Visible) then
			for _, item in panel:GetDescendants() do
				if item:IsA("TextButton") and (item.Text == text or item.Name == text) then
					fake.signalOf(item, "Activated"):Fire()
					return
				end
			end
		end
	end
	error(`No button {text}`)
end

local function pause()
	fake.signalOf(hud:FindFirstChild("Pause"), "Activated"):Fire()
end

local function shows(panel, text)
	for _, item in panel:GetDescendants() do
		if item:IsA("TextLabel") and item.Text:find(text, 1, true) then
			return true
		end
	end
	return false
end

test("opens on the main menu, with the bike riding behind it", function()
	assert(menu.Enabled and not hud.Enabled and not pads.Enabled, "no menu")
	frames(4)
	assert(ride.demo and ride.progress > 0.05, "nothing is riding")
	assert(session.profile().coins == 0, "the demo earned coins")
	button("GARAGE")
	assert(shows(menu, "later update"), "no notice")
end)

test("the demo never crashes, and starts over at the end", function()
	local restarts, last = 0, ride.progress
	for _ = 1, 60 * 45 do
		frames(1 / 60)
		if ride.progress < last - 0.01 then
			assert(last > 0.98, `crashed at {last}`)
			restarts += 1
		end
		last = ride.progress
	end
	assert(restarts >= 1, "never started over")
end)

test("a tap on a world and then a level starts it", function()
	button("PLAY")
	assert(worlds.Visible and not menu.Enabled, "no worlds")
	button("World2")
	assert(worlds.Visible, "opened a world that is not built yet")
	button("World1")
	assert(levels.Visible and not worlds.Visible, "no levels")
	button("Back")
	button("Back")
	assert(menu.Enabled and not worlds.Visible, "cannot get back to the menu")
	button("PLAY")
	button("World1")
	button("Level7")
	assert(levels.Visible, "started a level that is not built yet")
	for number, level in LevelRegistry do
		assert(shows(levels:FindFirstChild(`Level{number}`, true), level.name), `level {number} is missing`)
	end
	button("Level1")
	assert(not levels.Visible and hud.Enabled and not ride.paused and not ride.demo, "did not start")
end)

test("the clock waits for the first input", function()
	frames(1)
	assert(ride.time == 0 and ride.progress < 0.01, "started by itself")
end)

test("two thumbs work together, and letting go stops", function()
	local go = touch("GO")
	local lean = touch("LEAN FWD")
	local held = input.read()
	assert(held.throttle and held.lean == 1, "missed a finger")
	lean()
	held = input.read()
	assert(held.throttle and held.lean == 0, "lean stuck")
	frames(1)
	assert(ride.progress > 0.005 and ride.time > 0.9, "did not move")
	go()
	assert(not input.read().throttle, "throttle stuck")
end)

test("losing focus lets go of everything", function()
	touch("GO")
	fake.signalOf(UserInputService, "WindowFocusReleased"):Fire()
	assert(not input.read().throttle, "throttle stuck")
end)

test("pause stops the ride and resume continues it", function()
	pause()
	local time, progress = ride.time, ride.progress
	frames(1)
	assert(pausePanel.Visible and ride.time == time and ride.progress == progress, "kept going")
	button("RESUME")
	frames(0.2)
	assert(not pausePanel.Visible and ride.time > time, "did not resume")
end)

test("a crash restarts by itself at the last checkpoint", function()
	pause()
	button("START AGAIN")
	fake.held.W = true
	local checkpoint = LevelRegistry[1].track.checkpoints[1]
	local track = LevelRegistry[1].track
	local share = (checkpoint.x - track.start.x) / (track.finish.x - track.start.x)
	while ride.progress < share + 0.02 do
		frames(0.1)
		assert(ride.time < 30, "never reached the checkpoint")
	end
	fake.held.A = true -- lean back and hold it
	local before = ride.time
	local furthest, restarted = ride.progress, false
	while ride.time < before + 12 do
		frames(1 / 60)
		if ride.progress < furthest - 0.004 then
			restarted = true
			break
		end
		furthest = math.max(furthest, ride.progress)
	end
	fake.held.A = nil
	assert(restarted and math.abs(ride.progress - share) < 0.03, `went back to {ride.progress}, not {share}`)
	assert(ride.time > before, "the clock was reset")
end)

-- Holds GO until the finish line.
local function finish()
	fake.held.W = true
	while not ride.finished do
		frames(0.1, 60)
		assert(ride.time < 120, "never finished")
	end
	frames(1)
	fake.held.W = nil
end

test("the finish shows the time and the server pays out", function()
	pause()
	button("START AGAIN")
	frames(2)
	finish()
	assert(results.Visible and not hud.Enabled, "no results")
	local profile = session.profile()
	local record = profile.levels[1]
	assert(record.stars >= 1 and math.abs(record.best - ride.time) < 0.01, `server says {record.best}, device {ride.time}`)
	assert(ride.coins > 0, "collected no coins")
	assert(profile.coins >= 50 + 20 * record.stars + ride.coins, `only {profile.coins} coins`)
	assert(shows(results, `+{profile.coins} coins`) and shows(results, "NEW BEST TIME!"), "results do not match")
	require("@lune/task").wait(0.8)
	local lit = harness.shared("Config/Theme").UI.yellow
	for star = 1, 3 do
		local label = results:FindFirstChild("Star" .. star, true)
		assert((label.TextColor3 == lit) == (star <= record.stars), `star {star} is wrong`)
	end
end)

test("a retry has a fresh clock, and pays the replay amount", function()
	local before = session.profile().coins
	button("RETRY")
	frames(0.1)
	assert(not ride.finished and ride.time == 0 and ride.coins == 0 and ride.progress < 0.01, "did not reset")
	finish()
	local earned = session.profile().coins - before
	assert(earned >= 10 and earned < 50 + ride.coins, `earned {earned}`)
end)

test("every other level loads, and three more can be finished", function()
	for number = 2, #LevelRegistry do
		if results.Visible then
			button("NEXT LEVEL")
		else
			pause()
			button("LEVELS")
			button(`Level{number}`)
		end
		frames(1)
		assert(shows(hud, LevelRegistry[number].name), `level {number} is not showing`)
		assert(ride.time == 0 and ride.coins == 0, "left over from the last level")
		if number ~= 4 then -- Flip School cannot be finished by holding GO
			finish()
			assert(session.profile().levels[number].stars >= 1, `level {number} was not accepted`)
		else
			fake.held.W = true
			frames(3)
			fake.held.W = nil
		end
	end
	assert(session.profile().levels[4].best == 0, "level 4 counted without being finished")
	button("LEVELS")
	assert(levels.Visible and ride.demo, "no levels")
	button("Back")
	button("Back")
	local total = 0
	for _, record in session.profile().levels do
		total += record.stars
	end
	assert(shows(menu, `{total}/15`) and shows(menu, tostring(session.profile().coins)), "menu is out of date")
	button("PLAY")
	button("World1")
end)

test("does not leave parts behind", function()
	local function visit()
		if not levels.Visible then
			pause()
			button("LEVELS")
		end
		button("Level2")
		fake.held.W = true
		frames(6)
		fake.held.W = nil
		require("@lune/task").wait(1)
		return #workspace:GetDescendants()
	end
	local first = visit()
	visit()
	local last = visit()
	assert(last <= first + 6, `{last - first} extra instances`)
	print(`        ({last} instances in the world)`)
end)

test("no level has too much in it for a tablet", function()
	for number = 1, #LevelRegistry do
		pause()
		button("LEVELS")
		button(`Level{number}`)
		local count = #workspace:GetDescendants()
		print(`        (level {number}: {count} instances)`)
		assert(count < 6500, `{count} instances`)
	end
	pause()
end)

print("Sound")

test("every sound has an original file ready", function()
	local config = harness.shared("Config/SoundConfig")
	for name, entry in config.sounds do
		assert(require("@lune/fs").isFile(`assets/sounds/{entry.file}`), `{name} has no file`)
		assert(entry.id == "" or entry.id:match("^%d+$"), `{name} has a bad ID`)
	end
end)

test("sounds play once they have IDs", function()
	local sound = harness.require(controllers:FindFirstChild("SoundController"))
	local ready = {}
	for name, entry in harness.shared("Config/SoundConfig").sounds do
		ready[name] = table.clone(entry)
		ready[name].id = "1"
	end
	sound.start(ready)
	button("START AGAIN")
	fake.held.W = true
	frames(6)
	local engine = game:GetService("SoundService"):FindFirstChild("engine")
	assert(engine.Playing and engine.PlaybackSpeed > 1, "no engine note")
	pause()
	frames(1)
	assert(not engine.Playing, "the engine runs while paused")
	button("LEVELS")
	button("Level2")
	fake.held.W = true
	finish()
	require("@lune/task").wait(0.8)
	for _, name in { "click", "coin", "land", "checkpoint", "finish", "star", "menuMusic", "rideMusic" } do
		assert(fake.played[name], `{name} never played`)
	end
end)

harness.finish()
