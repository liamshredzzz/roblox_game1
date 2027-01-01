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
local server = harness.require(
	game:GetService("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Services"):FindFirstChild("ProfileService")
)
local LevelRegistry = harness.shared("Levels/LevelRegistry")
local TrackBuilder = harness.shared("Levels/TrackBuilder")
local bot = require("./bot")

-- Lets the bot see the bike that the client is riding.
local Sim = harness.shared("Physics/MotorcycleSimulation")
local spawn, bike = Sim.spawn, nil
Sim.spawn = function(...)
	bike = spawn(...)
	return bike
end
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
local garage = fake.playerGui:FindFirstChild("Garage")
local settings = sheet("Settings", "Settings")
local shop = fake.playerGui:FindFirstChild("Shop")

local function frames(seconds, fps)
	for _ = 1, seconds * (fps or 60) do
		fake.frame(1 / (fps or 60))
	end
end

local function press(key)
	fake.signalOf(UserInputService, "InputBegan"):Fire({ KeyCode = harness.Enum.KeyCode[key] })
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
	for _, panel in { settings, shop, garage, menu, pausePanel, results, worlds, levels } do
		if (if panel:IsA("ScreenGui") then panel.Enabled else panel.Visible) then
			for _, item in panel:GetDescendants() do
				local face = item:IsA("TextButton") and item:FindFirstChild("Face")
				local label = face and face:FindFirstChild("Label")
				if item:IsA("TextButton") and (item.Name == text or label and label.Text == text) then
					fake.signalOf(item, "Activated"):Fire()
					return
				end
			end
		end
	end
	error(`No button {text}`)
end

local function pause()
	fake.signalOf(hud:FindFirstChild("Pause", true), "Activated"):Fire()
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
	button("LEADERBOARDS")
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
	button("World5")
	button("Level41")
	assert(levels.Visible, "started a level in a world that has not been reached")
	button("Back")
	button("World1")
	assert(levels.Visible and not worlds.Visible, "no levels")
	button("Back")
	button("Back")
	assert(menu.Enabled and not worlds.Visible, "cannot get back to the menu")
	button("PLAY")
	button("World1")
	button("Level7")
	button("Level2")
	assert(levels.Visible, "started a level that is not open yet")
	for number = 1, 10 do
		local level = LevelRegistry[number]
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

test("a held button shrinks, and grows back", function()
	local face = pads:FindFirstChild("GO"):FindFirstChild("Face")
	frames(1 / 60)
	local up = face.Size.Y.Scale
	local go = touch("GO")
	frames(1 / 60)
	assert(face.Size.Y.Scale < up, "did not shrink")
	go()
	frames(1 / 60)
	assert(face.Size.Y.Scale == up, "stuck small")
end)

test("the riding buttons fit on a phone and a tablet", function()
	local camera = fake.camera
	local usual = camera.ViewportSize
	local Vector2 = require("@lune/roblox").Vector2
	for _, view in { Vector2.new(568, 320), Vector2.new(740, 360), Vector2.new(1024, 768), Vector2.new(1366, 1024) } do
		camera.ViewportSize = view
		fake.signalOf(camera, "ViewportSize"):Fire()
		local across = 0
		for _, name in { "LEAN BACK", "LEAN FWD", "BRAKE", "GO" } do
			local size = pads:FindFirstChild(name).Size.X.Offset
			assert(size >= 60, `{name} is only {size} wide`)
			across += size
		end
		assert(across < view.X * 0.7, `they cover {across} of {view.X}`)
	end
	camera.ViewportSize = usual
	fake.signalOf(camera, "ViewportSize"):Fire()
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
		local want = bot.input(track, bike, {})
		fake.held.A = want.lean < 0 or nil
		fake.held.D = want.lean > 0 or nil
		frames(1 / 60)
		assert(ride.time < 60, "never reached the checkpoint")
	end
	fake.held.D = nil
	fake.held.A = true -- lean back and hold it
	local before = ride.time
	local furthest, restarted = ride.progress, false
	while ride.time < before + 12 do
		frames(1 / 60)
		if ride.progress < furthest - 0.02 then
			restarted = true
			break
		end
		furthest = math.max(furthest, ride.progress)
	end
	fake.held.A = nil
	-- It may have wobbled on to a later checkpoint first
	local near = false
	for _, marker in track.checkpoints do
		local at = (marker.x - track.start.x) / (track.finish.x - track.start.x)
		near = near or math.abs(ride.progress - at) < 0.03
	end
	assert(restarted and near, `went back to {ride.progress}`)
	assert(ride.time > before, "the clock was reset")
end)

