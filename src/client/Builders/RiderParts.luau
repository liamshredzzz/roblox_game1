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

local NEON: PartKit.Options = { material = Enum.Material.Neon }

-- The heads and bodies of the skins from the shop. Each is seen from the +Z side.
local heads: { [string]: (holder: Instance, colors: Colors) -> () } = {
	ninjaSkin = function(holder, colors)
		PartKit.blob(holder, p(1.42, 1.46, 1.3), CFrame.new(-0.04, 0.02, 0), colors.helmet)
		-- Eyes in a slit, and a fold of cloth under the chin
		PanelKit.panel(holder, { v(0.16, 0.18), v(0.54, 0.2), v(0.58, -0.02), v(0.2, -0.04) }, 0.08, 1.34, colors.visorShine, colors.outline)
		PartKit.polygon(holder, { v(0.36, 0.2), v(0.5, 0.14), v(0.48, 0), v(0.38, 0) }, 0.68, 0.04, colors.visor)
		PanelKit.strip(holder, { p(-0.45, -0.5, 0.12), p(0.1, -0.68, 0.14), p(0.45, -0.56, 0.1) }, 1.0, colors.jersey)
		-- The headband, knotted at the back with two long ends
		PartKit.blob(holder, p(1.5, 0.3, 1.38), CFrame.new(-0.05, 0.42, 0) * CFrame.Angles(0, 0, -0.08), colors.helmetAccent)
		PartKit.ball(holder, 0.16, p(-0.8, 0.44, 0.1), colors.helmetAccent)
		PanelKit.strip(holder, { p(-0.8, 0.46, 0.08), p(-1.35, 0.62, 0.12), p(-1.95, 0.42, 0.13), p(-2.4, 0.56, 0.05) }, 0.12, colors.helmetAccent)
		PanelKit.strip(holder, { p(-0.8, 0.4, 0.08), p(-1.3, 0.18, 0.11), p(-1.75, 0.12, 0.05) }, 0.1, colors.helmetAccent)
	end,
	skeletonSkin = function(holder, colors)
		-- Skull, cheek and jaw
		PartKit.blob(holder, p(1.5, 1.4, 1.26), CFrame.new(-0.06, 0.12, 0), colors.helmet)
		PanelKit.panel(holder, { v(0.0, -0.16), v(0.5, -0.1), v(0.52, -0.38), v(0.05, -0.4) }, 0.08, 1.0, colors.helmet)
		PanelKit.panel(holder, { v(-0.06, -0.56), v(0.42, -0.54), v(0.4, -0.7), v(0.06, -0.72) }, 0.08, 0.86, colors.helmetAccent, colors.outline)
		for index = 0, 3 do
			PartKit.block(holder, p(0.04, 0.22, 1.12), CFrame.new(0.1 + index * 0.12, -0.42, 0), colors.outline)
		end
		-- A hollow eye with a light deep inside, and a nose
		PartKit.disc(holder, 0.26, 1.34, p(0.26, 0.1, 0), colors.visor)
		PartKit.disc(holder, 0.09, 1.4, p(0.32, 0.1, 0), colors.visorShine, NEON)
		PartKit.polygon(holder, { v(0.56, 0.0), v(0.68, -0.18), v(0.52, -0.16) }, 0.5, 0.1, colors.visor)
	end,
	robotSkin = function(holder, colors)
		PanelKit.panel(holder, { v(-0.52, 0.52), v(0.46, 0.52), v(0.54, -0.44), v(-0.52, -0.44) }, 0.12, 1.24, colors.helmet, colors.outline)
		PanelKit.panel(holder, { v(0.0, 0.34), v(0.52, 0.34), v(0.54, 0.06), v(0.0, 0.06) }, 0.06, 1.32, colors.visor)
		PartKit.block(holder, p(0.42, 0.12, 1.42), CFrame.new(0.3, 0.2, 0), colors.visorShine, NEON)
		for index = 0, 2 do
			PartKit.block(holder, p(0.06, 0.2, 1.36), CFrame.new(0.2 + index * 0.14, -0.26, 0), colors.visor)
		end
		-- An ear bolt and an antenna
		PartKit.disc(holder, 0.2, 1.4, p(-0.3, 0.06, 0), colors.helmetAccent)
		PartKit.disc(holder, 0.09, 1.46, p(-0.3, 0.06, 0), colors.outline)
		PartKit.rod(holder, 0.05, p(-0.3, 0.6, 0), p(-0.42, 1.08, 0), colors.outline)
		PartKit.ball(holder, 0.14, p(-0.43, 1.14, 0), colors.helmetAccent, NEON)
	end,
	astronautSkin = function(holder, colors)
		PartKit.blob(holder, p(1.78, 1.72, 1.5), CFrame.new(-0.04, 0.06, 0), colors.helmet)
		-- A gold visor in a grey frame, with a glint
		PanelKit.panel(holder, { v(0.02, 0.4), v(0.54, 0.34), v(0.62, -0.18), v(0.1, -0.28) }, 0.18, 1.5, colors.visor, colors.jerseyAccent)
		PartKit.polygon(holder, { v(0.12, 0.42), v(0.3, 0.4), v(0.16, -0.04), v(0.06, 0.02) }, 0.78, 0.04, colors.visorShine)
		PartKit.disc(holder, 0.2, 1.52, p(-0.42, 0.02, 0), colors.helmetAccent)
		PartKit.disc(holder, 0.1, 1.58, p(-0.42, 0.02, 0), colors.jerseyAccent)
		PanelKit.strip(holder, { p(-0.5, -0.72, 0.09), p(0.4, -0.76, 0.09) }, 1.1, colors.jerseyAccent)
	end,
}

