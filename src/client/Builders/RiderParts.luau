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

-- The hips are at the origin and the shoulders at (0, length).
function RiderParts.torso(holder: Instance, colors: Colors, length: number)
	PartKit.blob(holder, p(0.98, 0.95, 0.98), CFrame.new(0, 0.02, 0), colors.pants)
	PartKit.blob(holder, p(0.9, 1.25, 0.96), CFrame.new(0.02, 0.5, 0), colors.jersey)
	PartKit.blob(holder, p(1.06, 1.3, 1.16), CFrame.new(0, length - 0.38, 0), colors.jersey)
	-- A band round the chest, and a belt
	PartKit.blob(holder, p(1.08, 0.4, 1.18), CFrame.new(0, length * 0.62, 0) * CFrame.Angles(0, 0, 0.14), colors.jerseyAccent)
	PartKit.blob(holder, p(0.98, 0.2, 1.0), CFrame.new(0, 0.3, 0), colors.outline)
	-- Chest guard: a hard shell with a coloured plate, and a shoulder pad
	PartKit.blob(holder, p(0.62, 0.86, 1.2), CFrame.new(0.27, length * 0.66, 0) * CFrame.Angles(0, 0, 0.1), colors.outline)
	PartKit.blob(holder, p(0.5, 0.62, 1.26), CFrame.new(0.33, length * 0.68, 0) * CFrame.Angles(0, 0, 0.1), colors.helmetAccent)
	PartKit.blob(holder, p(0.66, 0.4, 1.34), CFrame.new(-0.02, length - 0.06, 0), colors.outline)
	-- Neck
	PartKit.rod(holder, 0.27, p(0, length - 0.05, 0), p(0.05, length + 0.4, 0), colors.outline)
end

-- The middle of the helmet is at the origin.
function RiderParts.head(holder: Instance, colors: Colors)
	-- Shell and chin guard
	PartKit.blob(holder, p(1.36, 1.3, 1.2), CFrame.new(-0.05, 0.05, 0), colors.helmet)
	PanelKit.strip(holder, { p(-0.12, -0.24, 0.34), p(0.4, -0.36, 0.22), p(0.74, -0.32, 0.15) }, 0.8, colors.helmet)
	PartKit.block(holder, p(0.24, 0.1, 0.86), CFrame.new(0.66, -0.33, 0) * CFrame.Angles(0, 0, 0.1), colors.outline)
	PartKit.block(holder, p(0.34, 0.12, 0.86), CFrame.new(0.2, -0.38, 0) * CFrame.Angles(0, 0, -0.2), colors.helmetAccent)
	-- Goggles: strap, frame, lens and a glint
	PartKit.blob(holder, p(1.4, 0.24, 1.26), CFrame.new(-0.05, 0.04, 0) * CFrame.Angles(0, 0, -0.06), colors.outline)
	PartKit.blob(holder, p(0.92, 0.7, 1.22), CFrame.new(0.34, 0.03, 0), colors.helmetAccent)
	PartKit.blob(holder, p(0.84, 0.54, 1.42), CFrame.new(0.4, 0.03, 0), colors.visor)
	PartKit.blob(holder, p(0.34, 0.13, 1.5), CFrame.new(0.42, 0.13, 0) * CFrame.Angles(0, 0, -0.25), colors.visorShine)
	-- A flash of colour over the crown, and the peak
	PartKit.blob(holder, p(1.24, 0.36, 1.16), CFrame.new(-0.13, 0.4, 0) * CFrame.Angles(0, 0, 0.12), colors.helmetAccent)
	PanelKit.strip(holder, { p(0, 0.5, 0.13), p(0.55, 0.58, 0.09), p(1.08, 0.48, 0.05) }, 0.88, colors.helmetAccent)
end

function RiderParts.glove(holder: Instance, colors: Colors)
	PartKit.blob(holder, p(0.52, 0.48, 0.48), CFrame.identity, colors.gloves)
	PartKit.blob(holder, p(0.34, 0.2, 0.54), CFrame.new(0.02, 0.09, 0), colors.helmetAccent)
end

-- The ankle is at the origin.
function RiderParts.boot(holder: Instance, colors: Colors)
	PartKit.block(holder, p(0.92, 0.11, 0.5), CFrame.new(0.17, -0.2, 0), colors.outline)
	PartKit.disc(holder, 0.25, 0.5, p(-0.03, 0.02, 0), colors.boots)
	PanelKit.strip(holder, { p(0, -0.02, 0.17), p(0.5, -0.07, 0.12) }, 0.5, colors.boots)
	-- Shin plate and buckles
	PanelKit.strip(holder, { p(0.12, 0.12, 0.07), p(0.1, 0.42, 0.09) }, 0.52, colors.helmetAccent)
	PartKit.block(holder, p(0.3, 0.09, 0.56), CFrame.new(0.27, 0, 0) * CFrame.Angles(0, 0, -0.5), colors.helmetAccent)
end

return RiderParts
