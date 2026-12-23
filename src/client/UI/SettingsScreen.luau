--!strict
-- Preferences: volumes, button size and a few switches.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Settings = require(ReplicatedStorage.Shared.Rules.Settings)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

local CARD = Vector2.new(720, 372)
local COLUMN = 324
local ROW = 66
local STEP = 0.05
local SIZES = { "SMALL", "MEDIUM", "LARGE" }

local SettingsScreen = {}

local sheet: Frame
local settings: Settings.Settings = Settings.defaults()
local onChange: (Settings.Settings) -> ()
local onClose: (Settings.Settings) -> ()
local redraw: { () -> () } = {}
local dragging: { [InputObject]: (x: number) -> () } = {}

local function changed()
	for _, draw in redraw do
		draw()
	end
	onChange(settings)
end

local function row(card: Frame, text: string, column: number, index: number): Frame
	local line = Instance.new("Frame")
	line.Name = text
	line.BackgroundTransparency = 1
	line.Position = UDim2.fromOffset(24 + (column - 1) * (COLUMN + 24), 82 + (index - 1) * ROW)
	line.Size = UDim2.fromOffset(COLUMN, ROW - 10)
	line.Parent = card
	local label = UI.label(line, text, 17, UDim2.new(0.6, 0, 1, 0), UDim2.new())
	label.TextXAlignment = Enum.TextXAlignment.Left
	return line
end

