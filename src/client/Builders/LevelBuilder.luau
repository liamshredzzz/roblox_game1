--!strict
-- Turns a track into something to look at: ground, boardwalks, ice, belts, loops,
-- flags and signs. Plants and props are in DecorationBuilder. What the bike collides with comes from
-- the same data, in shared/Levels/TrackBuilder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CollisionGeometry = require(ReplicatedStorage.Shared.Physics.CollisionGeometry)
local DecorationBuilder = require(script.Parent.DecorationBuilder)
local PartKit = require(script.Parent.PartKit)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local TrackBuilder = require(ReplicatedStorage.Shared.Levels.TrackBuilder)
local WorldTheme = require(ReplicatedStorage.Shared.Config.WorldTheme)

type Track = TrackBuilder.Track
type Chain = TrackBuilder.Chain
type Marker = TrackBuilder.Marker

-- The track is a strip that reaches further back than forward, so that it never
-- hides the wheels.
local FRONT = 2.2
local BACK = -15
local MIDDLE = (FRONT + BACK) / 2
local DEPTH = FRONT - BACK
local TURF = 1.5

local TURBO_WORKS = 4
local LAVA_WORLD = 5
local WATER_WORLD = 3
local POOL_DEPTH = 12 -- from the lower side of a gap to the lava or water in it

-- Of the level being built
local palette = WorldTheme[1]
local world = 1

local PLAIN: PartKit.Options = { shadow = false }

export type Checkpoint = {
	marker: Marker,
	setActive: (active: boolean) -> (),
}

export type Level = {
	folder: Folder,
	checkpoints: { Checkpoint },
}

local LevelBuilder = {}

-- A slab whose top face runs exactly from a to b.
local function slab(
	parent: Instance,
	a: CollisionGeometry.Point,
	b: CollisionGeometry.Point,
	thickness: number,
	raise: number,
	extend: number,
	z: number,
	depth: number,
	color: Color3
)
	local dx, dy = b.x - a.x, b.y - a.y
	local length = math.sqrt(dx * dx + dy * dy)
	PartKit.block(
		parent,
		Vector3.new(length + extend, thickness, depth),
		CFrame.new((a.x + b.x) / 2, (a.y + b.y) / 2, z)
			* CFrame.Angles(0, 0, math.atan2(dy, dx))
			* CFrame.new(0, raise - thickness / 2, 0),
		color
	)
end

