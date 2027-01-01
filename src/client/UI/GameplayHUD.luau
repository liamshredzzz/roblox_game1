--!strict
-- What is on screen while riding: the clock and the star it is good for, coins,
-- pause and restart, a progress bar, a timer for wheelies, and the pause panel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local BuildInfo = require(ReplicatedStorage.Shared.BuildInfo)
local FormatTime = require(ReplicatedStorage.Shared.Utilities.FormatTime)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local StarRating = require(ReplicatedStorage.Shared.Rules.StarRating)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

local BUTTON = 52
local GLASS = 0.2

export type Actions = {
	pause: () -> (),
	resume: () -> (),
	retry: () -> (),
	restart: () -> (),
	levels: () -> (),
	settings: () -> (),
	shop: () -> (),
}

local GameplayHUD = {}

local hud: ScreenGui
local clock: TextLabel
local target: TextLabel
local stars: UI.Stars
local progress: Frame
local hint: TextLabel
local hintPaint: Frame
local levelName: TextLabel
local coins: TextLabel
local wheelie: Frame
local wheelieTime: TextLabel
local wheelieCoins: TextLabel
local overlay: Frame
local detail: TextLabel
local level: LevelRegistry.Level
local hints = true
local startHint = ""

local function iconButton(parent: Instance, x: number, run: () -> ()): TextButton
	local button = Instance.new("TextButton")
	button.BackgroundTransparency = 1
	button.AutoButtonColor = false
	button.Text = ""
	button.Size = UDim2.fromOffset(BUTTON, BUTTON)
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, x, 0, 0)
	button.ZIndex = 3
	button.Parent = parent
	button.Activated:Connect(function()
		SoundController.play("click")
		run()
	end)
	return button
end

-- White letters on the paint
local function write(parent: Instance, text: string, textSize: number, size: UDim2, position: UDim2): TextLabel
	local label = UI.label(parent, text, textSize, size, position)
	label.Font = Theme.Font.ride
	label.TextColor3 = Theme.Ride.chalk
	label.ZIndex = 3
	return label
end

local function buildStopwatch(parent: Instance, position: UDim2)
	local watch = UI.icon(parent, 38, position)
	watch.ZIndex = 3
	UI.box(watch, 0.5, 0.06, 0.26, 0.1, 0, Theme.Ride.chalk)
	UI.box(watch, 0.5, 0.14, 0.1, 0.12, 0, Theme.Ride.chalk)
	UI.box(watch, 0.84, 0.2, 0.16, 0.1, 45, Theme.Ride.chalk)
	UI.dot(watch, 0.5, 0.58, 0.8, Theme.Ride.chalk)
	UI.dot(watch, 0.5, 0.58, 0.62, Theme.Ride.ink)
	UI.box(watch, 0.5, 0.48, 0.07, 0.24, 0, Theme.Ride.chalk)
	UI.box(watch, 0.57, 0.62, 0.07, 0.2, 135, Theme.Ride.chalk)
end

