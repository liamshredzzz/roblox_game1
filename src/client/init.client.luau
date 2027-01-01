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
local TextChatService = game:GetService("TextChatService")
local Workspace = game:GetService("Workspace")

local Curtain = require(script.UI.Curtain)
local CameraController = require(script.Controllers.CameraController)
local EffectsController = require(script.Controllers.EffectsController)
local GarageScene = require(script.Builders.GarageScene)
local GarageScreen = require(script.UI.GarageScreen)
local GameplayHUD = require(script.UI.GameplayHUD)
local InputController = require(script.Controllers.InputController)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local LevelSelect = require(script.UI.LevelSelect)
local MainMenu = require(script.UI.MainMenu)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)
local ResultsScreen = require(script.UI.ResultsScreen)
local RideController = require(script.Controllers.RideController)
local SessionController = require(script.Controllers.SessionController)
local Settings = require(ReplicatedStorage.Shared.Rules.Settings)
local SettingsScreen = require(script.UI.SettingsScreen)
local Shop = require(ReplicatedStorage.Shared.Rules.Shop)
local ShopScreen = require(script.UI.ShopScreen)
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
local afterShop: (() -> ())? = nil -- goes back to wherever the shop was opened from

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

-- True once the player's progress is here; until then, says so.
local function isLoaded(): boolean
	if not SessionController.isReady() then
		MainMenu.notify("Loading your progress...")
		return false
	end
	return true
end

local function openWorlds()
	if not isLoaded() then
		return
	end
	MainMenu.setVisible(false)
	LevelSelect.showWorlds()
end

local function nextLevel()
	local number = math.min(current.number + 1, #LevelRegistry)
	-- Usually the level just finished has opened this one, even if the server has
	-- yet to say so.
	if ResultsScreen.wasRefused() and not Progress.isOpen(SessionController.profile(), number) then
		chooseLevel()
	else
		play(LevelRegistry[number])
	end
end

local function openGarage()
	if not isLoaded() then
		return
	end
	MainMenu.setVisible(false)
	Curtain.lift()
	GarageScene.open(Shop.look(SessionController.profile()), world)
	GarageScreen.open()
end

local function closeGarage()
	Curtain.lift()
	GarageScreen.close()
	GarageScene.close()
	MainMenu.setVisible(true)
end

local function openShop(back: () -> (), item: string?)
	afterShop = back
	Curtain.lift()
	GarageScene.open(Shop.look(SessionController.profile()), world)
	ShopScreen.open(item)
end

local function closeShop()
	Curtain.lift()
	ShopScreen.close()
	GarageScene.close()
	if afterShop then
		afterShop()
	end
end

local function shopFromMenu()
	if isLoaded() then
		MainMenu.setVisible(false)
		openShop(function()
			MainMenu.setVisible(true)
		end)
	end
end

local function shopFromGarage(item: string)
	GarageScreen.close()
	GarageScene.close()
	openShop(openGarage, item)
end

-- The ride waits, and is still paused on the way back.
local function shopFromRide()
	if ride.finished or ride.demo or not SessionController.isReady() then
		return
	end
	pause()
	GameplayHUD.setPaused(false)
	openShop(pause)
end

local function openSettings()
	if isLoaded() then
		SettingsScreen.open(SessionController.profile().settings)
	end
end

local function applySettings(settings: Settings.Settings)
	SoundController.setVolume("Music", settings.music)
	SoundController.setVolume("Effects", settings.effects)
	SoundController.setVolume("Interface", settings.effects)
	SoundController.setVolume("Engine", settings.engine)
	TouchControls.setSize(settings.controls)
	CameraController.setShake(settings.shake and not settings.reduced)
	EffectsController.setReduced(settings.reduced)
	RideController.setCalm(settings.reduced)
	ResultsScreen.setCalm(settings.reduced)
	RideController.setAutoRestart(settings.autoRestart)
	GameplayHUD.setHints(settings.hints)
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
	settings = openSettings,
	shop = shopFromRide,
})
ResultsScreen.start(playerGui, { next = nextLevel, retry = restart, levels = chooseLevel })
LevelSelect.start(playerGui, play, openMenu)
MainMenu.start(playerGui, { play = openWorlds, garage = openGarage, shop = shopFromMenu, settings = openSettings })
GarageScreen.start(playerGui, SessionController.profile(), {
	show = function(bike)
		GarageScene.show(Shop.look(SessionController.profile(), nil, bike))
	end,
	buy = function(id)
		SessionController.send("buy", id)
	end,
	equip = function(id)
		SessionController.send("equip", id)
	end,
	shop = shopFromGarage,
	back = closeGarage,
})
ShopScreen.start(playerGui, SessionController.profile(), {
	show = GarageScene.show,
	send = SessionController.shop,
	back = closeShop,
})
SettingsScreen.start(playerGui, applySettings, function(settings)
	SessionController.profile().settings = settings
	SessionController.send("settings", settings)
end)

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