-- Rides to the finish line with the keys.
local function finish(number)
	local track = LevelRegistry[number or 1].track
	local moving = bot.needsPlan(track)
	local geometry = TrackBuilder.createGeometry(track)
	local options = { memory = { tries = 0 } }
	while not ride.finished do
		local want = if moving then bot.careful(track, geometry, bike, options) else bot.input(track, bike, {})
		fake.held.W = want.throttle or nil
		fake.held.S = want.brake or nil
		fake.held.A = want.lean < 0 or nil
		fake.held.D = want.lean > 0 or nil
		frames(1 / 60)
		assert(ride.time < 120, "never finished")
	end
	fake.held.W, fake.held.S, fake.held.A, fake.held.D = nil, nil, nil, nil
	frames(1)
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

test("the first world can be ridden from end to end", function()
	for number = 2, 10 do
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
		if number ~= 4 then -- left unfinished, to see that the next one stays shut
			finish(number)
			assert(session.profile().levels[number].stars >= 1, `level {number} was not accepted`)
		else
			-- Next level must stay shut until it is.
			fake.held.W = true
			frames(3)
			fake.held.W = nil
			pause()
			button("LEVELS")
			button("Level5")
			assert(levels.Visible, "level 5 is open too soon")
			assert(shows(levels, "Finish level 4"), "does not say how to open level 5")
			server.get(fake.player).levels[4] = { best = 50, stars = 2 }
			session.send("hello")
			button("Level5")
			frames(0.1)
			pause()
		end
	end
	button("LEVELS")
	assert(levels.Visible and ride.demo, "no levels")
	button("Back")
	button("Back")
	local total = 0
	for _, record in session.profile().levels do
		total += record.stars
	end
	assert(shows(menu, `{total}/{#LevelRegistry * 3}`) and shows(menu, tostring(session.profile().coins)), "menu is out of date")
	button("PLAY")
	button("World1")
end)

test("a bike can be bought and ridden, and settings changed", function()
	button("Back")
	button("Back")
	local before = session.profile().coins
	button("GARAGE")
	assert(garage.Enabled and workspace.World:FindFirstChild("Garage"), "no garage")
	frames(1)
	button("Next")
	assert(shows(garage, "BLUEBOLT") and before >= 250, `only {before} coins`)
	button("Action")
	assert(session.profile().bike == "bluebolt" and session.profile().coins == before - 250, "not bought")
	assert(shows(garage, "You are riding this one"))
	button("Bike12")
	assert(shows(garage, "Find it in the shop"))
	button("Action")
	assert(shop.Enabled and not garage.Enabled and shows(shop, "ROYAL FLAME"), "did not go to the bike in the shop")
	button("Back")
	assert(garage.Enabled and not shop.Enabled, "did not come back from the shop")
	assert(session.profile().bike == "bluebolt", "rode a locked bike")
	button("Back")
	assert(menu.Enabled and not workspace.World:FindFirstChild("Garage"), "left the garage behind")

	button("SETTINGS")
	fake.signalOf(settings:FindFirstChild("Camera shake", true):FindFirstChild("Switch"), "Activated"):Fire()
	button("Size")
	button("DONE")
	assert(not settings.Visible and menu.Enabled)
	assert(session.profile().settings.shake == false and session.profile().settings.controls == 3)
	button("PLAY")
	button("World1")
end)

