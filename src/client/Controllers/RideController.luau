--!strict
-- One rider's go at a track: runs the physics, draws the bike, and handles
-- checkpoints, crashes, restarts and the finish.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage.Shared
local BikeConfig = require(Shared.Config.BikeConfig)
local BikeBuilder = require(script.Parent.Parent.Builders.BikeBuilder)
local CameraController = require(script.Parent.CameraController)
local CollisionGeometry = require(Shared.Physics.CollisionGeometry)
local DemoRider = require(script.Parent.DemoRider)
local EffectsController = require(script.Parent.EffectsController)
local EnvironmentBuilder = require(script.Parent.Parent.Builders.EnvironmentBuilder)
local FixedStepper = require(Shared.Physics.FixedStepper)
local FlipBonus = require(Shared.Rules.FlipBonus)
local GameConfig = require(Shared.Config.GameConfig)
local InputController = require(script.Parent.InputController)
local LevelBuilder = require(script.Parent.Parent.Builders.LevelBuilder)
local LevelRegistry = require(Shared.Levels.LevelRegistry)
local MotorcycleSimulation = require(Shared.Physics.MotorcycleSimulation)
local Net = require(Shared.Net)
local ObstacleBuilder = require(script.Parent.Parent.Builders.ObstacleBuilder)
local PhysicsConfig = require(Shared.Config.PhysicsConfig)
local SoundController = require(script.Parent.SoundController)
local Theme = require(Shared.Config.Theme)
local TrackBuilder = require(Shared.Levels.TrackBuilder)

local NO_INPUT: MotorcycleSimulation.Input = { throttle = false, brake = false, lean = 0 }
local COAST: MotorcycleSimulation.Input = { throttle = false, brake = true, lean = 0 }
local SIZE = PhysicsConfig.size
local RIDER_RADIUS = 0.9 * SIZE
local COIN_REACH = 3.4 * SIZE
-- A landing earns a "NICE LANDING!" after this long in the air, if it is gentle
-- and nothing better is said about the jump.
local NICE_AIR_SECONDS = 0.75
local NICE_LANDING_SPEED = 30
local NICE_WAIT = 0.35

-- The rider or a wheel, tumbling by itself after a crash
type Loose = { x: number, y: number, angle: number, vx: number, vy: number, spin: number, radius: number }

export type Ride = {
	time: number, -- with the time won by flips taken off
	started: boolean,
	finished: boolean,
	paused: boolean,
	demo: boolean, -- riding by itself behind the menus
	progress: number,
	coins: number, -- collected so far
}

-- What the rest of the game wants to hear about
export type Listeners = {
	go: () -> (), -- the first touch of the controls
	checkpoint: (number: number) -> (),
	finish: (claim: Net.FinishClaim) -> (),
}

local RideController = {}

local ride: Ride = { time = 0, started = false, finished = false, paused = false, demo = false, progress = 0, coins = 0 }
RideController.ride = ride

local listeners: Listeners
local world: Instance
local loaded: Folder? = nil
local track: TrackBuilder.Track
local geometry: CollisionGeometry.Geometry
local scenery: LevelBuilder.Level
local environment: EnvironmentBuilder.Environment
local obstacles: ObstacleBuilder.Obstacles
local bike: BikeBuilder.Bike
local painted: BikeConfig.Paint? = nil
local autoRestart = true
local state: MotorcycleSimulation.State
local lastGround = 0
local stepper: FixedStepper.Stepper
local reached = 0 -- the last checkpoint passed
local sinceCrash = 0
local thrown: Loose? = nil
local wheels: { Loose } = {} -- rear and front, once they have come off
local won = 0 -- seconds taken off the clock by flips
local lean = 0
local collected: { number } = {}
local isCollected: { [number]: boolean } = {}
local stunts: Net.StuntCounts
local lastAirTime = 0
local niceLandingIn = 0
local input = NO_INPUT

