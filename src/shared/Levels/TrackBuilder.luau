--!strict
-- Draws a track the way you would with a pen: start somewhere, then add hills,
-- ramps, gaps and loops one after another. The result is plain data that both
-- the physics and the scenery are built from, so what you see is what you ride.
--
-- Distances are in studs. Every call continues from where the last one ended.

local CollisionGeometry = require(script.Parent.Parent.Physics.CollisionGeometry)

type Point = CollisionGeometry.Point

local SAMPLE = 2 -- length of the straight pieces that curves are made from
local GROUND_DEPTH = 45 -- how far solid ground extends below the track

export type Style = "ground" | "wood"

export type Chain = {
	style: Style,
	top: { Point },
	-- Solid ground reaches down to a fixed height; wood has a thickness.
	thickness: number?,
}

export type Marker = { x: number, y: number }
export type Sign = { x: number, y: number, text: string }

export type Track = {
	id: string,
	name: string,
	chains: { Chain },
	loops: { CollisionGeometry.Loop },
	signs: { Sign },
	start: Marker,
	checkpoints: { Marker },
	finish: Marker?,
	bottom: number, -- where solid ground ends
	killHeight: number, -- falling below this is a crash
}

local TrackBuilder = {}
TrackBuilder.__index = TrackBuilder

type Fields = {
	track: Track,
	chain: Chain,
	x: number,
	y: number,
	angle: number,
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
			signs = {},
			start = { x = x, y = y },
			checkpoints = {},
			finish = nil,
			bottom = 0,
			killHeight = 0,
		},
		chain = chain,
		x = x,
		y = y,
		angle = 0,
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
	local lowest = math.huge
	for _, chain in self.track.chains do
		for _, point in chain.top do
			lowest = math.min(lowest, point.y)
		end
	end
	self.track.bottom = lowest - GROUND_DEPTH
	self.track.killHeight = lowest - 22
	return self.track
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
	return geometry
end

return TrackBuilder
