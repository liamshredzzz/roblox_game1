-- Starts the whole client in a stand-in for Roblox and plays it with keys and
-- touches. It cannot show how things look or feel; it catches code that errors.
local fake = require("./fakeRoblox")
local harness = require("./harness")
local test = harness.test

local game = harness.game
local client = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"):FindFirstChild("Client")
local UserInputService = game:GetService("UserInputService")

print("Client")

test("starts without errors", function()
	harness.run(client)
end)

local workspace = game:GetService("Workspace")
local ride = harness.require(client:FindFirstChild("Controllers"):FindFirstChild("RideController")).ride
local input = harness.require(client:FindFirstChild("Controllers"):FindFirstChild("InputController"))
local hud = fake.playerGui:FindFirstChild("HUD")
local overlay = fake.playerGui:FindFirstChild("Panels"):FindFirstChild("Overlay")
local pads = fake.playerGui:FindFirstChild("TouchControls")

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

local function button(text)
	for _, item in overlay:GetDescendants() do
		if item:IsA("TextButton") and item.Text == text then
			fake.signalOf(item, "Activated"):Fire()
			return
		end
	end
	error(`No button {text}`)
end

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
	fake.signalOf(hud:FindFirstChild("Pause"), "Activated"):Fire()
	local time, progress = ride.time, ride.progress
	frames(1)
	assert(overlay.Visible and ride.time == time and ride.progress == progress, "kept going")
	button("RESUME")
	frames(0.2)
	assert(not overlay.Visible and ride.time > time, "did not resume")
end)

test("a crash restarts by itself at the last checkpoint", function()
	button("START AGAIN")
	fake.held.W = true
	while ride.progress < 0.28 do
		frames(0.1)
		assert(ride.time < 30, "never reached the checkpoint")
	end
	local passed = ride.progress
	fake.held.A = true -- lean back and hold it
	local before = ride.time
	local furthest, restarted = ride.progress, false
	while ride.time < before + 6 do
		frames(1 / 60)
		if ride.progress < furthest - 0.004 then
			restarted = true
			break
		end
		furthest = math.max(furthest, ride.progress)
	end
	fake.held.A = nil
	assert(restarted and ride.progress > passed - 0.12, "did not go back to the checkpoint")
	assert(ride.time > before, "the clock was reset")
end)

test("reaches the finish, then starts again with a fresh clock", function()
	while not ride.finished do
		frames(0.1, 30)
		assert(ride.time < 90, "never finished")
	end
	frames(3)
	assert(overlay.Visible, "no finish panel")
	button("START AGAIN")
	fake.held.W = nil
	frames(0.1)
	assert(not ride.finished and ride.time == 0 and ride.progress < 0.01, "did not reset")
end)

test("does not leave parts behind", function()
	local count = #workspace:GetDescendants()
	button("START AGAIN")
	fake.held.W = true
	frames(8)
	fake.held.W = nil
	button("START AGAIN")
	require("@lune/task").wait(1)
	local after = #workspace:GetDescendants()
	assert(after <= count + 6, `{after - count} extra instances`)
	print(`        ({after} instances in the world)`)
end)

harness.finish()