local torsos: { [string]: (holder: Instance, colors: Colors, length: number) -> () } = {
	ninjaSkin = function(holder, colors, length)
		PartKit.blob(holder, p(0.72, 0.62, 0.82), CFrame.new(0, 0.02, 0), colors.pants)
		PartKit.blob(holder, p(0.66, 1.0, 0.8), CFrame.new(0, 0.4, 0), colors.jersey)
		PartKit.blob(holder, p(0.76, 0.86, 0.94), CFrame.new(0, length - 0.28, 0), colors.jersey)
		-- A sash, a crossed collar, and a sword on the back
		PartKit.blob(holder, p(0.76, 0.2, 0.88), CFrame.new(0, 0.2, 0), colors.jerseyAccent)
		PartKit.block(holder, p(0.1, 0.62, 0.06), CFrame.new(0.12, length - 0.32, 0.45) * CFrame.Angles(0, 0, -0.5), colors.jerseyAccent)
		PartKit.rod(holder, 0.08, p(-0.34, 0.1, 0.3), p(-0.5, length + 0.2, 0.3), colors.outline)
		PartKit.rod(holder, 0.06, p(-0.5, length + 0.2, 0.3), p(-0.56, length + 0.6, 0.3), colors.jerseyAccent)
	end,
	skeletonSkin = function(holder, colors, length)
		PartKit.blob(holder, p(0.5, 1.2, 0.6), CFrame.new(0, length / 2, 0), colors.jersey)
		PartKit.blob(holder, p(0.64, 0.4, 0.8), CFrame.new(0, 0.02, 0), colors.jerseyAccent)
		PartKit.rod(holder, 0.1, p(-0.12, 0.1, 0), p(-0.06, length + 0.3, 0), colors.jerseyAccent)
		for index = 0, 3 do
			PartKit.blob(holder, p(0.74 - index * 0.06, 0.13, 0.86), CFrame.new(0.04, length - 0.08 - index * 0.21, 0) * CFrame.Angles(0, 0, -0.22), colors.jerseyAccent)
		end
	end,
	robotSkin = function(holder, colors, length)
		PartKit.block(holder, p(0.56, 0.4, 0.7), CFrame.new(0, 0.04, 0), colors.pants)
		PartKit.rod(holder, 0.2, p(0, 0.15, 0), p(0, 0.5, 0), colors.outline)
		PanelKit.panel(holder, { v(-0.3, length + 0.02), v(0.3, length - 0.02), v(0.24, 0.42), v(-0.24, 0.42) }, 0.08, 0.9, colors.jersey, colors.outline)
		PartKit.block(holder, p(0.34, 0.26, 0.96), CFrame.new(0.06, 0.72, 0), colors.visor)
		for index = 0, 1 do
			PartKit.block(holder, p(0.09, 0.09, 1.0), CFrame.new(-0.02 + index * 0.16, 0.74, 0), if index == 0 then colors.visorShine else colors.helmetAccent, NEON)
		end
		PartKit.rod(holder, 0.16, p(0, length - 0.05, 0), p(0.05, length + 0.3, 0), colors.outline)
	end,
	astronautSkin = function(holder, colors, length)
		PartKit.blob(holder, p(0.84, 0.7, 0.92), CFrame.new(0, 0.04, 0), colors.pants)
		PartKit.blob(holder, p(0.88, 1.2, 1.0), CFrame.new(0, 0.55, 0), colors.jersey)
		PartKit.blob(holder, p(0.86, 0.14, 1.0), CFrame.new(0, 0.24, 0), colors.helmetAccent)
		-- The air pack, with a hose round to the chest
		PanelKit.panel(holder, { v(-0.74, length + 0.02), v(-0.42, length + 0.06), v(-0.36, 0.3), v(-0.7, 0.28) }, 0.1, 0.72, colors.jerseyAccent, colors.outline)
		PartKit.block(holder, p(0.12, 0.12, 0.86), CFrame.new(-0.58, 0.86, 0), colors.helmetAccent, NEON)
		PartKit.rod(holder, 0.06, p(-0.4, 0.62, 0.48), p(0.2, 0.72, 0.5), colors.boots)
		PartKit.rod(holder, 0.2, p(0, length - 0.1, 0), p(0.05, length + 0.3, 0), colors.jerseyAccent)
	end,
}

-- The hips are at the origin and the shoulders at (0, length). The rider is
-- small, with a big helmet, like a toy.
function RiderParts.torso(holder: Instance, colors: Colors, length: number, skin: string?)
	local special = if skin then torsos[skin] else nil
	if special then
		special(holder, colors, length)
		return
	end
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
function RiderParts.head(holder: Instance, colors: Colors, skin: string?)
	local special = if skin then heads[skin] else nil
	if special then
		special(holder, colors)
		return
	end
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