test("without automatic restarts, a crash waits for the button", function()
	button("Back")
	button("Back")
	button("SETTINGS")
	fake.signalOf(settings:FindFirstChild("Ride again after a crash", true):FindFirstChild("Switch"), "Activated"):Fire()
	button("DONE")
	button("PLAY")
	button("World1")
	button("Level4")
	fake.held.W = true
	fake.held.A = true
	local hint = "Tap the round arrow"
	for _ = 1, 60 * 20 do
		frames(1 / 60)
		if shows(hud, hint) then
			break
		end
	end
	assert(shows(hud, hint), "never crashed")
	frames(3)
	fake.held.W, fake.held.A = nil, nil
	assert(shows(hud, hint), "restarted by itself")
	fake.signalOf(hud:FindFirstChild("Retry", true), "Activated"):Fire()
	frames(0.2)
	assert(not shows(hud, hint), "still waiting")
	pause()
	button("SETTINGS")
	fake.signalOf(settings:FindFirstChild("Ride again after a crash", true):FindFirstChild("Switch"), "Activated"):Fire()
	button("DONE")
	button("RESUME")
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
	local record = server.get(fake.player).levels
	for number = 1, #LevelRegistry - 1 do
		if record[number].best == 0 then
			record[number] = { best = 50, stars = 1 }
		end
	end
	session.send("hello")
	for number = 1, #LevelRegistry do
		pause()
		button("LEVELS")
		button("Back")
		button(`World{(number - 1) // 10 + 1}`)
		button(`Level{number}`)
		assert(shows(hud, LevelRegistry[number].name), `level {number} did not open`)
		frames(0.5)
		local count = #workspace:GetDescendants()
		print(`        (level {number}: {count} instances)`)
		assert(count < 7500, `{count} instances`)
	end
	pause()
end)

test("every bike can be built, stays light and has its wheels the right size", function()
	local roblox = require("@lune/roblox")
	local builder = harness.require(client:FindFirstChild("Builders"):FindFirstChild("BikeBuilder"))
	local wheel = harness.shared("Config/PhysicsConfig").wheelRadius
	local far = roblox.Vector3.new(100, 0, 0)
	for _, item in harness.shared("Config/BikeConfig") do
		local made = builder.build(workspace, item.paint)
		made.move(roblox.CFrame.new(), -far, 0, far, 0, { lean = 0, limbs = 0 })
		local count, reach = 0, 0
		for _, part in made.model:GetDescendants() do
			if part:IsA("BasePart") then
				count += 1
				local top = (part.CFrame * roblox.CFrame.new(0, part.Size.Y / 2, 0)).Position
				if top.X > 90 and math.abs(top.Z) < 0.01 then -- on the front wheel
					reach = math.max(reach, (top - far).Magnitude)
				end
			end
		end
		made.model:Destroy()
		assert(count <= 490, `{item.name} has {count} parts`)
		assert(reach > wheel - 0.05 and reach <= wheel, `{item.name} has wheels {reach} in radius`)
	end
end)

test("the shocks at both ends squash and stretch with the wheels", function()
	local roblox = require("@lune/roblox")
	local builder = harness.require(client:FindFirstChild("Builders"):FindFirstChild("BikeBuilder"))
	local config = harness.shared("Config/PhysicsConfig")
	local coil = harness.shared("Config/Theme").Bike.spring
	local made = builder.build(workspace, harness.shared("Config/BikeConfig")[1].paint)
	-- How far the coils at one end of the bike reach, from the lowest to the highest
	local function reach(squeezed, side)
		local axle = config.wheelY + squeezed
		made.move(roblox.CFrame.new(), roblox.Vector3.new(-config.wheelX, axle, 0), 0, roblox.Vector3.new(config.wheelX, axle, 0), 0, { lean = 0, limbs = 0 })
		local low, high = math.huge, -math.huge
		for _, part in made.model:GetChildren() do
			if part:IsA("BasePart") and part.Color == coil and math.abs(part.Size.X - 0.075 * config.size) < 1e-3 and part.CFrame.Position.X * side > 0 then
				low, high = math.min(low, part.CFrame.Position.Y), math.max(high, part.CFrame.Position.Y)
			end
		end
		return high - low
	end
	for _, side in { -1, 1 } do
		local long, short = reach(0, side), reach(config.suspensionTravel, side)
		assert(long > 1 and short < long * 0.75, `{side}: from {long} to {short}`)
	end
	made.model:Destroy()
end)

print("Sound")

test("every sound has an original file ready", function()
	local config = harness.shared("Config/SoundConfig")
	for name, entry in config.sounds do
		assert(require("@lune/fs").isFile(`assets/sounds/{entry.file}`), `{name} has no file`)
		assert(entry.id == "" or entry.id:match("^%d+$"), `{name} has a bad ID`)
	end
end)

