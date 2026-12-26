--!strict
-- Draws a track the way you would with a pen: start somewhere, then add hills,
-- ramps, gaps and loops one after another. The result is plain data that both
-- the physics and the scenery are built from, so what you see is what you ride.
--
-- Distances are in studs. Every call continues from where the last one ended.

local CollisionGeometry = require(script.Parent.Parent.Physics.CollisionGeometry)
local ObstacleMotion = require(script.Parent.Parent.Physics.ObstacleMotion)
local PhysicsConfig = require(script.Parent.Parent.Config.PhysicsConfig)

type Point = CollisionGeometry.Point

local SAMPLE = 2 -- length of the straight pieces that curves are made from
local GROUND_DEPTH = 45 -- how far solid ground extends below the track
local FALL_DEPTH = 17 -- falling this far below the track nearby is a crash
local FALL_REACH = 70
local FALL_CELL = 20
local ROOF_THICKNESS = 60
-- From the ground to the top of the helmet
local RIDER_REACH = 6 * PhysicsConfig.size

-- ice and belt look like ground and boardwalk, but slip and carry the bike along.
-- hanging is a sagging bridge of planks on chains.
export type Style = "ground" | "wood" | "ice" | "belt" | "hanging"

export type Chain = {
	style: Style,
	top: { Point },
	-- Solid ground reaches down to a fixed height; wood has a thickness.
	thickness: number?,
	surface: CollisionGeometry.SurfaceOptions?,
}

-- What an obstacle is, which decides how it is drawn
export type Look =
	"plank" | "platform" | "bumper" | "spring" | "ramp" | "blade"
	| "seesaw" | "boat" | "cart" | "lift" | "carriage" | "gear" | "piston" -- to ride on
	| "booster" -- throws the bike forward
	| "wreckingBall" | "saw" | "crusher" | "icicle" | "rock" | "tnt" | "charge" | "snowball" | "geyser" -- to stay clear of

-- Large scenery that a level is built around. It never gets in the way.
export type PropKind = "lighthouse" | "bigWheel" | "rails" | "tower" | "volcano"
export type Prop = { kind: PropKind, x: number, y: number, length: number }

-- Anything solid that is not part of the ground. Its outline is clockwise and
-- relative to (x, y), which is also what it swings or spins about.
export type Obstacle = {
	look: Look,
	x: number,
	y: number,
	points: { Point },
	motion: ObstacleMotion.Motion,
	surface: CollisionGeometry.SurfaceOptions?,
}

-- Rock over the track: its underside, from left to right
export type Roof = { points: { Point } }

export type Marker = { x: number, y: number }
export type Sign = { x: number, y: number, text: string }

export type Track = {
	id: string,
	name: string,
	chains: { Chain },
	loops: { CollisionGeometry.Loop },
	obstacles: { Obstacle },
	coins: { Marker },
	signs: { Sign },
	props: { Prop },
	chases: { CollisionGeometry.Chase },
	roofs: { Roof },
	start: Marker,
	checkpoints: { Marker },
	finish: Marker?,
	bottom: number, -- where solid ground ends
	lowest: number, -- the lowest point of the track itself
	fallHeights: { [number]: number }, -- see TrackBuilder.fallHeight
}

local TrackBuilder = {}
TrackBuilder.__index = TrackBuilder

type Fields = {
	track: Track,
	chain: Chain,
	x: number,
	y: number,
	angle: number,
	groundCoins: { { x: number, y: number, height: number } },
	caves: { { from: number, to: number, height: number } },
}
export type TrackBuilder = typeof(setmetatable({} :: Fields, TrackBuilder))

function TrackBuilder.new(id: string, name: string, x: number, y: number): TrackBuilder
	local chain: Chain = { style = "ground", top = { { x = x, y = y } } }
	local fields: Fields = {
		track = {
			id = id,
			name = name,
			chains = { chain },
			loops = {},
			obstacles = {},
			coins = {},
			signs = {},
			props = {},
			chases = {},
			roofs = {},
			start = { x = x, y = y },
			checkpoints = {},
			finish = nil,
			bottom = 0,
			lowest = 0,
			fallHeights = {},
		},
		chain = chain,
		x = x,
		y = y,
		angle = 0,
		groundCoins = {},
		caves = {},
	}
	return setmetatable(fields, TrackBuilder)
end

local function moveTo(self: TrackBuilder, x: number, y: number)
	self.x = x
	self.y = y
	table.insert(self.chain.top, { x = x, y = y })
end

