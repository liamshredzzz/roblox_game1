--!strict
-- The bike, simulated in two dimensions at a fixed rate.
--
-- One rigid body carries two wheels on springs. A wheel is a circle at the end
-- of its suspension; however far it would sink into the ground is how far the
-- spring is squeezed. Past the end of the travel the ground is simply solid.
--
-- Nothing here touches Roblox instances or the clock. The same start and the
-- same inputs always give the same ride, which is what makes it testable and
-- will let the server replay a run to check it.

local CollisionGeometry = require(script.Parent.CollisionGeometry)
local PhysicsConfig = require(script.Parent.Parent.Config.PhysicsConfig)

type Geometry = CollisionGeometry.Geometry
type Contact = CollisionGeometry.Contact
type LoopSide = CollisionGeometry.LoopSide

export type Input = {
	throttle: boolean,
	brake: boolean,
	lean: number, -- -1 tips the bike backward, 1 forward
}

export type CrashReason = "helmet" | "body" | "stuck" | "hazard" | "fell"

export type Event =
	{ kind: "crash", reason: CrashReason, speed: number }
	| { kind: "land", speed: number }
	| { kind: "flip", turns: number, backward: boolean }
	| { kind: "bigAir", seconds: number }
	| { kind: "launch", speed: number }
	| { kind: "wheelie", seconds: number }

export type Wheel = {
	compression: number,
	grounded: boolean,
	spin: number, -- angle, for drawing
	spinSpeed: number,
	-- Where the wheel is drawn, relative to the body
	x: number,
	y: number,
}

export type State = {
	time: number,
	x: number,
	y: number,
	angle: number,
	vx: number,
	vy: number,
	spin: number,
	rear: Wheel,
	front: Wheel,
	loopSides: { LoopSide },
	touched: { [number]: number }, -- when each obstacle was first ridden on or set off
	chases: { [number]: number }, -- how far each chase under way has come
	crashed: boolean,
	airTime: number,
	groundTime: number,
	-- The jump in progress, kept until the bike has settled
	jumpTurn: number,
	jumpTime: number,
	stuckTime: number,
	strandedTime: number,
	strandedX: number,
	wheelieTime: number, -- how long the wheelie going on now has lasted
	wheelieHop: number, -- how long its back wheel has been off the ground
	sinceLaunch: number,
	events: { Event },
}

local config = PhysicsConfig
local STEP = config.pace / (config.ticksPerSecond * config.substepsPerTick)
local AIRBORNE_SECONDS = 0.05

-- How hard a spring pushes back. It is soft at first, so that it can be seen
-- working, and firm toward the end, so that a big landing does not hit the stop.
local function springForce(compression: number): number
	local share = compression / config.suspensionTravel
	return config.springStiffness * compression * (1 + config.springRise * share * share)
end

-- How far each spring is squeezed by the weight of the bike
local function restCompression(): number
	local low, high = 0, config.suspensionTravel
	for _ = 1, 40 do
		local middle = (low + high) / 2
		if springForce(middle) < config.gravity / 2 then
			low = middle
		else
			high = middle
		end
	end
	return low
end

-- How far the body sits above flat ground at rest
local REST_COMPRESSION = restCompression()
local REST_HEIGHT = config.wheelRadius - config.wheelY - REST_COMPRESSION

local BOULDER_RADIUS = 6
local STRANDED_REACH = 5

local MotorcycleSimulation = {
	TICK = 1 / config.ticksPerSecond,
	REST_HEIGHT = REST_HEIGHT,
	REST_COMPRESSION = REST_COMPRESSION,
	BOULDER_RADIUS = BOULDER_RADIUS,
}

local function createWheel(x: number): Wheel
	return { compression = 0, grounded = false, spin = 0, spinSpeed = 0, x = x, y = config.wheelY }
end

-- Puts a bike at rest with its wheels on the ground at (x, groundY).
function MotorcycleSimulation.spawn(geometry: Geometry, x: number, groundY: number): State
	local loopSides: { LoopSide } = {}
	for index, loop in geometry.loops do
		loopSides[index] = if x < loop.x then "up" else "down"
	end
	return {
		time = 0,
		x = x,
		y = groundY + REST_HEIGHT,
		angle = 0,
		vx = 0,
		vy = 0,
		spin = 0,
		rear = createWheel(-config.wheelX),
		front = createWheel(config.wheelX),
		loopSides = loopSides,
		touched = {},
		chases = {},
		crashed = false,
		airTime = 0,
		groundTime = 1,
		jumpTurn = 0,
		jumpTime = 0,
		stuckTime = 0,
		strandedTime = 0,
		strandedX = x,
		wheelieTime = 0,
		wheelieHop = 0,
		sinceLaunch = 1,
		events = {},
	}
