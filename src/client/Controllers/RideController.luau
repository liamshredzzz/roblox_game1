--!strict
-- One rider's go at a track: runs the physics, draws the bike, and handles
-- checkpoints, crashes, restarts and the finish.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BikeBuilder = require(script.Parent.Parent.Builders.BikeBuilder)
local CameraController = require(script.Parent.CameraController)
local CollisionGeometry = require(Shared.Physics.CollisionGeometry)
local EffectsController = require(script.Parent.EffectsController)
local FixedStepper = require(Shared.Physics.FixedStepper)
local GameConfig = require(Shared.Config.GameConfig)
local InputController = require(script.Parent.InputController)
local LevelBuilder = require(script.Parent.Parent.Builders.LevelBuilder)
local MotorcycleSimulation = require(Shared.Physics.MotorcycleSimulation)
local PhysicsConfig = require(Shared.Config.PhysicsConfig)
local Theme = require(Shared.Config.Theme)
local TrackBuilder = require(Shared.Levels.TrackBuilder)

local NO_INPUT: MotorcycleSimulation.Input = { throttle = false, brake = false, lean = 0 }
local COAST: MotorcycleSimulation.Input = { throttle = false, brake = true, lean = 0 }
local RIDER_RADIUS = 0.9

type Rider = { x: number, y: number, angle: number, vx: number, vy: number, spin: number }

export type Ride = {
	time: number,
	started: boolean,
	finished: boolean,
	paused: boolean,
	progress: number,
}

local RideController = {}

local ride: Ride = { time = 0, started = false, finished = false, paused = false, progress = 0 }
RideController.ride = ride

local onFinish: (time: number) -> () = function() end
local track: TrackBuilder.Track
local geometry: CollisionGeometry.Geometry
local level: LevelBuilder.Level
local bike: BikeBuilder.Bike
local state: MotorcycleSimulation.State
local stepper: FixedStepper.Stepper
local reached = 0 -- the last checkpoint passed
local sinceCrash = 0
local thrown: Rider? = nil
local lean = 0

local function spawnAt(marker: TrackBuilder.Marker)
	state = MotorcycleSimulation.spawn(geometry, marker.x, marker.y)
	stepper = FixedStepper.new(state)
	sinceCrash = 0
	thrown = nil
	lean = 0
	CameraController.snap(state.y)
end

-- Back to the last checkpoint. The clock keeps running.
function RideController.retry()
	if not ride.finished then
		spawnAt(if reached > 0 then track.checkpoints[reached] else track.start)
	end
end

-- Back to the very start, with a fresh clock.
function RideController.restart()
	reached = 0
	for _, checkpoint in level.checkpoints do
		checkpoint.setActive(false)
	end
	ride.time = 0
	ride.started = false
	ride.finished = false
	ride.paused = false
	spawnAt(track.start)
end

function RideController.setPaused(paused: boolean)
	ride.paused = paused
	InputController.releaseAll()
end

local function throwRider()
	local cos, sin = math.cos(state.angle), math.sin(state.angle)
	thrown = {
		x = state.x - 0.2 * cos - 1.6 * sin,
		y = state.y - 0.2 * sin + 1.6 * cos,
		angle = state.angle,
		vx = math.clamp(state.vx * 0.6, -35, 35),
		vy = math.max(state.vy * 0.3, 0) + 24,
		spin = if state.vx >= 0 then -7 else 7,
	}
end

-- The rider tumbles as a single bouncing ball. This is only for show.
local function moveRider(rider: Rider, dt: number)
	rider.vy -= PhysicsConfig.gravity * dt
	rider.x += rider.vx * dt
	rider.y += rider.vy * dt
	rider.angle += rider.spin * dt
	local contacts =
		CollisionGeometry.query(geometry, rider.x, rider.y, RIDER_RADIUS, state.time, state.loopSides)
	for _, contact in contacts do
		rider.x += contact.nx * contact.depth
		rider.y += contact.ny * contact.depth
		local inward = rider.vx * contact.nx + rider.vy * contact.ny
		if inward < 0 then
			rider.vx = (rider.vx - 1.45 * inward * contact.nx) * 0.9
			rider.vy = (rider.vy - 1.45 * inward * contact.ny) * 0.9
			rider.spin *= 0.8
		end
	end
end

