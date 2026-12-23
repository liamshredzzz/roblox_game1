--!strict
-- Client entry point: builds the world and runs the ride.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local EffectsController = require(script.Controllers.EffectsController)
local EnvironmentBuilder = require(script.Builders.EnvironmentBuilder)
local GameplayHUD = require(script.UI.GameplayHUD)
local InputController = require(script.Controllers.InputController)
local RideController = require(script.Controllers.RideController)
local TestTrack = require(ReplicatedStorage.Shared.Levels.TestTrack)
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

local environment = EnvironmentBuilder.build(TestTrack, world)
EffectsController.start(world)

local ride = RideController.ride

local function closePanel()
	RideController.setPaused(false)
	GameplayHUD.hidePanel()
	TouchControls.setVisible(true)
end

local function pause()
	if not ride.finished then
		RideController.setPaused(true)
		GameplayHUD.showPause()
		TouchControls.setVisible(false)
	end
end

local function retry()
	if not ride.finished then
		closePanel()
		RideController.retry()
	end
end

local function restart()
	closePanel()
	RideController.restart()
end

InputController.start()
InputController.onKey({ Enum.KeyCode.R, Enum.KeyCode.ButtonY }, retry)
InputController.onKey({ Enum.KeyCode.P, Enum.KeyCode.ButtonStart }, function()
	if ride.paused then
		closePanel()
	else
		pause()
	end
end)
InputController.onKey({ Enum.KeyCode.Return }, function()
	if ride.finished then
		restart()
	end
end)
GuiService.MenuOpened:Connect(pause)

TouchControls.start(playerGui)
GameplayHUD.start(playerGui, TestTrack.name, {
	pause = pause,
	resume = closePanel,
	retry = retry,
	restart = restart,
})
RideController.start(TestTrack, world, function(time)
	GameplayHUD.showFinish(time)
	TouchControls.setVisible(false)
end)

-- After Roblox's own camera scripts, so that ours has the last word.
RunService:BindToRenderStep("FlipRush", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local cameraX, cameraY = RideController.update(dt)
	environment.follow(cameraX, cameraY)
	GameplayHUD.update(ride.time, ride.progress, ride.started)
	TouchControls.update()
end)