end

local function report(state: State, event: Event)
	table.insert(state.events, event)
end

local function crash(state: State, reason: CrashReason, speed: number)
	if not state.crashed then
		state.crashed = true
		report(state, { kind = "crash", reason = reason, speed = speed })
	end
end

function MotorcycleSimulation.crash(state: State, reason: CrashReason)
	crash(state, reason, math.sqrt(state.vx ^ 2 + state.vy ^ 2))
end

local function applyImpulse(state: State, rx: number, ry: number, ix: number, iy: number)
	state.vx += ix
	state.vy += iy
	state.spin += (rx * iy - ry * ix) / config.inertia
end

-- How much one unit of impulse along (dx, dy) at (rx, ry) changes the speed there
local function mobility(rx: number, ry: number, dx: number, dy: number): number
	local lever = rx * dy - ry * dx
	return 1 + lever * lever / config.inertia
end

-- Treats a contact as solid: moves the body out by depth and stops it moving
-- further in. Returns the speed it was moving in at.
local function resolveSolid(state: State, contact: Contact, rx: number, ry: number, depth: number): (number, number)
	local nx, ny = contact.nx, contact.ny
	local lever = rx * ny - ry * nx
	local give = 1 + lever * lever / config.inertia

	local push = depth / give
	state.x += nx * push
	state.y += ny * push
	state.angle += lever * push / config.inertia

	local vx = state.vx - state.spin * ry - contact.vx
	local vy = state.vy + state.spin * rx - contact.vy
	local inward = -(vx * nx + vy * ny)
	if inward <= 0 then
		return 0, 0
	end
	local impulse = inward / give
	applyImpulse(state, rx, ry, nx * impulse, ny * impulse)
	return inward, impulse
end

-- A spring always throws the bike the same way at the same speed, however it was
-- hit, and calms its spin, so that the jump can be learnt.
local function launch(state: State, contact: Contact)
	local surface = contact.surface
	local speed = math.sqrt(surface.launchX ^ 2 + surface.launchY ^ 2)
	if speed == 0 or state.crashed then
		return
	end
	local dx, dy = surface.launchX / speed, surface.launchY / speed
	local away = state.vx * dx + state.vy * dy
	state.vx += dx * (speed - away)
	state.vy += dy * (speed - away)
	state.spin *= 0.2
	if state.sinceLaunch > 0.3 then
		report(state, { kind = "launch", speed = speed })
	end
	state.sinceLaunch = 0
end

