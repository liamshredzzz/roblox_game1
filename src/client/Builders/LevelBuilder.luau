--!strict
-- Turns a track into something to look at: ground, boardwalks, loops, flags,
-- signs and the plants beside the track. What the bike collides with comes from
-- the same data, in shared/Levels/TrackBuilder.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CollisionGeometry = require(ReplicatedStorage.Shared.Physics.CollisionGeometry)
local PartKit = require(script.Parent.PartKit)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local TrackBuilder = require(ReplicatedStorage.Shared.Levels.TrackBuilder)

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

local palette = Theme.World.SunshineShores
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
	for index = 2, #top do
		local a, b = top[index - 1], top[index]
		slab(folder, a, b, TURF, 0, 0.15, MIDDLE + 0.2, DEPTH + 0.4, palette.grass)
		slab(folder, a, b, 0.42, 0.02, 0.1, MIDDLE + 0.35, DEPTH + 0.5, palette.grassHighlight)

		-- Earth below. The turf hides small steps; long slopes need a wedge.
		local low, high = math.min(a.y, b.y), math.max(a.y, b.y)
		local earth = low - 0.4
		PartKit.block(
			folder,
			Vector3.new(b.x - a.x, earth - track.bottom, DEPTH),
			CFrame.new((a.x + b.x) / 2, (earth + track.bottom) / 2, MIDDLE),
			palette.ground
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
				palette.ground
			)
		end
	end

	-- Stones in the cut face of the earth
	local x = chain.top[1].x + random:NextNumber(3, 9)
	local last = chain.top[#chain.top].x
	while x < last - 4 do
		local _, y = TrackBuilder.surface(track, x)
		local width = random:NextNumber(1.8, 4.5)
		PartKit.blob(
			folder,
			Vector3.new(width, width * random:NextNumber(0.4, 0.65), 0.6),
			CFrame.new(x, y - random:NextNumber(4.5, 17), FRONT),
			palette.groundShadow,
			PLAIN
		)
		x += random:NextNumber(6, 13)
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
	local board = PartKit.block(folder, Vector3.new(width, 3, 0.6), CFrame.new(sign.x, sign.y + 7.2, z), palette.wood)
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

local function buildPalm(folder: Instance, x: number, y: number, z: number, random: Random)
	local height = random:NextNumber(9, 14)
	local bend = random:NextNumber(-2.5, 2.5)
	local previous = Vector3.new(x, y - 0.5, z)
	for step = 1, 5 do
		local t = step / 5
		local point = Vector3.new(x + bend * t * t, y + height * t, z)
		PartKit.rod(folder, 0.62 - 0.05 * step, previous, point, if step % 2 == 0 then palette.woodDark else palette.wood)
		previous = point
	end
	for index = 0, 6 do
		local side = if index % 2 == 0 then 1 else -1
		local droop = -0.15 - 0.17 * index
		local length = random:NextNumber(5, 6.5)
		local yaw = random:NextNumber(-0.5, 0.5)
		PartKit.blob(
			folder,
			Vector3.new(length, 0.7, 1.7),
			CFrame.new(previous) * CFrame.Angles(0, yaw, side * (droop + 0.35)) * CFrame.new(side * length * 0.45, 0, 0),
			if index % 3 == 0 then palette.grass else palette.palm
		)
	end
	for index = -1, 1 do
		PartKit.ball(folder, 0.5, previous + Vector3.new(index * 0.7, -0.6, 0.5), palette.woodDark)
	end
end

local function buildBush(folder: Instance, x: number, y: number, z: number, random: Random)
	local size = random:NextNumber(1.6, 3)
	PartKit.blob(folder, Vector3.new(size * 1.6, size * 1.3, size), CFrame.new(x, y + 0.3, z), palette.palm)
	PartKit.blob(folder, Vector3.new(size * 1.1, size, size), CFrame.new(x + size * 0.7, y + 0.1, z + 0.5), palette.grassShadow)
end

local function buildUmbrella(folder: Instance, x: number, y: number, z: number)
	PartKit.rod(folder, 0.16, Vector3.new(x, y, z), Vector3.new(x + 0.6, y + 6, z), Theme.UI.cream)
	local lean = CFrame.new(x + 0.6, y + 5.6, z) * CFrame.Angles(0, 0, -0.1)
	PartKit.blob(folder, Vector3.new(7, 2.6, 7), lean, Theme.UI.red)
	PartKit.blob(folder, Vector3.new(3.4, 2.75, 7.1), lean, Theme.UI.cream)
end

local function buildSurfboard(folder: Instance, x: number, y: number, z: number, random: Random)
	local colors = { Theme.UI.lightBlue, Theme.UI.yellow, Theme.UI.orange }
	for index = 0, random:NextInteger(0, 1) do
		local place = CFrame.new(x + index * 2.6, y + 3.6, z) * CFrame.Angles(0, 0, 0.12 - 0.2 * index)
		PartKit.blob(folder, Vector3.new(2, 8.4, 0.6), place, colors[random:NextInteger(1, #colors)])
		PartKit.blob(folder, Vector3.new(0.5, 7.6, 0.75), place, Theme.UI.cream, PLAIN)
	end
end

local function buildShells(folder: Instance, x: number, y: number, z: number, random: Random)
	for index = 0, 2 do
		local size = random:NextNumber(0.6, 1)
		PartKit.blob(
			folder,
			Vector3.new(size * 1.3, size, size),
			CFrame.new(x + index * 1.7, y + size * 0.3, z + random:NextNumber(-0.8, 0.8)),
			if index == 1 then palette.sand else Theme.UI.cream,
			PLAIN
		)
	end
end

local function buildFence(folder: Instance, track: Track, x: number, z: number)
	for index = 0, 3 do
		local _, y = TrackBuilder.surface(track, x + index * 2.6)
		PartKit.block(folder, Vector3.new(0.5, 3.2, 0.4), CFrame.new(x + index * 2.6, y + 1.4, z), palette.wood)
	end
	local _, startY = TrackBuilder.surface(track, x)
	local _, endY = TrackBuilder.surface(track, x + 7.8)
	for _, height in { 1.1, 2.2 } do
		slab(folder, { x = x - 0.6, y = startY + height }, { x = x + 8.4, y = endY + height }, 0.45, 0.2, 0, z + 0.3, 0.3, palette.woodDark)
	end
end

-- Plants and props on the grass behind the riding line, away from anything the
-- rider needs to read.
local function decorate(folder: Instance, track: Track, random: Random)
	local x = track.chains[1].top[1].x + 6
	local last = track.chains[#track.chains].top
	local finish = last[#last].x - 6

	local function clear(place: number): boolean
		for _, sign in track.signs do
			if math.abs(sign.x - place) < 13 then
				return false
			end
		end
		for _, loop in track.loops do
			if math.abs(loop.x - place) < loop.radius + 8 then
				return false
			end
		end
		for _, checkpoint in track.checkpoints do
			if math.abs(checkpoint.x + 2 - place) < 7 then
				return false
			end
		end
		for _, obstacle in track.obstacles do
			if math.abs(obstacle.x - place) < 14 then
				return false
			end
		end
		return track.finish == nil or math.abs((track.finish :: Marker).x + 5 - place) > 12
	end

	while x < finish do
		local chain = TrackBuilder.surface(track, x)
		local ahead = TrackBuilder.surface(track, x + 9)
		if chain and ahead == chain and chain.style == "ground" and clear(x) and clear(x + 8) then
			local _, y = TrackBuilder.surface(track, x)
			local kind = random:NextInteger(1, 12)
			if kind <= 4 then
				buildPalm(folder, x, y, random:NextNumber(-13, -10), random)
			elseif kind <= 7 then
				buildBush(folder, x, y, random:NextNumber(-13, -6), random)
			elseif kind == 8 then
				buildUmbrella(folder, x, y, -10)
			elseif kind == 9 then
				buildSurfboard(folder, x, y, -10, random)
			elseif kind == 10 then
				buildShells(folder, x, y, -5, random)
			else
				buildFence(folder, track, x, -11)
			end
		end
		x += random:NextNumber(9, 19)
	end
end

function LevelBuilder.build(track: Track, parent: Instance): Level
	local folder = Instance.new("Folder")
	folder.Name = "Level"
	-- The same seed every time, so that a level always looks the same.
	local random = Random.new(7)

	for _, chain in track.chains do
		if chain.style == "wood" then
			buildBoardwalk(folder, track, chain)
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
	decorate(folder, track, random)

	folder.Parent = parent
	return { folder = folder, checkpoints = checkpoints }
end

return LevelBuilder