-- Drops points that make no visible difference, to save parts.
local function simplify(points: { CollisionGeometry.Point }): { CollisionGeometry.Point }
	local kept = { points[1] }
	local from = 1
	for index = 2, #points - 1 do
		local a, b = points[from], points[index + 1]
		for between = from + 1, index do
			local point = points[between]
			local line = a.y + (b.y - a.y) * (point.x - a.x) / (b.x - a.x)
			if math.abs(point.y - line) > 0.05 then
				table.insert(kept, points[index])
				from = index
				break
			end
		end
	end
	table.insert(kept, points[#points])
	return kept
end

local function buildGround(folder: Instance, track: Track, chain: Chain, random: Random)
	local top = simplify(chain.top)
	local ice = chain.style == "ice"
	local extras = palette.extras
	local turf = if ice then extras.ice or palette.turfShadow else palette.turf
	local highlight = if ice then extras.iceHighlight or palette.turfHighlight else palette.turfHighlight
	local earthColor = if ice then extras.iceShadow or palette.earth else palette.earth
	for index = 2, #top do
		local a, b = top[index - 1], top[index]
		slab(folder, a, b, TURF, 0, 0.15, MIDDLE + 0.2, DEPTH + 0.4, turf)
		slab(folder, a, b, 0.42, 0.02, 0.1, MIDDLE + 0.35, DEPTH + 0.5, highlight)

		-- Earth below. The turf hides small steps; long slopes need a wedge.
		local low, high = math.min(a.y, b.y), math.max(a.y, b.y)
		local earth = low - 0.4
		PartKit.block(
			folder,
			Vector3.new(b.x - a.x, earth - track.bottom, DEPTH),
			CFrame.new((a.x + b.x) / 2, (earth + track.bottom) / 2, MIDDLE),
			earthColor
		)
		if high - low > 1 then
			local corner = if a.y < b.y then b else a
			PartKit.triangle(
				folder,
				Vector2.new(a.x, earth),
				Vector2.new(b.x, earth),
				Vector2.new(corner.x, high - 0.4),
				MIDDLE,
				DEPTH,
				earthColor
			)
		end
	end

	-- Something in the cut face of the earth: stones, shine in ice, plates of metal
	local x = chain.top[1].x + random:NextNumber(3, 9)
	local last = chain.top[#chain.top].x
	while x < last - 4 do
		local _, y = TrackBuilder.surface(track, x)
		local width = random:NextNumber(1.8, 4.5)
		local place = CFrame.new(x, y - random:NextNumber(4.5, 17), FRONT)
		if ice then
			PartKit.block(folder, Vector3.new(0.7, width * 2, 0.3), place * CFrame.Angles(0, 0, -0.6), highlight, PLAIN)
		elseif world == TURBO_WORKS then
			PartKit.block(folder, Vector3.new(width * 2, width * 1.5, 0.3), place, palette.stone, PLAIN)
			PartKit.block(folder, Vector3.new(width * 2 - 0.8, 0.4, 0.4), place, palette.wood, PLAIN)
		else
			local blob = PartKit.blob(folder, Vector3.new(width, width * random:NextNumber(0.4, 0.65), 0.6), place, palette.stone, PLAIN)
			if world == LAVA_WORLD and random:NextInteger(1, 3) == 1 then
				blob.Color = extras.lavaGlow
				blob.Material = Enum.Material.Neon
			end
		end
		x += random:NextNumber(6, 13) * (if world == TURBO_WORKS then 1.8 else 1)
	end
end

local function buildBoardwalk(folder: Instance, track: Track, chain: Chain)
	local thickness = chain.thickness or 1.4
	for index = 2, #chain.top do
		local a, b = chain.top[index - 1], chain.top[index]
		slab(folder, a, b, 0.5, 0, 0.1, MIDDLE + 0.2, DEPTH - 3, palette.wood)
		slab(folder, a, b, thickness - 0.5, -0.5, 0.05, MIDDLE, DEPTH - 3.6, palette.woodDark)
	end

	local first, last = chain.top[1], chain.top[#chain.top]
	if last.x - first.x < 6 then
		return
	end
	-- Gaps between the planks
	for x = first.x + 2, last.x - 1, 2 do
		local _, y = TrackBuilder.surface(track, x)
		PartKit.block(
			folder,
			Vector3.new(0.14, 0.52, DEPTH - 2.96),
			CFrame.new(x, y - 0.24, MIDDLE + 0.2),
			palette.woodDark,
			PLAIN
		)
	end
	for _, x in { first.x + 1.5, last.x - 1.5 } do
		local _, y = TrackBuilder.surface(track, x)
		for _, z in { FRONT - 2.6, BACK + 3 } do
			local height = y - thickness - track.bottom
			PartKit.block(folder, Vector3.new(1.1, height, 1.1), CFrame.new(x, y - thickness - height / 2, z), palette.woodDark)
			PartKit.block(folder, Vector3.new(1.5, 0.5, 1.5), CFrame.new(x, y - thickness - 0.25, z), palette.wood)
		end
	end
end

-- A conveyor's bed and rollers. The arrows on it move, so ObstacleBuilder has them.
local function buildBelt(folder: Instance, chain: Chain)
	local rubber = palette.extras.rubber or palette.woodDark
	for index = 2, #chain.top do
		local a, b = chain.top[index - 1], chain.top[index]
		slab(folder, a, b, 0.5, 0, 0.1, MIDDLE + 0.2, DEPTH - 3, rubber)
		slab(folder, a, b, 1.3, -0.5, 0.05, MIDDLE, DEPTH - 3.6, palette.woodDark)
		slab(folder, a, b, 0.4, -1.75, 0.1, MIDDLE + 0.2, DEPTH - 3, rubber)
		for along = 0, math.floor((b.x - a.x) / 6) do
			local x = a.x + 1.2 + along * 6
			if x < b.x - 0.8 then
				local y = a.y + (b.y - a.y) * (x - a.x) / (b.x - a.x)
				PartKit.disc(folder, 0.75, 0.3, Vector3.new(x, y - 1.15, FRONT - 1.4), palette.wood, PLAIN)
			end
		end
	end
end

-- Fills the gaps between solid ground with lava, or with icy water.
local function buildPools(folder: Instance, track: Track)
	local ends: CollisionGeometry.Point? = nil
	local low = math.huge
	local color = if world == LAVA_WORLD then palette.extras.lava else palette.extras.ice
	local crust = if world == LAVA_WORLD then palette.extras.lavaYellow else palette.extras.iceHighlight
	for _, chain in track.chains do
		local first, last = chain.top[1], chain.top[#chain.top]
		if chain.style == "wood" or chain.style == "belt" then
			low = math.min(low, first.y, last.y)
			continue
		end
		if ends and first.x - ends.x > 5 then
			local top = math.min(low, ends.y, first.y) - POOL_DEPTH
			local width, middle = first.x - ends.x, (first.x + ends.x) / 2
			local pool = PartKit.block(folder, Vector3.new(width, 40, DEPTH), CFrame.new(middle, top - 20, MIDDLE - 0.1), color, PLAIN)
			local shine = PartKit.block(folder, Vector3.new(width, 0.8, DEPTH), CFrame.new(middle, top - 0.3, MIDDLE), crust, PLAIN)
			if world == LAVA_WORLD then
				pool.Material = Enum.Material.Neon
				shine.Material = Enum.Material.Neon
			end
		end
		ends = last
		low = math.huge
	end
end

local function buildLoop(folder: Instance, loop: CollisionGeometry.Loop)
	local pieces = 40
	local rim = loop.radius + 0.55
	local length = 2 * math.pi * rim / pieces * 1.06
	for index = 0, pieces - 1 do
		local turn = 2 * math.pi * (index + 0.5) / pieces
		-- The lower quarters sit behind the bike, which rides past in front of them.
		local front = if math.cos(turn) > 0.1 then -0.9 else 1.3
		local back = -7
		local cframe = CFrame.new(loop.x, loop.y, (front + back) / 2) * CFrame.Angles(0, 0, turn) * CFrame.new(0, -rim, 0)
		local color = if index % 4 < 2 then Theme.UI.orange else Theme.UI.cream
		PartKit.block(folder, Vector3.new(length, 1.1, front - back), cframe, color)
		PartKit.block(
			folder,
			Vector3.new(length, 0.35, front - back + 0.2),
			cframe * CFrame.new(0, -0.7, 0),
			Theme.UI.outline,
			PLAIN
		)
	end
	for _, side in { -1, 1 } do
		local x = loop.x + side * (loop.radius + 2.6)
		local height = loop.radius * 1.5
		PartKit.block(folder, Vector3.new(1.2, height, 1.2), CFrame.new(x, loop.y - loop.radius + height / 2, -5.5), palette.woodDark)
		PartKit.block(folder, Vector3.new(4, 0.9, 1), CFrame.new(x - side * 1.4, loop.y, -5.5), palette.woodDark)
	end
end

local function buildCheckpoint(folder: Instance, marker: Marker): Checkpoint
	local colors = Theme.Checkpoint
	local base = Vector3.new(marker.x, marker.y, -3)
	PartKit.rod(folder, 0.28, base, base + Vector3.new(0, 9, 0), colors.pole)
	local knob = PartKit.ball(folder, 0.5, base + Vector3.new(0, 9.2, 0), colors.inactive)
	local flag = PartKit.triangle(
		folder,
		Vector2.new(marker.x + 0.2, marker.y + 8.8),
		Vector2.new(marker.x + 0.2, marker.y + 5.4),
		Vector2.new(marker.x + 5, marker.y + 7.1),
		-3,
		0.3,
		colors.inactive
	)
	PartKit.block(folder, Vector3.new(2, 0.5, 2), CFrame.new(base), colors.pole)

	return {
		marker = marker,
		setActive = function(active: boolean)
			for _, part in flag do
				part.Color = if active then colors.active else colors.inactive
			end
			knob.Color = if active then colors.glow else colors.inactive
			knob.Material = if active then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end,
	}
end

local function writeOn(part: BasePart, text: string, color: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back -- the side that faces +Z, where the camera is
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.92, 0.8)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Font = Theme.Font.heavy
	label.TextScaled = true
	label.TextColor3 = color
	label.Text = text
	label.Parent = gui
	gui.Parent = part
end

local function buildSign(folder: Instance, sign: TrackBuilder.Sign)
	local z = -7
	local width = 4 + #sign.text * 0.75
	for _, side in { -1, 1 } do
		PartKit.block(
			folder,
			Vector3.new(0.6, 7, 0.6),
			CFrame.new(sign.x + side * width * 0.36, sign.y + 3.5, z - 0.5),
			palette.woodDark
		)
	end
	PartKit.block(folder, Vector3.new(width + 0.6, 3.6, 0.5), CFrame.new(sign.x, sign.y + 7.2, z - 0.1), palette.woodDark)
	-- The last two worlds' pale metal and stone would hide the letters.
	local color = if world >= TURBO_WORKS then Theme.UI.slate else palette.wood
	local board = PartKit.block(folder, Vector3.new(width, 3, 0.6), CFrame.new(sign.x, sign.y + 7.2, z), color)
	writeOn(board, sign.text, Theme.UI.cream)
end

local function buildFinish(folder: Instance, marker: Marker)
	local z = -3
	for _, side in { -1, 1 } do
		local base = Vector3.new(marker.x, marker.y, z + side * 4)
		PartKit.rod(folder, 0.45, base, base + Vector3.new(0, 14, 0), Theme.UI.orange)
		PartKit.ball(folder, 0.8, base + Vector3.new(0, 14.3, 0), Theme.UI.yellow)
	end
	-- A chequered flag hung across the view
	local size = 1.3
	for column = 0, 7 do
		for row = 0, 3 do
			local dark = (column + row) % 2 == 0
			PartKit.block(
				folder,
				Vector3.new(size, size, 0.3),
				CFrame.new(marker.x + 1 + column * size, marker.y + 13 - row * size, z + 3.9),
				if dark then Theme.UI.navy else Theme.UI.cream,
				PLAIN
			)
		end
	end
	local banner = PartKit.block(
		folder,
		Vector3.new(11.6, 2.2, 0.5),
		CFrame.new(marker.x + 5.5, marker.y + 7, z + 3.9),
		Theme.UI.orange
	)
	writeOn(banner, "FINISH", Theme.UI.cream)
end

function LevelBuilder.build(track: Track, parent: Instance, worldNumber: number): Level
	world = worldNumber
	palette = WorldTheme[world]
	local folder = Instance.new("Folder")
	folder.Name = "Level"
	-- The same seed every time, so that a level always looks the same.
	local random = Random.new(7)

	for _, chain in track.chains do
		if chain.style == "wood" then
			buildBoardwalk(folder, track, chain)
		elseif chain.style == "belt" then
			buildBelt(folder, chain)
		else
			buildGround(folder, track, chain, random)
		end
	end
	for _, loop in track.loops do
		buildLoop(folder, loop)
	end
	for _, sign in track.signs do
		buildSign(folder, sign)
	end
	local checkpoints: { Checkpoint } = {}
	for _, marker in track.checkpoints do
		table.insert(checkpoints, buildCheckpoint(folder, marker))
	end
	if track.finish then
		buildFinish(folder, track.finish)
	end
	if world == LAVA_WORLD or world == WATER_WORLD then
		buildPools(folder, track)
	end
	DecorationBuilder.build(folder, track, world, random)

	folder.Parent = parent
	return { folder = folder, checkpoints = checkpoints }
end

return LevelBuilder
