--!strict
-- What is on screen while riding: the clock and the star it is good for, coins,
-- pause and restart, a progress bar, and the pause panel.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local BuildInfo = require(ReplicatedStorage.Shared.BuildInfo)
local FormatTime = require(ReplicatedStorage.Shared.Utilities.FormatTime)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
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
}

local GameplayHUD = {}

local hud: ScreenGui
local clock: TextLabel
local target: TextLabel
local stars: UI.Stars
local progress: Frame
local hint: TextLabel
local levelName: TextLabel
local coins: TextLabel
local overlay: Frame
local detail: TextLabel
local level: LevelRegistry.Level
local hints = true
local startHint = ""

local function iconButton(parent: Instance, position: UDim2, anchor: Vector2, run: () -> ()): TextButton
	local button = UI.button(parent, "", 1, UDim2.fromOffset(BUTTON, BUTTON), Theme.Button.slate)
	button.AnchorPoint = anchor
	button.Position = position
	button.Activated:Connect(function()
		run()
	end)
	return button
end

local function buildHud(gui: ScreenGui, actions: Actions)
	local margin = Theme.Layout.margin
	local gap = Theme.Layout.gap

	local pause = iconButton(gui, UDim2.fromOffset(margin, margin), Vector2.zero, actions.pause)
	pause.Name = "Pause"
	local bars = UI.icon(UI.face(pause), 40, UDim2.fromScale(0.5, 0.52))
	UI.bar(bars, 0.34, 0.5, 0.19, 0.6, 0, Theme.UI.cream)
	UI.bar(bars, 0.66, 0.5, 0.19, 0.6, 0, Theme.UI.cream)

	levelName = UI.label(gui, "", 18, UDim2.fromOffset(220, BUTTON), UDim2.fromOffset(margin + BUTTON + gap, margin))
	levelName.TextXAlignment = Enum.TextXAlignment.Left
	UI.outlineText(levelName, 2.5)

	local again = iconButton(gui, UDim2.new(1, -margin, 0, margin), Vector2.new(1, 0), actions.retry)
	again.Name = "Retry"
	local circle = UI.icon(UI.face(again), 40, UDim2.fromScale(0.5, 0.54))
	UI.turnArrow(circle, 0.5, 0.5, 0.29, 0.13, -230, 50, Theme.UI.yellow)

	local purse = UI.panel(gui, UDim2.fromOffset(78, 36), Theme.UI.navy, GLASS)
	purse.AnchorPoint = Vector2.new(1, 0)
	purse.Position = UDim2.new(1, -margin - BUTTON - gap, 0, margin + 8)
	UI.coin(purse, 18, UDim2.fromOffset(19, 18))
	coins = UI.label(purse, "0", 18, UDim2.new(1, -36, 1, 0), UDim2.fromOffset(34, 0))
	coins.TextXAlignment = Enum.TextXAlignment.Left

	local timer = UI.panel(gui, UDim2.fromOffset(164, 66), Theme.UI.navy, GLASS)
	timer.AnchorPoint = Vector2.new(0.5, 0)
	timer.Position = UDim2.new(0.5, 0, 0, margin)
	UI.outline(timer, Theme.UI.slate, 2)
	clock = UI.label(timer, FormatTime(0), 26, UDim2.new(1, 0, 0, 36), UDim2.fromOffset(0, 4))
	stars = UI.stars(timer, 18, UDim2.fromOffset(16, 41), Vector2.zero)
	target = UI.label(timer, "", 14, UDim2.fromOffset(66, 18), UDim2.fromOffset(84, 41))
	target.TextXAlignment = Enum.TextXAlignment.Left

	local bar = UI.panel(gui, UDim2.fromOffset(164, 8), Theme.UI.navy, GLASS)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, margin + 74)
	progress = UI.panel(bar, UDim2.fromScale(0, 1), Theme.UI.yellow)

	hint = UI.label(gui, "", 22, UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 0, margin + 96))
	UI.outlineText(hint, 2.5)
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

	UI.label(card, `Phase 4 test, version {BuildInfo.version}`, 13, UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 1, -24))
end

function GameplayHUD.setLevel(newLevel: LevelRegistry.Level)
	level = newLevel
	levelName.Text = `{level.number}. {level.name}`
end

function GameplayHUD.update(time: number, amount: number, started: boolean, collected: number, waiting: boolean)
	clock.Text = FormatTime(time)
	progress.Size = UDim2.fromScale(amount, 1)
	hint.Visible = waiting or (hints and not started)
	hint.Text = if waiting then "Tap the round arrow to ride again" else startHint
	coins.Text = tostring(collected)

	-- The best rating still within reach, and how long it lasts
	local rating = StarRating(level.threeStars, level.twoStars, time)
	stars.set(rating)
	target.Text = if rating == 3 then `{level.threeStars}s` elseif rating == 2 then `{level.twoStars}s` else "finish!"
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
		then "Hold GO to ride. Lean in the air to flip!"
		else "W to go, S to brake, A and D to lean. R to retry, P to pause."

	buildPause(UI.screen("PauseScreen", 5, Enum.ScreenInsets.None, parent), actions)
end

return GameplayHUD
