--!strict
-- The buttons, panels and labels every screen is made from.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local QUICK = TweenInfo.new(0.09, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local UIComponents = {}

function UIComponents.round(target: GuiObject, radius: UDim?)
	local corner = Instance.new("UICorner")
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

return UIComponents