local function isPointer(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function slider(line: Frame, get: () -> number, set: (number) -> ())
	-- Taller than it looks, so that a thumb can find it
	local track = Instance.new("TextButton")
	track.Name = "Slider"
	track.AutoButtonColor = false
	track.BackgroundTransparency = 1
	track.Text = ""
	track.Position = UDim2.new(0.42, 0, 0, 0)
	track.Size = UDim2.new(0.4, 0, 1, 0)
	track.Parent = line
	local groove = UI.panel(track, UDim2.new(1, 0, 0, 12), Theme.UI.slate)
	groove.AnchorPoint = Vector2.new(0, 0.5)
	groove.Position = UDim2.fromScale(0, 0.5)
	local fill = UI.panel(groove, UDim2.fromScale(0, 1), Theme.UI.orange)
	local knob = UI.panel(track, UDim2.fromOffset(26, 26), Theme.UI.cream)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	UI.round(knob, UDim.new(0.5, 0))
	local value = UI.label(line, "", 17, UDim2.new(0.15, 0, 1, 0), UDim2.fromScale(0.85, 0))
	value.TextXAlignment = Enum.TextXAlignment.Right

	table.insert(redraw, function()
		local amount = get()
		fill.Size = UDim2.fromScale(amount, 1)
		knob.Position = UDim2.fromScale(amount, 0.5)
		value.Text = `{math.floor(amount * 100 + 0.5)}%`
	end)
	local function moveTo(x: number)
		local share = (x - track.AbsolutePosition.X) / math.max(1, track.AbsoluteSize.X)
		set(math.clamp(math.floor(share / STEP + 0.5) * STEP, 0, 1))
		changed()
	end
	track.InputBegan:Connect(function(input: InputObject)
		if isPointer(input) then
			dragging[input] = moveTo
			moveTo(input.Position.X)
		end
	end)
end

local function switch(line: Frame, get: () -> boolean, set: (boolean) -> ())
	local button = Instance.new("TextButton")
	button.Name = "Switch"
	button.AnchorPoint = Vector2.new(1, 0.5)
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Position = UDim2.fromScale(1, 0.5)
	button.Size = UDim2.fromOffset(92, 48)
	button.Text = ""
	button.Parent = line
	local track = UI.panel(button, UDim2.new(1, 0, 0, 40))
	track.AnchorPoint = Vector2.new(0, 0.5)
	track.Position = UDim2.fromScale(0, 0.5)
	UI.round(track, UDim.new(0.5, 0))
	UI.outline(track, Theme.UI.outline)
	local word = UI.label(track, "", 17, UDim2.new(1, -38, 1, 0), UDim2.new())
	word.Font = Theme.Font.button
	local knob = UI.panel(track, UDim2.fromOffset(32, 32), Theme.UI.cream)
	knob.AnchorPoint = Vector2.new(0.5, 0.5)
	UI.round(knob, UDim.new(0.5, 0))
	UI.outline(knob, Theme.UI.outline, 2)
	table.insert(redraw, function()
		local on = get()
		word.Text = if on then "ON" else "OFF"
		word.TextColor3 = if on then Theme.UI.white else Theme.UI.muted
		word.Position = UDim2.fromOffset(if on then 4 else 34, 0)
		track.BackgroundColor3 = if on then Theme.Button.done.face else Theme.Button.locked.lip
		knob.Position = UDim2.new(if on then 1 else 0, if on then -20 else 20, 0.5, 0)
	end)
	button.Activated:Connect(function()
		SoundController.play("click")
		set(not get())
		changed()
	end)
end

function SettingsScreen.open(current: Settings.Settings)
	settings = table.clone(current)
	for _, draw in redraw do
		draw()
	end
	sheet.Visible = true
end

function SettingsScreen.isOpen(): boolean
	return sheet.Visible
end

function SettingsScreen.close()
	if sheet.Visible then
		sheet.Visible = false
		table.clear(dragging)
		onClose(settings)
	end
end

-- changed runs as things are adjusted, and closed once at the end.
function SettingsScreen.start(parent: Instance, change: (Settings.Settings) -> (), closed: (Settings.Settings) -> ())
	onChange = change
	onClose = closed
	sheet = UI.overlay(UI.screen("Settings", 9, Enum.ScreenInsets.None, parent), "Settings")
	local card = UI.card(sheet, CARD.X, CARD.Y)
	local title = UI.label(card, "SETTINGS", 28, UDim2.fromOffset(300, 46), UDim2.fromOffset(24, 18))
	title.Font = Theme.Font.heavy
	title.TextColor3 = Theme.UI.yellow
	title.TextXAlignment = Enum.TextXAlignment.Left
	local done = UI.button(card, "DONE", 21, UDim2.fromOffset(130, 52), Theme.Button.orange)
	done.Position = UDim2.fromOffset(CARD.X - 154, 16)
	done.Activated:Connect(SettingsScreen.close)

	slider(row(card, "Music", 1, 1), function()
		return settings.music
	end, function(amount)
		settings.music = amount
	end)
	slider(row(card, "Sounds", 1, 2), function()
		return settings.effects
	end, function(amount)
		settings.effects = amount
	end)
	slider(row(card, "Engine", 1, 3), function()
		return settings.engine
	end, function(amount)
		settings.engine = amount
	end)
	local size = UI.button(row(card, "Touch buttons", 1, 4), "", 18, UDim2.fromOffset(122, 50), Theme.Button.blue)
	size.Name = "Size"
	size.AnchorPoint = Vector2.new(1, 0.5)
	size.Position = UDim2.fromScale(1, 0.5)
	table.insert(redraw, function()
		UI.setText(size, SIZES[settings.controls])
	end)
	size.Activated:Connect(function()
		settings.controls = settings.controls % #SIZES + 1
		changed()
	end)

	switch(row(card, "Ride again after a crash", 2, 1), function()
		return settings.autoRestart
	end, function(on)
		settings.autoRestart = on
	end)
	switch(row(card, "Camera shake", 2, 2), function()
		return settings.shake
	end, function(on)
		settings.shake = on
	end)
	switch(row(card, "Calmer effects", 2, 3), function()
		return settings.reduced
	end, function(on)
		settings.reduced = on
	end)
	switch(row(card, "Hints", 2, 4), function()
		return settings.hints
	end, function(on)
		settings.hints = on
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject)
		for start, moveTo in dragging do
			local mouse = input.UserInputType == Enum.UserInputType.MouseMovement
				and start.UserInputType == Enum.UserInputType.MouseButton1
			if input == start or mouse then
				moveTo(input.Position.X)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		dragging[input] = nil
	end)
end

return SettingsScreen