local function spawnAt(marker: TrackBuilder.Marker)
	state = MotorcycleSimulation.spawn(geometry, marker.x, marker.y)
	stepper = FixedStepper.new(state)
	sinceCrash = 0
	thrown = nil
	table.clear(wheels)
	lean = 0
	lastAirTime = 0
	niceLandingIn = 0
	lastGround = marker.y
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
	for _, checkpoint in scenery.checkpoints do
		checkpoint.setActive(false)
	end
	obstacles.resetCoins()
	collected = {}
	table.clear(isCollected)
	stunts = { frontFlip = 0, backFlip = 0, doubleFlip = 0, wheelie = 0, bigAir = 0 }
	ride.coins = 0
	ride.progress = 0
	ride.time = 0
	won = 0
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
		x = state.x + SIZE * (PhysicsConfig.riderX * cos - PhysicsConfig.riderY * sin),
		y = state.y + SIZE * (PhysicsConfig.riderX * sin + PhysicsConfig.riderY * cos),
		angle = state.angle,
		vx = math.clamp(state.vx * 0.6, -35, 35),
		vy = math.max(state.vy * 0.3, 0) + 24,
		spin = if state.vx >= 0 then -7 else 7,
		radius = RIDER_RADIUS,
	}
end

-- One wheel goes on ahead and the other bounces up and back.
local function loseWheels()
	local cos, sin = math.cos(state.angle), math.sin(state.angle)
	for index, wheel in { state.rear, state.front } do
		wheels[index] = {
			x = state.x + wheel.x * cos - wheel.y * sin,
			y = state.y + wheel.x * sin + wheel.y * cos,
			angle = state.angle + wheel.spin,
			vx = math.clamp(state.vx * 0.5, -30, 30) + (if index == 1 then -16 else 18),
			vy = math.max(state.vy * 0.3, 0) + (if index == 1 then 38 else 28),
			spin = if index == 1 then 9 else -14,
			radius = PhysicsConfig.wheelRadius,
		}
	end
end

-- Each tumbles as a single bouncing ball. This is only for show.
local function moveLoose(rider: Loose, dt: number)
	rider.vy -= PhysicsConfig.gravity * dt
	rider.x += rider.vx * dt
	rider.y += rider.vy * dt
	rider.angle += rider.spin * dt
	local contacts =
		CollisionGeometry.query(geometry, rider.x, rider.y, rider.radius, state)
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

local function say(text: string)
	niceLandingIn = 0
	if not ride.demo then
		EffectsController.words(text, state.x + 4, state.y + 6 * SIZE)
		SoundController.play("stunt")
	end
end

local function handleEvents()
	local wheelY = state.y - MotorcycleSimulation.REST_HEIGHT
	for _, event in state.events do
		if event.kind == "crash" then
			sinceCrash = 0
			throwRider()
			niceLandingIn = 0
			if event.reason == "fell" then
				EffectsController.splash(state.x, state.y + 4)
			else
				loseWheels()
				EffectsController.crash(state.x, state.y)
			end
			if not ride.demo then
				local fell = event.reason == "fell"
				CameraController.shake(1)
				SoundController.play(if fell then "fall" else "crash")
				EffectsController.words(if fell then "OOPS!" else "CRASH!", state.x, state.y + 6 * SIZE, Theme.UI.red)
			end
		elseif event.kind == "land" then
			if event.speed > 12 then
				EffectsController.land(state.x, wheelY, event.speed)
				if not ride.demo then
					SoundController.play("land", 1.25 - math.clamp(event.speed / 120, 0, 0.45))
				end
			end
			if lastAirTime > NICE_AIR_SECONDS and event.speed < NICE_LANDING_SPEED then
				niceLandingIn = NICE_WAIT
			end
		elseif event.kind == "flip" then
			if event.turns > 1 then
				stunts.doubleFlip += 1
			elseif event.backward then
				stunts.backFlip += 1
			else
				stunts.frontFlip += 1
			end
			local name = if event.turns > 1 then "DOUBLE FLIP!" elseif event.backward then "BACKFLIP!" else "FRONTFLIP!"
			if event.turns > 2 then
				name = `{event.turns}X FLIP!`
			end
			local bonus = FlipBonus.forTurns(event.turns)
			if ride.started and not ride.finished then
				won += bonus
				ride.time -= bonus
			end
			say(string.format("%s -%.1f SEC", name, bonus))
			EffectsController.celebrate(state.x, state.y + 3)
		elseif event.kind == "bigAir" then
			stunts.bigAir += 1
			say("BIG AIR!")
		elseif event.kind == "wheelie" then
			stunts.wheelie += 1
			say("WHEELIE!")
		elseif event.kind == "launch" then
			EffectsController.land(state.x, wheelY, 40)
			if not ride.demo then
				SoundController.play("spring")
			end
		end
	end
	table.clear(state.events)
