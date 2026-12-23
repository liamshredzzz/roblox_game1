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

export type Style = "ground" | "wood"

export type Chain = {
	style: Style,
	top: { Point },
	-- Solid ground reaches down to a fixed height; wood has a thickness.
	thickness: number?,
}

-- What an obstacle is, which decides how it is drawn
export type Look = "plank" | "platform" | "bumper" | "spring" | "ramp" | "blade"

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

-- Ends the current piece of ground and starts another across a gap.
function TrackBuilder.gap(self: TrackBuilder, length: number, rise: number, style: Style?): TrackBuilder
	self.x += length
	self.y += rise
	self.angle = 0
	local nextStyle: Style = style or "ground"
	self.chain = {
		style = nextStyle,
		top = { { x = self.x, y = self.y } },
		thickness = if nextStyle == "wood" then 1.4 else nil,
	}
	table.insert(self.track.chains, self.chain)
	return self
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
	motion: ObstacleMotion.Motion
): TrackBuilder
	addObstacle(self, {
		look = "platform",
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
		reachDown(obstacle.x, obstacle.y)
	end
	return self.track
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
		CollisionGeometry.addOutline(geometry, TrackBuilder.outline(track, chain), true)
	end

	for _, loop in track.loops do
		CollisionGeometry.addLoop(geometry, loop)
	end
	-- In order, so that an obstacle's number in the physics is its place in the list.
	for _, obstacle in track.obstacles do
		CollisionGeometry.addMover(geometry, obstacle.x, obstacle.y, obstacle.points, obstacle.motion, obstacle.surface)
	end
	return geometry
end

return TrackBuilder
