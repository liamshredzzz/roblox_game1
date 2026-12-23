--!strict
-- The title screen. The bike rides by itself behind it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

local STAGE = Vector2.new(400, 372)
local PULSE = TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local NOTICE_SECONDS = 2

export type Actions = { play: () -> (), garage: () -> (), settings: () -> () }

local MainMenu = {}

local screens: { ScreenGui } = {}
local stars: TextLabel
local coins: TextLabel
local notice: TextLabel
local notices = 0
local standing = "" -- shown whenever there is nothing else to say

local function titleWord(parent: Instance, text: string, color: Color3, x: number, y: number)
	local function word(offset: number, tint: Color3): TextLabel
		local label = UI.label(parent, text, 74, UDim2.fromOffset(260, 74), UDim2.fromOffset(x, y + offset))
		label.Font = Theme.Font.title
		label.TextColor3 = tint
		label.TextXAlignment = Enum.TextXAlignment.Left
		local edge = Instance.new("UIStroke")
		edge.Color = Theme.UI.navy
		edge.Thickness = 6
		edge.Parent = label
		return label
	end
	word(7, Theme.UI.navy).ZIndex = 1 -- the shadow
	word(0, color).ZIndex = 2
end

local function buildTitle(stage: Frame)
	local title = Instance.new("Frame")
	title.Name = "Title"
	title.BackgroundTransparency = 1
	title.Position = UDim2.fromOffset(0, 0)
	title.Size = UDim2.fromOffset(400, 140)
	title.Rotation = -4
	title.Parent = stage
	-- Speed lines trailing off behind the letters
	for index, line in { { 0.02, 0.3, 0.16 }, { -0.03, 0.42, 0.13 }, { 0.12, 0.8, 0.22 } } do
		local streak = UI.bar(title, line[1], line[2], line[3], 0.055, 0, if index == 2 then Theme.UI.yellow else Theme.UI.orange)
		streak.ZIndex = 1
	end
	titleWord(title, "FLIP", Theme.UI.cream, 46, -4)
	titleWord(title, "RUSH", Theme.UI.yellow, 96, 62)
end

-- A line at the bottom of the screen for a moment.
function MainMenu.notify(text: string)
	notices += 1
	local mine = notices
	notice.Text = text
	notice.Visible = true
	task.delay(NOTICE_SECONDS, function()
		if notices == mine then
			notice.Text = standing
			notice.Visible = standing ~= ""
		end
	end)
end

function MainMenu.refresh(profile: Net.Profile, starsPossible: number)
	local total = 0
	for _, record in profile.levels do
		total += record.stars
	end
	stars.Text = `{total}/{starsPossible}`
	coins.Text = tostring(profile.coins)
	standing = if profile.saving then "" else "Your progress can't be saved right now. Try rejoining."
	notice.Text = standing
	notice.Visible = standing ~= ""
end

function MainMenu.setVisible(visible: boolean)
	for _, gui in screens do
		gui.Enabled = visible
	end
end

function MainMenu.isOpen(): boolean
	return screens[1].Enabled
end

function MainMenu.start(parent: Instance, actions: Actions)
	local back = UI.screen("MenuShade", 3, Enum.ScreenInsets.None, parent)
	-- Darkens the left side, so that the buttons stand out from the scenery
	local shade = Instance.new("Frame")
	shade.BackgroundColor3 = Theme.UI.navy
	shade.BorderSizePixel = 0
	shade.Size = UDim2.fromScale(0.62, 1)
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new(0.35, 1)
	fade.Parent = shade
	shade.Parent = back

	local gui = UI.screen("MainMenu", 4, Enum.ScreenInsets.CoreUISafeInsets, parent)
	screens = { gui, back }
	stars = UI.counter(gui, false)
	coins = UI.counter(gui, true)

	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.AnchorPoint = Vector2.new(0, 0.5)
	stage.BackgroundTransparency = 1
	stage.Position = UDim2.new(0.05, 0, 0.5, 18)
	stage.Size = UDim2.fromOffset(STAGE.X, STAGE.Y)
	stage.Parent = gui
	-- Room above for the counters and Roblox's own buttons
	UI.fit(stage, STAGE.X * 1.7, STAGE.Y + 130, 1.4)
	buildTitle(stage)

	local shadow = UI.panel(stage, UDim2.fromOffset(320, 78), Theme.UI.darkOrange)
	shadow.Position = UDim2.fromOffset(20, 164)
	local start = UI.button(stage, "PLAY", 34, UDim2.fromOffset(320, 78), true)
	start.Position = UDim2.fromOffset(20, 157)
	local edge = start:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = Theme.UI.navy
		TweenService:Create(edge, PULSE, { Color = Theme.UI.yellow }):Play()
	end
	start.Activated:Connect(function()
		actions.play()
	end)

	for index, name in { "GARAGE", "LEADERBOARDS", "SETTINGS", "SHOP" } do
		local small = name == "SHOP"
		local column, row = (index - 1) % 2, (index - 1) // 2
		local button = UI.button(stage, name, if small then 14 else 15, UDim2.fromOffset(if small then 104 else 154, 52), false)
		button.Position = UDim2.fromOffset(20 + column * 166, 250 + row * 62)
		button.Activated:Connect(function()
			if name == "GARAGE" then
				actions.garage()
			elseif name == "SETTINGS" then
				actions.settings()
			else
				MainMenu.notify(`{name:sub(1, 1)}{name:sub(2):lower()} opens in a later update`)
			end
		end)
	end

	notice = UI.label(gui, "", 17, UDim2.fromOffset(500, 44), UDim2.new(0.5, 0, 1, -Theme.Layout.margin))
	notice.Name = "Notice"
	notice.AnchorPoint = Vector2.new(0.5, 1)
	notice.BackgroundColor3 = Theme.UI.navy
	notice.BackgroundTransparency = 0.1
	notice.Visible = false
	UI.round(notice)
end

return MainMenu
