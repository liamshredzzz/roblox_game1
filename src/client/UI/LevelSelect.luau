--!strict
-- Choosing where to ride: first a world, then one of its ten levels.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FormatTime = require(ReplicatedStorage.Shared.Utilities.FormatTime)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)
local WorldRegistry = require(ReplicatedStorage.Shared.Levels.WorldRegistry)

local LEVELS_PER_WORLD = 10
local CARD = Vector2.new(180, 262)
local TILE = Vector2.new(142, 134)
local GAP = 12
local PADDING = 22
local HEADER = 74
local COLUMNS = 5

type WorldCard = { progress: TextLabel, stars: TextLabel }
type Tile = { button: TextButton, name: TextLabel, detail: TextLabel, stars: UI.Stars, lock: Frame, number: TextLabel }

local LevelSelect = {}

local worldSheet: Frame
local levelSheet: Frame
local levelTitle: TextLabel
local levelStars: TextLabel
local cards: { WorldCard } = {}
local tiles: { Tile } = {}
local world = 1
local lastPlayed = 0
local profile: Net.Profile

-- How many levels of a world have been built
local function built(number: number): number
	return math.clamp(#LevelRegistry - (number - 1) * LEVELS_PER_WORLD, 0, LEVELS_PER_WORLD)
end

local function progress(number: number): (number, number)
	local finished, stars = 0, 0
	for index = (number - 1) * LEVELS_PER_WORLD + 1, number * LEVELS_PER_WORLD do
		local record = profile.levels[index]
		if record and record.best > 0 then
			finished += 1
			stars += record.stars
		end
	end
	return finished, stars
end

local function padlock(parent: Instance, position: UDim2, size: number): Frame
	local lock = Instance.new("Frame")
	lock.Name = "Lock"
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.BackgroundTransparency = 1
	lock.Position = position
	lock.Size = UDim2.fromOffset(size, size)
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0)
	ring.BackgroundTransparency = 1
	ring.Position = UDim2.fromScale(0.5, 0.06)
	ring.Size = UDim2.fromScale(0.44, 0.7)
	UI.round(ring, UDim.new(0.5, 0))
	UI.outline(ring, Theme.UI.muted, size * 0.1)
	ring.Parent = lock
	local body = UI.panel(lock, UDim2.fromScale(0.76, 0.54), Theme.UI.muted)
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Position = UDim2.fromScale(0.5, 1)
	UI.round(body, UDim.new(0.2, 0))
	lock.Parent = parent
	return lock
end

-- A small landscape in the world's own colours
local function buildPreview(parent: Instance, info: WorldRegistry.World, open: boolean)
	local view = Instance.new("Frame")
	view.Name = "Preview"
	view.BackgroundColor3 = Color3.new(1, 1, 1)
	view.BorderSizePixel = 0
	view.ClipsDescendants = true
	view.Position = UDim2.fromOffset(12, 12)
	view.Size = UDim2.new(1, -24, 0, 112)
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Color = ColorSequence.new(info.skyTop, info.skyBottom)
	sky.Parent = view

	local function round(x: number, y: number, width: number, height: number, color: Color3)
		local shape = Instance.new("Frame")
		shape.AnchorPoint = Vector2.new(0.5, 0.5)
		shape.BackgroundColor3 = color
		shape.BorderSizePixel = 0
		shape.Position = UDim2.fromScale(x, y)
		shape.Size = UDim2.fromScale(width, height)
		UI.round(shape, UDim.new(0.5, 0))
		shape.Parent = view
	end
	round(0.76, 0.26, 0.17, 0.24, Theme.UI.yellow)
	round(0.2, 0.86, 0.8, 0.95, info.far)
	round(0.86, 0.95, 0.7, 0.85, info.far)
	round(0.52, 1.12, 0.95, 0.95, info.near)
	local ground = Instance.new("Frame")
	ground.BackgroundColor3 = info.ground
	ground.BorderSizePixel = 0
	ground.Position = UDim2.fromScale(0, 0.84)
	ground.Size = UDim2.fromScale(1, 0.16)
	ground.Parent = view
	for _, x in { 0.14, 0.4, 0.88 } do
		round(x, 0.78, 0.08, 0.2, info.accent)
	end
	view.Parent = parent
	if not open then
		local dim = Instance.new("Frame")
		dim.BackgroundColor3 = Theme.UI.navy
		dim.BackgroundTransparency = 0.4
		dim.BorderSizePixel = 0
		dim.Size = UDim2.fromScale(1, 1)
		dim.Parent = view
		padlock(dim, UDim2.fromScale(0.5, 0.5), 46)
	end
end

local function header(card: Frame, text: string, back: () -> ()): (TextLabel, TextLabel)
	local button = UI.button(card, "", 1, UDim2.fromOffset(54, 50), Theme.Button.slate)
	button.Name = "Back"
	button.Position = UDim2.fromOffset(PADDING, 14)
	UI.triangle(UI.icon(UI.face(button), 28, UDim2.new(0.5, -2, 0.5, 1)), 0.5, 0.5, 1, -90, Theme.UI.cream)
	button.Activated:Connect(function()
		back()
	end)
	local title = UI.label(card, text, 26, UDim2.new(0.6, 0, 0, 46), UDim2.fromOffset(PADDING + 66, 14))
	title.Font = Theme.Font.heavy
	title.TextColor3 = Theme.UI.yellow
	title.TextXAlignment = Enum.TextXAlignment.Left
	local total = UI.label(card, "", 20, UDim2.new(0.3, 0, 0, 46), UDim2.new(0.7, -PADDING, 0, 14))
	total.TextXAlignment = Enum.TextXAlignment.Right
	return title, total
end

