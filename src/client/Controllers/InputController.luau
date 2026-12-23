--!strict
-- Turns keys, touches and gamepads into one riding input.
--
-- Nothing is remembered from key presses: held keys are read afresh each time,
-- and each finger is tracked until it lifts, so no control can get stuck on.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local MotorcycleSimulation = require(ReplicatedStorage.Shared.Physics.MotorcycleSimulation)

export type Action = "leanBack" | "leanForward" | "brake" | "throttle"

local KEYS: { [Action]: { Enum.KeyCode } } = {
	throttle = { Enum.KeyCode.W, Enum.KeyCode.Up },
	brake = { Enum.KeyCode.S, Enum.KeyCode.Down },
	leanBack = { Enum.KeyCode.A, Enum.KeyCode.Left },
	leanForward = { Enum.KeyCode.D, Enum.KeyCode.Right },
}
local PAD = Enum.UserInputType.Gamepad1
local PAD_BUTTONS: { [Action]: { Enum.KeyCode } } = {
	throttle = { Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonA },
	brake = { Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonX },
	leanBack = { Enum.KeyCode.DPadLeft },
	leanForward = { Enum.KeyCode.DPadRight },
}
local STICK_THRESHOLD = 0.35

local InputController = {}

local touchButtons: { [Action]: GuiButton } = {}
local touches: { [InputObject]: Action } = {}
local commands: { [Enum.KeyCode]: () -> () } = {}
local stick = 0

local function actionUnder(position: Vector3, margin: number): Action?
	for action, button in touchButtons do
		local corner, size = button.AbsolutePosition, button.AbsoluteSize
		if
			position.X >= corner.X - margin
			and position.X <= corner.X + size.X + margin
			and position.Y >= corner.Y - margin
			and position.Y <= corner.Y + size.Y + margin
		then
			return action
		end
	end
	return nil
end

local function isTouch(input: InputObject): boolean
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

-- Makes an on-screen button work one of the controls.
function InputController.addTouchButton(action: Action, button: GuiButton)
	touchButtons[action] = button
	button.InputBegan:Connect(function(input: InputObject)
		if isTouch(input) then
			touches[input] = action
		end
	end)
end

function InputController.releaseAll()
	table.clear(touches)
	stick = 0
end

function InputController.onKey(keys: { Enum.KeyCode }, run: () -> ())
	for _, key in keys do
		commands[key] = run
	end
end

function InputController.isHeld(action: Action): boolean
	for _, held in touches do
		if held == action then
			return true
		end
	end
	if UserInputService:GetFocusedTextBox() then
		return false -- typing in chat
	end
	for _, key in KEYS[action] do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	for _, key in PAD_BUTTONS[action] do
		if UserInputService:IsGamepadButtonDown(PAD, key) then
			return true
		end
	end
	if action == "leanBack" then
		return stick < -STICK_THRESHOLD
	elseif action == "leanForward" then
		return stick > STICK_THRESHOLD
	end
	return false
end

function InputController.read(): MotorcycleSimulation.Input
	local back = InputController.isHeld("leanBack")
	local forward = InputController.isHeld("leanForward")
	return {
		throttle = InputController.isHeld("throttle"),
		brake = InputController.isHeld("brake"),
		lean = (if forward then 1 else 0) - (if back then 1 else 0),
	}
end

function InputController.start()
	UserInputService.InputBegan:Connect(function(input: InputObject)
		local command = commands[input.KeyCode]
		if command and not UserInputService:GetFocusedTextBox() then
			command()
		end
	end)
	-- A thumb may slide from one button to its neighbour without lifting.
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			stick = input.Position.X
		elseif input.UserInputType == Enum.UserInputType.Touch and touches[input] then
			local inside = actionUnder(input.Position, 0)
			if inside then
				touches[input] = inside
			elseif not actionUnder(input.Position, GameConfig.Touch.slideMargin) then
				touches[input] = nil
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		touches[input] = nil
	end)
	UserInputService.WindowFocusReleased:Connect(InputController.releaseAll)
	GuiService.MenuOpened:Connect(InputController.releaseAll)
end

return InputController
