--!strict
-- Hides the moment when one level is swapped for another.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

local LIFT = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

local Curtain = {}

local sheet: Frame

-- Covers the screen at once and then clears.
function Curtain.lift()
	sheet.BackgroundTransparency = 0
	sheet.Visible = true
	local clear = TweenService:Create(sheet, LIFT, { BackgroundTransparency = 1 })
	clear.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			sheet.Visible = false
		end
	end)
	clear:Play()
end

function Curtain.start(parent: Instance)
	sheet = UI.overlay(UI.screen("Curtain", 20, Enum.ScreenInsets.None, parent), "Curtain")
	sheet.Active = false
	sheet.BackgroundColor3 = Theme.UI.navy
end

return Curtain