end

local function collectCoins()
	-- Measured from the middle of the bike and rider
	local x, y = state.x, state.y + 0.6 * SIZE
	for index, coin in track.coins do
		if not isCollected[index] and math.abs(coin.x - x) < COIN_REACH then
			if (coin.x - x) ^ 2 + (coin.y - y) ^ 2 < COIN_REACH ^ 2 then
				isCollected[index] = true
				table.insert(collected, index)
				ride.coins += 1
				obstacles.takeCoin(index)
				EffectsController.coin(coin.x, coin.y)
				if not ride.demo then
					SoundController.play("coin")
				end
			end
		end
	end
end

local function checkProgress()
	if state.crashed or ride.finished then
		return
	end
	collectCoins()
	for index = #track.checkpoints, reached + 1, -1 do
		local marker = track.checkpoints[index]
		if state.x >= marker.x then
			for passed = reached + 1, index do
				scenery.checkpoints[passed].setActive(true)
			end
			reached = index
			EffectsController.checkpoint(marker.x, marker.y + 8)
			if not ride.demo then
				listeners.checkpoint(index)
				SoundController.play("checkpoint")
				EffectsController.words("CHECKPOINT", marker.x + 4, marker.y + 12, Theme.UI.green)
			end
			break
		end
	end
	local finish = track.finish
	if finish then
		ride.progress = math.clamp((state.x - track.start.x) / (finish.x - track.start.x), 0, 1)
		if state.x >= finish.x then
			ride.finished = true
			EffectsController.celebrate(finish.x + 2, finish.y + 6)
			if not ride.demo then
				SoundController.play("finish")
				listeners.finish({ time = ride.time + won, coins = collected, stunts = stunts })
			end
		end
	end
end

local function draw(dt: number)
	local pose = FixedStepper.pose(stepper)
	local x, y = pose.x, pose.y

	-- The rider sits forward on the throttle and back on the brakes.
	local held = if state.crashed then NO_INPUT else input
	local target = -0.28 * held.lean
	if held.throttle then
		target -= 0.12
	elseif held.brake then
		target += 0.2
	end
	lean += (target - lean) * (1 - math.exp(-12 * dt))

	local riderCFrame: CFrame? = nil
	if thrown then
		riderCFrame = CFrame.new(thrown.x, thrown.y, 0) * CFrame.Angles(0, 0, thrown.angle)
	end
	-- Loose wheels are placed relative to the bike, like any others.
	local rearX, rearY, rearSpin = pose.rearX, pose.rearY, pose.rearSpin
	local frontX, frontY, frontSpin = pose.frontX, pose.frontY, pose.frontSpin
	if #wheels == 2 then
		local cos, sin = math.cos(pose.angle), math.sin(pose.angle)
		local function seen(wheel: Loose): (number, number, number)
			local dx, dy = wheel.x - x, wheel.y - y
			return dx * cos + dy * sin, dy * cos - dx * sin, wheel.angle - pose.angle
		end
		rearX, rearY, rearSpin = seen(wheels[1])
		frontX, frontY, frontSpin = seen(wheels[2])
	end
	bike.move(
		CFrame.new(x, y, 0) * CFrame.Angles(0, 0, pose.angle),
		Vector3.new(rearX, rearY, 0),
		rearSpin,
		Vector3.new(frontX, frontY, 0),
		frontSpin,
		{ lean = lean, limbs = if thrown then 1 else 0, thrown = riderCFrame }
	)

	if state.rear.grounded and held.throttle and math.abs(state.vx) > 3 then
		local cos, sin = math.cos(pose.angle), math.sin(pose.angle)
		local footX, footY = pose.rearX - 0.5 * SIZE, pose.rearY - PhysicsConfig.wheelRadius + 0.2
		local chain = TrackBuilder.surface(track, x)
		local wood = chain ~= nil and (chain.style == "wood" or chain.style == "hanging")
		EffectsController.ride(x + footX * cos - footY * sin, y + footX * sin + footY * cos, wood, dt)
	end
end

