--!strict
-- The showroom: a bike on a round platform against a dark wall. It stands far
-- below the levels, and the camera goes there while the garage or the shop is open.
-- In the shop it also shows off trails, crash effects and stunts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BikeBuilder = require(script.Parent.BikeBuilder)
local CrashEffect = require(script.Parent.CrashEffect)
local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local MotorcycleSimulation = require(ReplicatedStorage.Shared.Physics.MotorcycleSimulation)
local NameTag = require(script.Parent.NameTag)
local PartKit = require(script.Parent.PartKit)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)
local Shop = require(ReplicatedStorage.Shared.Rules.Shop)
local ShopConfig = require(ReplicatedStorage.Shared.Config.ShopConfig)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local TrailEffect = require(script.Parent.TrailEffect)

local FLOOR = -1500
local AXLE = PhysicsConfig.wheelX -- how far each wheel is from the middle of the bike
-- From the axles up to the middle of the bike, sitting on its springs
local RIDE_HEIGHT = MotorcycleSimulation.REST_HEIGHT - PhysicsConfig.wheelRadius
local HEIGHT = FLOOR + PhysicsConfig.wheelRadius + RIDE_HEIGHT
local VISIBLE_WIDTH = 24
local VISIBLE_HEIGHT = 18.5
-- What has to fit in the part of the screen that the shop leaves free
local SHOP_WIDTH = 15
local SHOP_HEIGHT = 12.5
local SWING = 0.35 -- radians the view swings each way
local SWING_SPEED = 0.5
local PLAIN: PartKit.Options = { shadow = false }
-- For the shop's previews
local RIDE_SPEED = 34
local CRASH_PAUSE = 1 -- seconds between crashes
local STUNT_SECONDS = 1.9
local STUNT_LIFT = 3.5

-- A part of the screen: its middle and size, as shares of the whole
export type Area = { x: number, y: number, width: number, height: number }

local GarageScene = {}

local folder: Folder
local bike: BikeBuilder.Bike? = nil
local trail: TrailEffect.Trail? = nil
local crash: CrashEffect.Crash? = nil
local tag: NameTag.Tag? = nil
local look: Shop.Look
local showing: ShopConfig.Slot? = nil -- what is being shown off
local built = "" -- the key of the look that the bike was built for
local clock = 0
local since = 0 -- since the last crash or stunt began
local stunt = 1

local lamps: { BasePart } = {}

local function buildRoom()
	table.clear(lamps)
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
		table.insert(lamps, light)
	end
	-- The platform: two steps with a bright edge
	for index, step in { { 7.4, 0.5, ui.slate }, { 6.6, 0.3, ui.orange }, { 6.4, 0.45, ui.panel } } do
		local radius, thick, color = step[1] :: number, step[2] :: number, step[3] :: Color3
		local top = FLOOR - 0.6 + index * 0.2
		local part = PartKit.disc(folder, radius, thick, Vector3.zero, color)
		part.CFrame = CFrame.new(0, top - thick / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
	end
end

local function place(shown: BikeBuilder.Bike, lift: number, depth: number, spin: number, flair: number)
	shown.move(
		CFrame.new(0, HEIGHT + lift, depth),
		Vector3.new(-AXLE, -RIDE_HEIGHT, 0),
		spin,
		Vector3.new(AXLE, -RIDE_HEIGHT, 0),
		spin,
		{ lean = 0, limbs = 0, stunt = stunt, flair = flair }
	)
end

-- Puts a look on the platform. A slot shows off what is in it.
function GarageScene.show(new: Shop.Look, slot: ShopConfig.Slot?)
	look = new
	showing = slot
	since = 0
	if not bike or built ~= new.key then
		if bike then
			bike.model:Destroy()
		end
		bike = BikeBuilder.build(folder, new.paint, new.skin)
		built = new.key
	end
	if trail then
		trail.destroy()
	end
	trail = if slot == "trail" and new.trail then TrailEffect.build(folder, new.trail) else nil
	if crash then
		crash.destroy()
	end
	crash = if slot == "crash" and new.crash then CrashEffect.build(folder, new.crash) else nil
	if tag then
		tag.destroy()
	end
	tag = if new.tag then NameTag.build(folder) else nil
	if tag then
		tag.move(0, HEIGHT)
	end
	if bike then
		place(bike, 0, 0, 0, 0)
	end
end

local function perform(dt: number)
	local shown = bike
	if not shown then
		return
	end
	local before = since
	since += dt
	if trail then
		place(shown, 0, 0, -clock * RIDE_SPEED / PhysicsConfig.wheelRadius, 0)
		trail.update(-AXLE, HEIGHT - RIDE_HEIGHT + 0.6 + math.sin(clock * 2.2) * 0.35, dt, RIDE_SPEED)
	elseif crash and look.crash then
		local length = CrashEffect.seconds(look.crash)
		if since >= length + CRASH_PAUSE then
			since = 0
		end
		-- It waits a moment before the first one, too.
		if before < CRASH_PAUSE / 2 and since >= CRASH_PAUSE / 2 then
			crash.play(0, HEIGHT, 0, look)
		end
		crash.update(dt)
		local gone = crash.hidesBike and since >= CRASH_PAUSE / 2 and since < CRASH_PAUSE / 2 + length
		place(shown, 0, if gone then 9000 else 0, 0, 0)
	elseif showing == "stunts" then
		if since >= STUNT_SECONDS then
			since = 0
			stunt = stunt % BikeBuilder.stunts + 1
		end
		local high = math.sin(math.pi * since / STUNT_SECONDS)
		place(shown, STUNT_LIFT * high, 0, 0, math.clamp(high * 1.8 - 0.6, 0, 1))
	end
end

-- Every frame while it can be seen. An area puts the bike in just that part of the
-- screen; without one it fills the garage.
function GarageScene.update(dt: number, area: Area?)
	clock += dt
	perform(dt)
	local camera = Workspace.CurrentCamera
	local view = camera.ViewportSize
	local aspect = if view.Y > 0 then view.X / view.Y else 16 / 9
	local spread = 2 * math.tan(math.rad(GameConfig.Camera.fieldOfView) / 2)
	local distance = math.max(VISIBLE_HEIGHT / spread, VISIBLE_WIDTH / (spread * aspect))
	local turn = math.sin(clock * SWING_SPEED) * SWING
	-- Aim below the bike, so that it sits above the panel at the bottom.
	local target = Vector3.new(0, FLOOR + 0.4, 0)
	local shift = Vector3.zero
	if area then
		distance = math.max(SHOP_HEIGHT / (spread * area.height), SHOP_WIDTH / (spread * aspect * area.width))
		target = Vector3.new(0, FLOOR + 4.4, 0)
		shift = Vector3.new((0.5 - area.x) * aspect, area.y - 0.5, 0) * spread * distance
		turn *= 0.6
	end
	for _, lamp in lamps do
		lamp.Transparency = if area then 1 else 0 -- one would stand right behind the bike
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = GameConfig.Camera.fieldOfView
	camera.CFrame = CFrame.new(target) * CFrame.Angles(0, turn, 0) * CFrame.new(shift + Vector3.new(0, 0, distance))
end

function GarageScene.open(new: Shop.Look, parent: Instance)
	clock = 0
	folder = Instance.new("Folder")
	folder.Name = "Garage"
	folder.Parent = parent
	buildRoom()
	GarageScene.show(new)
end

function GarageScene.close()
	folder:Destroy()
	bike, trail, crash, tag, showing = nil, nil, nil, nil, nil
	built = ""
end

return GarageScene
