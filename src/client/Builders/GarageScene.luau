--!strict
-- The showroom: a bike on a round platform against a dark wall. It stands far
-- below the levels, and the camera goes there while the garage is open.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BikeBuilder = require(script.Parent.BikeBuilder)
local BikeConfig = require(ReplicatedStorage.Shared.Config.BikeConfig)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local MotorcycleSimulation = require(ReplicatedStorage.Shared.Physics.MotorcycleSimulation)
local PartKit = require(script.Parent.PartKit)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local FLOOR = -1500
local AXLE = PhysicsConfig.wheelX -- how far each wheel is from the middle of the bike
-- From the axles up to the middle of the bike, sitting on its springs
local RIDE_HEIGHT = MotorcycleSimulation.REST_HEIGHT - PhysicsConfig.wheelRadius
local VISIBLE_WIDTH = 24
local VISIBLE_HEIGHT = 18.5
local SWING = 0.35 -- radians the view swings each way
local SWING_SPEED = 0.5
local PLAIN: PartKit.Options = { shadow = false }

local GarageScene = {}

local folder: Folder
local bike: BikeBuilder.Bike? = nil
local clock = 0

local function buildRoom()
	local ui = Theme.UI
	PartKit.block(folder, Vector3.new(260, 160, 1), CFrame.new(0, FLOOR + 40, -30), ui.navy, PLAIN)
	PartKit.block(folder, Vector3.new(260, 1, 80), CFrame.new(0, FLOOR - 1.4, 0), ui.panel, PLAIN)
	-- Soft rings of light on the wall
	for index, radius in { 17, 13, 9 } do
		PartKit.disc(folder, radius, 0.4, Vector3.new(0, FLOOR + 4, -29.4 + index * 0.3), ui.navy:Lerp(ui.slate, index * 0.28), PLAIN)
	end
	for _, side in { -1, 1 } do
		local light = PartKit.block(folder, Vector3.new(0.5, 13, 0.5), CFrame.new(side * 12.5, FLOOR + 5, -20), ui.lightBlue, PLAIN)
		light.Material = Enum.Material.Neon
	end
	-- The platform: two steps with a bright edge
	for index, step in { { 7.4, 0.5, ui.slate }, { 6.6, 0.3, ui.orange }, { 6.4, 0.45, ui.panel } } do
		local radius, thick, color = step[1] :: number, step[2] :: number, step[3] :: Color3
		local top = FLOOR - 0.6 + index * 0.2
		local part = PartKit.disc(folder, radius, thick, Vector3.zero, color)
		part.CFrame = CFrame.new(0, top - thick / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	end
end

function GarageScene.show(paint: BikeConfig.Paint)
	if bike then
		bike.model:Destroy()
	end
	local shown = BikeBuilder.build(folder, paint)
	local height = PhysicsConfig.wheelRadius + RIDE_HEIGHT
	shown.move(
		CFrame.new(0, FLOOR + height, 0),
		Vector3.new(-AXLE, -RIDE_HEIGHT, 0),
		0,
		Vector3.new(AXLE, -RIDE_HEIGHT, 0),
		0,
		{ lean = 0, limbs = 0 }
	)
	bike = shown
end

-- Every frame while the garage is open.
function GarageScene.update(dt: number)
	clock += dt
	local camera = Workspace.CurrentCamera
	local view = camera.ViewportSize
	local aspect = if view.Y > 0 then view.X / view.Y else 16 / 9
	local spread = 2 * math.tan(math.rad(GameConfig.Camera.fieldOfView) / 2)
	local distance = math.max(VISIBLE_HEIGHT / spread, VISIBLE_WIDTH / (spread * aspect))
	local turn = math.sin(clock * SWING_SPEED) * SWING
	-- Aim below the bike, so that it sits above the panel at the bottom.
	local target = Vector3.new(0, FLOOR + 0.4, 0)
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = GameConfig.Camera.fieldOfView
	camera.CFrame = CFrame.new(target) * CFrame.Angles(0, turn, 0) * CFrame.new(0, 0, distance)
end

function GarageScene.open(paint: BikeConfig.Paint, parent: Instance)
	clock = 0
	folder = Instance.new("Folder")
	folder.Name = "Garage"
	buildRoom()
	GarageScene.show(paint)
	folder.Parent = parent
end

function GarageScene.close()
	folder:Destroy()
	bike = nil
end

return GarageScene
