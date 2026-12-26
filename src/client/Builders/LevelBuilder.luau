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
local TURF = 1
local EDGE = 1.45 -- the turf and the dark line under it

local TURBO_WORKS = 4
local LAVA_WORLD = 5
local WATER_WORLD = 3
local SEA_WORLD = 1
local CANYON_WORLD = 2
local CAVE_COLORS = 6 -- in WorldTheme
local WINDOW = 44 -- between the torches in a cave
local POOL_DEPTH = 12 -- from the lower side of a gap to the lava or water in it

-- Of the level being built
local palette = WorldTheme[1]
local world = 1

local STRATA_LENGTH = 14
local STRATA_SHARE = 190 -- and at least this share of a long level, to save parts
local FINISH_Z = -8.6
local crackSpread = 1 -- further apart in a long level, to save parts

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

local FLAT_ENOUGH = 0.1

-- Drops points that make no visible difference, to save parts.
local function simplify(points: { CollisionGeometry.Point }): { CollisionGeometry.Point }
	local kept = { points[1] }
	local from = 1
	for index = 2, #points - 1 do
		local a, b = points[from], points[index + 1]
		for between = from + 1, index do
			local point = points[between]
			local line = a.y + (b.y - a.y) * (point.x - a.x) / (b.x - a.x)
			if math.abs(point.y - line) > FLAT_ENOUGH then
				table.insert(kept, points[index])
				from = index
				break
			end
		end
	end
	table.insert(kept, points[#points])
	return kept
end

-- How each world's cut rock looks. Seams follow the ground above them. In blocks,
-- they are thin, and cracks run between them; otherwise they are thick wavy bands.
type Rock = { seams: { { depth: number, thick: number, dark: number } }, blocks: boolean, wave: number }
local BLOCKS: Rock = {
	seams = { { depth = 5, thick = 0.5, dark = 0.5 }, { depth = 12.5, thick = 0.6, dark = 0.6 } },
	blocks = true,
	wave = 0.5,
}
local BANDS: Rock = {
	seams = { { depth = 4.6, thick = 1.5, dark = 0.28 }, { depth = 10.5, thick = 2.6, dark = 0.42 } },
	blocks = false,
	wave = 1.3,
}
local ROCKS: { Rock } = { BLOCKS, BANDS, BANDS, BLOCKS, BLOCKS }
local sandy = false -- the ground is smooth sand instead of rock

local function buildSeams(folder: Instance, track: Track, chain: Chain, color: Color3)
	-- Clear of the cliffs at either end, which a tilted seam would stick out of
	local first, last = chain.top[1].x + 2.6, chain.top[#chain.top].x - 2.6
	if last - first < STRATA_LENGTH / 2 then
		return
	end
	local rock = ROCKS[world]
	local ends = track.chains[#track.chains].top
	local piece = math.max(STRATA_LENGTH, (ends[#ends].x - track.chains[1].top[1].x) / STRATA_SHARE)
	local pieces = math.max(1, math.floor((last - first) / piece))
	local length = (last - first) / pieces
	for band, seam in rock.seams do
		local depth = seam.depth
		local shade = color:Lerp(if rock.blocks then Theme.UI.outline else palette.stone, seam.dark)
		local a: CollisionGeometry.Point? = nil
		for index = 0, pieces do
			local x = first + index * length
			local _, y = TrackBuilder.surface(track, x)
			local wave = rock.wave * math.sin(x * 0.11 + band * 2)
			local b = { x = x, y = y - depth + wave }
			if a then
				-- Never up through the turf where the ground dips between two ends
				local _, middle = TrackBuilder.surface(track, x - length / 2)
				local most = middle - depth + 2.5
				if (a.y + b.y) / 2 < most then
					slab(folder, a, b, seam.thick, 0, 0.3, FRONT + 0.05, 0.3, shade)
				end
			end
			a = b
		end
	end
end

-- Cracks down the cut face of the rock, which break the space between two seams
-- into rough blocks. In the lava world some of them glow.
local function buildCracks(folder: Instance, track: Track, chain: Chain, color: Color3, random: Random)
	local dark = color:Lerp(Theme.UI.outline, 0.5)
	local pale = color:Lerp(Theme.UI.cream, 0.16)
	local x = chain.top[1].x + random:NextNumber(4, 8)
	local last = chain.top[#chain.top].x
	local row = 0
	while x < last - 4 do
		local _, y = TrackBuilder.surface(track, x)
		local top, height = 1.6, 3.4
		if row == 1 then
			top, height = 5.4, 7
		elseif row == 2 then
			top, height = 13, 8
		end
		local tilt = CFrame.Angles(0, 0, random:NextNumber(-0.09, 0.09))
		local crack = PartKit.block(folder, Vector3.new(0.4, height, 0.3), CFrame.new(x, y - top - height / 2, FRONT) * tilt, dark, PLAIN)
		if world == LAVA_WORLD and random:NextInteger(1, 3) == 1 then
			crack.Color = palette.extras.lavaGlow
			crack.Material = Enum.Material.Neon
		elseif row > 0 then
			-- Light catches the edge of the block beside it
			PartKit.block(folder, Vector3.new(random:NextNumber(1.6, 3), random:NextNumber(1.6, 3.4), 0.3), CFrame.new(x + 2.4, y - top - 2.4, FRONT - 0.05) * tilt, pale, PLAIN)
		end
		row = (row + 1) % 3
		x += random:NextNumber(3.4, 6.4) * crackSpread
	end
end

-- Marks that the wind leaves in sand: short curved strokes, pale and dark
local function buildSwirls(folder: Instance, track: Track, chain: Chain, color: Color3, random: Random)
	local pale, dark = color:Lerp(palette.turfHighlight, 0.42), color:Lerp(palette.stone, 0.45)
	local x = chain.top[1].x + random:NextNumber(3, 6)
	local last = chain.top[#chain.top].x
	local count = 0
	while x < last - 7 do
		local _, y = TrackBuilder.surface(track, x)
		local _, ahead = TrackBuilder.surface(track, x + 5)
		count += 1
		local size = random:NextNumber(2.4, 4.2)
		local depth = ({ 4, 12, 7.5, 18 })[count % 4 + 1] + random:NextNumber(0, 2)
		local place = Vector2.new(x, math.min(y, ahead) - depth - size * 0.5)
		local turn = random:NextNumber(0.1, 0.45)
		for piece = 0, 2 do
			local angle = turn + piece * 0.32
			local out = Vector2.new(math.cos(angle), math.sin(angle)) * size
			PartKit.block(
				folder,
				Vector3.new(size * 1.08, 0.55 - piece * 0.14, 0.3),
				CFrame.new(place.X + out.X / 2, place.Y + out.Y / 2, FRONT) * CFrame.Angles(0, 0, angle),
				if count % 3 == 0 then dark else pale,
				PLAIN
			)
			place += out
		end
		x += random:NextNumber(7, 12) * crackSpread
	end
end

local function buildGround(folder: Instance, track: Track, chain: Chain, random: Random)
	local top = simplify(chain.top)
	local ice = chain.style == "ice"
	local extras = palette.extras
	local turf = if ice then extras.ice or palette.turfShadow else palette.turf
	local highlight = if ice then extras.iceHighlight or palette.turfHighlight else palette.turfHighlight
	local edge = turf:Lerp(Theme.UI.outline, if world <= CANYON_WORLD then 0.5 else 0.72)
	local earthColor = if ice then extras.iceShadow or palette.earth else palette.earth
	for index = 2, #top do
		local a, b = top[index - 1], top[index]
		slab(folder, a, b, TURF, 0, 0.15, MIDDLE + 0.2, DEPTH + 0.5, turf)
		slab(folder, a, b, EDGE, -0.05, 0.1, MIDDLE + 0.1, DEPTH + 0.3, edge)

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

	-- The trim goes on down the cliff at either end
	if world <= CANYON_WORLD and not ice then
		for _, corner in { { at = top[1], side = 1 }, { at = top[#top], side = -1 } } do
			local height = corner.at.y - 0.6 - track.bottom
			PartKit.block(folder, Vector3.new(0.7, height, 0.4), CFrame.new(corner.at.x + corner.side * 0.35, track.bottom + height / 2, FRONT), turf, PLAIN)
			PartKit.block(folder, Vector3.new(0.3, height, 0.4), CFrame.new(corner.at.x + corner.side * 0.85, track.bottom + height / 2, FRONT), edge, PLAIN)
		end
	end

	if sandy and not ice then
		buildSwirls(folder, track, chain, earthColor, random)
		return
	end
	if not ice and world ~= TURBO_WORKS then
		buildSeams(folder, track, chain, earthColor)
		if ROCKS[world].blocks then
			buildCracks(folder, track, chain, earthColor, random)
			return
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
			PartKit.blob(folder, Vector3.new(width, width * random:NextNumber(0.4, 0.65), 0.6), place, palette.stone, PLAIN)
		end
		x += random:NextNumber(6, 13) * (if world == TURBO_WORKS then 1.8 else 1)
	end
end

-- Thin legs that all lean the same way
local function buildStilts(folder: Instance, track: Track, chain: Chain, thickness: number)
	local first, last = chain.top[1].x, chain.top[#chain.top].x
	local count = math.max(1, math.floor((last - first) / 24))
	for index = 0, count do
		local x = first + 2 + (last - first - 4) * index / count
		local _, y = TrackBuilder.surface(track, x)
		for _, z in { FRONT - 2.6, BACK + 4 } do
			local top = Vector3.new(x, y - thickness, z)
			local foot = Vector3.new(x + (y - track.bottom) * 0.3, track.bottom, z)
			PartKit.rod(folder, 0.55, top, foot, if z > 0 then palette.wood else palette.woodDark)
		end
	end
end

-- Stone huts whose flat roofs are what the bike rides on, standing over the water
local HUT_WIDTH = 30
local HUT_HEIGHT = 15
local function buildHuts(folder: Instance, track: Track, chain: Chain, thickness: number)
	local first, last = chain.top[1].x, chain.top[#chain.top].x
	local wall, cobble = palette.extras.wall, palette.extras.cobble
	local count = math.max(1, math.floor((last - first) / (HUT_WIDTH + 6)))
	local spacing = (last - first) / count
	local random = Random.new(math.floor(first))
	for index = 0, count - 1 do
		local middle = first + spacing * (index + 0.5)
		local half = math.min(HUT_WIDTH, spacing - 5) / 2
		local _, left = TrackBuilder.surface(track, middle - half)
		local _, right = TrackBuilder.surface(track, middle + half)
		if math.abs(left - right) > 3 then
			continue -- under a ramp
		end
		local top = math.min(left, right) - thickness
		local z, deep = -2, 5
		local function stones(x: number, y: number, width: number, height: number)
			PartKit.block(folder, Vector3.new(width, height, deep), CFrame.new(x, y, z), wall)
		end
		-- Two windows and a door, left open to what is behind
		local window, sill = 4.4, top - 9
		stones(middle, top - 1.2, half * 2, 2.4)
		for _, side in { -1, 1 } do
			stones(middle + side * (half - 1.8), top - HUT_HEIGHT / 2, 3.6, HUT_HEIGHT)
			local inner, outer = 2.6, half - 3.6 - window
			stones(middle + side * (inner + outer) / 2, top - HUT_HEIGHT / 2, outer - inner, HUT_HEIGHT)
			stones(middle + side * (half - 3.6 - window / 2), (sill + top - HUT_HEIGHT) / 2, window, sill - top + HUT_HEIGHT)
			-- Eaves
			PartKit.block(folder, Vector3.new(4.5, 0.8, deep + 2), CFrame.new(middle + side * (half + 0.8), top - 1, z) * CFrame.Angles(0, 0, -side * 0.45), palette.wood)
		end
		stones(middle, top - 4, 5.4, 4)
		for _, side in { -1, 1 } do
			for row = 0, 2 do
				for _, across in { half - 1.8, 4.7 } do
					local size = random:NextNumber(3, 4)
					PartKit.blob(folder, Vector3.new(size, size * random:NextNumber(0.9, 1.3), 0.4), CFrame.new(middle + side * across + random:NextNumber(-0.4, 0.4), top - 3.2 - row * 4.3, z + deep / 2) * CFrame.Angles(0, 0, random:NextNumber(-0.5, 0.5)), cobble, PLAIN)
				end
			end
		end
		-- The floor it stands on, and its legs
		local base = top - HUT_HEIGHT
		PartKit.block(folder, Vector3.new(half * 2 + 5, 1.5, deep + 4), CFrame.new(middle, base - 0.75, z), palette.wood)
		PartKit.block(folder, Vector3.new(half * 2 + 5.4, 0.4, deep + 4.4), CFrame.new(middle, base - 1.6, z), palette.woodDark)
		for leg = -1, 1 do
			local height = base - 1.5 - track.bottom
			PartKit.block(folder, Vector3.new(0.7, height, 0.7), CFrame.new(middle + leg * (half - 1), base - 1.5 - height / 2, z + 1.5), palette.woodDark)
		end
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
	for x = first.x + 3, last.x - 1, 3 do
		local _, y = TrackBuilder.surface(track, x)
		PartKit.block(
			folder,
			Vector3.new(0.14, 0.52, DEPTH - 2.96),
			CFrame.new(x, y - 0.24, MIDDLE + 0.2),
			palette.woodDark,
			PLAIN
		)
	end
	if world == SEA_WORLD and last.x - first.x > 24 then
		buildHuts(folder, track, chain, thickness)
		return
	elseif world == CANYON_WORLD then
		buildStilts(folder, track, chain, thickness)
		return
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

-- Planks on chains, sagging from one cliff to the next
local function buildHanging(folder: Instance, chain: Chain)
	local top = chain.top
	for index = 2, #top do
		local a, b = top[index - 1], top[index]
		slab(folder, a, b, 0.9, 0, -0.35, MIDDLE + 0.2, DEPTH - 4, if index % 2 == 0 then palette.wood else palette.wood:Lerp(palette.woodDark, 0.25))
		slab(folder, a, b, 0.35, -0.35, 0.2, FRONT - 1.6, 0.4, palette.woodDark)
		-- A rope to hold on to, at the back
		slab(folder, { x = a.x, y = a.y + 3.4 }, { x = b.x, y = b.y + 3.4 }, 0.25, 0, 0.1, BACK + 3, 0.25, palette.woodDark)
		if index % 3 == 0 then
			PartKit.block(folder, Vector3.new(0.3, 3.4, 0.3), CFrame.new(a.x, a.y + 1.6, BACK + 3), palette.woodDark, PLAIN)
		end
	end
	-- Chains that tie each end to the rock
	for _, tie in { { at = top[1], to = top[3], side = 1 }, { at = top[#top], to = top[#top - 2], side = -1 } } do
		local from = Vector3.new(tie.to.x, tie.to.y - 0.6, FRONT - 1)
		local anchor = Vector3.new(tie.at.x, tie.at.y - 8, FRONT - 1)
		local links = 6
		for index = 0, links - 1 do
			local a, b = from:Lerp(anchor, index / links), from:Lerp(anchor, (index + 0.8) / links)
			PartKit.rod(folder, if index % 2 == 0 then 0.3 else 0.2, a, b, Theme.UI.muted, PLAIN)
		end
		PartKit.block(folder, Vector3.new(1.3, 4.2, DEPTH - 3), CFrame.new(tie.at.x - tie.side * 0.4, tie.at.y + 1.5, BACK + 8), palette.woodDark)
	end
end

local function flame(folder: Instance, place: Vector3)
	PartKit.block(folder, Vector3.new(0.7, 3, 0.7), CFrame.new(place - Vector3.new(0, 1.8, 0)), palette.woodDark, PLAIN)
	for index, size in { 1.9, 1.1 } do
		local part = PartKit.triangle(
			folder,
			Vector2.new(place.X - size / 2, place.Y - 0.4),
			Vector2.new(place.X + size / 2, place.Y - 0.4),
			Vector2.new(place.X, place.Y + size * 1.5),
			place.Z + index * 0.3,
			0.6,
			if index == 1 then Theme.UI.orange else Theme.UI.yellow,
			PLAIN
		)
		for _, piece in part do
			piece.Material = Enum.Material.Neon
		end
	end
end

-- The dark wall behind a cave, with torches on it and ragged holes to the sky
local function buildCaveWall(folder: Instance, track: Track, from: number, to: number, bottom: number, top: number, color: Color3)
	local z = BACK - 1
	local line = color:Lerp(Color3.new(), 0.45)
	local function wall(left: number, right: number, low: number, high: number)
		PartKit.block(folder, Vector3.new(right - left, high - low, 1), CFrame.new((left + right) / 2, (low + high) / 2, z), color, PLAIN)
	end
	local count = math.max(1, math.floor((to - from) / WINDOW + 0.5))
	local width = (to - from) / count
	local ground = track.start.y
	for index = 0, count - 1 do
		local left = from + index * width
		local right, middle = left + width, left + width / 2
		local chain, y = TrackBuilder.surface(track, middle)
		ground = if chain then y else ground
		local open = index % 2 == 1 or count == 1
		if open then
			-- An uneven hole: a gap in the wall, with its corners filled in
			local l, r = left + 3, right - 4
			local low, high = ground + 7, ground + 31
			wall(left, l, bottom, top)
			wall(r, right, bottom, top)
			wall(l, r, bottom, low)
			if top > high then
				wall(l, r, high, top)
			end
			for _, corner in {
				{ x = l, y = low, across = 13, up = 9 },
				{ x = r, y = low, across = -9, up = 12 },
				{ x = l, y = high, across = 8, up = -11 },
				{ x = r, y = high, across = -14, up = -7 },
			} do
				local at = Vector2.new(corner.x, corner.y)
				PartKit.triangle(folder, at, at + Vector2.new(corner.across, 0), at + Vector2.new(0, corner.up), z, 1, color, PLAIN)
			end
		else
			wall(left, right, bottom, top)
			if chain then
				flame(folder, Vector3.new(middle, y + 13, BACK + 0.6))
			end
			for row = 0, 2 do
				PartKit.block(folder, Vector3.new(width, 1, 0.3), CFrame.new(middle, ground + 5 + row * 10, z + 0.55), line, PLAIN)
				PartKit.block(folder, Vector3.new(0.5, 7, 0.3), CFrame.new(left + width * (0.2 + row * 0.28), ground + 10 + row * 10, z + 0.55), line, PLAIN)
			end
		end
	end
end

-- The rock over a cave, and the dark wall behind it
local function buildRoof(folder: Instance, track: Track, roof: TrackBuilder.Roof)
	local HEIGHT = 58
	local points = roof.points
	local shade = palette.earth:Lerp(Color3.fromHex("#1C1209"), 0.88)
	for index = 2, #points do
		local a, b = points[index - 1], points[index]
		local high = math.max(a.y, b.y)
		PartKit.block(folder, Vector3.new(b.x - a.x + 0.05, HEIGHT, DEPTH), CFrame.new((a.x + b.x) / 2, high + HEIGHT / 2, MIDDLE), palette.earth)
		if math.abs(a.y - b.y) > 0.2 then
			local corner = if a.y < b.y then a else b
			PartKit.triangle(folder, Vector2.new(a.x, high), Vector2.new(b.x, high), Vector2.new(corner.x, corner.y), MIDDLE, DEPTH, palette.earth)
		end
		slab(folder, a, b, 1, 0.5, 0.3, MIDDLE + 0.3, DEPTH + 0.5, palette.turf)
		slab(folder, a, b, 0.4, 0.95, 0.3, MIDDLE + 0.32, DEPTH + 0.5, palette.turf:Lerp(Theme.UI.outline, 0.5))
		-- Courses of carved blocks, with cracks between them
		for row, up in { 9, 20 } do
			slab(folder, { x = a.x, y = a.y + up }, { x = b.x, y = b.y + up }, 1, 0, 0.3, FRONT + 0.05, 0.3, palette.stone)
			if index % 2 == row % 2 then
				PartKit.block(folder, Vector3.new(0.45, 7.5, 0.3), CFrame.new(a.x, a.y + up - 5, FRONT), palette.stone, PLAIN)
			end
		end
	end

	local first, last = points[1], points[#points]
	local high = -math.huge
	for _, point in points do
		high = math.max(high, point.y)
	end
	local bottom = track.bottom
	local width, middle = last.x - first.x - 6, (first.x + last.x) / 2
	buildCaveWall(folder, track, middle - width / 2, middle + width / 2, bottom, high + 6, shade)
	-- Pale rock round both mouths
	for _, edge in { first.x + 4, last.x - 4 } do
		for index, across in { 7, 4 } do
			PartKit.block(folder, Vector3.new(across, high - bottom + 6, 0.5), CFrame.new(edge, (high + bottom) / 2 + 3, BACK - 0.6 + index * 0.4), shade:Lerp(palette.earth, 0.12 + 0.1 * index), PLAIN)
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

-- Fills the gaps between solid ground with lava, or with water.
local function buildPools(folder: Instance, track: Track)
	local ends: CollisionGeometry.Point? = nil
	local low = math.huge
	local extras = palette.extras
	local color = extras.lava or extras.ice or extras.oceanDark -- each world has one of them
	local crust = extras.lavaYellow or extras.iceHighlight or extras.oceanLight
	for _, chain in track.chains do
		local first, last = chain.top[1], chain.top[#chain.top]
		if chain.style == "wood" or chain.style == "belt" or chain.style == "hanging" then
			for _, point in chain.top do
				low = math.min(low, point.y)
			end
			continue
		end
		if ends and first.x - ends.x > 5 then
			local top = math.min(low, ends.y, first.y) - POOL_DEPTH
			local width, middle = first.x - ends.x, (first.x + ends.x) / 2
			-- Lava and ice show their top; water is flat, with a pale line along the waves
			local flat = extras.lava == nil and extras.ice == nil
			local depth = if flat then 1 else DEPTH
			local z = if flat then FRONT - 0.6 else MIDDLE
			local pool = PartKit.block(folder, Vector3.new(width, 40, depth), CFrame.new(middle, top - 20, z - 0.1), color, PLAIN)
			local shine = PartKit.block(folder, Vector3.new(width, if flat then 0.35 else 0.8, depth), CFrame.new(middle, top - 0.3, z), crust, PLAIN)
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
		local color = if index % 4 < 2 then palette.wood else palette.wood:Lerp(palette.woodDark, 0.35)
		PartKit.block(folder, Vector3.new(length, 1.1, front - back), cframe, color)
		PartKit.block(
			folder,
			Vector3.new(length, 0.35, front - back + 0.2),
			cframe * CFrame.new(0, -0.7, 0),
			palette.woodDark,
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

-- A traffic light that turns green
local function buildCheckpoint(folder: Instance, marker: Marker): Checkpoint
	local colors = Theme.Checkpoint
	local base = Vector3.new(marker.x, marker.y, -3)
	PartKit.rod(folder, 0.3, base, base + Vector3.new(0, 8, 0), colors.pole)
	PartKit.block(folder, Vector3.new(3, 5.4, 1.4), CFrame.new(base + Vector3.new(0, 10, 0)), colors.box)
	PartKit.block(folder, Vector3.new(3.6, 0.5, 2), CFrame.new(base + Vector3.new(0, 12.8, 0)), colors.pole)
	local stop = PartKit.disc(folder, 1, 0.4, base + Vector3.new(0, 11.3, 0.8), colors.stop)
	local go = PartKit.disc(folder, 1, 0.4, base + Vector3.new(0, 8.8, 0.8), colors.off)
	PartKit.block(folder, Vector3.new(2, 0.5, 2), CFrame.new(base), colors.pole)

	return {
		marker = marker,
		setActive = function(active: boolean)
			stop.Color = if active then colors.off else colors.stop
			stop.Material = if active then Enum.Material.SmoothPlastic else Enum.Material.Neon
			go.Color = if active then colors.glow else colors.off
			go.Material = if active then Enum.Material.Neon else Enum.Material.SmoothPlastic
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
	-- The whole view past the line is chequered
	local size, columns, rows = 6, 10, 11
	local width, height = size * columns, size * rows
	local veil: PartKit.Options = { shadow = false, transparency = 0.25 }
	PartKit.block(folder, Vector3.new(width, height, 0.2), CFrame.new(marker.x + width / 2, marker.y + height / 2, FINISH_Z), Theme.UI.cream, veil)
	for column = 0, columns - 1 do
		for row = 0, rows - 1 do
			if (column + row) % 2 == 0 then
				PartKit.block(
					folder,
					Vector3.new(size, size, 0.3),
					CFrame.new(marker.x + (column + 0.5) * size, marker.y + (row + 0.5) * size, FINISH_Z + 0.3),
					Theme.UI.navy,
					veil
				)
			end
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
	local cave = world == SEA_WORLD and #track.roofs > 0
	sandy = world == SEA_WORLD and not cave
	palette = WorldTheme[if cave then CAVE_COLORS else world]
	local folder = Instance.new("Folder")
	folder.Name = "Level"
	-- The same seed every time, so that a level always looks the same.
	local random = Random.new(7)
	local ends = track.chains[#track.chains].top
	crackSpread = math.max(1, (ends[#ends].x - track.start.x) / 2600)

	for _, chain in track.chains do
		if chain.style == "wood" then
			buildBoardwalk(folder, track, chain)
		elseif chain.style == "hanging" then
			buildHanging(folder, chain)
		elseif chain.style == "belt" then
			buildBelt(folder, chain)
		else
			buildGround(folder, track, chain, random)
		end
	end
	for _, loop in track.loops do
		buildLoop(folder, loop)
	end
	for _, roof in track.roofs do
		buildRoof(folder, track, roof)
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
	if world == LAVA_WORLD or world == WATER_WORLD or world == SEA_WORLD or world == CANYON_WORLD then
		buildPools(folder, track)
	end
	DecorationBuilder.build(folder, track, world, random)

	folder.Parent = parent
	return { folder = folder, checkpoints = checkpoints }
end

return LevelBuilder