local function buildHud(gui: ScreenGui, actions: Actions)
	local margin = Theme.Layout.margin

	local name = UI.brush(gui, UDim2.fromOffset(190, BUTTON))
	name.Position = UDim2.fromOffset(4, 4)
	levelName = write(name, "", 24, UDim2.new(1, -margin, 1, 0), UDim2.fromOffset(margin, 0))
	levelName.TextXAlignment = Enum.TextXAlignment.Left

	-- Coins, and the two buttons
	local tools = UI.brush(gui, UDim2.fromOffset(BUTTON * 2 + 84, BUTTON))
	tools.AnchorPoint = Vector2.new(1, 0)
	tools.Position = UDim2.new(1, -4, 0, 4)
	local again = iconButton(tools, -4, actions.retry)
	again.Name = "Retry"
	UI.turnArrow(UI.icon(again, 36, UDim2.fromScale(0.5, 0.52)), 0.5, 0.5, 0.32, 0.15, -230, 50, Theme.Ride.chalk)
	local pause = iconButton(tools, -4 - BUTTON, actions.pause)
	pause.Name = "Pause"
	local bars = UI.icon(pause, 36, UDim2.fromScale(0.5, 0.5))
	UI.box(bars, 0.3, 0.5, 0.22, 0.8, 2, Theme.Ride.chalk)
	UI.box(bars, 0.72, 0.5, 0.22, 0.8, -2, Theme.Ride.chalk)
	local purse = UI.icon(tools, 24, UDim2.fromOffset(24, BUTTON / 2))
	purse.ZIndex = 3
	UI.coin(purse, 20, UDim2.fromScale(0.5, 0.5))
	coins = write(tools, "0", 24, UDim2.fromOffset(40, BUTTON), UDim2.fromOffset(42, 0))
	coins.TextXAlignment = Enum.TextXAlignment.Left

	-- Under the other buttons, where it is out of the way of the clock on a phone
	local shop = UI.brush(gui, UDim2.fromOffset(112, 40))
	shop.AnchorPoint = Vector2.new(1, 0)
	shop.Position = UDim2.new(1, -4, 0, BUTTON + 12)
	local enter = iconButton(shop, 0, actions.shop)
	enter.Name = "Shop"
	enter.Size = UDim2.fromScale(1, 1)
	local cart = UI.icon(enter, 26, UDim2.fromOffset(24, 20))
	UI.box(cart, 0.12, 0.2, 0.24, 0.12, 0, Theme.Ride.chalk)
	UI.box(cart, 0.27, 0.42, 0.12, 0.54, -14, Theme.Ride.chalk)
	UI.round(UI.box(cart, 0.65, 0.43, 0.68, 0.36, 0, Theme.Ride.paint), UDim.new(0.2, 0))
	UI.box(cart, 0.62, 0.69, 0.62, 0.1, 0, Theme.Ride.chalk)
	UI.dot(cart, 0.44, 0.87, 0.2, Theme.Ride.chalk)
	UI.dot(cart, 0.82, 0.87, 0.2, Theme.Ride.chalk)
	write(enter, "SHOP", 22, UDim2.new(1, -44, 1, 0), UDim2.fromOffset(42, 0)).TextXAlignment = Enum.TextXAlignment.Left

	local timer = UI.brush(gui, UDim2.fromOffset(196, 58))
	timer.AnchorPoint = Vector2.new(0.5, 0)
	timer.Position = UDim2.new(0.5, 0, 0, 4)
	buildStopwatch(timer, UDim2.fromOffset(28, 28))
	clock = write(timer, FormatTime(0), 30, UDim2.fromOffset(136, 34), UDim2.fromOffset(54, 2))
	clock.TextXAlignment = Enum.TextXAlignment.Left
	stars = UI.stars(timer, 15, UDim2.fromOffset(56, 37), Vector2.zero)
	stars.holder.ZIndex = 3
	target = write(timer, "", 15, UDim2.fromOffset(66, 15), UDim2.fromOffset(114, 37))
	target.TextXAlignment = Enum.TextXAlignment.Left

	local bar = UI.panel(gui, UDim2.fromOffset(150, 5), Theme.Ride.ink, GLASS)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 72)
	progress = UI.panel(bar, UDim2.fromScale(0, 1), Theme.Ride.paint)

	-- Counts up during a wheelie, with the coins it is worth so far
	wheelie = UI.brush(gui, UDim2.fromOffset(250, 78))
	wheelie.Name = "Wheelie"
	wheelie.AnchorPoint = Vector2.new(0.5, 0)
	wheelie.Position = UDim2.new(0.5, 0, 0, 88)
	wheelie.Visible = false
	UI.fit(wheelie, 250, 500, 1) -- smaller on a phone, to leave the track ahead in view
	write(wheelie, "WHEELIE", 18, UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 5)).TextColor3 = Theme.Ride.paint
	wheelieTime = write(wheelie, "", 46, UDim2.fromOffset(128, 48), UDim2.fromOffset(8, 25))
	wheelieTime.Name = "Seconds"
	UI.coin(wheelie, 26, UDim2.fromOffset(160, 49))
	wheelieCoins = write(wheelie, "", 34, UDim2.fromOffset(66, 48), UDim2.fromOffset(180, 25))
	wheelieCoins.Name = "Coins"
	wheelieCoins.TextXAlignment = Enum.TextXAlignment.Left

	hintPaint = UI.brush(gui, UDim2.fromOffset(500, 40))
	hintPaint.AnchorPoint = Vector2.new(0.5, 0)
	hintPaint.Position = UDim2.new(0.5, 0, 0, 90)
	hint = write(hintPaint, "", 22, UDim2.fromScale(1, 1), UDim2.new())
