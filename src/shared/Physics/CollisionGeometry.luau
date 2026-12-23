--!strict
-- The solid outline of a level, as line segments with an outside and an inside.
-- The bike is made of circles, so the only question asked here is "what does
-- this circle touch, how deeply, and which way is out?"
--
-- Outlines are listed clockwise (X right, Y up), which puts the outside on the
-- left of each segment. Segments are sorted into columns so that a query only
-- looks at the ones nearby.

local ObstacleMotion = require(script.Parent.ObstacleMotion)

local CELL = 8
local MOVER_CELL = 32
local SAME_DIRECTION = 0.8 -- contacts closer than this in angle count as one
local BEHIND = 0.45 -- how far inside a surface a circle's centre is still pushed out

export type Point = { x: number, y: number }

-- A loop's lower quarters overlap the ground on either side of it, so only the
-- quarter the bike is heading for is solid. See MotorcycleSimulation. Loops are
-- true circles, because short straight pieces would cost the bike its speed.
export type LoopSide = "up" | "down"

export type Loop = { x: number, y: number, radius: number }

-- What a surface does besides being solid
export type Surface = {
	grip: number, -- 1 is normal ground, less is slippery
	hazard: boolean, -- touching it is a crash
	launchX: number, -- a spring: the velocity it throws the bike off with
	launchY: number,
	flow: number, -- a conveyor: how fast it carries the bike along
}

export type SurfaceOptions = {
	grip: number?,
	hazard: boolean?,
	launchX: number?,
	launchY: number?,
	flow: number?,
}

export type Segment = {
	ax: number,
	ay: number,
	tx: number,
	ty: number,
	length: number,
	nx: number,
	ny: number,
	surface: Surface,
}

-- A solid that moves. Its outline is relative to a pivot at (x, y).
export type Mover = {
	x: number,
	y: number,
	left: number, -- the furthest that any part of it ever gets
	right: number,
	segments: { Segment },
	motion: ObstacleMotion.Motion,
}

-- The parts of a ride that decide where obstacles are
export type Moment = {
	time: number,
	loopSides: { LoopSide },
	touched: { [number]: number }, -- when each collapsing obstacle was first touched
}

-- Something that comes after the rider: a boulder, an avalanche or rising lava.
-- It sets off when the rider is between from and to, and keeps up well enough
-- to stay in sight.
export type Chase = {
	kind: "boulder" | "avalanche" | "lava",
	from: number,
	to: number,
	speed: number,
	lead: number, -- how far behind (or below) it starts, and at most ever is
	-- Height of the track every CHASE_SAMPLE studs from `from`
	heights: { number },
}

export type Contact = {
	nx: number,
	ny: number,
	depth: number,
	px: number,
	py: number,
	vx: number,
	vy: number,
	surface: Surface,
	mover: number, -- which moving obstacle this is, or 0
}

export type Geometry = {
	columns: { [number]: { Segment } },
	movers: { Mover },
	moverColumns: { [number]: { number } },
	triggers: { { mover: number, x: number, ahead: number } }, -- set off by the rider coming close
	loops: { Loop },
	chases: { Chase },
}

local CollisionGeometry = {
	CHASE_SAMPLE = 4,
}

function CollisionGeometry.new(): Geometry
	return { columns = {}, movers = {}, moverColumns = {}, triggers = {}, loops = {}, chases = {} }
end

local function createSegment(a: Point, b: Point, surface: Surface): Segment?
	local dx, dy = b.x - a.x, b.y - a.y
	local length = math.sqrt(dx * dx + dy * dy)
	if length < 1e-4 then
		return nil
	end
	local tx, ty = dx / length, dy / length
	return {
		ax = a.x,
		ay = a.y,
		tx = tx,
		ty = ty,
		length = length,
		nx = -ty,
		ny = tx,
		surface = surface,
	}
end

