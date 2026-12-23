--!strict
-- A plain level picker. The full world map comes with the menus in Phase 3.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FormatTime = require(ReplicatedStorage.Shared.Utilities.FormatTime)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

local TILE = Vector2.new(132, 150)
local GAP = 12
local PADDING = 22

type Tile = { button: TextButton, stars: UI.Stars, best: TextLabel }

local LevelSelect = {}

local overlay: Frame
local purse: TextLabel
local tiles: { Tile } = {}

function LevelSelect.refresh(profile: Net.Profile)
	purse.Text = `{profile.coins} coins`
	for index, tile in tiles do
		local record = profile.levels[index]
		local finished = record.best > 0
		tile.stars.set(record.stars)
		tile.best.Text = if finished then FormatTime(record.best) else "Not ridden yet"
		tile.button.BackgroundColor3 = if finished then Theme.UI.levelDone else Theme.UI.slate
	end
end

function LevelSelect.setVisible(visible: boolean)
	overlay.Visible = visible
end

function LevelSelect.isOpen(): boolean
	return overlay.Visible
end

function LevelSelect.start(parent: Instance, choose: (level: LevelRegistry.Level) -> ())
	local gui = UI.screen("Levels", 7, Enum.ScreenInsets.None, parent)
	overlay = UI.overlay(gui, "Levels")
	local width = PADDING * 2 + #LevelRegistry * TILE.X + (#LevelRegistry - 1) * GAP
	local card = UI.card(overlay, width, 262)

	local title = UI.label(card, "SUNSHINE SHORES", 26, UDim2.new(0.6, 0, 0, 34), UDim2.fromOffset(PADDING, 18))
	title.Font = Theme.Font.heavy
	title.TextColor3 = Theme.UI.yellow
	title.TextXAlignment = Enum.TextXAlignment.Left
	purse = UI.label(card, "0 coins", 20, UDim2.new(0.35, 0, 0, 34), UDim2.new(0.65, -PADDING, 0, 18))
	purse.TextXAlignment = Enum.TextXAlignment.Right

	for index, level in LevelRegistry do
		local button = UI.button(card, "", 1, UDim2.fromOffset(TILE.X, TILE.Y), false)
		button.Name = `Level{index}`
		button.Position = UDim2.fromOffset(PADDING + (index - 1) * (TILE.X + GAP), 68)
		local number = UI.label(button, tostring(level.number), 40, UDim2.new(1, 0, 0, 44), UDim2.fromOffset(0, 8))
		number.Font = Theme.Font.heavy
		local name = UI.label(button, level.name, 14, UDim2.new(1, -12, 0, 34), UDim2.fromOffset(6, 52))
		name.TextWrapped = true
		local stars = UI.stars(button, 24, UDim2.new(0.5, 0, 0, 90), Vector2.new(0.5, 0))
		local best = UI.label(button, "", 13, UDim2.new(1, 0, 0, 18), UDim2.fromOffset(0, 122))
		button.Activated:Connect(function()
			choose(level)
		end)
		tiles[index] = { button = button, stars = stars, best = best }
	end
	UI.label(card, "Beat the clock for up to three stars", 14, UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 230))
end

return LevelSelect
