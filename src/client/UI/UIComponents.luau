--!strict
-- The buttons, panels and labels every screen is made from.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local QUICK = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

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

-- A button that swells under the mouse and sinks when pressed.
function UIComponents.button(parent: Instance, text: string, textSize: number, size: UDim2, primary: boolean): TextButton
	local button = Instance.new("TextButton")
	button.AutoButtonColor = false
	button.BackgroundColor3 = if primary then Theme.UI.orange else Theme.UI.panel
	button.BorderSizePixel = 0
	button.Font = Theme.Font.heavy
	button.Text = text
	button.TextColor3 = Theme.UI.cream
	button.TextSize = textSize
	button.Size = size
	UIComponents.round(button)
	UIComponents.outline(button, if primary then Theme.UI.darkOrange else Theme.UI.slate)

	local scale = Instance.new("UIScale")
	scale.Parent = button
	local function resize(target: number)
		TweenService:Create(scale, QUICK, { Scale = target }):Play()
	end
	button.MouseEnter:Connect(function()
		resize(1.04)
	end)
	button.MouseLeave:Connect(function()
		resize(1)
	end)
	button.MouseButton1Down:Connect(function()
		resize(0.95)
	end)
	button.MouseButton1Up:Connect(function()
		resize(1)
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