local function stepWheel(state: State, geometry: Geometry, wheel: Wheel, isRear: boolean, input: Input)
	local localX = if isRear then -config.wheelX else config.wheelX
	local cos, sin = math.cos(state.angle), math.sin(state.angle)
	local wx = localX * cos - config.wheelY * sin
	local wy = localX * sin + config.wheelY * cos

	local contacts = CollisionGeometry.query(
		geometry,
		state.x + wx,
		state.y + wy,
		config.wheelRadius,
		state
	)

	wheel.grounded = #contacts > 0
	wheel.compression = 0
	local lift, shiftX, shiftY = 0, 0, 0

	for _, contact in contacts do
		if contact.surface.hazard then
			crash(state, "hazard", 0)
		end

		if contact.mover > 0 and not state.touched[contact.mover] then
			state.touched[contact.mover] = state.time
		end

		local nx, ny = contact.nx, contact.ny
		local rx, ry = contact.px - state.x, contact.py - state.y
		local solidImpulse = 0
		if contact.depth > config.suspensionTravel then
			local _, impulse = resolveSolid(state, contact, rx, ry, contact.depth - config.suspensionTravel)
			solidImpulse = impulse
		end

		local compression = math.min(contact.depth, config.suspensionTravel)
		local vx = state.vx - state.spin * ry - contact.vx
		local vy = state.vy + state.spin * rx - contact.vy
		local outward = vx * nx + vy * ny
		-- The damper may slow the bike but never pull it back down.
		local damping = if outward > 0 then config.reboundDamping else config.compressionDamping
		local load = math.max(0, springForce(compression) - damping * outward)
		applyImpulse(state, rx, ry, nx * load * STEP, ny * load * STEP)

		wheel.compression = math.max(wheel.compression, compression)
		shiftX += nx * compression
		shiftY += ny * compression

		-- Along the ground. Forward is clockwise from the normal, so it keeps
		-- meaning "the way the bike is heading" all the way round a loop.
		local tx, ty = ny, -nx
		local rolling = vx * tx + vy * ty - contact.surface.flow
		local gripLimit = config.tireGrip * contact.surface.grip * (load * STEP + solidImpulse * 0.5)
		local give = mobility(rx, ry, tx, ty)
		local drive = 0 -- impulse along the ground

		if state.crashed then
			drive = -math.clamp(rolling / give, -config.rollingResistance * 4 * STEP, config.rollingResistance * 4 * STEP)
		elseif input.brake and rolling > 1 then
			local share = if isRear then 1 - config.frontBrakeShare else config.frontBrakeShare
			if not isRear and not state.rear.grounded then
				share *= 0.15 -- ease off rather than send the rider over the bars
			end
			drive = -math.min(config.brakeDeceleration * share * STEP, rolling / give)
		elseif input.brake then
			if isRear and rolling > -config.reverseSpeed then
				drive = -config.reverseAcceleration * STEP
			end
		elseif input.throttle then
			if isRear and rolling < config.maxSpeed then
				local effort = 1 - math.max(0, rolling / config.maxSpeed) ^ 4
				drive = config.acceleration * effort * STEP
			elseif isRear then
				drive = -config.overspeedDrag * STEP
			end
		else
			local resistance = config.rollingResistance * STEP
			drive = -math.clamp(rolling / give, -resistance, resistance)
		end

		launch(state, contact)

		drive = math.clamp(drive, -gripLimit, gripLimit)
		applyImpulse(state, rx, ry, tx * drive, ty * drive)

		-- Pushes at the centre of mass, so that climbing does not cause wheelies.
		if input.throttle and not input.brake and not state.crashed and isRear and ty > 0 and rolling < config.maxSpeed then
			local assist = math.min(config.gravity * ty * config.hillAssist * STEP, gripLimit)
			state.vx += tx * assist
			state.vy += ty * assist
		end

		lift = rolling
	end

	-- Drawing: keep the tyre on the surface, and roll it.
	if wheel.grounded then
		wheel.spinSpeed = -lift / config.wheelRadius
	elseif input.throttle and isRear and not state.crashed then
		wheel.spinSpeed = math.max(wheel.spinSpeed - 90 * STEP, -config.maxSpeed / config.wheelRadius)
	elseif input.brake then
		wheel.spinSpeed *= 1 - math.min(1, 12 * STEP)
	end
	wheel.spin = (wheel.spin + wheel.spinSpeed * STEP) % (2 * math.pi)
	wheel.x = localX + shiftX * cos + shiftY * sin
	wheel.y = config.wheelY - shiftX * sin + shiftY * cos
end

-- Returns whether any part other than the wheels is touching something.
local function stepBody(state: State, geometry: Geometry): (boolean, boolean)
	local touching, riderTouching = false, false
	for _, collider in config.colliders do
		-- A crashed rider has left the bike.
		if collider.rider and state.crashed then
			continue
		end
		local cos, sin = math.cos(state.angle), math.sin(state.angle)
		local cx = collider.x * cos - collider.y * sin
		local cy = collider.x * sin + collider.y * cos
		local contacts = CollisionGeometry.query(
			geometry,
			state.x + cx,
			state.y + cy,
			collider.radius,
			state
		)
		for _, contact in contacts do
			touching = true
			riderTouching = riderTouching or collider.rider
			if contact.surface.hazard then
				crash(state, "hazard", 0)
			end

			local rx, ry = contact.px - state.x, contact.py - state.y
			local impact, impulse = resolveSolid(state, contact, rx, ry, contact.depth)

			if collider.name == "helmet" and impact > config.helmetCrashSpeed then
				crash(state, "helmet", impact)
			elseif impact > config.bodyCrashSpeed and (collider.rider or cos < 0) then
				crash(state, "body", impact)
			end

			local tx, ty = contact.ny, -contact.nx
			local vx = state.vx - state.spin * ry - contact.vx
			local vy = state.vy + state.spin * rx - contact.vy
			local sliding = vx * tx + vy * ty
			local limit = config.bodyFriction * impulse
			local friction = -math.clamp(sliding / mobility(rx, ry, tx, ty), -limit, limit)
			applyImpulse(state, rx, ry, tx * friction, ty * friction)
		end
	end
	return touching, riderTouching
