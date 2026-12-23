--!strict
-- Runs the simulation at its own steady rate whatever the screen's frame rate
-- is, and works out where to draw the bike in between two ticks.

local CollisionGeometry = require(script.Parent.CollisionGeometry)
local MotorcycleSimulation = require(script.Parent.MotorcycleSimulation)

type State = MotorcycleSimulation.State

local TICK = MotorcycleSimulation.TICK
local LONGEST_FRAME = 0.1 -- after a long stall, slow down rather than skip ahead

export type Pose = {
	x: number,
	y: number,
	angle: number,
	rearX: number,
	rearY: number,
	rearSpin: number,
	frontX: number,
	frontY: number,
	frontSpin: number,
}

export type Stepper = {
	leftover: number,
	before: Pose,
	after: Pose,
}

local FixedStepper = {}

local function poseOf(state: State): Pose
	return {
		x = state.x,
		y = state.y,
		angle = state.angle,
		rearX = state.rear.x,
		rearY = state.rear.y,
		rearSpin = state.rear.spin,
		frontX = state.front.x,
		frontY = state.front.y,
		frontSpin = state.front.spin,
	}
end

function FixedStepper.new(state: State): Stepper
	local pose = poseOf(state)
	return { leftover = 0, before = pose, after = pose }
end

function FixedStepper.advance(
	stepper: Stepper,
	state: State,
	geometry: CollisionGeometry.Geometry,
	input: MotorcycleSimulation.Input,
	seconds: number
)
	stepper.leftover += math.min(seconds, LONGEST_FRAME)
	while stepper.leftover >= TICK do
		stepper.leftover -= TICK
		MotorcycleSimulation.tick(state, geometry, input)
		stepper.before = stepper.after
		stepper.after = poseOf(state)
	end
end

local function blend(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function blendTurn(a: number, b: number, t: number): number
	local turn = (b - a + math.pi) % (2 * math.pi) - math.pi
	return a + turn * t
end

function FixedStepper.pose(stepper: Stepper): Pose
	local a, b, t = stepper.before, stepper.after, stepper.leftover / TICK
	return {
		x = blend(a.x, b.x, t),
		y = blend(a.y, b.y, t),
		angle = blend(a.angle, b.angle, t),
		rearX = blend(a.rearX, b.rearX, t),
		rearY = blend(a.rearY, b.rearY, t),
		rearSpin = blendTurn(a.rearSpin, b.rearSpin, t),
		frontX = blend(a.frontX, b.frontX, t),
		frontY = blend(a.frontY, b.frontY, t),
		frontSpin = blendTurn(a.frontSpin, b.frontSpin, t),
	}
end

return FixedStepper