local function showProfile()
	local profile = SessionController.profile()
	LevelSelect.refresh(profile)
	MainMenu.refresh(profile, #LevelRegistry * 3)
	GarageScreen.refresh(profile)
	ShopScreen.refresh(profile)
	RideController.setLook(Shop.look(profile))
	if not SettingsScreen.isOpen() then
		applySettings(profile.settings)
	end
end
SessionController.start(showProfile, ResultsScreen.fill)
showProfile()

InputController.start()
InputController.onKey({ Enum.KeyCode.R, Enum.KeyCode.ButtonY }, function()
	if ride.demo or ShopScreen.isOpen() then
		return
	elseif ride.finished then
		restart()
	else
		retry()
	end
end)
InputController.onKey({ Enum.KeyCode.P, Enum.KeyCode.ButtonStart }, function()
	if SettingsScreen.isOpen() then
		SettingsScreen.close()
	elseif ShopScreen.isOpen() then
		closeShop()
	elseif not ride.paused then
		pause()
	else
		resume()
	end
end)
InputController.onKey({ Enum.KeyCode.Return }, function()
	if ResultsScreen.isOpen() then
		nextLevel()
	elseif MainMenu.isOpen() and not SettingsScreen.isOpen() then
		openWorlds()
	end
end)
InputController.onKey({ Enum.KeyCode.ButtonB }, function()
	if ShopScreen.isOpen() then
		closeShop()
	end
end)
for key, by in { [Enum.KeyCode.ButtonL1] = -1, [Enum.KeyCode.ButtonR1] = 1 } do
	InputController.onKey({ key }, function()
		if ShopScreen.isOpen() then
			ShopScreen.step(by)
		end
	end)
end
GuiService.MenuOpened:Connect(function()
	if not ShopScreen.isOpen() then
		pause()
	end
end)

-- VIPs have a tag by their name in the chat. The server says who they are.
TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
	local source = message.TextSource
	local sender = if source then Players:GetPlayerByUserId(source.UserId) else nil
	if not sender or sender:GetAttribute("VIP") ~= true then
		return nil
	end
	local properties = Instance.new("TextChatMessageProperties")
	properties.PrefixText = `<font color="#FFD24A"><b>[VIP]</b></font> {message.PrefixText}`
	return properties
end

showRiding(false)
RideController.load(current, true)
SoundController.playMusic("menuMusic")
openMenu()

-- After Roblox's own camera scripts, so that ours has the last word.
RunService:BindToRenderStep("FlipRush", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	if ShopScreen.isOpen() then
		ShopScreen.update()
		GarageScene.update(dt, ShopScreen.area())
		SoundController.engine(false, 0, false, false, dt) -- it may have been running
		return
	elseif GarageScreen.isOpen() then
		GarageScene.update(dt)
		return
	end
	RideController.update(dt)
	if not ride.demo then
		GameplayHUD.update(ride.time, ride.progress, ride.started, ride.coins, RideController.isWaiting())
		GameplayHUD.setWheelie(ride.wheelie.seconds, ride.wheelie.coins, ride.wheelie.paid)
		TouchControls.update()
	end
end)