-- Straight on, at the current angle.
function TrackBuilder.straight(self: TrackBuilder, length: number): TrackBuilder
	moveTo(self, self.x + math.cos(self.angle) * length, self.y + math.sin(self.angle) * length)
	return self
end

-- Bends to a new angle, in degrees above the horizon. A larger radius is gentler.
function TrackBuilder.bend(self: TrackBuilder, degrees: number, radius: number): TrackBuilder
	local target = math.rad(degrees)
	local turn = target - self.angle
	local steps = math.max(1, math.ceil(math.abs(turn) * radius / SAMPLE))
	local first = self.angle
	-- Points on the arc itself; the angle between them is the arc's mean angle.
	local chord = 2 * radius * math.sin(math.abs(turn) / steps / 2)
	for step = 1, steps do
		local direction = first + turn * (step - 0.5) / steps
		moveTo(self, self.x + math.cos(direction) * chord, self.y + math.sin(direction) * chord)
	end
	self.angle = target
	return self
end

-- Curves up into a ramp and leaves a short lip to take off from.
function TrackBuilder.kicker(self: TrackBuilder, degrees: number, radius: number?): TrackBuilder
	return self:bend(degrees, radius or 70):straight(5)
end

-- A downhill to come down on, which then levels out.
function TrackBuilder.landing(self: TrackBuilder, degrees: number, length: number): TrackBuilder
	return self:bend(-degrees, 46):straight(length):bend(0, 64)
end

-- A smooth rise or fall that starts and ends level.
function TrackBuilder.hill(self: TrackBuilder, length: number, rise: number): TrackBuilder
	local startX, startY = self.x, self.y
	local steps = math.ceil(length / SAMPLE)
	for step = 1, steps do
		local t = step / steps
		moveTo(self, startX + length * t, startY + rise * (1 - math.cos(math.pi * t)) / 2)
	end
	self.angle = 0
	return self
end

local ICE_GRIP = 0.34

local function newChain(self: TrackBuilder, style: Style, flow: number?)
	self.chain = {
		style = style,
		top = { { x = self.x, y = self.y } },
		thickness = if style == "wood" then 1.4 elseif style == "belt" then 2.2 elseif style == "hanging" then 1 else nil,
		surface = if style == "ice" then { grip = ICE_GRIP } elseif flow then { flow = flow } else nil,
	}
	table.insert(self.track.chains, self.chain)
end

-- Ends the current piece of ground and starts another across a gap.
function TrackBuilder.gap(self: TrackBuilder, length: number, rise: number, style: Style?): TrackBuilder
	self.x += length
	self.y += rise
	self.angle = 0
	newChain(self, style or "ground")
	return self
end

-- Changes what the track is made of from here on, without a gap. flow is how fast
-- a belt runs: forward, or backward if it is negative.
function TrackBuilder.become(self: TrackBuilder, style: Style, flow: number?): TrackBuilder
	self.x += math.cos(self.angle) * 0.1
	self.y += math.sin(self.angle) * 0.1
	newChain(self, style, flow)
	return self
end

-- The three shapes that most levels are made of ----------------------------------

local TYPICAL_SPEED = 72

-- Coins that follow the arc of a jump at an ordinary speed, down to the ground on
-- the far side if that is `drop` lower.
local function arcCoins(self: TrackBuilder, degrees: number, drop: number?)
	local seconds = 0.55 + degrees / 48
	if drop then
		local up = TYPICAL_SPEED * math.sin(math.rad(degrees))
		local flight = (up + math.sqrt(math.max(0, up * up + 2 * PhysicsConfig.gravity * drop))) / PhysicsConfig.gravity
		seconds = math.min(seconds, flight - 0.1)
	end
	self:coinJump(math.max(3, math.floor(degrees / 8)), TYPICAL_SPEED, seconds)
end

local function takeOff(self: TrackBuilder, degrees: number, drop: number?)
	self:kicker(degrees, if degrees < 41 then 56 else 70)
	arcCoins(self, degrees, drop)
end

-- A jump over the top of a mound, down a slope on its far side.
function TrackBuilder.hop(self: TrackBuilder, degrees: number, slope: number, length: number): TrackBuilder
	takeOff(self, degrees)
	if degrees >= 41 then
		self:bend(0, 14)
	end
	return self:landing(slope, length)
end

-- Puts things in a gap. It is called at the lip, before the pen moves across.
export type Fill = (pen: TrackBuilder) -> ()

