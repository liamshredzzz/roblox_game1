--!strict
-- The garage's buttons: look through the bikes, buy one, ride one.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BikeConfig = require(ReplicatedStorage.Shared.Config.BikeConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)
local WorldRegistry = require(ReplicatedStorage.Shared.Levels.WorldRegistry)

local PANEL = Vector2.new(720, 168)
local SWATCH = 44
local SWATCH_GAP = 12

export type Actions = {
	show: (paint: BikeConfig.Paint) -> (),
	buy: (id: string) -> (),
	equip: (id: string) -> (),
	back: () -> (),
}

type Swatch = { edge: UIStroke, mark: TextLabel }

local GarageScreen = {}

local gui: ScreenGui
local actions: Actions
local coins: TextLabel
local name: TextLabel
local status: TextLabel
local button: TextButton
local buttonEdge: UIStroke
local swatches: { Swatch } = {}
local shown = 1
local profile: Net.Profile
local act: (() -> ())? = nil

local function requirement(bike: BikeConfig.Bike): string
	if bike.world then
		return `Finish every level of {WorldRegistry[bike.world].name}`
	elseif bike.level then
		return `Finish level {bike.level}`
	end
	return bike.premium or ""
end

local function setButton(text: string, ready: boolean, run: (() -> ())?)
	button.Text = text
	button.Active = run ~= nil
	button.BackgroundColor3 = if ready then Theme.UI.orange else Theme.UI.levelLocked
	button.TextColor3 = if ready then Theme.UI.cream else Theme.UI.muted
	buttonEdge.Color = if ready then Theme.UI.darkOrange else Theme.UI.slate
	act = run
end

local function describe()
	local bike = BikeConfig[shown]
	local owned = Progress.ownsBike(profile, bike)
	name.Text = bike.name:upper()
	if owned then
		local riding = profile.bike == bike.id
		status.Text = if riding then "You are riding this one" else "Yours"
		if riding then
			setButton("RIDING", false, nil)
		else
			setButton("RIDE IT", true, function()
				actions.equip(bike.id)
			end)
		end
	elseif bike.price then
		local missing = bike.price - profile.coins
		status.Text = if missing > 0 then `{missing} more coins to go` else "You can afford this one"
		setButton(`BUY  {bike.price}`, missing <= 0, if missing > 0
			then nil
			else function()
				actions.buy(bike.id)
			end)
	else
		status.Text = requirement(bike)
		setButton("LOCKED", false, nil)
	end

	coins.Text = tostring(profile.coins)
	for index, swatch in swatches do
		local other = BikeConfig[index]
		swatch.edge.Color = if index == shown then Theme.UI.cream else Theme.UI.slate
		-- A tick for the one being ridden, a dot for others that are owned
		swatch.mark.Text = if profile.bike == other.id then "✓" elseif Progress.ownsBike(profile, other) then "•" else ""
	end
end

local function choose(index: number)
	shown = (index - 1) % #BikeConfig + 1
	actions.show(BikeConfig[shown].paint)
	describe()
end

function GarageScreen.refresh(newProfile: Net.Profile)
	profile = newProfile
	describe()
end

function GarageScreen.open()
	gui.Enabled = true
	for index, bike in BikeConfig do
		if bike.id == profile.bike then
			shown = index
		end
	end
	describe()
end

function GarageScreen.close()
	gui.Enabled = false
end

function GarageScreen.isOpen(): boolean
	return gui.Enabled
end

function GarageScreen.start(parent: Instance, newProfile: Net.Profile, newActions: Actions)
	profile = newProfile
	actions = newActions
	gui = UI.screen("Garage", 4, Enum.ScreenInsets.CoreUISafeInsets, parent)
	gui.Enabled = false
	local margin = Theme.Layout.margin

	local back = UI.button(gui, "", 1, UDim2.fromOffset(56, 48), false)
	back.Name = "Back"
	back.Position = UDim2.fromOffset(margin, margin)
	UI.arrow(back, 0.46, 0.5, 0.42, -90, Theme.UI.cream)
	back.Activated:Connect(function()
		actions.back()
	end)
	local title = UI.label(gui, "GARAGE", 28, UDim2.fromOffset(200, 48), UDim2.fromOffset(margin + 70, margin))
	title.Font = Theme.Font.heavy
	title.TextColor3 = Theme.UI.yellow
	title.TextXAlignment = Enum.TextXAlignment.Left
	coins = UI.counter(gui, true)

	for _, side in { -1, 1 } do
		local arrow = UI.button(gui, "", 1, UDim2.fromOffset(64, 76), false)
		arrow.Name = if side < 0 then "Previous" else "Next"
		arrow.AnchorPoint = Vector2.new(0.5, 0.5)
		arrow.Position = UDim2.fromScale(0.5 + side * 0.36, 0.38)
		UI.arrow(arrow, 0.5, 0.5, 0.42, side * 90, Theme.UI.cream)
		arrow.Activated:Connect(function()
			choose(shown + side)
		end)
	end

	local panel = UI.panel(gui, UDim2.fromOffset(PANEL.X, PANEL.Y), Theme.UI.panel)
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -margin)
	UI.outline(panel, Theme.UI.outline)
	-- Never more than about two fifths of the screen
	UI.fit(panel, PANEL.X, PANEL.Y * 2.5, 1.35)

	name = UI.label(panel, "", 28, UDim2.fromOffset(430, 34), UDim2.fromOffset(24, 16))
	name.Font = Theme.Font.heavy
	name.TextXAlignment = Enum.TextXAlignment.Left
	status = UI.label(panel, "", 17, UDim2.fromOffset(430, 24), UDim2.fromOffset(24, 54))
	status.TextXAlignment = Enum.TextXAlignment.Left

	button = UI.button(panel, "", 22, UDim2.fromOffset(220, 64), true)
	button.Name = "Action"
	button.Position = UDim2.fromOffset(PANEL.X - 244, 16)
	buttonEdge = button:FindFirstChildOfClass("UIStroke") :: UIStroke
	button.Activated:Connect(function()
		local run = act
		if run then
			run()
		end
	end)

	local width = #BikeConfig * SWATCH + (#BikeConfig - 1) * SWATCH_GAP
	for index, bike in BikeConfig do
		local swatch = UI.button(panel, "", 1, UDim2.fromOffset(SWATCH, SWATCH), false)
		swatch.Name = `Bike{index}`
		swatch.BackgroundColor3 = bike.paint.body
		swatch.Position = UDim2.fromOffset((PANEL.X - width) / 2 + (index - 1) * (SWATCH + SWATCH_GAP), 104)
		local stripe = UI.panel(swatch, UDim2.new(1, -16, 0, 8), bike.paint.highlight)
		stripe.Position = UDim2.new(0, 8, 1, -14)
		local mark = UI.label(swatch, "", 20, UDim2.new(1, 0, 0, 26), UDim2.fromOffset(0, 2))
		local edge = Instance.new("UIStroke")
		edge.Color = Theme.UI.outline
		edge.Thickness = 2
		edge.Parent = mark
		swatches[index] = { edge = swatch:FindFirstChildOfClass("UIStroke") :: UIStroke, mark = mark }
		swatch.Activated:Connect(function()
			choose(index)
		end)
	end
	describe()
end

return GarageScreen
