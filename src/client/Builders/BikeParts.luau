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
local WHEEL_WIDTH = 0.65
local SHROUD_DEPTH = 1.02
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

local SPOKES = 9
local KNOBS = 18

function BikeParts.wheel(holder: Instance, colors: Colors, driven: boolean)
	local function disc(radius: number, extra: number, color: Color3)
		PartKit.disc(holder, radius, WHEEL_WIDTH + extra, Vector3.zero, color)
	end
	disc(WHEEL_RADIUS - 0.09, 0, colors.tire)
	disc(WHEEL_RADIUS - 0.19, 0.04, colors.tread)
	disc(WHEEL_RADIUS - 0.27, 0.08, colors.tire)
	-- The rim, with a painted line round it
	disc(WHEEL_RADIUS - 0.33, 0.12, colors.rim)
	disc(WHEEL_RADIUS - 0.4, 0.14, colors.body)
	disc(WHEEL_RADIUS - 0.45, 0.16, colors.rim)
	disc(WHEEL_RADIUS - 0.51, 0.18, colors.outline)
	for index = 0, SPOKES - 1 do
		local turn = CFrame.Angles(0, 0, math.pi / SPOKES * index)
		PartKit.block(holder, p((WHEEL_RADIUS - 0.47) * 2, 0.05, WHEEL_WIDTH + 0.21), turn, colors.rim)
	end
	-- Brake disc with holes in it, or the sprocket that the chain drives
	if driven then
		disc(0.42, 0.24, colors.spring)
		for index = 0, 5 do
			local turn = CFrame.Angles(0, 0, math.pi / 6 * index)
			PartKit.block(holder, p(0.92, 0.09, WHEEL_WIDTH + 0.22), turn, colors.spring)
		end
		disc(0.31, 0.26, colors.outline)
	else
		disc(0.46, 0.24, colors.engine)
		for index = 0, 5 do
			local turn = math.pi / 3 * index
			local at = p(math.cos(turn) * 0.37, math.sin(turn) * 0.37, 0)
			PartKit.disc(holder, 0.05, WHEEL_WIDTH + 0.27, at, colors.outline)
		end
		disc(0.29, 0.27, colors.outline)
	end
	disc(0.2, 0.32, colors.rim)
	disc(0.1, 0.38, colors.hub)
	-- Knobbly tread. The knobs stay inside the wheel's collision circle.
	for index = 0, KNOBS - 1 do
		local turn = CFrame.Angles(0, 0, 2 * math.pi / KNOBS * index)
		PartKit.block(
			holder,
			p(0.24, 0.2, WHEEL_WIDTH + 0.06),
			turn * CFrame.new(0, WHEEL_RADIUS - 0.11, 0),
			colors.tire
		)
	end
end

-- What sits on the front axle without turning: the brake caliper and its hose guard.
function BikeParts.caliper(holder: Instance, colors: Colors)
	PartKit.block(holder, p(0.26, 0.36, 0.3), CFrame.new(-0.36, 0.2, 0.42) * CFrame.Angles(0, 0, 0.5), colors.spring)
	PartKit.disc(holder, 0.06, 0.34, p(-0.36, 0.2, 0.42), colors.outline)
	PartKit.disc(holder, 0.16, 1.16, Vector3.zero, colors.fork)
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
}

