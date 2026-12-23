--!strict
-- The side-on camera. It never turns; it follows the bike, looks further ahead
-- the faster the bike goes, and backs away a little at speed and in big jumps.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GameConfig = require(ReplicatedStorage.Shared.Config.GameConfig)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)

local config = GameConfig.Camera

local CameraController = {}

local lead = config.leadSlow
local height = 0
local zoom = 0

local function approach(current: number, target: number, speed: number, dt: number): number
	return current + (target - current) * (1 - math.exp(-speed * dt))
end

local function baseDistance(camera: Camera): number
	local view = camera.ViewportSize
	local aspect = if view.Y > 0 then view.X / view.Y else 16 / 9
	local widthPerStud = 2 * math.tan(math.rad(config.fieldOfView) / 2) * aspect
	return math.max(config.distance, config.visibleWidth / widthPerStud)
end

-- Jumps straight to the bike, for starts and restarts.
function CameraController.snap(y: number)
	lead = config.leadSlow
	height = y + config.height
	zoom = 0
end

function CameraController.update(x: number, y: number, vx: number, vy: number, airTime: number, dt: number): (number, number)
	local camera = Workspace.CurrentCamera
	local pace = math.clamp(math.abs(vx) / PhysicsConfig.maxSpeed, 0, 1)

	local targetLead = config.leadSlow + (config.leadFast - config.leadSlow) * pace
	if vx < -4 then
		targetLead = -config.leadSlow * 0.5
	end
	lead = approach(lead, targetLead, config.leadSpeed, dt)

	-- Aim where the bike is about to be, which cancels most of the lag of a long
	-- fall. Never let it leave the middle of the screen.
	height = approach(height, y + config.height + vy * 0.1, config.followSpeed, dt)
	height = math.clamp(height, y - 9, y + 13)

	local jump = math.clamp((airTime - 0.35) / 0.8, 0, 1)
	zoom = approach(zoom, math.max(pace * 0.6, jump), config.zoomSpeed, dt)

	local cameraX = x + lead
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = config.fieldOfView
	-- With no rotation a camera looks along -Z, which is straight at the track.
	camera.CFrame = CFrame.new(cameraX, height, baseDistance(camera) * (1 + config.zoomOut * zoom))
	return cameraX, height
end

return CameraController