-- A jump across a gap, down a slope on the other side, which starts `drop` lower.
function TrackBuilder.leap(
	self: TrackBuilder,
	degrees: number,
	gap: number,
	drop: number,
	slope: number,
	length: number,
	style: Style?,
	fill: Fill?
): TrackBuilder
	takeOff(self, degrees)
	if fill then
		fill(self)
	end
	return self:gap(gap, -drop, style):straight(5):landing(slope, length)
end

-- A jump across a gap on to something level.
function TrackBuilder.skip(
	self: TrackBuilder,
	degrees: number,
	gap: number,
	drop: number,
	length: number,
	style: Style?,
	fill: Fill?
): TrackBuilder
	takeOff(self, degrees, drop)
	if fill then
		fill(self)
	end
	return self:gap(gap, -drop, style):straight(length)
end

export type Ferry = {
	degrees: number, -- the ramp up to it
	reach: number, -- the gap before it
	drop: number, -- how far below the ramp it is
	length: number,
	motion: ObstacleMotion.Motion,
	look: Look?,
	after: number, -- the gap behind it, and how far down the next ground is
	down: number,
	style: Style?,
}

-- Longer at each end than asked for, so that the bike does not stand across the gap
local FERRY_SPARE = 2.5

-- A jump on to something that moves, and off the end of it on to level ground.
function TrackBuilder.ferry(self: TrackBuilder, ferry: Ferry): TrackBuilder
	takeOff(self, ferry.degrees)
	self:platform(ferry.reach + ferry.length / 2, -ferry.drop, ferry.length + 2 * FERRY_SPARE, ferry.motion, ferry.look)
	return self:gap(ferry.reach + ferry.length + ferry.after, -(ferry.drop + ferry.down), ferry.style):straight(30)
end

-- Rollers, each `height` high and a little lower than the last, that throw a fast
-- bike from crest to crest.
function TrackBuilder.waves(self: TrackBuilder, count: number, length: number, height: number): TrackBuilder
	for _ = 1, count do
		self:hill(length, height):coins(3, 9, 6):hill(length, -height - 3)
	end
	return self
end

-- The start of every level: a slope to roll off, and a wall behind.
function TrackBuilder.begin(self: TrackBuilder, sign: string): TrackBuilder
	return self:hill(22, -16):straight(24):start():straight(16):sign(sign)
end

-- A checkpoint, a sign, and room to get going again.
function TrackBuilder.rest(self: TrackBuilder, sign: string, runUp: number): TrackBuilder
	return self:straight(26):checkpoint():straight(22):sign(sign):straight(runUp)
end

-- The end of every level: the finish line, and a slope that stops the bike.
function TrackBuilder.over(self: TrackBuilder): TrackBuilder
	return self:straight(40):finish():straight(60):hill(26, 18):straight(10)
end

-- A full loop standing on level ground.
function TrackBuilder.loop(self: TrackBuilder, radius: number): TrackBuilder
	assert(math.abs(self.angle) < 1e-6, "A loop must stand on level ground")
	table.insert(self.track.loops, { x = self.x, y = self.y + radius, radius = radius })
	return self
end

local function addObstacle(self: TrackBuilder, obstacle: Obstacle)
	table.insert(self.track.obstacles, obstacle)
end

local function box(left: number, right: number, top: number, bottom: number): { Point }
	return { { x = left, y = top }, { x = right, y = top }, { x = right, y = bottom }, { x = left, y = bottom } }
end

-- A moving platform. ahead and up place its middle relative to here; follow it
-- with a gap, since it does not move the pen.
function TrackBuilder.platform(
	self: TrackBuilder,
	ahead: number,
	up: number,
	length: number,
	motion: ObstacleMotion.Motion,
	look: Look?
): TrackBuilder
	addObstacle(self, {
		look = look or "platform",
		x = self.x + ahead,
		y = self.y + up,
		points = box(-length / 2, length / 2, 0, -1.4),
		motion = motion,
	})
	return self
end

-- A bridge whose planks drop, one by one, a moment after they are ridden on.
-- It ends in thin air, so follow it with a gap (0 wide to step straight off).
function TrackBuilder.bridge(self: TrackBuilder, planks: number, plankLength: number, delay: number): TrackBuilder
	for index = 1, planks do
		addObstacle(self, {
			look = "plank",
			x = self.x + (index - 0.5) * plankLength,
			y = self.y,
			points = box(-plankLength / 2, plankLength / 2, 0, -1.2),
			motion = { kind = "collapse", delay = delay },
		})
	end
	self.x += planks * plankLength
	return self
end