function BikeParts.body(holder: Instance, colors: Colors, graphic: BikeConfig.Graphic, glow: PartKit.Options?)
	local edge = colors.outline
	local function panel(corners: { Vector2 }, radius: number, depth: number, color: Color3, outlined: boolean?)
		PanelKit.panel(holder, corners, radius, depth, color, if outlined then edge else nil)
	end
	local function strip(points: { Vector3 }, depth: number, color: Color3)
		PanelKit.strip(holder, points, depth, color)
	end

	-- Frame: a cradle under the engine, a rail under the seat and a brace
	strip({ p(1.2, 1.05, 0.11), p(0.72, -0.62, 0.11), p(-0.5, -0.72, 0.11), p(-0.55, 0.45, 0.11) }, 0.56, colors.frame)
	strip({ p(-0.5, 0.35, 0.08), p(-1.75, 1.0, 0.08) }, 0.56, colors.frame)
	strip({ p(1.0, 0.5, 0.06), p(-0.5, 0.62, 0.06) }, 0.6, colors.frame)
	-- Skid plate, bent up at the front
	strip({ p(-0.45, -0.8, 0.06), p(0.62, -0.72, 0.06), p(0.92, -0.2, 0.05) }, 0.7, colors.rim)

	-- Engine: crankcase, a cylinder with cooling fins, and round covers with bolts
	panel({ v(-0.35, -0.5), v(0.42, -0.5), v(0.3, -0.12), v(-0.32, -0.12) }, 0.13, 0.76, colors.hub, true)
	PartKit.block(holder, p(0.52, 0.7, 0.7), CFrame.new(0.29, 0.3, 0) * CFrame.Angles(0, 0, -0.28), colors.outline)
	for index = 0, 5 do
		PartKit.block(
			holder,
			p(0.74 - index * 0.02, 0.065, 0.8),
			CFrame.new(0.2 + index * 0.033, 0.04 + index * 0.115, 0) * CFrame.Angles(0, 0, -0.28),
			colors.engine
		)
	end
	PartKit.disc(holder, 0.35, 0.86, p(0.1, -0.32, 0), colors.engine)
	PartKit.disc(holder, 0.25, 0.92, p(0.1, -0.32, 0), colors.outline)
	PartKit.disc(holder, 0.21, 0.96, p(0.1, -0.32, 0), colors.body)
	for index = 0, 4 do
		local turn = 2 * math.pi / 5 * index
		PartKit.disc(holder, 0.035, 0.94, p(0.1 + math.cos(turn) * 0.3, -0.32 + math.sin(turn) * 0.3, 0), colors.outline)
	end
	-- The front sprocket
	PartKit.disc(holder, 0.2, 0.9, p(-0.38, -0.28, 0), colors.outline)
	PartKit.disc(holder, 0.12, 0.98, p(-0.38, -0.28, 0), colors.spring)

	-- Exhaust: a pipe that curls out of the engine, up past the shock to a fat silencer
	local pipe = { p(0.5, 0.42, 0.36), p(0.86, 0.22, 0.4), p(0.78, -0.08, 0.42), p(0.3, -0.02, 0.45), p(-0.9, 0.55, 0.4) }
	for index = 1, #pipe - 1 do
		PartKit.rod(holder, 0.095, pipe[index], pipe[index + 1], colors.rim)
		PartKit.ball(holder, 0.095, pipe[index + 1], colors.rim)
	end
	-- Its heat shield
	PartKit.rod(holder, 0.12, pipe[4]:Lerp(pipe[5], 0.2), pipe[4]:Lerp(pipe[5], 0.62), colors.hub)
	local back, tip = p(-1.05, 0.62, 0.4), p(-2.4, 1.06, 0.44)
	PartKit.rod(holder, 0.22, back, tip, edge)
	PartKit.rod(holder, 0.225, back:Lerp(tip, 0.05), back:Lerp(tip, 0.82), colors.rim)
	PartKit.rod(holder, 0.235, back:Lerp(tip, 0.46), back:Lerp(tip, 0.7), colors.graphic)
	PartKit.rod(holder, 0.235, back:Lerp(tip, 0.76), back:Lerp(tip, 0.79), edge)
	PartKit.rod(holder, 0.12, tip, back:Lerp(tip, 1.07), colors.hub)

	-- Rear fender: a long tail that kicks up, with a light and a mud flap
	strip({ p(-1.05, 0.98, 0.18), p(-2.05, 1.2, 0.14), p(-3.05, 1.62, 0.07) }, 0.72, colors.body)
	strip({ p(-1.75, 1.05, 0.06), p(-2.4, 1.22, 0.06), p(-2.75, 1.38, 0.05) }, 0.76, colors.shadow)
	PartKit.block(holder, p(0.3, 0.12, 0.5), CFrame.new(-2.95, 1.45, 0) * CFrame.Angles(0, 0, -0.4), colors.light, { material = Enum.Material.Neon })
	-- Number board under the seat, with a 1 on it
	panel({ v(-1.55, 0.92), v(-0.95, 0.42), v(-0.3, 0.5), v(-0.28, 0.86) }, 0.09, 0.9, colors.highlight, true)
	strip({ p(-0.86, 0.68, 0.04), p(-0.72, 0.82, 0.045), p(-0.72, 0.5, 0.045) }, 0.98, colors.outline)
	-- Seat, with ribs and a stitched line
	strip({ p(-2.0, 1.4, 0.09), p(-1.1, 1.14, 0.16), p(-0.1, 1.1, 0.17) }, 0.66, colors.seat)
	strip({ p(-1.85, 1.31, 0.03), p(-1.1, 1.06, 0.03), p(-0.2, 1.02, 0.03) }, 0.7, colors.graphic)
	for index = 0, 3 do
		local x = -1.65 + index * 0.17
		PartKit.block(holder, p(0.05, 0.12, 0.7), CFrame.new(x, 1.37 - index * 0.045, 0) * CFrame.Angles(0, 0, -0.28), colors.tread)
	end

	-- Tank, then the shroud over the front of it
	panel({ v(-0.12, 0.8), v(0.95, 0.75), v(1.1, 1.12), v(0.5, 1.28), v(0.1, 1.16) }, 0.12, 0.8, colors.body, true)
	PartKit.disc(holder, 0.15, 0.4, p(0.55, 1.4, 0), colors.hub)
	panel({ v(0.28, 0.88), v(0.78, 0.12), v(1.0, 0.06), v(1.42, 0.7), v(1.36, 1.0) }, 0.1, SHROUD_DEPTH, colors.body, true)
	for _, shape in graphics[graphic] do
		PartKit.polygon(holder, shape, SHROUD_DEPTH / 2, GRAPHIC_DEPTH, colors.graphic, glow)
	end

	-- Louvres that feed air to the radiator
	for index = 0, 2 do
		PartKit.block(
			holder,
			p(0.05, 0.36 - index * 0.05, SHROUD_DEPTH + 0.06),
			CFrame.new(1.32 - index * 0.1, 0.6 - index * 0.13, 0) * CFrame.Angles(0, 0, -0.55),
			colors.shadow
		)
	end

	-- Front fender, high over the wheel so that the fork has room to move
	strip({ p(1.5, 1.12, 0.07), p(2.2, 1.18, 0.07), p(2.8, 1.09, 0.07) }, 0.64, colors.shadow)
	strip({ p(1.3, 1.2, 0.13), p(2.1, 1.33, 0.13), p(2.8, 1.23, 0.1), p(3.4, 0.98, 0.05) }, 0.7, colors.body)
	strip({ p(2.0, 1.34, 0.03), p(2.7, 1.25, 0.03) }, 0.74, colors.graphic)
	-- Number plate and headlight
	panel({ v(1.5, 1.38), v(1.76, 1.42), v(1.62, 2.0), v(1.42, 1.98) }, 0.12, 0.7, colors.highlight, true)
	PartKit.block(holder, p(0.12, 0.24, 0.44), CFrame.new(1.85, 1.6, 0) * CFrame.Angles(0, 0, 0.22), colors.lamp, { material = Enum.Material.Neon })

	-- Clamps, handlebars with a pad, a brake lever and a hand guard, then the footpegs
	PartKit.block(holder, p(0.4, 0.16, 1.06), CFrame.new(1.3, 1.36, 0) * CFrame.Angles(0, 0, -0.32), colors.rim)
	PartKit.block(holder, p(0.36, 0.13, 1.06), CFrame.new(1.45, 0.92, 0) * CFrame.Angles(0, 0, -0.32), colors.rim)
	PartKit.rod(holder, 0.1, p(1.32, 1.3, 0), p(1.12, 1.62, 0), colors.frame)
	PartKit.rod(holder, 0.09, p(1.1, 1.62, -0.85), p(1.1, 1.62, 0.85), colors.grip)
	PartKit.rod(holder, 0.15, p(1.12, 1.68, -0.3), p(1.12, 1.68, 0.3), colors.body)
	PartKit.rod(holder, 0.14, p(1.1, 1.62, 0.42), p(1.1, 1.62, 0.9), colors.grip)
	strip({ p(1.3, 1.5, 0.05), p(1.42, 1.72, 0.05), p(1.3, 1.88, 0.04) }, 1.9, colors.body)
	PartKit.block(holder, p(0.44, 0.1, 1.5), CFrame.new(0.05, -0.85, 0), colors.hub)
	for index = 0, 2 do
		PartKit.block(holder, p(0.05, 0.07, 1.52), CFrame.new(-0.1 + index * 0.15, -0.77, 0), colors.rim)
	end
	-- Kick start lever
	PartKit.rod(holder, 0.045, p(-0.2, -0.1, 0.5), p(-0.32, 0.42, 0.56), colors.rim)
end

return BikeParts
