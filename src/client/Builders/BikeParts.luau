--!strict
-- The look of the bike itself: wheels, bodywork and painted graphics.
-- Coordinates are relative to the bike's centre of mass: X forward, Y up, Z
-- toward the camera. The camera only ever sees the +Z side, so the graphics are
-- on that side alone. Everything is drawn for a bike of size 1, and BikeBuilder
-- makes it as big as PhysicsConfig says.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BikeConfig = require(ReplicatedStorage.Shared.Config.BikeConfig)
local PanelKit = require(script.Parent.PanelKit)
local PartKit = require(script.Parent.PartKit)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)

local WHEEL_RADIUS = PhysicsConfig.wheelRadius / PhysicsConfig.size
local WHEEL_WIDTH = 0.46
local GRAPHIC_DEPTH = 0.08

export type Colors = {
	body: Color3,
	highlight: Color3,
	shadow: Color3,
	graphic: Color3,
	rim: Color3,
	frame: Color3,
	tire: Color3,
	tread: Color3,
	hub: Color3,
	seat: Color3,
	engine: Color3,
	grip: Color3,
	outline: Color3,
	spring: Color3,
	fork: Color3,
	light: Color3,
	lamp: Color3,
}

local BikeParts = {}

local v = Vector2.new
local p = Vector3.new

local SPOKES = 8
local TIRE_PIECES = 22
local RIM_PIECES = 18

-- A ring of short bars, open in the middle, so that the track shows through the wheel.
local function ring(holder: Instance, outer: number, inner: number, pieces: number, depth: number, color: Color3, options: PartKit.Options?)
	local thick = outer - inner
	local length = 2 * outer * math.tan(math.pi / pieces) + 0.01
	for index = 0, pieces - 1 do
		local turn = CFrame.Angles(0, 0, 2 * math.pi / pieces * index)
		PartKit.block(holder, p(length, thick, depth), turn * CFrame.new(0, outer - thick / 2, 0), color, options)
	end
end

function BikeParts.wheel(holder: Instance, colors: Colors, driven: boolean, glow: PartKit.Options?)
	-- The corners of the tyre are its knobs, and stay inside the collision circle.
	ring(holder, WHEEL_RADIUS - 0.02, WHEEL_RADIUS - 0.32, TIRE_PIECES, WHEEL_WIDTH, colors.tire)
	ring(holder, WHEEL_RADIUS - 0.3, WHEEL_RADIUS - 0.41, RIM_PIECES, WHEEL_WIDTH + 0.06, colors.rim, glow)
	for index = 0, SPOKES - 1 do
		local turn = CFrame.Angles(0, 0, math.pi / SPOKES * index)
		PartKit.block(holder, p((WHEEL_RADIUS - 0.36) * 2, 0.035, 0.1), turn, colors.rim)
	end
	-- The sprocket that the chain drives, or a brake disc
	PartKit.disc(holder, 0.3, WHEEL_WIDTH - 0.04, Vector3.zero, colors.outline)
	PartKit.disc(holder, 0.25, WHEEL_WIDTH, Vector3.zero, if driven then colors.engine else colors.rim)
	PartKit.disc(holder, 0.13, WHEEL_WIDTH + 0.12, Vector3.zero, colors.hub)
end

-- What sits on the front axle without turning: the brake caliper and the fork's foot.
function BikeParts.caliper(holder: Instance, colors: Colors)
	PartKit.block(holder, p(0.2, 0.28, 0.24), CFrame.new(-0.27, 0.13, 0.3) * CFrame.Angles(0, 0, 0.5), colors.engine)
	PartKit.disc(holder, 0.13, 0.86, Vector3.zero, colors.shadow)
end

