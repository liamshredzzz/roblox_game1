--!strict
-- The look of the bike itself: wheels, bodywork and painted graphics.
-- Coordinates are relative to the bike's centre of mass: X forward, Y up, Z
-- toward the camera. The camera only ever sees the +Z side, so the graphics are
-- on that side alone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BikeConfig = require(ReplicatedStorage.Shared.Config.BikeConfig)
local PanelKit = require(script.Parent.PanelKit)
local PartKit = require(script.Parent.PartKit)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)

local WHEEL_RADIUS = PhysicsConfig.wheelRadius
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
}

local BikeParts = {}

local v = Vector2.new
local p = Vector3.new

function BikeParts.wheel(holder: Instance, colors: Colors)
	local function disc(radius: number, extra: number, color: Color3)
		PartKit.disc(holder, radius, WHEEL_WIDTH + extra, Vector3.zero, color)
	end
	disc(WHEEL_RADIUS - 0.09, 0, colors.tire)
	disc(WHEEL_RADIUS - 0.2, 0.04, colors.tread)
	disc(WHEEL_RADIUS - 0.29, 0.08, colors.tire)
	disc(WHEEL_RADIUS - 0.36, 0.12, colors.rim)
	disc(WHEEL_RADIUS - 0.49, 0.16, colors.outline)
	for index = 0, 4 do
		local turn = CFrame.Angles(0, 0, math.pi / 5 * index)
		PartKit.block(holder, p((WHEEL_RADIUS - 0.44) * 2, 0.075, WHEEL_WIDTH + 0.2), turn, colors.rim)
	end
	-- Brake disc and hub
	disc(0.4, 0.24, colors.engine)
	disc(0.3, 0.28, colors.tire)
	disc(0.2, 0.32, colors.rim)
	-- Knobbly tread. The knobs stay inside the wheel's collision circle.
	for index = 0, 15 do
		local turn = CFrame.Angles(0, 0, math.pi / 8 * index)
		PartKit.block(
			holder,
			p(0.25, 0.2, WHEEL_WIDTH + 0.06),
			turn * CFrame.new(0, WHEEL_RADIUS - 0.11, 0),
			colors.tire
		)
	end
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

	-- Frame: a cradle under the engine and a rail under the seat
	strip({ p(1.1, 0.9, 0.11), p(0.72, -0.62, 0.11), p(-0.5, -0.72, 0.11), p(-0.62, 0.45, 0.11) }, 0.56, colors.frame)
	strip({ p(-0.5, 0.35, 0.08), p(-1.75, 0.92, 0.08) }, 0.56, colors.frame)
	-- Shock absorber
	strip({ p(-0.42, 0.45, 0.13), p(-0.78, -0.42, 0.13) }, 0.4, colors.highlight)

	-- Engine: crankcase, cylinder with cooling fins, and round covers
	panel({ v(-0.35, -0.5), v(0.42, -0.5), v(0.3, -0.12), v(-0.32, -0.12) }, 0.13, 0.76, colors.hub)
	for index = 0, 3 do
		PartKit.block(
			holder,
			p(0.72 - index * 0.03, 0.09, 0.78),
			CFrame.new(0.22 + index * 0.045, 0.09 + index * 0.15, 0) * CFrame.Angles(0, 0, -0.28),
			colors.engine
		)
	end
	PartKit.block(holder, p(0.52, 0.66, 0.7), CFrame.new(0.29, 0.3, 0) * CFrame.Angles(0, 0, -0.28), colors.hub)
	PartKit.disc(holder, 0.33, 0.86, p(0.1, -0.32, 0), colors.engine)
	PartKit.disc(holder, 0.21, 0.92, p(0.1, -0.32, 0), colors.graphic)
	PartKit.disc(holder, 0.2, 0.86, p(-0.36, -0.24, 0), colors.engine)

	-- Exhaust: a pipe that curls out of the engine to a fat silencer
	local pipe = { p(0.5, 0.2, 0.36), p(0.62, -0.02, 0.4), p(0.4, -0.12, 0.44), p(-0.72, 0.2, 0.48) }
	for index = 1, #pipe - 1 do
		PartKit.rod(holder, 0.1, pipe[index], pipe[index + 1], colors.rim)
		PartKit.ball(holder, 0.1, pipe[index + 1], colors.rim)
	end
	local back, tip = p(-0.8, 0.24, 0.48), p(-2.1, 0.76, 0.48)
	PartKit.rod(holder, 0.25, back, tip, edge)
	PartKit.rod(holder, 0.255, back:Lerp(tip, 0.05), back:Lerp(tip, 0.8), colors.rim)
	PartKit.rod(holder, 0.27, back:Lerp(tip, 0.24), back:Lerp(tip, 0.33), colors.graphic)
	PartKit.rod(holder, 0.13, tip, back:Lerp(tip, 1.08), colors.hub)

	-- Rear fender: a long tail that kicks up
	strip({ p(-1.05, 0.84, 0.2), p(-2.05, 1.02, 0.17), p(-3.0, 1.42, 0.08) }, 0.72, colors.body)
	strip({ p(-1.75, 0.85, 0.06), p(-2.4, 1.03, 0.06) }, 0.76, colors.shadow)
	-- Side panel under the seat
	panel({ v(-1.5, 0.76), v(-0.62, 0.3), v(-0.3, 0.72) }, 0.1, 0.86, colors.highlight, true)
	-- Seat, with a stitched line
	strip({ p(-2.0, 1.27, 0.1), p(-1.1, 1.08, 0.17), p(-0.1, 1.08, 0.17) }, 0.66, colors.seat)
	strip({ p(-1.85, 1.2, 0.03), p(-1.1, 1.0, 0.03), p(-0.2, 1.0, 0.03) }, 0.7, colors.graphic)

	-- Tank, then the shroud over the front of it
	panel({ v(-0.12, 0.8), v(0.95, 0.75), v(1.1, 1.12), v(0.5, 1.28), v(0.1, 1.16) }, 0.12, 0.8, colors.body, true)
	PartKit.disc(holder, 0.15, 0.4, p(0.55, 1.4, 0), colors.hub)
	panel({ v(0.28, 0.88), v(0.78, 0.12), v(1.0, 0.06), v(1.42, 0.7), v(1.36, 1.0) }, 0.1, SHROUD_DEPTH, colors.body, true)
	for _, shape in graphics[graphic] do
		PartKit.polygon(holder, shape, SHROUD_DEPTH / 2, GRAPHIC_DEPTH, colors.graphic, glow)
	end

	-- Front fender, arched over the wheel, with a darker underside
	strip({ p(1.55, 0.7, 0.08), p(2.2, 0.74, 0.08), p(2.8, 0.66, 0.08) }, 0.68, colors.shadow)
	strip({ p(1.35, 0.8, 0.15), p(2.1, 0.92, 0.15), p(2.75, 0.83, 0.12), p(3.3, 0.6, 0.06) }, 0.74, colors.body)
	-- Number plate
	panel({ v(1.5, 1.1), v(1.72, 1.14), v(1.6, 1.72), v(1.42, 1.7) }, 0.13, 0.7, colors.highlight)

	-- Handlebars and footpegs
	PartKit.rod(holder, 0.1, p(1.32, 1.1, 0), p(1.12, 1.58, 0), colors.frame)
	PartKit.rod(holder, 0.09, p(1.1, 1.58, -0.85), p(1.1, 1.58, 0.85), colors.grip)
	PartKit.rod(holder, 0.14, p(1.1, 1.58, 0.42), p(1.1, 1.58, 0.9), colors.grip)
	PartKit.block(holder, p(0.42, 0.1, 1.5), CFrame.new(0.05, -0.85, 0), colors.hub)
end

return BikeParts
