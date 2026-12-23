--!strict
-- A small staircase of platforms with a coin on each, plus a version sign.
-- It exists to prove that publishing works; replace it with the real game.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BuildInfo = require(ReplicatedStorage.Shared.BuildInfo)
local Scores = require(script.Parent.Scores)

local PLATFORM_COUNT = 8
local PLATFORM_SIZE = Vector3.new(10, 1, 10)
local FIRST_PLATFORM = Vector3.new(0, 3, -22)
local PLATFORM_STEP = Vector3.new(0, 4, -16) -- a default jump clears 7.2 studs
local COIN_RESPAWN_SECONDS = 5

local TestLevel = {}

local function createPart(name: string, size: Vector3, position: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Size = size
	part.Position = position
	part.Color = color
	return part
end

local function createCoin(position: Vector3, parent: Instance)
	local coin = createPart("Coin", Vector3.new(3, 3, 3), position, Color3.fromRGB(255, 200, 40))
	coin.Shape = Enum.PartType.Ball
	coin.Material = Enum.Material.Neon
	coin.CanCollide = false

	local available = true
	coin.Touched:Connect(function(hit: BasePart)
		local character = hit:FindFirstAncestorOfClass("Model")
		local player = character and Players:GetPlayerFromCharacter(character)
		if not available or not player then
			return
		end

		available = false
		coin.Transparency = 1
		Scores.addCoin(player)

		task.delay(COIN_RESPAWN_SECONDS, function()
			coin.Transparency = 0
			available = true
		end)
	end)

	coin.Parent = parent
end

local function createSign(parent: Instance)
	local sign =
		createPart("VersionSign", Vector3.new(16, 8, 1), Vector3.new(-18, 5, -20), Color3.fromRGB(35, 40, 60))

	-- Players spawn looking toward -Z, so they see the sign's back face.
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 80
	label.TextWrapped = true
	label.Text = `It works!\nVersion {BuildInfo.version}`
	label.Parent = gui

	gui.Parent = sign
	sign.Parent = parent
end

function TestLevel.build()
	local level = Instance.new("Folder")
	level.Name = "TestLevel"

	for index = 0, PLATFORM_COUNT - 1 do
		local position = FIRST_PLATFORM + PLATFORM_STEP * index
		local color = Color3.fromHSV(index / PLATFORM_COUNT, 0.6, 0.95)
		createPart(`Platform{index + 1}`, PLATFORM_SIZE, position, color).Parent = level
		createCoin(position + Vector3.new(0, 3, 0), level)
	end

	createSign(level)
	level.Parent = Workspace
end

return TestLevel