end

local function buildPause(gui: ScreenGui, actions: Actions)
	overlay = UI.overlay(gui, "Pause")
	local card = UI.card(overlay, 420, 300)

	local title = UI.label(card, "PAUSED", 32, UDim2.new(1, 0, 0, 40), UDim2.fromOffset(0, 12))
	title.Font = Theme.Font.heavy
	title.TextColor3 = Theme.UI.yellow
	detail = UI.label(card, "", 18, UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 50))

	for index, option in
		{
			{ text = "RESUME", run = actions.resume },
			{ text = "LAST CHECKPOINT", run = actions.retry },
			{ text = "START AGAIN", run = actions.restart },
			{ text = "LEVELS", run = actions.levels },
			{ text = "SETTINGS", run = actions.settings },
		}
	do
		-- RESUME across the top, and the rest two by two
		local first = index == 1
		local button = UI.button(card, option.text, if first then 24 else 17, UDim2.fromOffset(if first then 372 else 180, 54), if first then Theme.Button.orange else Theme.Button.blue)
		button.Position = UDim2.fromOffset(if first or index % 2 == 0 then 24 else 216, 82 + index // 2 * 64)
		button.Activated:Connect(function()
			option.run()
		end)
	end

	UI.label(card, `Version {BuildInfo.version}`, 13, UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 1, -24))
end

function GameplayHUD.setLevel(newLevel: LevelRegistry.Level)
	level = newLevel
	levelName.Text = `{level.number}. {level.name}`
end

function GameplayHUD.update(time: number, amount: number, started: boolean, collected: number, waiting: boolean)
	clock.Text = FormatTime(time)
	progress.Size = UDim2.fromScale(amount, 1)
	hintPaint.Visible = waiting or (hints and not started)
	hint.Text = if waiting then "Tap the round arrow to ride again" else startHint
	coins.Text = tostring(collected)

	-- The best rating still within reach, and how long it lasts
	local rating = StarRating(level.threeStars, level.twoStars, time)
	stars.set(rating)
	target.Text = if rating == 3 then `{level.threeStars}s` elseif rating == 2 then `{level.twoStars}s` else "finish!"
end

-- `seconds` is 0 when there is no wheelie. Once it is paid for, it lights up.
function GameplayHUD.setWheelie(seconds: number, earned: number, paid: boolean)
	wheelie.Visible = seconds > 0
	if seconds > 0 then
		local color = if paid then Theme.UI.yellow else Theme.Ride.chalk
		wheelieTime.Text = string.format("%.1fs", math.floor(seconds * 10) / 10)
		wheelieTime.TextColor3 = color
		wheelieCoins.Text = `+{earned}`
		wheelieCoins.TextColor3 = color
	end
end

function GameplayHUD.setHints(on: boolean)
	hints = on
end

function GameplayHUD.setVisible(visible: boolean)
	hud.Enabled = visible
end

function GameplayHUD.setPaused(paused: boolean)
	overlay.Visible = paused
	detail.Text = `{levelName.Text}   {clock.Text}`
end

function GameplayHUD.start(parent: Instance, actions: Actions)
	-- Below the Roblox bar at the top, and clear of notches
	hud = UI.screen("HUD", 2, Enum.ScreenInsets.CoreUISafeInsets, parent)
	buildHud(hud, actions)
	startHint = if UserInputService.TouchEnabled
		then "Hold the right arrow to ride. Lean in the air to flip!"
		else "W to go, S to brake, A and D to lean. R to retry, P to pause."

	buildPause(UI.screen("PauseScreen", 5, Enum.ScreenInsets.None, parent), actions)
end

return GameplayHUD
