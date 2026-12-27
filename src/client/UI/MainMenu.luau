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

export type Actions = { play: () -> (), garage: () -> (), shop: () -> (), settings: () -> () }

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

local drawIcon: { [string]: (icon: Frame) -> () } = {
	GARAGE = function(icon) -- a wheel
		UI.dot(icon, 0.5, 0.5, 1, Theme.UI.outline)
		UI.dot(icon, 0.5, 0.5, 0.72, Theme.UI.cream)
		for _, turn in { 0, 60, 120 } do
			UI.bar(icon, 0.5, 0.5, 0.7, 0.09, turn, Theme.UI.outline)
		end
		UI.dot(icon, 0.5, 0.5, 0.28, Theme.UI.orange)
	end,
	LEADERBOARDS = function(icon) -- a podium
		for index, height in { 0.55, 0.9, 0.38 } do
			local step = UI.bar(icon, 0.17 + (index - 1) * 0.33, 0.95 - height / 2, 0.29, height, 0, if index == 2 then Theme.UI.yellow else Theme.UI.cream)
			UI.round(step, UDim.new(0.2, 0))
		end
	end,
	SETTINGS = function(icon) -- a cog
		for _, turn in { 0, 45, 90, 135 } do
			local teeth = UI.bar(icon, 0.5, 0.5, 1, 0.24, turn, Theme.UI.cream)
			UI.round(teeth, UDim.new(0.25, 0))
		end
		UI.dot(icon, 0.5, 0.5, 0.74, Theme.UI.cream)
		UI.dot(icon, 0.5, 0.5, 0.32, Theme.Button.blue.lip)
	end,
	SHOP = function(icon) -- a coin
		UI.dot(icon, 0.5, 0.5, 1, Theme.UI.darkOrange)
		UI.dot(icon, 0.5, 0.5, 0.84, Theme.UI.yellow)
		UI.bar(icon, 0.5, 0.5, 0.14, 0.44, 0, Theme.UI.orange)
	end,
}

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

	local start = UI.button(stage, "PLAY", 42, UDim2.fromOffset(340, 86), Theme.Button.orange)
	start.Position = UDim2.fromOffset(20, 152)
	UI.triangle(UI.icon(UI.face(start), 46, UDim2.new(0.5, -88, 0.5, 0)), 0.5, 0.5, 1, 90, Theme.UI.white)
	TweenService:Create(UI.edge(start), PULSE, { Color = Theme.UI.yellow }):Play()
	start.Activated:Connect(function()
		actions.play()
	end)

	for index, name in { "GARAGE", "LEADERBOARDS", "SETTINGS", "SHOP" } do
		local column, row = (index - 1) % 2, (index - 1) // 2
		local button = UI.button(stage, name, 16, UDim2.fromOffset(164, 54), Theme.Button.blue)
		button.Position = UDim2.fromOffset(20 + column * 176, 252 + row * 66)
		local label = UI.face(button):FindFirstChild("Label") :: TextLabel
		label.Position = UDim2.fromOffset(42, 0)
		label.Size = UDim2.new(1, -46, 1, 0)
		label.TextXAlignment = Enum.TextXAlignment.Left
		drawIcon[name](UI.icon(UI.face(button), 26, UDim2.new(0, 23, 0.5, 0)))
		button.Activated:Connect(function()
			if name == "GARAGE" then
				actions.garage()
			elseif name == "SETTINGS" then
				actions.settings()
			elseif name == "SHOP" then
				actions.shop()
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
