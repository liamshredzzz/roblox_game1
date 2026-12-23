--!strict
-- What is on screen while riding: the clock, pause and restart, a progress bar,
-- and the panels for pausing and finishing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local BuildInfo = require(ReplicatedStorage.Shared.BuildInfo)
local FormatTime = require(ReplicatedStorage.Shared.Utilities.FormatTime)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

local BUTTON = 52
local GLASS = 0.2
local CARD_WIDTH = 360

export type Actions = {
	pause: () -> (),
	resume: () -> (),
	retry: () -> (),
	restart: () -> (),
}

local GameplayHUD = {}

local clock: TextLabel
local progress: Frame
local hint: TextLabel
local overlay: Frame
local card: Frame
local title: TextLabel
local detail: TextLabel
local resume: TextButton
local retry: TextButton

local function iconButton(parent: Instance, position: UDim2, anchor: Vector2, run: () -> ()): TextButton
	local button = UI.button(parent, "", 1, UDim2.fromOffset(BUTTON, BUTTON), false)
	button.AnchorPoint = anchor
	button.Position = position
	button.BackgroundColor3 = Theme.UI.navy
	button.BackgroundTransparency = GLASS
	button.Activated:Connect(function()
		run()
	end)
	return button
end

local function buildHud(gui: ScreenGui, actions: Actions, trackName: string)
	local margin = Theme.Layout.margin

	local pause = iconButton(gui, UDim2.fromOffset(margin, margin), Vector2.zero, actions.pause)
	pause.Name = "Pause"
	UI.bar(pause, 0.37, 0.5, 0.13, 0.46, 0, Theme.UI.cream)
	UI.bar(pause, 0.63, 0.5, 0.13, 0.46, 0, Theme.UI.cream)

	local name = UI.label(
		gui,
		trackName,
		18,
		UDim2.fromOffset(200, BUTTON),
		UDim2.fromOffset(margin + BUTTON + Theme.Layout.gap, margin)
	)
	name.TextXAlignment = Enum.TextXAlignment.Left
	local nameOutline = Instance.new("UIStroke")
	nameOutline.Color = Theme.UI.navy
	nameOutline.Thickness = 2
	nameOutline.Parent = name

	local again = iconButton(gui, UDim2.new(1, -margin, 0, margin), Vector2.new(1, 0), actions.retry)
	again.Name = "Retry"
	-- A ring with a gap and an arrowhead
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.52)
	ring.Size = UDim2.fromScale(0.44, 0.44)
	ring.BackgroundTransparency = 1
	UI.round(ring, UDim.new(0.5, 0))
	UI.outline(ring, Theme.UI.cream, 4)
	ring.Parent = again
	UI.arrow(again, 0.74, 0.36, 0.32, 140, Theme.UI.yellow)

	local timer = UI.panel(gui, UDim2.fromOffset(164, 44), Theme.UI.navy, GLASS)
	timer.AnchorPoint = Vector2.new(0.5, 0)
	timer.Position = UDim2.new(0.5, 0, 0, margin)
	UI.outline(timer, Theme.UI.slate, 2)
	clock = UI.label(timer, FormatTime(0), 26, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))

	local bar = UI.panel(gui, UDim2.fromOffset(164, 8), Theme.UI.navy, GLASS)
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, margin + 52)
	progress = UI.panel(bar, UDim2.fromScale(0, 1), Theme.UI.yellow)

	hint = UI.label(gui, "", 22, UDim2.new(1, 0, 0, 30), UDim2.new(0, 0, 0, margin + BUTTON + 30))
	local hintOutline = Instance.new("UIStroke")
	hintOutline.Color = Theme.UI.navy
	hintOutline.Thickness = 2.5
	hintOutline.Parent = hint
end

local function buildOverlay(gui: ScreenGui, actions: Actions)
	overlay = Instance.new("Frame")
	overlay.Name = "Overlay"
	overlay.Active = true
	overlay.BackgroundColor3 = Theme.UI.navy
	overlay.BackgroundTransparency = 0.45
	overlay.BorderSizePixel = 0
	overlay.Size = UDim2.fromScale(1, 1)
	overlay.Visible = false
	overlay.Parent = gui

	card = UI.panel(overlay, UDim2.fromOffset(CARD_WIDTH, 324), Theme.UI.panel)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	UI.outline(card, Theme.UI.outline)

	title = UI.label(card, "", 34, UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 16))
	title.Font = Theme.Font.heavy
	title.TextColor3 = Theme.UI.yellow
	detail = UI.label(card, "", 22, UDim2.new(1, 0, 0, 28), UDim2.fromOffset(0, 60))

	local list = Instance.new("Frame")
	list.BackgroundTransparency = 1
	list.Position = UDim2.fromOffset(0, 100)
	list.Size = UDim2.new(1, 0, 0, 200)
	list.Parent = card
	local layout = Instance.new("UIListLayout")
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 12)
	layout.Parent = list

	local function option(text: string, order: number, primary: boolean, run: () -> ()): TextButton
		local button = UI.button(list, text, 20, UDim2.fromOffset(300, 56), primary)
		button.LayoutOrder = order
		button.Activated:Connect(function()
			run()
		end)
		return button
	end
	resume = option("RESUME", 1, true, actions.resume)
	retry = option("LAST CHECKPOINT", 2, false, actions.retry)
	option("START AGAIN", 3, false, actions.restart)

	local version = UI.label(card, `Phase 1 test, version {BuildInfo.version}`, 13, UDim2.new(1, 0, 0, 18), UDim2.new(0, 0, 1, 6))
	version.TextColor3 = Theme.UI.cream
end

function GameplayHUD.update(time: number, amount: number, started: boolean)
	clock.Text = FormatTime(time)
	progress.Size = UDim2.fromScale(amount, 1)
	hint.Visible = not started
end

function GameplayHUD.showPause()
	title.Text = "PAUSED"
	detail.Text = clock.Text
	card.Size = UDim2.fromOffset(CARD_WIDTH, 324)
	resume.Visible = true
	retry.Visible = true
	overlay.Visible = true
end

function GameplayHUD.showFinish(time: number)
	title.Text = "YOU MADE IT!"
	detail.Text = FormatTime(time)
	card.Size = UDim2.fromOffset(CARD_WIDTH, 188)
	resume.Visible = false
	retry.Visible = false
	overlay.Visible = true
end

function GameplayHUD.hidePanel()
	overlay.Visible = false
end

function GameplayHUD.start(parent: Instance, trackName: string, actions: Actions)
	-- Below the Roblox bar at the top, and clear of notches
	local gui = UI.screen("HUD", 2, Enum.ScreenInsets.CoreUISafeInsets, parent)
	buildHud(gui, actions, trackName)
	hint.Text = if UserInputService.TouchEnabled
		then "Hold GO to ride. Lean in the air to flip!"
		else "W to go, S to brake, A and D to lean. R to retry, P to pause."

	local panels = UI.screen("Panels", 5, Enum.ScreenInsets.None, parent)
	buildOverlay(panels, actions)
end

return GameplayHUD
