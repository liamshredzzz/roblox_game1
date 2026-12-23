--!strict
-- Client entry point: builds the screens and passes messages between the ride,
-- the screens and the server.

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local EffectsController = require(script.Controllers.EffectsController)
local GameplayHUD = require(script.UI.GameplayHUD)
local InputController = require(script.Controllers.InputController)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local LevelSelect = require(script.UI.LevelSelect)
local ResultsScreen = require(script.UI.ResultsScreen)
local RideController = require(script.Controllers.RideController)
local SessionController = require(script.Controllers.SessionController)
local TouchControls = require(script.UI.TouchControls)

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

-- Roblox's own thumbstick, player list and so on would sit on top of ours.
GuiService.TouchControlsEnabled = false
for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Health, Enum.CoreGuiType.EmotesMenu } do
	-- Can fail for a moment while Roblox is still loading. Only cosmetic.
	pcall(function()
		StarterGui:SetCoreGuiEnabled(kind, false)
	end)
end

local world = Instance.new("Folder")
world.Name = "World"
world.Parent = Workspace

local ride = RideController.ride
local current = LevelRegistry[1]

local function showRiding(riding: boolean)
	GameplayHUD.setVisible(riding)
	TouchControls.setVisible(riding)
end

local function setPaused(paused: boolean)
	if paused ~= ride.paused then
		RideController.setPaused(paused)
		SessionController.send(if paused then "pause" else "resume")
	end
end

-- Closes every panel and gets back to riding.
local function resume()
	setPaused(false)
	GameplayHUD.setPaused(false)
	ResultsScreen.close()
	LevelSelect.setVisible(false)
	showRiding(true)
end

local function restart()
	resume()
	SessionController.send("start", current.number)
	RideController.restart()
end

local function play(level: LevelRegistry.Level)
	current = level
	GameplayHUD.setLevel(level)
	RideController.load(level)
	restart()
end

local function pause()
	if ride.finished or LevelSelect.isOpen() then
		return
	end
	setPaused(true)
	GameplayHUD.setPaused(true)
	showRiding(false)
end

local function retry()
	if not ride.finished and not LevelSelect.isOpen() then
		resume()
		RideController.retry()
	end
end

local function chooseLevel()
	setPaused(true)
	GameplayHUD.setPaused(false)
	ResultsScreen.close()
	showRiding(false)
	LevelSelect.setVisible(true)
end

local function nextLevel()
	play(LevelRegistry[math.min(current.number + 1, #LevelRegistry)])
end

EffectsController.start(world)
TouchControls.start(playerGui)
GameplayHUD.start(playerGui, {
	pause = pause,
	resume = resume,
	retry = retry,
	restart = restart,
	levels = chooseLevel,
})
ResultsScreen.start(playerGui, { next = nextLevel, retry = restart, levels = chooseLevel })
LevelSelect.start(playerGui, play)

SessionController.start(function()
	LevelSelect.refresh(SessionController.profile())
end, ResultsScreen.fill)
LevelSelect.refresh(SessionController.profile())

RideController.start(world, {
	go = function()
		SessionController.send("go")
	end,
	checkpoint = function(number)
		SessionController.send("checkpoint", number)
	end,
	finish = function(claim)
		showRiding(false)
		ResultsScreen.open(current, claim.time)
		SessionController.send("finish", claim)
	end,
})

InputController.start()
InputController.onKey({ Enum.KeyCode.R, Enum.KeyCode.ButtonY }, function()
	if ride.finished then
		restart()
	else
		retry()
	end
end)
InputController.onKey({ Enum.KeyCode.P, Enum.KeyCode.ButtonStart }, function()
	if not ride.paused then
		pause()
	elseif not LevelSelect.isOpen() then
		resume()
	end
end)
InputController.onKey({ Enum.KeyCode.Return }, function()
	if ResultsScreen.isOpen() then
		nextLevel()
	end
end)
GuiService.MenuOpened:Connect(pause)

play(current)
chooseLevel()

-- After Roblox's own camera scripts, so that ours has the last word.
RunService:BindToRenderStep("FlipRush", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	RideController.update(dt)
	GameplayHUD.update(ride.time, ride.progress, ride.started, ride.coins)
	TouchControls.update()
end)
