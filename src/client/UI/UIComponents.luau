--!strict
-- The buttons, panels and labels every screen is made from.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local QUICK = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local SHINE = 0.28 -- how much lighter the top edge of a button is than its face

local UIComponents = {}

function UIComponents.round(target: GuiObject, radius: UDim?)
	local corner = target:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius = radius or UDim.new(0, Theme.Layout.corner)
	corner.Parent = target
end

function UIComponents.outline(target: GuiObject, color: Color3, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness or Theme.Layout.stroke
	stroke.Parent = target
	return stroke
end

function UIComponents.screen(name: string, order: number, insets: Enum.ScreenInsets, parent: Instance): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = order
	gui.ResetOnSpawn = false
	gui.ScreenInsets = insets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent
	return gui
end

function UIComponents.panel(parent: Instance, size: UDim2, color: Color3?, transparency: number?): Frame
	local frame = Instance.new("Frame")
	frame.Size = size
	frame.BackgroundColor3 = color or Theme.UI.navy
	frame.BackgroundTransparency = transparency or 0
	frame.BorderSizePixel = 0
	UIComponents.round(frame)
	frame.Parent = parent
	return frame
end

-- A dark sheet over the whole screen, hidden to begin with.
function UIComponents.overlay(gui: ScreenGui, name: string): Frame
	local sheet = Instance.new("Frame")
	sheet.Name = name
	sheet.Active = true
	sheet.BackgroundColor3 = Theme.UI.navy
	sheet.BackgroundTransparency = 0.45
	sheet.BorderSizePixel = 0
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.Visible = false
	sheet.Parent = gui
	return sheet
end

-- A panel in the middle of a sheet. It shrinks to fit a small phone and grows a
-- little on a tablet.
function UIComponents.card(sheet: Frame, width: number, height: number): Frame
	local card = UIComponents.panel(sheet, UDim2.fromOffset(width, height), Theme.UI.panel)
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	UIComponents.outline(card, Theme.UI.outline)

	UIComponents.fit(card, width, height, 1.35)
	return card
end

-- Scales something with a size in pixels so that it fits any screen.
function UIComponents.fit(target: GuiObject, width: number, height: number, largest: number)
	local scale = Instance.new("UIScale")
	scale.Parent = target
	local camera = Workspace.CurrentCamera :: Camera
	local function fit()
		local screen = camera.ViewportSize
		scale.Scale = math.clamp(math.min((screen.X - 24) / width, (screen.Y - 24) / height), 0.4, largest)
	end
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)
	fit()
end