local function createSegments(points: { Point }, closed: boolean, options: SurfaceOptions?): { Segment }
	local settings: SurfaceOptions = options or {}
	local surface: Surface = {
		grip = settings.grip or 1,
		hazard = settings.hazard == true,
		launchX = settings.launchX or 0,
		launchY = settings.launchY or 0,
		flow = settings.flow or 0,
	}
	local segments = {}
	for index = 1, if closed then #points else #points - 1 do
		local segment = createSegment(points[index], points[index % #points + 1], surface)
		if segment then
			table.insert(segments, segment)
		end
	end
	return segments
end

function CollisionGeometry.addOutline(geometry: Geometry, points: { Point }, closed: boolean, options: SurfaceOptions?)
	for _, segment in createSegments(points, closed, options) do
		local endX = segment.ax + segment.tx * segment.length
		local first = math.floor(math.min(segment.ax, endX) / CELL)
		local last = math.floor(math.max(segment.ax, endX) / CELL)
		for column = first, last do
			local list = geometry.columns[column]
			if not list then
				list = {}
				geometry.columns[column] = list
			end
			table.insert(list, segment)
		end
	end
end

-- Adds a moving solid and returns its number.
function CollisionGeometry.addMover(
	geometry: Geometry,
	x: number,
	y: number,
	points: { Point },
	motion: ObstacleMotion.Motion,
	options: SurfaceOptions?
): number
	local reach = 0
	for _, point in points do
		reach = math.max(reach, math.sqrt(point.x ^ 2 + point.y ^ 2))
	end
	local left, right = x - reach, x + reach
	if motion.kind == "slide" then
		left += math.min(0, motion.dx)
		right += math.max(0, motion.dx)
	elseif motion.kind == "run" then
		right += motion.distance
	end
	table.insert(geometry.movers, {
		x = x,
		y = y,
		left = left,
		right = right,
		segments = createSegments(points, true, options),
		motion = motion,
	})
	local number = #geometry.movers
	for column = math.floor(left / MOVER_CELL), math.floor(right / MOVER_CELL) do
		local list = geometry.moverColumns[column]
		if not list then
			list = {}
			geometry.moverColumns[column] = list
		end
		table.insert(list, number)
	end
	local ahead = ObstacleMotion.trigger(motion)
	if ahead then
		table.insert(geometry.triggers, { mover = number, x = x, ahead = ahead })
	end
	return number
end

function CollisionGeometry.addLoop(geometry: Geometry, loop: Loop)
	table.insert(geometry.loops, loop)
end

function CollisionGeometry.addChase(geometry: Geometry, chase: Chase)
	table.insert(geometry.chases, chase)
end

-- The height of the track under a chase at x.
function CollisionGeometry.chaseHeight(chase: Chase, x: number): number
	local at = math.clamp((x - chase.from) / CollisionGeometry.CHASE_SAMPLE + 1, 1, #chase.heights)
	local index = math.min(math.floor(at), #chase.heights - 1)
	local a, b = chase.heights[index], chase.heights[index + 1]
	return a + (b - a) * (at - index)
end

local LOOP_SURFACE: Surface = { grip = 1, hazard = false, launchX = 0, launchY = 0, flow = 0 }

-- Tests one circle against the inside of a loop.
local function testLoop(loop: Loop, side: LoopSide, x: number, y: number, radius: number, found: { Contact })
	local dx, dy = x - loop.x, y - loop.y
	local distance = math.sqrt(dx * dx + dy * dy)
	local depth = distance + radius - loop.radius
	if depth <= 0 or distance >= loop.radius then
		return
	end
	if dy < 0 and side ~= (if dx > 0 then "up" else "down") then
		return
	end
	local outX, outY = dx / distance, dy / distance
	table.insert(found, {
		nx = -outX,
		ny = -outY,
		depth = depth,
		px = loop.x + outX * loop.radius,
		py = loop.y + outY * loop.radius,
		vx = 0,
		vy = 0,
		surface = LOOP_SURFACE,
		mover = 0,
	})
end

-- Tests one circle against one segment and appends a contact if they touch.
local function testSegment(
	segment: Segment,
	x: number,
	y: number,
	radius: number,
	found: { Contact }
)
	local dx, dy = x - segment.ax, y - segment.ay
	local height = dx * segment.nx + dy * segment.ny
	if height >= radius or height < -BEHIND then
		return
	end

	local along = dx * segment.tx + dy * segment.ty
	local nx, ny, depth = segment.nx, segment.ny, radius - height
	if along < 0 or along > segment.length then
		-- Past an end: only the corner itself can be touched, and only from outside.
		if height < 0 then
			return
		end
		along = if along < 0 then 0 else segment.length
		local cx = dx - segment.tx * along
		local cy = dy - segment.ty * along
		local distance = math.sqrt(cx * cx + cy * cy)
		if distance >= radius or distance < 1e-6 then
			return
		end
		nx, ny, depth = cx / distance, cy / distance, radius - distance
	end

	table.insert(found, {
		nx = nx,
		ny = ny,
		depth = depth,
		px = segment.ax + segment.tx * along,
		py = segment.ay + segment.ty * along,
		vx = 0,
		vy = 0,
		surface = segment.surface,
		mover = 0,
	})
end

local MOMENT_LATER = 1 / 240

-- Tests one circle against a moving solid: works out where the circle is as seen
-- by the solid, then turns whatever it touches back the right way round.
local function testMover(
	mover: Mover,
	index: number,
	x: number,
	y: number,
	radius: number,
	moment: Moment,
	found: { Contact }
)
	local time, touchedAt = moment.time, moment.touched[index]
	if not ObstacleMotion.isSolid(mover.motion, time, touchedAt) then
		return
	end
	local shiftX, shiftY, turn = ObstacleMotion.pose(mover.motion, time, touchedAt)
	local cos, sin = math.cos(turn), math.sin(turn)
	local originX, originY = mover.x + shiftX, mover.y + shiftY
	local dx, dy = x - originX, y - originY
	local localX, localY = dx * cos + dy * sin, dy * cos - dx * sin

	local before = #found
	for _, segment in mover.segments do
		testSegment(segment, localX, localY, radius, found)
	end
	if #found == before then
		return
	end

	local laterX, laterY, laterTurn = ObstacleMotion.pose(mover.motion, time + MOMENT_LATER, touchedAt)
	local laterCos, laterSin = math.cos(laterTurn), math.sin(laterTurn)
	for number = before + 1, #found do
		local contact = found[number]
		local nx, ny, px, py = contact.nx, contact.ny, contact.px, contact.py
		contact.nx = nx * cos - ny * sin
		contact.ny = nx * sin + ny * cos
		contact.px = originX + px * cos - py * sin
		contact.py = originY + px * sin + py * cos
		contact.vx = (mover.x + laterX + px * laterCos - py * laterSin - contact.px) / MOMENT_LATER
		contact.vy = (mover.y + laterY + px * laterSin + py * laterCos - contact.py) / MOMENT_LATER
		contact.mover = index
	end
end

local function deeper(a: Contact, b: Contact): boolean
	return a.depth > b.depth
end

-- Everything a circle touches, deepest first. A curve is many short segments
-- that nearly agree, so contacts pointing the same way are merged into one.
function CollisionGeometry.query(
	geometry: Geometry,
	x: number,
	y: number,
	radius: number,
	moment: Moment
): { Contact }
	local found: { Contact } = {}

	local first = math.floor((x - radius) / CELL)
	local last = math.floor((x + radius) / CELL)
	for column = first, last do
		local list = geometry.columns[column]
		if list then
			for _, segment in list do
				testSegment(segment, x, y, radius, found)
			end
		end
	end

	for index, loop in geometry.loops do
		testLoop(loop, moment.loopSides[index], x, y, radius, found)
	end

	-- A mover is listed in every column it can reach, and a circle that straddles
	-- two columns must not meet it twice.
	local firstColumn, lastColumn = math.floor((x - radius) / MOVER_CELL), math.floor((x + radius) / MOVER_CELL)
	for column = firstColumn, lastColumn do
		local list = geometry.moverColumns[column]
		if list then
			for _, index in list do
				local mover = geometry.movers[index]
				local met = column > firstColumn and math.floor(mover.left / MOVER_CELL) < column
				if not met and x + radius > mover.left and x - radius < mover.right then
					testMover(mover, index, x, y, radius, moment, found)
				end
			end
		end
	end

	if #found < 2 then
		return found
	end

	table.sort(found, deeper)
	local kept: { Contact } = {}
	for _, contact in found do
		local isNew = true
		for _, other in kept do
			if contact.nx * other.nx + contact.ny * other.ny > SAME_DIRECTION then
				isNew = false
				if contact.surface.hazard then
					other.surface = contact.surface
				end
				break
			end
		end
		if isNew then
			table.insert(kept, contact)
		end
	end
	return kept
end

return CollisionGeometry