local function showWorld(number: number)
	world = number
	local info = WorldRegistry[number]
	local _, earned = progress(number)
	levelTitle.Text = info.name:upper()
	levelStars.Text = `★ {earned}/{LEVELS_PER_WORLD * 3}`
	for index, tile in tiles do
		local level = (number - 1) * LEVELS_PER_WORLD + index
		local exists = index <= built(number)
		local open = exists and Progress.isOpen(profile, level)
		local record = profile.levels[level]
		local finished = record ~= nil and record.best > 0
		tile.button.Name = `Level{level}`
		tile.button.Active = open
		UI.paint(tile.button, if not open
			then Theme.Button.locked
			elseif level == lastPlayed then Theme.Button.orange
			elseif finished then Theme.Button.done
			else Theme.Button.slate)
		tile.number.Text = tostring(level)
		tile.number.Visible = open
		tile.lock.Visible = not open
		tile.name.Text = info.levels[index]
		tile.stars.holder.Visible = open
		tile.stars.set(if record then record.stars else 0)
		tile.detail.Text = if not exists then "Coming soon" elseif not open then `Finish level {level - 1}` elseif finished then FormatTime(record.best) elseif table.find(profile.skipped, level) then "Skipped" else "Not ridden yet"
	end
end

function LevelSelect.refresh(newProfile: Net.Profile)
	profile = newProfile
	for index, card in cards do
		local finished, earned = progress(index)
		local open = built(index) > 0
		card.progress.Text = if open then `{finished}/{LEVELS_PER_WORLD} levels` else "Coming soon"
		card.stars.Text = if open then `★ {earned}/{LEVELS_PER_WORLD * 3}` else ""
	end
	showWorld(world)
end

function LevelSelect.showWorlds()
	worldSheet.Visible = true
	levelSheet.Visible = false
end

-- Opens the levels of whichever world a level is in, with that level picked out.
function LevelSelect.showLevels(level: number)
	lastPlayed = level
	showWorld((level - 1) // LEVELS_PER_WORLD + 1)
	worldSheet.Visible = false
	levelSheet.Visible = true
end

function LevelSelect.hide()
	worldSheet.Visible = false
	levelSheet.Visible = false
end

function LevelSelect.isOpen(): boolean
	return worldSheet.Visible or levelSheet.Visible
end

function LevelSelect.start(parent: Instance, choose: (level: LevelRegistry.Level) -> (), back: () -> ())
	local gui = UI.screen("Levels", 7, Enum.ScreenInsets.None, parent)

	worldSheet = UI.overlay(gui, "Worlds")
	local width = PADDING * 2 + #WorldRegistry * CARD.X + (#WorldRegistry - 1) * GAP
	local worlds = UI.card(worldSheet, width, HEADER + CARD.Y + PADDING)
	header(worlds, "CHOOSE A WORLD", back)
	for index, info in WorldRegistry do
		local open = built(index) > 0
		local button = UI.button(worlds, "", 1, UDim2.fromOffset(CARD.X, CARD.Y), if open then Theme.Button.slate else Theme.Button.locked)
		button.Name = `World{index}`
		button.Active = open
		button.Position = UDim2.fromOffset(PADDING + (index - 1) * (CARD.X + GAP), HEADER)
		local face = UI.face(button)
		buildPreview(face, info, open)
		local name = UI.label(face, info.name, 19, UDim2.new(1, -16, 0, 50), UDim2.fromOffset(8, 132))
		name.Font = Theme.Font.heavy
		name.TextWrapped = true
		local levels = UI.label(face, "", 16, UDim2.new(1, 0, 0, 22), UDim2.fromOffset(0, 190))
		local stars = UI.label(face, "", 18, UDim2.new(1, 0, 0, 24), UDim2.fromOffset(0, 218))
		stars.TextColor3 = Theme.UI.yellow
		cards[index] = { progress = levels, stars = stars }
		button.Activated:Connect(function()
			if open then
				LevelSelect.showLevels((index - 1) * LEVELS_PER_WORLD + 1)
			end
		end)
	end

	levelSheet = UI.overlay(gui, "Levels")
	width = PADDING * 2 + COLUMNS * TILE.X + (COLUMNS - 1) * GAP
	local grid = UI.card(levelSheet, width, HEADER + TILE.Y * 2 + GAP + PADDING)
	levelTitle, levelStars = header(grid, "", LevelSelect.showWorlds)
	for index = 1, LEVELS_PER_WORLD do
		local column, row = (index - 1) % COLUMNS, (index - 1) // COLUMNS
		local button = UI.button(grid, "", 1, UDim2.fromOffset(TILE.X, TILE.Y), Theme.Button.slate)
		button.Position = UDim2.fromOffset(PADDING + column * (TILE.X + GAP), HEADER + row * (TILE.Y + GAP))
		local face = UI.face(button)
		local number = UI.label(face, "", 34, UDim2.new(1, 0, 0, 38), UDim2.fromOffset(0, 6))
		number.Font = Theme.Font.button
		UI.outlineText(number, 3)
		local name = UI.label(face, "", 14, UDim2.new(1, -8, 0, 20), UDim2.fromOffset(4, 46))
		local stars = UI.stars(face, 24, UDim2.new(0.5, 0, 0, 72), Vector2.new(0.5, 0))
		local detail = UI.label(face, "", 14, UDim2.new(1, 0, 0, 20), UDim2.fromOffset(0, 104))
		local lock = padlock(face, UDim2.new(0.5, 0, 0, 26), 30)
		tiles[index] = { button = button, number = number, name = name, stars = stars, detail = detail, lock = lock }
		button.Activated:Connect(function()
			local level = LevelRegistry[(world - 1) * LEVELS_PER_WORLD + index]
			if level and Progress.isOpen(profile, level.number) then
				choose(level)
			end
		end)
	end
end

return LevelSelect