-- What is after the rider at the moment, if anything
local function chaserKind(): string?
	local index = next(state.chases)
	return if index then geometry.chases[index].kind else nil
end

function RideController.update(dt: number)
	if not ride.paused then
		input = if ride.demo
			then DemoRider(track, state)
			elseif ride.finished then COAST
			else InputController.read()
		if not ride.started and (input.throttle or input.brake or input.lean ~= 0) then
			ride.started = true
			if not ride.demo then
				listeners.go()
			end
		end
		if ride.started and not ride.finished then
			ride.time += dt
		end

		FixedStepper.advance(stepper, state, geometry, input, dt)
		if state.y < TrackBuilder.fallHeight(track, state.x) and not ride.finished then
			MotorcycleSimulation.crash(state, "fell")
		end
		handleEvents()
		lastAirTime = state.airTime
		if niceLandingIn > 0 then
			niceLandingIn -= dt
			if niceLandingIn <= 0 then
				say("NICE LANDING!")
			end
		end
		checkProgress()
		if ride.demo and ride.finished then
			RideController.restart()
		end

		if state.crashed then
			if thrown then
				moveLoose(thrown, math.min(dt, 1 / 30) * PhysicsConfig.pace)
			end
			for _, wheel in wheels do
				moveLoose(wheel, math.min(dt, 1 / 30) * PhysicsConfig.pace)
			end
			sinceCrash += dt
			if sinceCrash >= GameConfig.Ride.restartSeconds and (autoRestart or ride.demo or ride.finished) then
				if ride.finished then
					sinceCrash = -math.huge -- leave it lying past the finish
				else
					RideController.retry()
				end
			end
		end
	end

	draw(if ride.paused then 0 else dt)
	SoundController.engine(
		not (ride.paused or ride.demo or state.crashed),
		state.vx,
		input.throttle,
		state.airTime > 0.1,
		dt
	)
	local pose = FixedStepper.pose(stepper)
	-- Over a gap, measure from the last ground there was.
	local below, groundY = TrackBuilder.surface(track, pose.x)
	if below then
		lastGround = groundY
	end
	local cameraX, cameraY = CameraController.update(
		pose.x,
		pose.y,
		state.vx,
		state.vy,
		state.airTime,
		pose.y - lastGround,
		chaserKind(),
		if ride.paused then 0 else dt
	)
	environment.follow(cameraX, cameraY, if ride.paused then 0 else dt)
	EffectsController.follow(cameraX, cameraY)
	obstacles.update(cameraX, state.time, state.touched, state.chases)
end

-- Something fell to bits, or blew up.
local function burst(look: TrackBuilder.Look, x: number, y: number)
	if look == "tnt" or look == "charge" then
		EffectsController.explode(x, y)
		if not ride.demo then
			CameraController.shake(0.6)
			SoundController.play("crash", 0.7)
		end
	else
		EffectsController.shatter(x, y)
	end
end

-- Clears away the current level and builds another. In a demo the bike rides by
-- itself, over to the right to leave room for a menu.
function RideController.load(level: LevelRegistry.Level, demo: boolean?)
	ride.demo = demo == true
	CameraController.setMenu(ride.demo)
	if loaded then
		loaded:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "Course"
	loaded = folder

	track = level.track
	geometry = TrackBuilder.createGeometry(track)
	environment = EnvironmentBuilder.build(track, folder, level.world)
	scenery = LevelBuilder.build(track, folder, level.world)
	obstacles = ObstacleBuilder.build(track, folder, level.world, burst)
	EffectsController.setWorld(level.world)
	folder.Parent = world
	RideController.restart()
end

-- Changes to another bike. It rides the same.
function RideController.setPaint(paint: BikeConfig.Paint)
	if paint ~= painted then
		if painted then
			bike.model:Destroy()
		end
		painted = paint
		bike = BikeBuilder.build(world, paint)
	end
end

-- With this off, a crashed bike waits for the restart button.
function RideController.setAutoRestart(on: boolean)
	autoRestart = on
end

function RideController.isWaiting(): boolean
	return state.crashed and not autoRestart and sinceCrash >= GameConfig.Ride.restartSeconds
end

function RideController.start(parent: Instance, newListeners: Listeners)
	world = parent
	listeners = newListeners
end

return RideController
