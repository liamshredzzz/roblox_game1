--!strict
-- Four big round thumb buttons, each an arrow: lean on the left, brake and go on
-- the right.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local InputController = require(script.Parent.Parent.Controllers.InputController)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

type Action = InputController.Action
type Pad = { action: Action, button: TextButton, face: Frame, disc: Frame, held: boolean }

local config = GameConfig.Touch
-- Shares of a button's size
local ARROW = 0.7
local PRESSED = 0.62
-- How see-through the dark disc is
local CLEAR = 0.45
local CLEAR_PRESSED = 0.15

local TouchControls = {}

local gui: ScreenGui
local pads: { Pad } = {}
local size = 1

-- Orange arrows with a black outline, and a white one around that. Each is drawn
-- three times, from the back: grow is how much bigger this layer is.
type Draw = (icon: GuiObject, grow: number, color: Color3) -> ()

-- A thick arrow bent over the top, with a flat foot
local function drawLean(direction: number): Draw
	return function(icon, grow, color)
		for step = 0, 6 do
			local angle = -direction * (72 - step * 19)
			local around = math.rad(angle)
			UI.box(icon, 0.5 + 0.36 * math.sin(around), 0.74 - 0.36 * math.cos(around), 0.17 + grow, 0.25 + grow, angle, color)
		end
		UI.triangle(icon, 0.5 + direction * 0.34, 0.69, 0.5 + grow * 1.3, direction * 158, color)
	end
end

-- 1 points the way the bike goes, -1 back
local function drawArrow(direction: number): Draw
	return function(icon, grow, color)
		UI.box(icon, 0.5 - 0.24 * direction, 0.5, 0.44 + grow, 0.4 + grow, 2 * direction, color)
		UI.box(icon, 0.5 - 0.4 * direction, 0.5, 0.13 + grow, 0.5 + grow, -3 * direction, color)
		UI.triangle(icon, 0.5 + 0.2 * direction, 0.5, 0.8 + grow * 1.3, 90 * direction, color)
	end
end

-- Black scratches, where paint has come off
local function scratch(icon: GuiObject, marks: { { number } })
	for _, mark in marks do
		UI.box(icon, mark[1], mark[2], mark[3], 0.022, mark[4], Theme.Ride.ink)
	end
end

local LEAN_MARKS = { { 0.3, 0.42, 0.13, -40 }, { 0.44, 0.33, 0.11, -14 }, { 0.62, 0.42, 0.12, 24 }, { 0.72, 0.56, 0.1, 50 } }
local ARROW_MARKS = { { 0.3, 0.42, 0.12, 6 }, { 0.42, 0.6, 0.14, -8 }, { 0.58, 0.46, 0.13, -48 }, { 0.62, 0.58, 0.1, 35 } }

local function createPad(action: Action, name: string, draw: Draw, marks: { { number } }): Pad
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Text = ""

	local disc = UI.dot(button, 0.5, 0.5, 1, Theme.Ride.ink)
	disc.Name = "Disc"
	disc.BackgroundTransparency = CLEAR
	local face = Instance.new("Frame")
	face.Name = "Face"
	face.AnchorPoint = Vector2.new(0.5, 0.5)
	face.BackgroundTransparency = 1
	face.Position = UDim2.fromScale(0.5, 0.5)
	face.Size = UDim2.fromScale(ARROW, ARROW)
	face.ZIndex = 2
	face.Parent = button

	for index, layer in { { grow = 0.16, color = Theme.Ride.chalk }, { grow = 0.1, color = Theme.Ride.ink }, { grow = 0, color = Theme.Ride.paint } } do
		local icon = Instance.new("Frame")
		icon.Name = `Layer{index}`
		icon.BackgroundTransparency = 1
		icon.Size = UDim2.fromScale(1, 1)
		icon.ZIndex = index
		draw(icon, layer.grow, layer.color)
		if index == 3 then
			scratch(icon, marks)
		end
		icon.Parent = face
	end

	button.Parent = gui
	InputController.addTouchButton(action, button)
	return { action = action, button = button, face = face, disc = disc, held = false }
end

local function layOut()
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1024, 768)
	local side = math.clamp(math.min(view.X, view.Y) * config.screenShare, config.smallest, config.largest) * size
	local margin = Theme.Layout.margin
	-- Outwards in, from each bottom corner
	for _, corner in { { right = false, pads = { pads[1], pads[2] } }, { right = true, pads = { pads[4], pads[3] } } } do
		local x = margin
		for _, pad in corner.pads do
			local across = if pad.action == "throttle" then side * config.goScale else side
			local edge = if corner.right then 1 else 0
			pad.button.AnchorPoint = Vector2.new(edge, 1)
			pad.button.Size = UDim2.fromOffset(across, across)
			pad.button.Position = UDim2.new(edge, if corner.right then -x else x, 1, -margin)
			x += across + config.gap
		end
	end
end

-- Presses in whichever controls are held, whether by thumb or by key.
function TouchControls.update()
	for _, pad in pads do
		local held = InputController.isHeld(pad.action)
		if held ~= pad.held then
			pad.held = held
			local size = if held then PRESSED else ARROW
			pad.face.Size = UDim2.fromScale(size, size)
			pad.disc.BackgroundTransparency = if held then CLEAR_PRESSED else CLEAR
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
		createPad("leanBack", "LEAN BACK", drawLean(-1), LEAN_MARKS),
		createPad("leanForward", "LEAN FWD", drawLean(1), LEAN_MARKS),
		createPad("brake", "BRAKE", drawArrow(-1), ARROW_MARKS),
		createPad("throttle", "GO", drawArrow(1), ARROW_MARKS),
	}

	layOut()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(layOut)
	end
	TouchControls.setVisible(true)
end

return TouchControls