-- Each graphic is a set of shapes on the shroud, the coloured panel beside the tank.
local graphics: { [BikeConfig.Graphic]: { { Vector2 } } } = {
	stripes = {
		{ v(0.42, 0.86), v(0.62, 0.86), v(1.12, 0.14), v(0.98, 0.1) },
		{ v(0.78, 0.86), v(0.92, 0.86), v(1.26, 0.36), v(1.18, 0.26) },
	},
	bolt = {
		{ v(0.95, 1.0), v(1.24, 1.0), v(0.86, 0.5), v(0.66, 0.5) },
		{ v(0.78, 0.6), v(1.2, 0.6), v(0.68, 0.02) },
	},
	flames = {
		{ v(1.42, 0.92), v(0.35, 0.96), v(1.3, 0.66) },
		{ v(1.42, 0.74), v(0.42, 0.58), v(1.2, 0.36) },
		{ v(1.3, 0.5), v(0.6, 0.18), v(1.02, 0.08) },
	},
	stars = {
		{ v(0.92, 1.0), v(1.0, 0.68), v(0.92, 0.36), v(0.84, 0.68) },
		{ v(0.6, 0.68), v(0.92, 0.76), v(1.24, 0.68), v(0.92, 0.6) },
		{ v(1.26, 1.0), v(1.33, 0.92), v(1.26, 0.84), v(1.19, 0.92) },
		{ v(0.8, 0.28), v(0.88, 0.19), v(0.8, 0.1), v(0.72, 0.19) },
	},
	hazard = {
		{ v(0.36, 0.98), v(0.56, 0.98), v(0.38, 0.62), v(0.28, 0.76) },
		{ v(0.74, 0.98), v(0.94, 0.98), v(0.62, 0.3), v(0.5, 0.46) },
		{ v(1.12, 0.98), v(1.32, 0.98), v(0.87, 0.08), v(0.73, 0.16) },
	},
	circuit = {
		{ v(0.38, 0.86), v(0.44, 0.92), v(1.08, 0.92), v(1.06, 0.86) },
		{ v(1.02, 0.92), v(1.1, 0.92), v(1.32, 0.62), v(1.25, 0.6) },
		{ v(0.5, 0.62), v(0.54, 0.68), v(0.98, 0.68), v(0.96, 0.62) },
		{ v(0.92, 0.68), v(1.0, 0.68), v(1.12, 0.26), v(1.04, 0.24) },
		{ v(0.64, 0.42), v(0.76, 0.42), v(0.8, 0.14), v(0.72, 0.2) },
	},
	shards = {
		{ v(0.42, 1.0), v(0.72, 1.0), v(0.5, 0.52) },
		{ v(0.82, 1.0), v(1.1, 1.0), v(0.74, 0.14) },
		{ v(1.2, 1.0), v(1.42, 0.94), v(1.06, 0.34) },
	},
	crown = {
		{ v(0.62, 0.38), v(1.2, 0.38), v(1.2, 0.52), v(0.62, 0.52) },
		{ v(0.62, 0.52), v(0.88, 0.52), v(0.56, 0.92) },
		{ v(0.72, 0.52), v(1.1, 0.52), v(0.91, 1.02) },
		{ v(0.94, 0.52), v(1.2, 0.52), v(1.26, 0.92) },
	},
	wings = {
		{ v(0.4, 0.62), v(1.3, 1.0), v(1.38, 0.86), v(0.5, 0.48) },
		{ v(0.54, 0.42), v(1.24, 0.72), v(1.26, 0.58), v(0.62, 0.3) },
		{ v(0.66, 0.24), v(1.08, 0.44), v(1.06, 0.31), v(0.72, 0.14) },
	},
	ghost = {
		{ v(0.68, 0.34), v(1.12, 0.34), v(1.12, 0.74), v(1.02, 0.92), v(0.9, 0.98), v(0.78, 0.92), v(0.68, 0.74) },
		{ v(0.68, 0.36), v(0.83, 0.36), v(0.75, 0.18) },
		{ v(0.83, 0.36), v(0.97, 0.36), v(0.9, 0.18) },
		{ v(0.97, 0.36), v(1.12, 0.36), v(1.05, 0.18) },
	},
	grid = {
		{ v(0.36, 0.94), v(1.36, 0.94), v(1.32, 0.86), v(0.36, 0.86) },
		{ v(0.44, 0.66), v(1.2, 0.66), v(1.15, 0.58), v(0.5, 0.58) },
		{ v(0.58, 0.38), v(1.02, 0.38), v(0.97, 0.3), v(0.63, 0.3) },
		{ v(0.72, 1.0), v(0.8, 1.0), v(0.84, 0.1), v(0.78, 0.1) },
	},
	chevrons = {
		{ v(0.36, 0.96), v(0.5, 0.96), v(0.72, 0.6), v(0.58, 0.6) },
		{ v(0.46, 0.3), v(0.58, 0.24), v(0.72, 0.6), v(0.58, 0.6) },
		{ v(0.66, 0.96), v(0.8, 0.96), v(1.02, 0.6), v(0.88, 0.6) },
		{ v(0.7, 0.24), v(0.82, 0.18), v(1.02, 0.6), v(0.88, 0.6) },
		{ v(0.96, 0.96), v(1.1, 0.96), v(1.28, 0.66), v(1.14, 0.66) },
	},
}