-- A springboard on level ground.
function TrackBuilder.spring(self: TrackBuilder, speed: number, width: number?): TrackBuilder
	local length = width or 6
	addObstacle(self, {
		look = "spring",
		x = self.x + length / 2,
		y = self.y,
		points = {
			{ x = -length / 2 - 0.8, y = 0 },
			{ x = -length / 2, y = 0.7 },
			{ x = length / 2, y = 0.7 },
			{ x = length / 2 + 0.8, y = 0 },
		},
		motion = { kind = "still" },
		surface = { launchY = speed },
	})
	return self
end

-- A padded weight on a rope, hanging from a point above the track.
function TrackBuilder.bumper(
	self: TrackBuilder,
	height: number,
	rope: number,
	size: number,
	motion: ObstacleMotion.Motion
): TrackBuilder
	local half = size / 2
	local cut = half * 0.45
	addObstacle(self, {
		look = "bumper",
		x = self.x,
		y = self.y + height,
		points = {
			{ x = -half + cut, y = half - rope },
			{ x = half - cut, y = half - rope },
			{ x = half, y = half - cut - rope },
			{ x = half, y = -half + cut - rope },
			{ x = half - cut, y = -half - rope },
			{ x = -half + cut, y = -half - rope },
			{ x = -half, y = -half + cut - rope },
			{ x = -half, y = half - cut - rope },
		},
		motion = motion,
	})
	return self
end

-- Things that hurt --------------------------------------------------------------

local CHARGE_DROP = 6.5 -- from a bridge to the dynamite under it
local HAZARD: CollisionGeometry.SurfaceOptions = { hazard = true }

local function round(radius: number, sides: number): { Point }
	local points: { Point } = {}
	for side = 0, sides - 1 do
		local turn = 2 * math.pi * side / sides -- clockwise from the top
		table.insert(points, { x = radius * math.sin(turn), y = radius * math.cos(turn) })
	end
	return points
end

-- A padded weight that hangs down to just above the track and swings across it.
function TrackBuilder.pad(self: TrackBuilder, rope: number, size: number, period: number, phase: number?): TrackBuilder
	return self:bumper(rope + size / 2 + 1.2, rope, size, { kind = "swing", degrees = 62, period = period, phase = phase })
end

