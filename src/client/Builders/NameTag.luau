--!strict
-- The gold VIP tag that floats over a rider.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local PartKit = require(script.Parent.PartKit)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local HEIGHT = 5.2 * PhysicsConfig.size -- above the middle of the bike

export type Tag = { move: (x: number, y: number) -> (), show: (visible: boolean) -> (), destroy: () -> () }

local NameTag = {}

function NameTag.build(parent: Instance): Tag
	local anchor = PartKit.block(parent, Vector3.new(0.2, 0.2, 0.2), CFrame.identity, Theme.UI.yellow, { name = "NameTag", transparency = 1, shadow = false })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(9, 1.5) -- in studs
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true

	-- The name, on a dark plate with a gold edge
	local plate = Instance.new("Frame")
	plate.BackgroundColor3 = Theme.UI.outline
	plate.BackgroundTransparency = 0.15
	plate.BorderSizePixel = 0
	plate.Size = UDim2.fromScale(1, 1)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.3, 0)
	corner.Parent = plate
	local edge = Instance.new("UIStroke")
	edge.Color = Theme.UI.yellow
	edge.Thickness = 2
	edge.Parent = plate

	local function words(text: string, x: number, width: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(x, 0.16)
		label.Size = UDim2.fromScale(width, 0.68)
		label.Font = Theme.Font.heavy
		label.Text = text
		label.TextColor3 = color
		label.TextScaled = true
		label.Parent = plate
		return label
	end
	local badge = words("VIP", 0.03, 0.24, Theme.UI.outline)
	badge.BackgroundColor3 = Theme.UI.yellow
	badge.BackgroundTransparency = 0
	local badgeCorner = Instance.new("UICorner")
	badgeCorner.CornerRadius = UDim.new(0.25, 0)
	badgeCorner.Parent = badge
	words(Players.LocalPlayer.DisplayName, 0.3, 0.66, Theme.UI.cream)

	plate.Parent = gui
	gui.Parent = anchor
	return {
		move = function(x: number, y: number)
			anchor.CFrame = CFrame.new(x, y + HEIGHT, 1)
		end,
		show = function(visible: boolean)
			gui.Enabled = visible
		end,
		destroy = function()
			anchor:Destroy()
		end,
	}
end

return NameTag