-- Dark shapes on top of a graphic
local marks: { [BikeConfig.Graphic]: { { Vector2 } } } = {
	ghost = {
		{ v(0.92, 0.82), v(0.98, 0.82), v(0.98, 0.62), v(0.92, 0.62) },
		{ v(1.03, 0.82), v(1.08, 0.82), v(1.08, 0.62), v(1.03, 0.62) },
	},
}

-- The graphics are drawn for a shroud from (0.28, 0.06) to (1.42, 1.0).
local function onShroud(point: Vector2): Vector2
	return v(-0.02 + (point.X - 0.28) * 0.84, 0.5 + (point.Y - 0.06) * 0.84)
end

-- A slim, high body with a long tail and a long front fender, and plenty of air
-- between it and the wheels.
function BikeParts.body(holder: Instance, colors: Colors, graphic: BikeConfig.Graphic, glow: PartKit.Options?, rags: boolean?)
	local edge = colors.outline
	local function panel(corners: { Vector2 }, radius: number, depth: number, color: Color3, outlined: boolean?)
		PanelKit.panel(holder, corners, radius, depth, color, if outlined then edge else nil)
	end
	local function strip(points: { Vector3 }, depth: number, color: Color3)
		PanelKit.strip(holder, points, depth, color)
	end

	-- Frame: down from the forks, under the engine and up to the seat
	strip({ p(0.9, 1.25, 0.09), p(0.5, -0.4, 0.09), p(-0.75, -0.55, 0.09), p(-1.0, 0.5, 0.09) }, 0.4, colors.frame)
	strip({ p(-0.8, 0.3, 0.06), p(-2.2, 1.25, 0.06) }, 0.4, colors.frame)

	-- Engine: a cylinder with cooling fins above round covers
	panel({ v(-0.85, -0.3), v(-0.55, -0.45), v(0.2, -0.4), v(0.15, 0.1), v(-0.7, 0.15) }, 0.1, 0.5, colors.hub, true)
	for index = 0, 4 do
		PartKit.block(
			holder,
			p(0.56, 0.06, 0.54),
			CFrame.new(-0.42 + index * 0.02, 0.24 + index * 0.11, 0) * CFrame.Angles(0, 0, -0.15),
			colors.engine
		)
	end
	PartKit.disc(holder, 0.29, 0.62, p(-0.5, -0.14, 0), edge)
	PartKit.disc(holder, 0.24, 0.66, p(-0.5, -0.14, 0), colors.engine)
	PartKit.disc(holder, 0.12, 0.7, p(-0.5, -0.14, 0), colors.hub)
	PartKit.disc(holder, 0.13, 0.64, p(-0.86, -0.3, 0), edge)
	-- Skid plate, in the bike's own colour, bent up at the front
	panel({ v(-0.22, -0.42), v(0.22, -0.4), v(0.6, 0.2), v(0.2, 0.42) }, 0.08, 0.64, colors.shadow, true)

	-- Rear fender: a long thin tail, with a light under the end
	strip({ p(-1.2, 1.3, 0.1), p(-2.4, 1.5, 0.08), p(-3.35, 1.52, 0.03) }, 0.44, colors.body)
	PartKit.block(holder, p(0.26, 0.09, 0.34), CFrame.new(-2.98, 1.42, 0), colors.light, { material = Enum.Material.Neon })
	-- Exhaust: a pipe out of the engine to a silencer that shows below the side panel
	local pipe = { p(0.12, 0.6, 0.34), p(-0.2, 0.42, 0.36), p(-0.95, 0.5, 0.3) }
	for index = 1, #pipe - 1 do
		PartKit.rod(holder, 0.075, pipe[index], pipe[index + 1], colors.rim)
		PartKit.ball(holder, 0.075, pipe[index + 1], colors.rim)
	end
	PartKit.rod(holder, 0.13, p(-1.15, 0.5, 0.2), p(-2.5, 1.02, 0.2), colors.engine)
	-- Side panel
	panel({ v(-2.72, 1.38), v(-1.15, 1.06), v(-0.98, 0.68), v(-1.25, 0.5), v(-2.5, 1.12) }, 0.08, 0.72, colors.highlight, true)
	strip({ p(-2.45, 1.26, 0.035), p(-1.35, 0.86, 0.035) }, 0.78, colors.body)
	-- Seat
	strip({ p(-2.35, 1.56, 0.05), p(-1.4, 1.42, 0.12), p(-0.2, 1.48, 0.12), p(0.15, 1.58, 0.07) }, 0.5, colors.seat)

	-- Tank and shroud in one, narrowing down to the engine
	panel({ v(-0.3, 1.42), v(0.5, 1.58), v(1.04, 1.28), v(0.98, 0.94), v(0.52, 0.22), v(0.3, 0.2), v(-0.02, 0.8) }, 0.1, 0.8, colors.body, true)
	local function draw(shapes: { { Vector2 } }, z: number, color: Color3, options: PartKit.Options?)
		for _, shape in shapes do
			local corners = {}
			for index, corner in shape do
				corners[index] = onShroud(corner)
			end
			PartKit.polygon(holder, corners, z, GRAPHIC_DEPTH, color, options)
		end
	end
	draw(graphics[graphic], 0.4, colors.graphic, glow)
	draw(marks[graphic] or {}, 0.44, edge)
	if rags then
		-- Wisps hanging off the tail
		for index, rag in { { -2.1, 1.2, 0.5 }, { -2.55, 1.35, 0.75 }, { -3.0, 1.4, 0.6 } } do
			local x, y, long = rag[1], rag[2], rag[3]
			PartKit.polygon(holder, { v(x, y + 0.15), v(x + 0.4, y + 0.1), v(x - long * 0.7, y - long) }, 0.1 * index, 0.1, colors.highlight)
		end
	end
	PartKit.disc(holder, 0.12, 0.3, p(0.35, 1.64, 0), colors.hub)

	-- Front fender, long and high over the wheel so that the fork has room to move
	strip({ p(1.0, 1.26, 0.05), p(1.65, 1.43, 0.09), p(2.3, 1.33, 0.08), p(2.98, 0.95, 0.03) }, 0.44, colors.body)
	strip({ p(1.15, 1.2, 0.04), p(1.65, 1.33, 0.05), p(2.25, 1.24, 0.04) }, 0.46, colors.shadow)

	-- Clamps, a small number plate, handlebars and footpegs
	PartKit.block(holder, p(0.34, 0.12, 0.84), CFrame.new(0.86, 1.86, 0) * CFrame.Angles(0, 0, -0.45), colors.hub)
	PartKit.block(holder, p(0.3, 0.1, 0.84), CFrame.new(1.05, 1.5, 0) * CFrame.Angles(0, 0, -0.45), colors.hub)
	panel({ v(1.06, 1.62), v(1.22, 1.68), v(1.04, 2.1), v(0.92, 2.06) }, 0.06, 0.5, colors.shadow, true)
	PartKit.rod(holder, 0.07, p(0.84, 1.9, 0), p(0.62, 2.14, 0), colors.frame)
	PartKit.rod(holder, 0.07, p(0.6, 2.14, -0.7), p(0.6, 2.14, 0.7), colors.grip)
	PartKit.rod(holder, 0.11, p(0.6, 2.14, 0.34), p(0.6, 2.14, 0.76), colors.grip)
	PartKit.block(holder, p(0.36, 0.08, 1.2), CFrame.new(-0.5, -0.36, 0), colors.hub)
end

return BikeParts
