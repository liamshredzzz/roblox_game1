--!strict
-- The solid outline of a level, as line segments with an outside and an inside.
-- The bike is made of circles, so the only question asked here is "what does
-- this circle touch, how deeply, and which way is out?"
--
-- Outlines are listed clockwise (X right, Y up), which puts the outside on the
-- left of each segment. Segments are sorted into columns so that a query only
-- looks at the ones nearby.

local CELL = 8
local SAME_DIRECTION = 0.8 -- contacts closer than this in angle count as one
local BEHIND = 0.45 -- how far inside a surface a circle's centre is still pushed out

export type Point = { x: number, y: number }

-- A loop's lower quarters overlap the ground on either side of it, so only the
-- quarter the bike is heading for is solid. See MotorcycleSimulation. Loops are
-- true circles, because short straight pieces would cost the bike its speed.
export type LoopSide = "up" | "down"

export type Loop = { x: number, y: number, radius: number }

export type Segment = {
	ax: number,
	ay: number,
	tx: number,
	ty: number,
	length: number,
	nx: number,
	ny: number,
	grip: number,
	hazard: boolean,
}

export type SurfaceOptions = {
	grip: number?,
	hazard: boolean?,
}

-- A solid that moves. offset is a pure function of the run's time, so that a
-- restart or a replay always sees the platform in the same place.
export type Mover = {
	segments: { Segment },
	offset: (time: number) -> (number, number),
}

export type Contact = {
	nx: number,
	ny: number,
	depth: number,
	px: number,
	py: number,
	vx: number,
	vy: number,
	grip: number,
	hazard: boolean,
}

export type Geometry = {
	columns: { [number]: { Segment } },
	movers: { Mover },
	loops: { Loop },
}

local CollisionGeometry = {}

function CollisionGeometry.new(): Geometry
	return { columns = {}, movers = {}, loops = {} }
end

local function createSegment(a: Point, b: Point, options: SurfaceOptions): Segment?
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
		grip = options.grip or 1,
		hazard = options.hazard == true,
	}
end

local function createSegments(points: { Point }, closed: boolean, options: SurfaceOptions): { Segment }
	local segments = {}
	for index = 1, if closed then #points else #points - 1 do
		local segment = createSegment(points[index], points[index % #points + 1], options)
		if segment then
			table.insert(segments, segment)
		end
	end
	return segments
end

function CollisionGeometry.addOutline(geometry: Geometry, points: { Point }, closed: boolean, options: SurfaceOptions?)
	for _, segment in createSegments(points, closed, options or {}) do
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

function CollisionGeometry.addMover(
	geometry: Geometry,
	points: { Point },
	offset: (number) -> (number, number),
	options: SurfaceOptions?
)
	table.insert(geometry.movers, { segments = createSegments(points, true, options or {}), offset = offset })
end

function CollisionGeometry.addLoop(geometry: Geometry, loop: Loop)
	table.insert(geometry.loops, loop)
end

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
		grip = 1,
		hazard = false,
	})
end

-- Tests one circle against one segment and appends a contact if they touch.
local function testSegment(
	segment: Segment,
	x: number,
	y: number,
	radius: number,
	vx: number,
	vy: number,
	shiftX: number,
	shiftY: number,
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
		px = segment.ax + segment.tx * along + shiftX,
		py = segment.ay + segment.ty * along + shiftY,
		vx = vx,
		vy = vy,
		grip = segment.grip,
		hazard = segment.hazard,
	})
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
	time: number,
	loopSides: { LoopSide }
): { Contact }
	local found: { Contact } = {}

	local first = math.floor((x - radius) / CELL)
	local last = math.floor((x + radius) / CELL)
	for column = first, last do
		local list = geometry.columns[column]
		if list then
			for _, segment in list do
				testSegment(segment, x, y, radius, 0, 0, 0, 0, found)
			end
		end
	end

	for index, loop in geometry.loops do
		testLoop(loop, loopSides[index], x, y, radius, found)
	end

	for _, mover in geometry.movers do
		local shiftX, shiftY = mover.offset(time)
		local nextX, nextY = mover.offset(time + 1 / 240)
		local vx, vy = (nextX - shiftX) * 240, (nextY - shiftY) * 240
		for _, segment in mover.segments do
			testSegment(segment, x - shiftX, y - shiftY, radius, vx, vy, shiftX, shiftY, found)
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
				other.hazard = other.hazard or contact.hazard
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