function UIComponents.label(parent: Instance, text: string, textSize: number, size: UDim2, position: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Theme.Font.bold
	label.Text = text
	label.TextSize = textSize
	label.TextColor3 = Theme.UI.cream
	label.Size = size
	label.Position = position
	label.Parent = parent
	return label
end

-- Outlines the letters of a label.
function UIComponents.outlineText(label: TextLabel, thickness: number): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Theme.UI.outline
	stroke.Thickness = thickness
	stroke.Parent = label
	return stroke
end

export type ButtonStyle = { read face: Color3, read lip: Color3, read text: Color3 }

-- The raised part of a button. Anything drawn on a button goes on this, so that
-- it moves when the button is pressed.
function UIComponents.face(button: TextButton): Frame
	return (button :: any).Face
end

-- The line around a button.
function UIComponents.edge(button: TextButton): UIStroke
	return (button :: any).Lip.UIStroke
end

function UIComponents.setText(button: TextButton, text: string)
	(button :: any).Face.Label.Text = text
end

function UIComponents.paint(button: TextButton, style: ButtonStyle)
	local parts = button :: any
	parts.Face.BackgroundColor3 = style.face
	parts.Face.Shine.BackgroundColor3 = style.face:Lerp(Theme.UI.white, SHINE)
	parts.Lip.BackgroundColor3 = style.lip
	parts.Face.Label.TextColor3 = style.text
end

-- A chunky button that sinks when pressed. The button itself is invisible and
-- never moves, so that it stays under the finger.
function UIComponents.button(parent: Instance, text: string, textSize: number, size: UDim2, style: ButtonStyle): TextButton
	local depth = Theme.Layout.buttonDepth
	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Name = if text == "" then "Button" else text
	button.Size = size
	button.Text = ""

	local lip = UIComponents.panel(button, UDim2.fromScale(1, 1), style.lip)
	lip.Name = "Lip"
	UIComponents.outline(lip, Theme.UI.outline)

	local face = UIComponents.panel(button, UDim2.new(1, 0, 1, -depth), style.face)
	face.Name = "Face"
	face.ZIndex = 2
	local shade = Instance.new("UIGradient")
	shade.Color = Theme.buttonShade
	shade.Rotation = 90
	shade.Parent = face
	-- Light catching the top edge
	local shine = UIComponents.panel(face, UDim2.new(1, -20, 0, 3), style.face:Lerp(Theme.UI.white, SHINE))
	shine.Name = "Shine"
	shine.Position = UDim2.fromOffset(10, 4)

	local label = UIComponents.label(face, text, textSize, UDim2.fromScale(1, 1), UDim2.new())
	label.Name = "Label"
	label.Font = Theme.Font.button
	label.TextColor3 = style.text
	UIComponents.outlineText(label, if textSize > 24 then 3 else 2)

	local function sink(y: number)
		TweenService:Create(face, QUICK, { Position = UDim2.fromOffset(0, y) }):Play()
	end
	button.MouseEnter:Connect(function()
		if button.Active then
			sink(-2)
		end
	end)
	button.MouseLeave:Connect(function()
		sink(0)
	end)
	button.MouseButton1Down:Connect(function()
		if button.Active then
			sink(depth - 1)
		end
	end)
	button.MouseButton1Up:Connect(function()
		sink(0)
	end)
	button.Activated:Connect(function()
		SoundController.play("click")
	end)
	button.Parent = parent
	return button
end

-- A bar with round ends, for drawing icons. Position is its middle.
function UIComponents.bar(parent: Instance, x: number, y: number, length: number, thickness: number, turn: number, color: Color3): Frame
	local bar = Instance.new("Frame")
	bar.AnchorPoint = Vector2.new(0.5, 0.5)
	bar.Position = UDim2.fromScale(x, y)
	bar.Size = UDim2.fromScale(length, thickness)
	bar.Rotation = turn
	bar.BackgroundColor3 = color
	bar.BorderSizePixel = 0
	UIComponents.round(bar, UDim.new(0.5, 0))
	bar.Parent = parent
	return bar
end

-- The same with square ends
function UIComponents.box(parent: Instance, x: number, y: number, length: number, thickness: number, turn: number, color: Color3): Frame
	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(x, y)
	box.Size = UDim2.fromScale(length, thickness)
	box.Rotation = turn
	box.BackgroundColor3 = color
	box.BorderSizePixel = 0
	box.Parent = parent
	return box
end

-- A rough stroke of black paint to write on. Its ragged ends stick out past size.
function UIComponents.brush(parent: Instance, size: UDim2): Frame
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = size
	local bristles = {
		-- middle x, middle y, length, thickness, turn
		{ 0.52, 0.09, 0.8, 0.1, -1 }, { 0.47, 0.2, 1.02, 0.17, 0.5 }, { 0.53, 0.36, 1.12, 0.2, -0.6 },
		{ 0.48, 0.53, 1.08, 0.22, 0.4 }, { 0.54, 0.7, 1.16, 0.2, -0.5 }, { 0.46, 0.84, 0.98, 0.16, 0.8 },
		{ 0.6, 0.95, 0.72, 0.08, -0.8 }, { 1.1, 0.5, 0.16, 0.05, -2 }, { -0.09, 0.66, 0.14, 0.05, 2 }, { 1.06, 0.16, 0.12, 0.05, -3 },
	}
	for _, bristle in bristles do
		local stroke = UIComponents.box(holder, bristle[1], bristle[2], bristle[3], bristle[4], bristle[5], Theme.Ride.ink)
		stroke.Name = "Bristle"
	end
	holder.Parent = parent
	return holder
end

-- An arrowhead. Turn 0 points up and turns go clockwise, in degrees.
function UIComponents.arrow(parent: Instance, x: number, y: number, size: number, turn: number, color: Color3): Frame
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(x, y)
	holder.Size = UDim2.fromScale(size, size)
	holder.BackgroundTransparency = 1
	holder.Rotation = turn
	UIComponents.bar(holder, 0.3, 0.5, 0.68, 0.22, -45, color)
	UIComponents.bar(holder, 0.7, 0.5, 0.68, 0.22, 45, color)
	holder.Parent = parent
	return holder
end

-- A filled circle. Position is its middle.
function UIComponents.dot(parent: Instance, x: number, y: number, size: number, color: Color3): Frame
	return UIComponents.bar(parent, x, y, size, size, 0, color)
end

-- A filled triangle with round corners. Turn 0 points up, as for arrows.
function UIComponents.triangle(parent: Instance, x: number, y: number, size: number, turn: number, color: Color3): Frame
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(x, y)
	holder.Size = UDim2.fromScale(size, size)
	holder.BackgroundTransparency = 1
	holder.Rotation = turn
	-- Three thick sides, and a dot to fill the hole between them
	UIComponents.bar(holder, 0.5, 0.7, 0.89, 0.2, 0, color)
	UIComponents.bar(holder, 0.327, 0.4, 0.89, 0.2, -60, color)
	UIComponents.bar(holder, 0.673, 0.4, 0.89, 0.2, 60, color)
	UIComponents.dot(holder, 0.5, 0.5, 0.44, color)
	holder.Parent = parent
	return holder
end

-- An arrow bent around a circle, from one angle to another. Angles go clockwise
-- from the top, in degrees.
function UIComponents.turnArrow(parent: Instance, x: number, y: number, radius: number, thickness: number, from: number, to: number, color: Color3)
	local steps = math.ceil(math.abs(to - from) / 8)
	local turn = (to - from) / steps
	local length = 2 * radius * math.sin(math.rad(math.abs(turn) / 2)) + thickness
	for step = 1, steps do
		local angle = from + turn * (step - 0.5)
		local around = math.rad(angle)
		UIComponents.bar(parent, x + radius * math.sin(around), y - radius * math.cos(around), length, thickness, angle, color)
	end
	local tip = math.rad(to)
	local facing = to + if to > from then 90 else -90
	UIComponents.triangle(parent, x + radius * math.sin(tip), y - radius * math.cos(tip), thickness * 3, facing, color)
end

-- A square to draw an icon in. Position is its middle.
function UIComponents.icon(parent: Instance, size: number, position: UDim2): Frame
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.BackgroundTransparency = 1
	icon.Position = position
	icon.Size = UDim2.fromOffset(size, size)
	icon.Parent = parent
	return icon
end

-- A coin to put beside a number. Position is its middle.
function UIComponents.coin(parent: Instance, size: number, position: UDim2)
	local coin = UIComponents.panel(parent, UDim2.fromOffset(size, size), Theme.UI.yellow)
	coin.AnchorPoint = Vector2.new(0.5, 0.5)
	coin.Position = position
	UIComponents.round(coin, UDim.new(0.5, 0))
	UIComponents.outline(coin, Theme.UI.orange, 2)
end

-- A number in a top corner of the screen: stars on the left, coins on the right.
function UIComponents.counter(parent: Instance, right: boolean): TextLabel
	local margin = Theme.Layout.margin
	local chip = UIComponents.panel(parent, UDim2.fromOffset(124, 44), Theme.UI.navy, 0.15)
	chip.AnchorPoint = Vector2.new(if right then 1 else 0, 0)
	chip.Position = UDim2.new(if right then 1 else 0, if right then -margin else margin, 0, margin)
	UIComponents.outline(chip, Theme.UI.slate, 2)
	if right then
		UIComponents.coin(chip, 20, UDim2.fromOffset(24, 22))
	else
		local icon = UIComponents.label(chip, "★", 24, UDim2.fromOffset(28, 44), UDim2.fromOffset(10, 0))
		icon.TextColor3 = Theme.UI.yellow
	end
	local value = UIComponents.label(chip, "0", 18, UDim2.new(1, -52, 1, 0), UDim2.fromOffset(44, 0))
	value.TextXAlignment = Enum.TextXAlignment.Left
	return value
end

-- Three stars in a row, filled up to a count.
export type Stars = { holder: Frame, set: (count: number) -> (), labels: { TextLabel } }

function UIComponents.stars(parent: Instance, size: number, position: UDim2, anchor: Vector2): Stars
	local holder = Instance.new("Frame")
	holder.AnchorPoint = anchor
	holder.BackgroundTransparency = 1
	holder.Position = position
	holder.Size = UDim2.fromOffset(size * 3.3, size)
	holder.Parent = parent
	local labels: { TextLabel } = {}
	for index = 1, 3 do
		local label = UIComponents.label(holder, "★", size, UDim2.fromOffset(size, size), UDim2.fromOffset(size * 1.15 * (index - 1), 0))
		label.Name = `Star{index}`
		label.TextColor3 = Theme.UI.emptyStar
		UIComponents.outlineText(label, math.max(1, size / 20))
		labels[index] = label
	end
	return {
		holder = holder,
		labels = labels,
		set = function(count: number)
			for index, label in labels do
				label.TextColor3 = if index <= count then Theme.UI.yellow else Theme.UI.emptyStar
			end
		end,
	}
end

return UIComponents