end

local function stepLean(state: State, lean: number, throttle: boolean, airborne: boolean)
	-- Leaning forward turns the bike clockwise, which is negative.
	local direction = -lean
	if airborne then
		local target = direction * config.airSpinSpeed
		-- The spinning rear wheel lifts the nose, so holding GO alone ends badly.
		if lean == 0 and throttle and state.airTime > config.throttleLiftDelay then
			target = config.throttleLift
		end
		local rate = if lean == 0 then config.airSpinDamping else config.airSpinAcceleration
		state.spin += math.clamp(target - state.spin, -rate * STEP, rate * STEP)
	else
		if direction * state.spin < config.groundLeanSpeed then
			-- Leaning works through momentum: standing still, a lean only rocks the
			-- bike. Leaning back toward upright always has full strength.
			local pace = math.min(1, math.sqrt(state.vx ^ 2 + state.vy ^ 2) / config.fullLeanSpeed)
			local strength = config.standingLeanShare + (1 - config.standingLeanShare) * pace
			if direction * math.sin(state.angle) < -0.5 then
				strength = 1
			end
			state.spin += direction * config.groundLeanTorque * strength / config.inertia * STEP
		end
		state.spin *= 1 - config.groundSpinDamping * STEP
		-- A landing on one wheel can whip the bike round. Soak up what no rider
		-- asked for. With both wheels down, turning fast just means a tight curve.
		if not (state.rear.grounded and state.front.grounded) and math.abs(state.spin) > config.groundLeanSpeed then
			state.spin *= 1 - config.whipDamping * STEP
		end
	end
end

-- A landed flip is worth speed, so tricks are the fast way through a level.
local function boost(state: State, turns: number)
	local speed = math.sqrt(state.vx ^ 2 + state.vy ^ 2)
	if speed > 1 and speed < config.boostedSpeed then
		local faster = math.min(config.boostedSpeed, speed + config.flipBoost * turns) / speed
		state.vx *= faster
		state.vy *= faster
	end
end

-- A wheelie goes on until the front wheel comes down or the bike takes off. One
-- that ends in a crash is never reported.
local function trackWheelie(state: State)
	if state.crashed then
		state.wheelieTime = 0
	elseif state.rear.grounded and not state.front.grounded and state.vx > config.wheelieSpeed then
		state.wheelieTime += STEP
		state.wheelieHop = 0
	elseif state.wheelieTime > 0 then
		-- Dragging its tail, the bike either comes back down or crashes, so wait.
		state.wheelieHop = if state.airTime > 0 then state.wheelieHop + STEP else 0
		if state.front.grounded or state.wheelieHop > config.wheelieHopSeconds then
			if state.wheelieTime > config.wheelieSeconds then
				report(state, { kind = "wheelie", seconds = state.wheelieTime })
			end
			state.wheelieTime = 0
		end
	end
end

local function trackJump(state: State, grounded: boolean, fallSpeed: number)
	if not grounded then
		state.airTime += STEP
		state.groundTime = 0
		state.jumpTurn += state.spin * STEP
		state.jumpTime = math.max(state.jumpTime, state.airTime)
		return
	end

	if state.airTime > 0.12 then
		report(state, { kind = "land", speed = fallSpeed })
	end
	state.airTime = 0
	state.groundTime += STEP

	if state.groundTime < config.stuntSettleSeconds or state.jumpTime == 0 then
		return
	end
	-- Both wheels must be down, so a bike sliding on its side earns nothing.
	if state.rear.grounded and state.front.grounded or state.groundTime > 0.8 then
		if not state.crashed and state.rear.grounded then
			local turns = math.floor((math.abs(state.jumpTurn) + config.flipTolerance) / (2 * math.pi))
			if turns > 0 then
				report(state, { kind = "flip", turns = turns, backward = state.jumpTurn > 0 })
				boost(state, turns)
			elseif state.jumpTime > config.bigAirSeconds then
				report(state, { kind = "bigAir", seconds = state.jumpTime })
			end
		end
		state.jumpTime = 0
		state.jumpTurn = 0
	end
end

