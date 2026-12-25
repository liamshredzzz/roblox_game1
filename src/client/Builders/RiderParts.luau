--!strict
-- The look of the rider, one body part at a time. Everything faces along +X.

local PanelKit = require(script.Parent.PanelKit)
local PartKit = require(script.Parent.PartKit)

export type Colors = {
	helmet: Color3,
	helmetAccent: Color3,
	visor: Color3,
	visorShine: Color3,
	jersey: Color3,
	jerseyAccent: Color3,
	pants: Color3,
	gloves: Color3,
	boots: Color3,
	outline: Color3,
}

local RiderParts = {}

local p = Vector3.new
local v = Vector2.new

-- The hips are at the origin and the shoulders at (0, length). The rider is
-- small, with a big helmet, like a toy.
function RiderParts.torso(holder: Instance, colors: Colors, length: number)
	PartKit.blob(holder, p(0.72, 0.62, 0.82), CFrame.new(0, 0.02, 0), colors.pants)
	PartKit.blob(holder, p(0.66, 0.95, 0.8), CFrame.new(0, 0.38, 0), colors.jersey)
	PartKit.blob(holder, p(0.76, 0.86, 0.94), CFrame.new(0, length - 0.28, 0), colors.jersey)
	-- A belt, and a guard over the back and shoulders
	PartKit.blob(holder, p(0.72, 0.14, 0.84), CFrame.new(0, 0.2, 0), colors.outline)
	PartKit.blob(holder, p(0.3, 0.62, 0.98), CFrame.new(-0.2, length * 0.62, 0), colors.jerseyAccent)
	-- Neck
	PartKit.rod(holder, 0.19, p(0, length - 0.1, 0), p(0.05, length + 0.3, 0), colors.outline)
end

-- The middle of the helmet is at the origin.
function RiderParts.head(holder: Instance, colors: Colors)
	-- Shell and chin guard
	PartKit.blob(holder, p(1.5, 1.46, 1.3), CFrame.new(-0.04, 0.04, 0), colors.helmet)
	PanelKit.strip(holder, { p(-0.1, -0.3, 0.38), p(0.38, -0.42, 0.26), p(0.62, -0.42, 0.16) }, 0.84, colors.helmet)
	PartKit.block(holder, p(0.3, 0.09, 0.9), CFrame.new(0.5, -0.46, 0) * CFrame.Angles(0, 0, 0.1), colors.outline)
	-- Goggles: a wide strap, then the lens with a glint across it
	PartKit.blob(holder, p(1.56, 0.42, 1.36), CFrame.new(-0.06, 0.14, 0) * CFrame.Angles(0, 0, -0.2), colors.helmetAccent)
	PanelKit.panel(
		holder,
		{ v(0.3, 0.26), v(0.64, 0.2), v(0.68, -0.14), v(0.5, -0.24), v(0.34, -0.16) },
		0.1,
		1.42,
		colors.visorShine,
		colors.outline
	)
	PartKit.polygon(holder, { v(0.34, 0.3), v(0.46, 0.28), v(0.4, -0.2), v(0.32, -0.16) }, 0.71, 0.03, colors.visor)
	-- A dark peak growing out of the forehead
	PanelKit.strip(holder, { p(-0.05, 0.62, 0.1), p(0.55, 0.5, 0.12), p(1.08, 0.36, 0.05) }, 0.94, colors.outline)
end

function RiderParts.glove(holder: Instance, colors: Colors)
	PartKit.blob(holder, p(0.4, 0.36, 0.4), CFrame.identity, colors.gloves)
	PartKit.blob(holder, p(0.28, 0.16, 0.46), CFrame.new(0.02, 0.07, 0), colors.helmetAccent)
end

-- The ankle is at the origin.
function RiderParts.boot(holder: Instance, colors: Colors)
	PartKit.block(holder, p(0.72, 0.08, 0.42), CFrame.new(0.15, -0.2, 0), colors.outline)
	PartKit.disc(holder, 0.2, 0.42, p(-0.02, 0, 0), colors.helmetAccent)
	PanelKit.strip(holder, { p(0, -0.03, 0.15), p(0.4, -0.08, 0.1) }, 0.42, colors.helmetAccent)
end

return RiderParts