local function handleEvents()
	local wheelY = state.y - 2
	for _, event in state.events do
		if event.kind == "crash" then
			sinceCrash = 0
			throwRider()
			EffectsController.crash(state.x, state.y)
			EffectsController.words(if event.reason == "fell" then "SPLASH!" else "CRASH!", state.x, state.y + 6, Theme.UI.red)
		elseif event.kind == "land" then
			if event.speed > 12 then
				EffectsController.land(state.x, wheelY, event.speed)
			end
		elseif event.kind == "flip" then
			local name = if event.turns > 1 then "DOUBLE FLIP!" elseif event.backward then "BACKFLIP!" else "FRONTFLIP!"
			if event.turns > 2 then
				name = `{event.turns}X FLIP!`
			end
			EffectsController.words(name, state.x + 4, state.y + 6)
			EffectsController.celebrate(state.x, state.y + 3)
		elseif event.kind == "bigAir" then
			EffectsController.words("BIG AIR!", state.x + 4, state.y + 6)
		end
	end
	table.clear(state.events)
end

local function checkProgress()
	if state.crashed or ride.finished then
		return
	end
	for index = #track.checkpoints, reached + 1, -1 do
		local marker = track.checkpoints[index]
		if state.x >= marker.x then
			for passed = reached + 1, index do
				level.checkpoints[passed].setActive(true)
			end
			reached = index
			EffectsController.words("CHECKPOINT", marker.x + 4, marker.y + 12, Theme.UI.green)
			EffectsController.celebrate(marker.x, marker.y + 8)
			break
		end
	end
	local finish = track.finish
	if finish then
		ride.progress = math.clamp((state.x - track.start.x) / (finish.x - track.start.x), 0, 1)
		if state.x >= finish.x then
			ride.finished = true
			EffectsController.celebrate(finish.x + 2, finish.y + 6)
			onFinish(ride.time)
		end
	end
end

local function draw(dt: number)
	local pose = FixedStepper.pose(stepper)
	local x, y = pose.x, pose.y

	-- The rider sits forward on the throttle and back on the brakes.
	local input = if state.crashed then NO_INPUT else InputController.read()
	local target = -0.28 * input.lean
	if input.throttle then
		target -= 0.12
	elseif input.brake then
		target += 0.2
	end
	lean += (target - lean) * (1 - math.exp(-12 * dt))

	local riderCFrame: CFrame? = nil
	if thrown then
		riderCFrame = CFrame.new(thrown.x, thrown.y, 0) * CFrame.Angles(0, 0, thrown.angle)
	end
	bike.move(
		CFrame.new(x, y, 0) * CFrame.Angles(0, 0, pose.angle),
		Vector3.new(pose.rearX, pose.rearY, 0),
		pose.rearSpin,
		Vector3.new(pose.frontX, pose.frontY, 0),
		pose.frontSpin,
		{ lean = lean, limbs = if thrown then 1 else 0, thrown = riderCFrame }
	)

	if state.rear.grounded and input.throttle and math.abs(state.vx) > 3 then
		local cos, sin = math.cos(pose.angle), math.sin(pose.angle)
		local footX, footY = pose.rearX - 0.5, pose.rearY - PhysicsConfig.wheelRadius + 0.2
		EffectsController.ride(x + footX * cos - footY * sin, y + footX * sin + footY * cos, dt)
	end
end

-- Runs one frame and returns where the camera ended up.
function RideController.update(dt: number): (number, number)
	if not ride.paused then
		local input = if ride.finished then COAST else InputController.read()
		if input.throttle or input.brake or input.lean ~= 0 then
			ride.started = true
		end
		if ride.started and not ride.finished then
			ride.time += dt
		end

		FixedStepper.advance(stepper, state, geometry, input, dt)
		if state.y < track.killHeight and not ride.finished then
			MotorcycleSimulation.crash(state, "fell")
		end
		handleEvents()
		checkProgress()

		if state.crashed then
			if thrown then
				moveRider(thrown, math.min(dt, 1 / 30))
			end
			sinceCrash += dt
			if sinceCrash >= GameConfig.Ride.restartSeconds then
				if ride.finished then
					sinceCrash = -math.huge -- leave it lying past the finish
				else
					RideController.retry()
				end
			end
		end
	end

	draw(if ride.paused then 0 else dt)
	local pose = FixedStepper.pose(stepper)
	return CameraController.update(pose.x, pose.y, state.vx, state.vy, state.airTime, if ride.paused then 0 else dt)
end

function RideController.start(newTrack: TrackBuilder.Track, parent: Instance, finished: (time: number) -> ())
	track = newTrack
	onFinish = finished
	geometry = TrackBuilder.createGeometry(track)
	level = LevelBuilder.build(track, parent)
	bike = BikeBuilder.build(parent)
	RideController.restart()
end

return RideController