-- An iron ball on a chain, swinging from a point above the track.
function TrackBuilder.wreckingBall(self: TrackBuilder, rope: number, size: number, period: number, phase: number?): TrackBuilder
	self:pad(rope, size, period, phase)
	local obstacle = self.track.obstacles[#self.track.obstacles]
	obstacle.look = "wreckingBall"
	obstacle.surface = HAZARD
	return self
end

-- A press that slams down on the track. phase shifts it within its period.
function TrackBuilder.crusher(self: TrackBuilder, period: number, phase: number?): TrackBuilder
	addObstacle(self, {
		look = "crusher",
		x = self.x,
		y = self.y + 14,
		points = box(-4, 4, 26, 0),
		motion = { kind = "stamp", dy = -13, period = period, phase = phase },
		surface = HAZARD,
	})
	return self
end

-- A spinning blade. Put it in a gap, or give it somewhere to slide.
function TrackBuilder.saw(self: TrackBuilder, ahead: number, up: number, radius: number, motion: ObstacleMotion.Motion): TrackBuilder
	addObstacle(self, {
		look = "saw",
		x = self.x + ahead,
		y = self.y + up,
		points = round(radius, 12),
		motion = motion,
		surface = HAZARD,
	})
	return self
end

-- Falls on this spot from `height` up, `delay` after the rider comes within
-- `ahead`. A long way ahead, it lands before the rider arrives; close, it lands
-- just behind one who keeps moving.
function TrackBuilder.falling(
	self: TrackBuilder,
	look: "icicle" | "rock",
	height: number,
	ahead: number,
	delay: number
): TrackBuilder
	addObstacle(self, {
		look = look,
		x = self.x,
		y = self.y + height,
		points = if look == "icicle"
			then { { x = -1.5, y = 8 }, { x = 1.5, y = 8 }, { x = 0, y = 0 } }
			else round(2.8, 8),
		motion = { kind = "drop", ahead = ahead, delay = delay, height = height },
		surface = HAZARD,
	})
	return self
end

-- A crate of dynamite beside the track. It does no harm until it goes off.
function TrackBuilder.tnt(self: TrackBuilder, ahead: number, fuse: number): TrackBuilder
	addObstacle(self, {
		look = "tnt",
		x = self.x,
		y = self.y + 2,
		points = round(8, 12),
		motion = { kind = "blast", ahead = ahead, fuse = fuse },
		surface = HAZARD,
	})
	return self
end

-- Snowballs that roll down across the track, one every `period` seconds.
function TrackBuilder.snowballs(self: TrackBuilder, period: number, phase: number?): TrackBuilder
	addObstacle(self, {
		look = "snowball",
		x = self.x,
		y = self.y + 3,
		points = round(3, 10),
		motion = { kind = "cross", period = period, phase = phase },
		surface = HAZARD,
	})
	return self
end

-- A jet that bursts out of a gap, `ahead` from here, to `height` above here.
function TrackBuilder.geyser(self: TrackBuilder, ahead: number, height: number, period: number, phase: number?): TrackBuilder
	local REST = 34
	addObstacle(self, {
		look = "geyser",
		x = self.x + ahead,
		y = self.y - REST,
		points = box(-2.6, 2.6, 0, -REST - height),
		motion = { kind = "stamp", dy = REST + height, period = period, phase = phase },
		surface = HAZARD,
	})
	return self
end

-- Something that comes after the rider for the next `length` studs. `lead` is how
-- far behind it starts, and also the most that it can ever fall behind.
function TrackBuilder.chase(
	self: TrackBuilder,
	kind: "boulder" | "avalanche" | "lava",
	length: number,
	speed: number,
	lead: number
): TrackBuilder
	table.insert(self.track.chases, {
		kind = kind,
		from = self.x,
		to = self.x + length,
		speed = speed,
		lead = lead,
		heights = {} :: { number },
	})
	return self
end

-- Set pieces ---------------------------------------------------------------------

-- A bridge that sags between two cliffs, `rise` higher at the far end, which it
-- leaves going upward. Start it on level ground. `crates` of dynamite can be slung
-- under it; each blows up just behind a rider who keeps moving.
function TrackBuilder.hanging(self: TrackBuilder, length: number, sag: number, rise: number?, crates: number?): TrackBuilder
	local up = rise or 0
	self:become("hanging")
	local startX, startY = self.x, self.y
	local function height(t: number): number
		return startY + up * t - 4 * sag * t * (1 - t)
	end
	for index = 1, crates or 0 do
		local t = (index - 0.5) / (crates or 1)
		addObstacle(self, {
			look = "charge",
			x = startX + length * t,
			y = height(t) - CHARGE_DROP,
			points = round(8, 12),
			motion = { kind = "blast", ahead = 0, fuse = 0.42 },
			surface = HAZARD,
		})
	end
	local steps = math.ceil(length / 4)
	for step = 1, steps do
		local t = step / steps
		moveTo(self, startX + length * t, height(t))
	end
	return self:gap(0.1, 0)
end

-- A slab on a trestle in a gap `reach` wide. It rests with its far end up, like a
-- ramp, and tips forward under the bike. The ground beyond is `drop` lower.
function TrackBuilder.seesaw(self: TrackBuilder, length: number, degrees: number, drop: number, style: Style?): TrackBuilder
	local SPACE = 3
	local half = length / 2
	local across = half * math.cos(math.rad(degrees))
	addObstacle(self, {
		look = "seesaw",
		x = self.x + SPACE + across,
		y = self.y + half * math.sin(math.rad(degrees)) - 0.3,
		points = box(-half, half, 0, -2.4),
		motion = { kind = "tip", from = degrees, to = -degrees, seconds = 0.9 },
	})
	return self:gap(2 * across + 2 * SPACE + 6, -drop, style)
end

-- A boat in a gap, rocking on the waves. Its deck is `drop` below the jump that
-- leads to it, and the ground beyond is `down` lower than the deck.
function TrackBuilder.boat(
	self: TrackBuilder,
	reach: number,
	drop: number,
	length: number,
	after: number,
	down: number,
	style: Style?
): TrackBuilder
	addObstacle(self, {
		look = "boat",
		x = self.x + reach + length / 2,
		y = self.y - drop,
		points = box(-length / 2, length / 2, 0, -4),
		motion = { kind = "swing", degrees = 4, period = 3.2 },
	})
	return self:gap(reach + length + after, -(drop + down), style)
end

-- Rock closes over the track from here until daylight(), `height` above it.
function TrackBuilder.cave(self: TrackBuilder, height: number): TrackBuilder
	table.insert(self.caves, { from = self.x, to = self.x, height = height })
	return self
end

function TrackBuilder.daylight(self: TrackBuilder): TrackBuilder
	self.caves[#self.caves].to = self.x
	return self
end

-- A loop with a giant blade turning in the middle of it.
function TrackBuilder.sawLoop(self: TrackBuilder, radius: number): TrackBuilder
	self:loop(radius)
	return self:saw(0, radius, radius - RIDER_REACH - 1.6, { kind = "still" })
end

-- Things that move the bike along ------------------------------------------------

-- A strip on level ground that shoots the bike forward.
function TrackBuilder.booster(self: TrackBuilder, speed: number): TrackBuilder
	addObstacle(self, {
		look = "booster",
		x = self.x + 5,
		y = self.y,
		points = { { x = -5.6, y = 0 }, { x = -5, y = 0.25 }, { x = 5, y = 0.25 }, { x = 5.6, y = 0 } },
		motion = { kind = "still" },
		surface = { launchX = speed },
	})
	self:straight(12)
	return self
end

-- A booster on the lip of a ramp. It always fires the bike at the same speed and
-- angle, so the far side, `drop` lower, is put where the shot comes down.
function TrackBuilder.shoot(
	self: TrackBuilder,
	degrees: number,
	speed: number,
	drop: number,
	slope: number,
	length: number,
	style: Style?,
	fill: Fill?
): TrackBuilder
	local STRIP, SHORT = 11, 16 -- the shot lands this far past the edge
	self:bend(degrees, 70)
	local cos, sin = math.cos(self.angle), math.sin(self.angle)
	local points: { Point } = {}
	for _, point in { { x = -5.6, y = 0 }, { x = -5, y = 0.25 }, { x = 5, y = 0.25 }, { x = 5.6, y = 0 } } do
		table.insert(points, { x = point.x * cos - point.y * sin, y = point.x * sin + point.y * cos })
	end
	addObstacle(self, {
		look = "booster",
		x = self.x + cos * STRIP / 2,
		y = self.y + sin * STRIP / 2,
		points = points,
		motion = { kind = "still" },
		surface = { launchX = speed * cos, launchY = speed * sin },
	})
	self:straight(STRIP)
	local gravity = PhysicsConfig.gravity
	local seconds = (speed * sin + math.sqrt((speed * sin) ^ 2 + 2 * gravity * drop)) / gravity
	self:coinJump(math.floor(seconds * 3.4), speed, seconds * 0.8)
	if fill then
		fill(self)
	end
	self:gap(speed * cos * seconds - SHORT, -drop, style)
	return if slope == 0 then self:straight(length) else self:straight(5):landing(slope, length)
end

-- A turning wheel in a gap, to ride over the top of. A negative period turns its
-- top forward.
function TrackBuilder.gear(self: TrackBuilder, radius: number, period: number, phase: number?): TrackBuilder
	-- The wheel stands a little proud of the ground where it meets it.
	local half = radius * 0.62
	local rise = radius - math.sqrt(radius * radius - half * half)
	addObstacle(self, {
		look = "gear",
		x = self.x + half,
		y = self.y + rise - radius,
		points = round(radius, 36),
		motion = { kind = "spin", period = period, phase = phase or 0 },
	})
	return self:gap(half * 2, 0)
end

-- A train that pulls away as the rider comes up to it, with a ramp at the front
-- of every roof. ahead and up place the back of it.
function TrackBuilder.train(self: TrackBuilder, ahead: number, up: number, carriages: number, motion: ObstacleMotion.Run): TrackBuilder
	local LENGTH, SPACE = 54, 15
	for index = 1, carriages do
		local x = self.x + ahead + (index - 1) * (LENGTH + SPACE) + LENGTH / 2
		local own = table.clone(motion)
		-- Every carriage must set off at the same moment as the first.
		own.ahead = motion.ahead + x - (self.x + ahead)
		addObstacle(self, {
			look = "carriage",
			x = x,
			y = self.y + up,
			points = {
				{ x = -LENGTH / 2, y = 0 },
				{ x = 5, y = 0 },
				{ x = 13, y = 0.9 },
				{ x = 20, y = 2.8 },
				{ x = LENGTH / 2, y = 5.6 },
				{ x = LENGTH / 2, y = -8 },
				{ x = -LENGTH / 2, y = -8 },
			},
			motion = own,
		})
	end
	return self
end

function TrackBuilder.prop(self: TrackBuilder, kind: PropKind, length: number?, ahead: number?, up: number?): TrackBuilder
	table.insert(self.track.props, { kind = kind, x = self.x + (ahead or 0), y = self.y + (up or 0), length = length or 0 })
	return self
end

-- A wooden kicker standing on level ground. Does not move the pen.
function TrackBuilder.ramp(self: TrackBuilder, length: number, rise: number): TrackBuilder
	-- A slightly hollow curve, so that the bike is not stopped by its foot
	local points: { Point } = {}
	for step = 0, 6 do
		local t = step / 6
		table.insert(points, { x = length * t, y = rise * (0.35 * t + 0.65 * t * t) })
	end
	table.insert(points, { x = length + 0.6, y = 0 })
	addObstacle(self, { look = "ramp", x = self.x, y = self.y, points = points, motion = { kind = "still" } })
	return self
end

-- A row of coins ahead, floating the same height above whatever the ground does.
function TrackBuilder.coins(self: TrackBuilder, count: number, spacing: number, height: number?): TrackBuilder
	for index = 0, count - 1 do
		table.insert(self.groundCoins, { x = self.x + index * spacing, y = self.y, height = height or 2.6 })
	end
	return self
end

-- Coins along the path of a jump that leaves from here at a given speed, spread
-- over a number of seconds. degrees and height describe a ramp standing here;
-- without them the jump follows the ground's own angle.
function TrackBuilder.coinJump(
	self: TrackBuilder,
	count: number,
	speed: number,
	seconds: number,
	degrees: number?,
	height: number?
): TrackBuilder
	local angle = if degrees then math.rad(degrees) else self.angle
	local across = speed * math.cos(angle)
	local up = speed * math.sin(angle)
	for index = 1, count do
		local t = seconds * (index - 0.5) / count + 0.12
		table.insert(self.track.coins, {
			x = self.x + across * t,
			y = self.y + (height or 0) + 3.4 + up * t - PhysicsConfig.gravity / 2 * t * t,
		})
	end
	return self
end

function TrackBuilder.start(self: TrackBuilder): TrackBuilder
	self.track.start = { x = self.x, y = self.y }
	return self
end

function TrackBuilder.checkpoint(self: TrackBuilder): TrackBuilder
	table.insert(self.track.checkpoints, { x = self.x, y = self.y })
	return self
end

function TrackBuilder.finish(self: TrackBuilder): TrackBuilder
	self.track.finish = { x = self.x, y = self.y }
	return self
end

function TrackBuilder.sign(self: TrackBuilder, text: string): TrackBuilder
	table.insert(self.track.signs, { x = self.x, y = self.y, text = text })
	return self
end

function TrackBuilder.build(self: TrackBuilder): Track
	local lowest = self.track.chains[1].top[1].y
	for _, chain in self.track.chains do
		for _, point in chain.top do
			lowest = math.min(lowest, point.y)
		end
	end
	self.track.lowest = lowest
	self.track.bottom = lowest - GROUND_DEPTH
	for _, coin in self.groundCoins do
		local chain, height = TrackBuilder.surface(self.track, coin.x)
		-- Over a bridge there is no ground, so use the height of the pen.
		table.insert(self.track.coins, { x = coin.x, y = (if chain then height else coin.y) + coin.height })
	end

	local fallHeights = self.track.fallHeights
	local function reachDown(x: number, y: number)
		for cell = math.floor((x - FALL_REACH) / FALL_CELL), math.floor((x + FALL_REACH) / FALL_CELL) do
			fallHeights[cell] = math.min(fallHeights[cell] or math.huge, y - FALL_DEPTH)
		end
	end
	for _, chain in self.track.chains do
		for index, point in chain.top do
			reachDown(point.x, point.y)
			-- A long straight has no points of its own along the way
			local last = chain.top[index - 1]
			if last then
				local pieces = math.ceil((point.x - last.x) / FALL_CELL)
				for piece = 1, pieces - 1 do
					local t = piece / pieces
					reachDown(last.x + (point.x - last.x) * t, last.y + (point.y - last.y) * t)
				end
			end
		end
	end
	for _, obstacle in self.track.obstacles do
		local motion = obstacle.motion
		if obstacle.surface and obstacle.surface.hazard then
			continue
		elseif motion.kind == "slide" then
			reachDown(obstacle.x, obstacle.y + math.min(0, motion.dy))
			reachDown(obstacle.x + motion.dx, obstacle.y + math.min(0, motion.dy))
		elseif motion.kind == "run" then
			for along = 0, motion.distance, FALL_CELL do
				reachDown(obstacle.x + along, obstacle.y)
			end
		else
			reachDown(obstacle.x, obstacle.y)
		end
	end
	for _, cave in self.caves do
		table.insert(self.track.roofs, TrackBuilder.roof(self.track, cave.from, cave.to, cave.height))
	end
	for _, chase in self.track.chases do
		local height = self.track.chains[1].top[1].y
		for x = chase.from, chase.to + CollisionGeometry.CHASE_SAMPLE, CollisionGeometry.CHASE_SAMPLE do
			local chain, y = TrackBuilder.surface(self.track, x)
			-- Over a gap, slope toward the far side
			height = if chain then y else height + (TrackBuilder.nextHeight(self.track, x) - height) * 0.2
			table.insert(chase.heights, height)
		end
	end
	return self.track
end

-- The underside of the rock over a stretch of track. It follows the highest ground
-- nearby, so that a bump never narrows the way, and flares at both mouths.
function TrackBuilder.roof(track: Track, from: number, to: number, height: number): Roof
	local SPACING, AROUND = 6, 4
	local ground: { number } = {}
	local count = math.max(4, math.ceil((to - from) / SPACING))
	local last = track.chains[1].top[1].y
	for index = 0, count do
		local chain, y = TrackBuilder.surface(track, from + (to - from) * index / count)
		last = if chain then y else last
		table.insert(ground, last)
	end
	local function around(list: { number }, index: number, highest: boolean): number
		local best, total, number = -math.huge, 0, 0
		for other = math.max(1, index - AROUND), math.min(#list, index + AROUND) do
			best = math.max(best, list[other])
			total += list[other]
			number += 1
		end
		return if highest then best else total / number
	end
	local tops: { number } = {}
	for index = 1, #ground do
		tops[index] = around(ground, index, true)
	end
	local points: { Point } = {}
	for index = 1, #tops do
		local x = from + (to - from) * (index - 1) / count
		local flare = math.max(0, 3 - math.min(index - 1, #tops - index)) * 4
		local rough = 1.6 * math.sin(x * 0.17) + 1.2 * math.sin(x * 0.43)
		table.insert(points, { x = x, y = around(tops, index, false) + height + flare + rough })
	end
	return { points = points }
end

-- The piece of track above or below x, and its height there.
function TrackBuilder.surface(track: Track, x: number): (Chain?, number)
	for _, chain in track.chains do
		local top = chain.top
		if x >= top[1].x and x <= top[#top].x then
			for index = 2, #top do
				local a, b = top[index - 1], top[index]
				if x <= b.x then
					return chain, a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x)
				end
			end
		end
	end
	return nil, 0
end

-- The height of the next piece of track that starts after x.
function TrackBuilder.nextHeight(track: Track, x: number): number
	for _, chain in track.chains do
		if chain.top[1].x >= x then
			return chain.top[1].y
		end
	end
	local last = track.chains[#track.chains].top
	return last[#last].y
end

-- Below this height at x, the bike has fallen. It follows the track, so that a
-- fall from high up is over as quickly as one from low down.
function TrackBuilder.fallHeight(track: Track, x: number): number
	return track.fallHeights[math.floor(x / FALL_CELL)] or track.lowest - FALL_DEPTH
end

-- The closed outline of a piece of track, clockwise.
function TrackBuilder.outline(track: Track, chain: Chain): { Point }
	local points = table.clone(chain.top)
	if chain.thickness then
		for index = #chain.top, 1, -1 do
			local point = chain.top[index]
			table.insert(points, { x = point.x, y = point.y - chain.thickness })
		end
	else
		table.insert(points, { x = chain.top[#chain.top].x, y = track.bottom })
		table.insert(points, { x = chain.top[1].x, y = track.bottom })
	end
	return points
end

-- Turns a track into something the bike can collide with.
function TrackBuilder.createGeometry(track: Track): CollisionGeometry.Geometry
	local geometry = CollisionGeometry.new()
	for _, chain in track.chains do
		CollisionGeometry.addOutline(geometry, TrackBuilder.outline(track, chain), true, chain.surface)
	end

	for _, roof in track.roofs do
		local first, last = roof.points[1], roof.points[#roof.points]
		local outline = { { x = first.x, y = first.y + ROOF_THICKNESS }, { x = last.x, y = last.y + ROOF_THICKNESS } }
		for index = #roof.points, 1, -1 do
			table.insert(outline, roof.points[index])
		end
		CollisionGeometry.addOutline(geometry, outline, true)
	end
	for _, loop in track.loops do
		CollisionGeometry.addLoop(geometry, loop)
	end
	for _, chase in track.chases do
		CollisionGeometry.addChase(geometry, chase)
	end
	-- In order, so that an obstacle's number in the physics is its place in the list.
	for _, obstacle in track.obstacles do
		CollisionGeometry.addMover(geometry, obstacle.x, obstacle.y, obstacle.points, obstacle.motion, obstacle.surface)
	end
	return geometry
end

return TrackBuilder
