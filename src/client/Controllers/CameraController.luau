--!strict
-- The side-on camera. It never turns; it follows the bike, looks further ahead
-- the faster the bike goes, and backs away a little at speed and in big jumps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)

local config = GameConfig.Camera

local CameraController = {}

local lead = 0
local height = 0
local zoom = 0
local high = 0
local menu = false
local chased = 0 -- 0 to 1
local below = 0
local shaking = 0
local clock = 0
local shakes = true

local function approach(current: number, target: number, speed: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-speed * dt))
end

-- How far away the camera is, and how much of the track it sees from there
local function baseView(camera: Camera): (number, number)
	local view = camera.ViewportSize
	local aspect = if view.Y > 0 then view.X / view.Y else 16 / 9
	local widthPerStud = 2 * math.tan(math.rad(config.fieldOfView) / 2) * aspect
	local distance = math.max(config.distance, config.visibleWidth / widthPerStud)
	return distance, distance * widthPerStud
end

-- Behind a menu the bike rides on the right, clear of the buttons.
function CameraController.setMenu(on: boolean)
	menu = on
end

function CameraController.setShake(on: boolean)
	shakes = on
end

-- A short jolt. 1 is a crash.
function CameraController.shake(strength: number)
	if shakes then
		shaking = math.max(shaking, strength)
	end
end

local function usualLead(): number
	if menu then
		return config.leadMenu
	end
	local _, width = baseView(Workspace.CurrentCamera)
	return width * config.leadSlow
end

-- Jumps straight to the bike, for starts and restarts.
function CameraController.snap(y: number)
	lead = usualLead()
	shaking = 0
	height = y + config.height
	zoom = 0
	high = 0
	chased = 0
	below = 0
end

-- above is how far the bike is over the track, and chaser what is after it.
function CameraController.update(
	x: number,
	y: number,
	vx: number,
	vy: number,
	airTime: number,
	above: number,
	chaser: string?,
	dt: number
): (number, number)
	local camera = Workspace.CurrentCamera
	local pace = math.clamp(math.abs(vx) / PhysicsConfig.maxSpeed, 0, 1)

	local distance, width = baseView(camera)

	local targetLead = width * (config.leadSlow + (config.leadFast - config.leadSlow) * pace)
	if menu then
		targetLead = config.leadMenu
	elseif vx < -4 then
		targetLead = 0
	end
	chased = approach(chased, if chaser and not menu then 1 else 0, config.chasedSpeed, dt)
	below = approach(below, if chaser == "lava" and not menu then config.dropChased else 0, config.chasedSpeed, dt)
	if not menu then
		targetLead += (config.leadChased - targetLead) * chased
	end
	lead = approach(lead, targetLead, config.leadSpeed, dt)

	-- Aim where the bike is about to be, which cancels most of the lag of a long
	-- fall. Never let it leave the middle of the screen.
	local extra = math.min(math.max(0, above - config.highStart), config.highZoomMost / config.highZoom)
	high = approach(high, extra, config.zoomSpeed * 2, dt)
	height = approach(height, y + config.height + vy * 0.1 - high * config.highDrop, config.followSpeed, dt)
	height = math.clamp(height, y - 9 - high * config.highDrop, y + 13)

	local jump = math.clamp((airTime - 0.35) / 0.8, 0, 1)
	zoom = approach(zoom, math.max(pace * 0.6, jump), config.zoomSpeed, dt)

	local cameraX = x + lead
	local cameraY = height - below
	clock += dt
	shaking = math.max(0, shaking - dt * config.shakeFade)
	local jolt = shaking * shaking * config.shakeSize
	local shakeX, shakeY = math.sin(clock * 61) * jolt, math.sin(clock * 47 + 1) * jolt
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = config.fieldOfView
	-- With no rotation a camera looks along -Z, which is straight at the track.
	camera.CFrame = CFrame.new(cameraX + shakeX, cameraY + shakeY, distance * (1 + config.zoomChased * chased + config.zoomOut * zoom + config.highZoom * high))
	return cameraX, cameraY
end

return CameraController
