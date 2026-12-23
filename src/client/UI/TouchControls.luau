--!strict
-- Four big thumb buttons: lean on the left, brake and go on the right.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local InputController = require(script.Parent.Parent.Controllers.InputController)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

type Action = InputController.Action
type Pad = { action: Action, button: TextButton, held: boolean, scale: UIScale, activeColor: Color3 }

local config = GameConfig.Touch
local IDLE_TRANSPARENCY = 0.25

local TouchControls = {}

local gui: ScreenGui
local pads: { Pad } = {}
local size = 1

-- A little bike tipping one way, with an arrow
local function drawLean(button: GuiObject, direction: number)
	local color = Theme.UI.white
	local bike = Instance.new("Frame")
	bike.AnchorPoint = Vector2.new(0.5, 0.5)
	bike.Position = UDim2.fromScale(0.5 - direction * 0.08, 0.4)
	bike.Size = UDim2.fromScale(0.5, 0.5)
	bike.BackgroundTransparency = 1
	bike.Rotation = direction * 24
	bike.Parent = button
	for _, x in { 0.18, 0.82 } do
		local wheel = Instance.new("Frame")
		wheel.AnchorPoint = Vector2.new(0.5, 0.5)
		wheel.Position = UDim2.fromScale(x, 0.62)
		wheel.Size = UDim2.fromScale(0.34, 0.34)
		wheel.BackgroundTransparency = 1
		UI.round(wheel, UDim.new(0.5, 0))
		UI.outline(wheel, color, 3)
		wheel.Parent = bike
	end
	UI.bar(bike, 0.5, 0.46, 0.62, 0.14, 0, color)
	UI.bar(bike, 0.78, 0.36, 0.34, 0.11, 70, color)
	UI.arrow(button, 0.5 + direction * 0.33, 0.4, 0.2, direction * 90, color)
end

local function drawPedal(button: GuiObject, up: boolean)
	local turn = if up then 0 else 180
	UI.arrow(button, 0.5, 0.31, 0.36, turn, Theme.UI.white)
	UI.arrow(button, 0.5, 0.5, 0.36, turn, Theme.UI.white)
end

local function createPad(action: Action, name: string, activeColor: Color3): Pad
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = false
	button.Text = ""
	button.BackgroundColor3 = Theme.UI.navy
	button.BackgroundTransparency = IDLE_TRANSPARENCY
	button.BorderSizePixel = 0
	UI.round(button, UDim.new(0.28, 0))
	UI.outline(button, Theme.UI.cream, 3)
	local scale = Instance.new("UIScale")
	scale.Parent = button

	local label = UI.label(button, name, 14, UDim2.fromScale(1, 0.2), UDim2.fromScale(0, 0.74))
	label.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 16
	limit.Parent = label

	button.Parent = gui
	InputController.addTouchButton(action, button)
	return { action = action, button = button, held = false, scale = scale, activeColor = activeColor }
end

local function layOut()
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1024, 768)
	local side = math.clamp(math.min(view.X, view.Y) * config.screenShare, config.smallest, config.largest) * size
	local margin = Theme.Layout.margin
	for index, pad in pads do
		local fromLeft = index <= 2
		local slot = if fromLeft then index - 1 else 4 - index
		local offset = margin + slot * (side + config.gap) + side / 2
		pad.button.AnchorPoint = Vector2.new(0.5, 0.5)
		pad.button.Size = UDim2.fromOffset(side, side)
		pad.button.Position = UDim2.new(if fromLeft then 0 else 1, if fromLeft then offset else -offset, 1, -margin - side / 2)
	end
end

-- Lights up whichever controls are held, whether by thumb or by key.
function TouchControls.update()
	for _, pad in pads do
		local held = InputController.isHeld(pad.action)
		if held ~= pad.held then
			pad.held = held
			pad.button.BackgroundColor3 = if held then pad.activeColor else Theme.UI.navy
			pad.button.BackgroundTransparency = if held then 0.1 else IDLE_TRANSPARENCY
			pad.scale.Scale = if held then 0.93 else 1
		end
	end
end

-- 1 is small, 2 medium and 3 large.
function TouchControls.setSize(choice: number)
	size = config.sizes[choice]
	layOut()
end

function TouchControls.setVisible(visible: boolean)
	gui.Enabled = visible and UserInputService.TouchEnabled
end

function TouchControls.start(parent: Instance)
	gui = UI.screen("TouchControls", 1, Enum.ScreenInsets.DeviceSafeInsets, parent)
	pads = {
		createPad("leanBack", "LEAN BACK", Theme.UI.lightBlue),
		createPad("leanForward", "LEAN FWD", Theme.UI.lightBlue),
		createPad("brake", "BRAKE", Theme.UI.red),
		createPad("throttle", "GO", Theme.UI.green),
	}
	drawLean(pads[1].button, -1)
	drawLean(pads[2].button, 1)
	drawPedal(pads[3].button, false)
	drawPedal(pads[4].button, true)

	layOut()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(layOut)
	end
	TouchControls.setVisible(true)
end

return TouchControls
