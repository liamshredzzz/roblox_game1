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

local Curtain = require(script.UI.Curtain)
local EffectsController = require(script.Controllers.EffectsController)
local GameplayHUD = require(script.UI.GameplayHUD)
local InputController = require(script.Controllers.InputController)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local LevelSelect = require(script.UI.LevelSelect)
local MainMenu = require(script.UI.MainMenu)
local ResultsScreen = require(script.UI.ResultsScreen)
local RideController = require(script.Controllers.RideController)
local SessionController = require(script.Controllers.SessionController)
local SoundController = require(script.Controllers.SoundController)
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
	showRiding(true)
end

local function restart()
	resume()
	SessionController.send("start", current.number)
	RideController.restart()
end

local function play(level: LevelRegistry.Level)
	current = level
	Curtain.lift()
	MainMenu.setVisible(false)
	LevelSelect.hide()
	GameplayHUD.setLevel(level)
	RideController.load(level)
	SoundController.playMusic("rideMusic")
	restart()
end

local function pause()
	if ride.finished or ride.demo then
		return
	end
	setPaused(true)
	GameplayHUD.setPaused(true)
	showRiding(false)
end

local function retry()
	if not ride.finished and not ride.demo then
		resume()
		RideController.retry()
	end
end

-- Leaves the ride for the menus, with the bike riding by itself behind them.
local function leave()
	if ride.demo then
		return
	end
	Curtain.lift()
	GameplayHUD.setPaused(false)
	ResultsScreen.close()
	showRiding(false)
	RideController.load(current, true)
	SoundController.playMusic("menuMusic")
end

local function chooseLevel()
	leave()
	MainMenu.setVisible(false)
	LevelSelect.showLevels(current.number)
end

local function openMenu()
	leave()
	LevelSelect.hide()
	MainMenu.setVisible(true)
end

local function openWorlds()
	MainMenu.setVisible(false)
	LevelSelect.showWorlds()
end

local function nextLevel()
	play(LevelRegistry[math.min(current.number + 1, #LevelRegistry)])
end

SoundController.start()
Curtain.start(playerGui)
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
LevelSelect.start(playerGui, play, openMenu)
MainMenu.start(playerGui, openWorlds)

local function showProfile()
	local profile = SessionController.profile()
	LevelSelect.refresh(profile)
	MainMenu.refresh(profile, #LevelRegistry * 3)
end
SessionController.start(showProfile, ResultsScreen.fill)
showProfile()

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
	if ride.demo then
		return
	elseif ride.finished then
		restart()
	else
		retry()
	end
end)
InputController.onKey({ Enum.KeyCode.P, Enum.KeyCode.ButtonStart }, function()
	if not ride.paused then
		pause()
	else
		resume()
	end
end)
InputController.onKey({ Enum.KeyCode.Return }, function()
	if ResultsScreen.isOpen() then
		nextLevel()
	elseif MainMenu.isOpen() then
		openWorlds()
	end
end)
GuiService.MenuOpened:Connect(pause)

showRiding(false)
RideController.load(current, true)
SoundController.playMusic("menuMusic")
openMenu()

-- After Roblox's own camera scripts, so that ours has the last word.
RunService:BindToRenderStep("FlipRush", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	RideController.update(dt)
	if not ride.demo then
		GameplayHUD.update(ride.time, ride.progress, ride.started, ride.coins)
		TouchControls.update()
	end
end)