test("every sound has its own ID, and the game uses it", function()
	local folder = game:GetService("SoundService")
	local seen = {}
	for name, entry in harness.shared("Config/SoundConfig").sounds do
		if entry.id ~= "" then -- a new or changed sound is silent until it is uploaded
			assert(not seen[entry.id], `{name} shares its ID with another sound`)
			seen[entry.id] = true
			assert(folder:FindFirstChild(name).SoundId == `rbxassetid://{entry.id}`, `{name} plays the wrong thing`)
		end
	end
	for _, name in { "menuMusic", "rideMusic", "click", "coin", "land" } do
		assert(fake.played[name], `{name} never played`)
	end
	for _, group in folder:GetChildren() do
		assert(not group:IsA("SoundGroup") or group.Volume > 0, `{group.Name} is turned down to nothing`)
	end
end)

test("the engine follows the throttle and changes gear", function()
	local sound = harness.require(controllers:FindFirstChild("SoundController"))
	local top = harness.shared("Config/PhysicsConfig").maxSpeed
	local folder = game:GetService("SoundService")
	for _, old in folder:GetChildren() do
		old.Parent = nil
	end
	local entries = table.clone(harness.shared("Config/SoundConfig").sounds)
	for _, name in { "engine", "idle" } do
		entries[name] = table.clone(entries[name])
		entries[name].id = "1"
	end
	sound.start(entries)
	local engine, idle = folder:FindFirstChild("engine"), folder:FindFirstChild("idle")
	local function run(seconds, speed, throttle, airborne, running)
		for _ = 1, seconds * 60 do
			sound.engine(running ~= false, speed, throttle, airborne == true, 1 / 60)
		end
	end
	run(1, 0, false)
	assert(idle.Playing and not engine.Playing, "no ticking over at a standstill")
	run(1, 0, true)
	assert(engine.Playing and engine.Volume > 0.5 and not idle.Playing, "the throttle does nothing")
	local drops, before = 0, engine.PlaybackSpeed
	local falling = false
	for step = 1, 240 do
		run(1 / 60, top * step / 240, true)
		local now = engine.PlaybackSpeed < before - 0.005
		drops += if now and not falling then 1 else 0
		falling, before = now, engine.PlaybackSpeed
	end
	assert(drops == 4, `{drops} changes of gear on the way to top speed`)
	run(1, top, true, true)
	assert(engine.PlaybackSpeed > before, "does not rev up in the air")
	run(1, top, false)
	assert(idle.Volume > engine.Volume, "still pulling off the throttle")
	run(1, 0, false, false, false)
	assert(not engine.Playing and not idle.Playing, "runs when it should be off")
end)

test("sounds play once they have IDs", function()
	local sound = harness.require(controllers:FindFirstChild("SoundController"))
	local ready = {}
	for name, entry in harness.shared("Config/SoundConfig").sounds do
		ready[name] = table.clone(entry)
		ready[name].id = "1"
	end
	for _, old in game:GetService("SoundService"):GetChildren() do
		old.Parent = nil
	end
	table.clear(fake.played)
	sound.start(ready)
	button("START AGAIN")
	fake.held.W = true
	frames(3)
	local engine = game:GetService("SoundService"):FindFirstChild("engine")
	assert(engine.Playing and engine.Volume > 0.3, "no engine note")
	pause()
	frames(1)
	assert(not engine.Playing, "the engine runs while paused")
	button("LEVELS")
	button("Back")
	button("World1")
	button("Level2")
	finish(2)
	require("@lune/task").wait(0.8)
	for _, name in { "click", "coin", "land", "checkpoint", "finish", "star", "menuMusic", "rideMusic" } do
		assert(fake.played[name], `{name} never played`)
	end
end)

print("Leaving and coming back")

test("leaving saves everything, and coming back finds it", function()
	local before = session.profile()
	local Players = game:GetService("Players")
	fake.signalOf(Players, "PlayerRemoving"):Fire(fake.player)
	assert(server.get(fake.player) == nil)
	local key, stored = next(fake.saves)
	assert(key and stored.coins == before.coins and stored.lock == nil, "not saved")
	fake.signalOf(Players, "PlayerAdded"):Fire(fake.player)
	local after = session.profile()
	assert(after ~= before and after.coins == before.coins and after.bike == "bluebolt" and after.levels[1].best == before.levels[1].best)
	fake.shutDown()
	assert(fake.saves[key].lock == nil, "shutting down did not let go of the save")
end)

harness.finish()
