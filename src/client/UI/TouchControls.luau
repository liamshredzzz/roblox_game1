--!strict
-- Four big round thumb buttons: lean on the left, brake and go on the right.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local InputController = require(script.Parent.Parent.Controllers.InputController)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

type Action = InputController.Action
type Pad = { action: Action, button: TextButton, face: Frame, ring: UIStroke, held: boolean, style: UI.ButtonStyle }

local config = GameConfig.Touch
-- Shares of a button's size
local DISC = 0.88
local RAISED = 0.46 -- the middle of the face
local SINK = 0.06 -- how far it goes down when held

local TouchControls = {}

local gui: ScreenGui
local pads: { Pad } = {}
local size = 1

-- What each button shows. Drawn twice: a dark copy just below, then the white.
local function drawLean(icon: GuiObject, direction: number, color: Color3)
	UI.turnArrow(icon, 0.5, 0.58, 0.32, 0.15, -direction * 100, direction * 75, color)
end

local function drawGo(icon: GuiObject, color: Color3)
	UI.triangle(icon, 0.54, 0.5, 0.95, 90, color)
end

local function drawStop(icon: GuiObject, color: Color3)
	UI.round(UI.bar(icon, 0.5, 0.5, 0.62, 0.62, 0, color), UDim.new(0.2, 0))
end

local function createPad(action: Action, name: string, style: UI.ButtonStyle, draw: (icon: GuiObject, color: Color3) -> ()): Pad
	local button = Instance.new("TextButton")
	button.Name = name
	button.AutoButtonColor = false
	button.BackgroundTransparency = 1
	button.Text = ""

	-- Tall enough to go around the face both up and pressed in
	local lip = UI.bar(button, 0.5, RAISED + SINK / 2, DISC, DISC + SINK, 0, style.lip)
	lip.Name = "Lip"
	local ring = UI.outline(lip, Theme.UI.outline, 4)
	local face = UI.dot(button, 0.5, RAISED, DISC, style.face)
	face.Name = "Face"
	face.ZIndex = 2
	local shade = Instance.new("UIGradient")
	shade.Color = Theme.buttonShade
	shade.Rotation = 90
	shade.Parent = face
	-- Light on the top of the dome
	local shine = UI.bar(face, 0.5, 0.11, 0.46, 0.1, 0, Theme.UI.white)
	shine.BackgroundTransparency = 0.6

	for _, layer in { { drop = 0.04, color = style.lip }, { drop = 0, color = Theme.UI.white } } do
		local icon = Instance.new("Frame")
		icon.Name = "Icon"
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.BackgroundTransparency = 1
		icon.Position = UDim2.fromScale(0.5, 0.49 + layer.drop)
		icon.Size = UDim2.fromScale(0.62, 0.62)
		icon.ZIndex = if layer.drop > 0 then 2 else 3
		draw(icon, layer.color)
		icon.Parent = face
	end

	-- The name, on a tag across the bottom
	local tag = UI.panel(button, UDim2.fromScale(0.3 + 0.07 * #name, 0.19), Theme.UI.outline)
	tag.Name = "Tag"
	tag.AnchorPoint = Vector2.new(0.5, 1)
	tag.Position = UDim2.fromScale(0.5, 1)
	tag.ZIndex = 3
	UI.round(tag, UDim.new(0.5, 0))
	local label = UI.label(tag, name, 14, UDim2.fromScale(0.86, 0.8), UDim2.fromScale(0.07, 0.1))
	label.Font = Theme.Font.button
	label.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 19
	limit.Parent = label

	button.Parent = gui
	InputController.addTouchButton(action, button)
	return { action = action, button = button, face = face, ring = ring, held = false, style = style }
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
			pad.face.Position = UDim2.fromScale(0.5, if held then RAISED + SINK * 0.8 else RAISED)
			pad.face.BackgroundColor3 = if held then pad.style.face:Lerp(Theme.UI.white, 0.2) else pad.style.face
			pad.ring.Color = if held then Theme.UI.white else Theme.UI.outline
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
		createPad("leanBack", "LEAN BACK", Theme.Button.blue, function(icon, color)
			drawLean(icon, -1, color)
		end),
		createPad("leanForward", "LEAN FWD", Theme.Button.blue, function(icon, color)
			drawLean(icon, 1, color)
		end),
		createPad("brake", "BRAKE", Theme.Button.red, drawStop),
		createPad("throttle", "GO", Theme.Button.green, drawGo),
	}

	layOut()
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(layOut)
	end
	TouchControls.setVisible(true)
end

return TouchControls