local function stepLoops(state: State, geometry: Geometry)
	for index, loop in geometry.loops do
		local dx, dy = state.x - loop.x, state.y - loop.y
		if dy > 0 and dx * dx + dy * dy < loop.radius * loop.radius then
			state.loopSides[index] = if dx < 0 then "down" else "up"
		elseif dx < -loop.radius * 1.5 then
			state.loopSides[index] = "up"
		end
	end
end

local TRIGGER_PASSED = 10 -- nothing further behind the rider than this is set off

local function stepTriggers(state: State, geometry: Geometry)
	for _, trigger in geometry.triggers do
		local off = trigger.x - state.x
		if off <= trigger.ahead and off > -TRIGGER_PASSED and not state.touched[trigger.mover] then
			state.touched[trigger.mover] = state.time
		end
	end
end

local AVALANCHE_BITE = 2 -- how far into the snow a rider can be and get away

-- Whatever is chasing the rider moves at its own speed, but never falls so far
-- back that it is forgotten. A chase starts afresh from every checkpoint.
local function stepChases(state: State, geometry: Geometry)
	for index, chase in geometry.chases do
		if state.x < chase.from or state.x > chase.to then
			state.chases[index] = nil
			continue
		end
		local tick = config.pace / config.ticksPerSecond
		-- Going round a loop gets the rider no further, so the chase holds off.
		for _, loop in geometry.loops do
			if math.abs(state.x - loop.x) < loop.radius + 5 then
				tick *= 0.1
			end
		end
		if chase.kind == "lava" then
			local floor = CollisionGeometry.chaseHeight(chase, state.x) - chase.lead
			local level = math.max((state.chases[index] or floor) + chase.speed * tick, floor)
			state.chases[index] = level
			if state.y - REST_HEIGHT < level then
				crash(state, "hazard", 0)
			end
		else
			local front = math.max((state.chases[index] or -math.huge) + chase.speed * tick, state.x - chase.lead)
			state.chases[index] = front
			local ground = CollisionGeometry.chaseHeight(chase, front)
			if chase.kind == "avalanche" then
				if front - AVALANCHE_BITE > state.x then
					crash(state, "hazard", 0)
				end
			elseif front > state.x and front - 2 * BOULDER_RADIUS < state.x and state.y < ground + 2 * BOULDER_RADIUS then
				crash(state, "hazard", 0)
			end
		end
	end
end

-- Advances one tick. Events from the tick are appended to state.events, which
-- the caller empties.
function MotorcycleSimulation.tick(state: State, geometry: Geometry, input: Input)
	local lean = if state.crashed then 0 else input.lean

	stepTriggers(state, geometry)
	if not state.crashed then
		stepChases(state, geometry)
	end
	for _ = 1, config.substepsPerTick do
		local fallSpeed = -state.vy
		state.time += STEP
		state.sinceLaunch += STEP
		state.vy = math.max(state.vy - config.gravity * STEP, -config.maxFallSpeed)

		stepLoops(state, geometry)
		stepWheel(state, geometry, state.rear, true, input)
		stepWheel(state, geometry, state.front, false, input)
		local touching, riderTouching = stepBody(state, geometry)

		local grounded = state.rear.grounded or state.front.grounded or touching
		trackJump(state, grounded, fallSpeed)
		trackWheelie(state)
		stepLean(state, lean, input.throttle and not state.crashed, state.airTime > AIRBORNE_SECONDS)

		state.x += state.vx * STEP
		state.y += state.vy * STEP
		state.angle += state.spin * STEP

		-- On the throttle and getting nowhere: wedged against a wall or across a gap,
		-- or hanging from the edge of something that moves. Rocking back and forth on
		-- the spot does not start the count again, but waiting winds it down.
		if math.abs(state.x - state.strandedX) > STRANDED_REACH or state.airTime > 0.3 then
			state.strandedX = state.x
			state.strandedTime = 0
		elseif input.throttle and grounded then
			state.strandedTime += STEP
			if state.strandedTime > config.strandedSeconds then
				crash(state, "stuck", 0)
			end
		else
			state.strandedTime = math.max(0, state.strandedTime - STEP * 0.5)
		end

		if riderTouching then
			state.stuckTime += STEP
			if state.stuckTime > config.stuckSeconds then
				crash(state, "stuck", 0)
			end
		elseif state.rear.grounded and state.front.grounded then
			state.stuckTime = 0
		else
			-- Contact flickers while resting, so forget it slowly.
			state.stuckTime = math.max(0, state.stuckTime - STEP * 0.1)
		end
	end
end

return MotorcycleSimulation
