--!strict
-- Smooth cartoon shapes made of plain parts: flat panels with round corners,
-- and curved strips. A panel can have a dark edge, like a line in a drawing.

local PartKit = require(script.Parent.PartKit)

local PanelKit = {}

local EDGE = 0.05 -- how wide the line is
local EDGE_STEP = 0.08 -- how much thinner the line is than its shape, so that it stays behind it
local NO_SHADOW: PartKit.Options = { shadow = false }

local function flat(point: Vector2 | Vector3): Vector3
	return Vector3.new(point.X, point.Y, 0)
end

local function bar(parent: Instance, a: Vector3, b: Vector3, width: number, depth: number, color: Color3, options: PartKit.Options?)
	PartKit.block(parent, Vector3.new((b - a).Magnitude, width, depth), PartKit.between(a, b), color, options)
end

-- A panel whose corners all bulge outward, rounded by a radius. Its depth is how
-- thick it is from side to side.
function PanelKit.panel(parent: Instance, corners: { Vector2 }, radius: number, depth: number, color: Color3, edge: Color3?)
	local function rim(size: number, thick: number, paint: Color3, options: PartKit.Options?)
		for index, corner in corners do
			PartKit.disc(parent, size, thick, flat(corner), paint, options)
			bar(parent, flat(corner), flat(corners[index % #corners + 1]), size * 2, thick, paint, options)
		end
	end
	if edge then
		rim(radius + EDGE, depth - EDGE_STEP, edge, NO_SHADOW)
	end
	rim(radius, depth, color)
	PartKit.polygon(parent, corners, 0, depth, color)
end

-- A strip through some points. X and Y are the place and Z is half its width there.
function PanelKit.strip(parent: Instance, points: { Vector3 }, depth: number, color: Color3)
	for index, point in points do
		PartKit.disc(parent, point.Z, depth, flat(point), color)
		local after = points[index + 1]
		if after then
			if point.Z == after.Z then
				bar(parent, flat(point), flat(after), point.Z * 2, depth, color)
			else
				local a, b = Vector2.new(point.X, point.Y), Vector2.new(after.X, after.Y)
				local along = (b - a).Unit
				local side = Vector2.new(-along.Y, along.X)
				PartKit.polygon(parent, {
					a + side * point.Z,
					b + side * after.Z,
					b - side * after.Z,
					a - side * point.Z,
				}, 0, depth, color)
			end
		end
	end
end

return PanelKit
