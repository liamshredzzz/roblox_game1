--!strict
-- What stands on the ground beside the track in each world, and the few big props
-- that a level is built around. All of it is behind the riding line.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartKit = require(script.Parent.PartKit)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local TrackBuilder = require(ReplicatedStorage.Shared.Levels.TrackBuilder)
local WorldTheme = require(ReplicatedStorage.Shared.Config.WorldTheme)

type Track = TrackBuilder.Track
type Marker = TrackBuilder.Marker

local PLAIN: PartKit.Options = { shadow = false }

local palette = WorldTheme[1] -- of the level being built

local DecorationBuilder = {}

local function neon(part: BasePart, color: Color3)
	part.Color = color
	part.Material = Enum.Material.Neon
end

-- A straight piece that follows a slope from a to b, its top `raise` above it
local function rail(folder: Instance, ax: number, ay: number, bx: number, by: number, z: number, color: Color3)
	PartKit.block(
		folder,
		Vector3.new(math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2), 0.45, 0.3),
		CFrame.new((ax + bx) / 2, (ay + by) / 2, z) * CFrame.Angles(0, 0, math.atan2(by - ay, bx - ax)),
		color
	)
end

-- Sunshine Shores ----------------------------------------------------------------

-- A pair of tall palms that lean apart, with big drooping leaves
local function buildPalm(folder: Instance, x: number, y: number, z: number, random: Random)
	local trunk = Color3.fromHex("#A08D80")
	for tree = 1, 2 do
		local height = random:NextNumber(13, 21)
		local bend = (tree - 1.45) * random:NextNumber(5, 8)
		local depth = z - tree * 0.9
		local previous = Vector3.new(x + tree * 1.6, y - 1, depth)
		for step = 1, 3 do
			local t = step / 3
			local point = Vector3.new(x + tree * 1.6 + bend * t * t, y + height * t, depth)
			PartKit.rod(folder, 0.95 - 0.12 * step, previous, point, if step % 2 == 0 then trunk else trunk:Lerp(palette.woodDark, 0.25))
			previous = point
		end
		for index = 0, 5 do
			-- Out in a fan, each leaf in two pieces so that it bends down
			local angle = math.rad(-25 + index * 46)
			local out = Vector3.new(math.cos(angle), math.sin(angle), 0)
			local length = random:NextNumber(4.2, 5.4)
			local elbow = previous + out * length
			local droop = Vector3.new(out.X * 0.75, math.min(out.Y, 0.3) - 0.75, 0).Unit
			local color = if index % 2 == 0 then palette.plant else palette.plant:Lerp(palette.extras.leafDark, 0.55)
			local at = Vector3.new(0, 0, (index % 3) * 0.4)
			PartKit.blob(folder, Vector3.new(length * 1.35, 2.5, 0.7), PartKit.between(previous + at, elbow + at), color)
			PartKit.blob(folder, Vector3.new(length * 1.15, 1.9, 0.6), PartKit.between(elbow + at - droop, elbow + at + droop * length * 0.8), color)
		end
	end
end

local function buildBush(folder: Instance, x: number, y: number, z: number, random: Random)
	local size = random:NextNumber(1.6, 3)
	PartKit.blob(folder, Vector3.new(size * 1.6, size * 1.3, size), CFrame.new(x, y + 0.3, z), palette.plant)
	PartKit.blob(folder, Vector3.new(size * 1.1, size, size), CFrame.new(x + size * 0.7, y + 0.1, z + 0.5), palette.turfShadow)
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
			if index == 1 then palette.extras.sand else Theme.UI.cream,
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
		rail(folder, x - 0.6, startY + height, x + 8.4, endY + height, z + 0.3, palette.woodDark)
	end
end

-- Rustrock Canyon ----------------------------------------------------------------

local function buildCactus(folder: Instance, x: number, y: number, z: number, random: Random)
	local height = random:NextNumber(6, 10)
	PartKit.rod(folder, 1, Vector3.new(x, y - 0.5, z), Vector3.new(x, y + height, z), palette.plant)
	PartKit.ball(folder, 1, Vector3.new(x, y + height, z), palette.plant)
	for _, side in { -1, 1 } do
		local at = y + height * random:NextNumber(0.35, 0.55)
		local reach, up = side * 2.4, random:NextNumber(2, 3.6)
		PartKit.rod(folder, 0.65, Vector3.new(x, at, z), Vector3.new(x + reach, at, z), palette.plant)
		PartKit.ball(folder, 0.65, Vector3.new(x + reach, at, z), palette.plant)
		PartKit.rod(folder, 0.65, Vector3.new(x + reach, at, z), Vector3.new(x + reach, at + up, z), palette.plant)
		PartKit.ball(folder, 0.65, Vector3.new(x + reach, at + up, z), palette.plant)
	end
end

local function buildRocks(folder: Instance, x: number, y: number, z: number, random: Random, color: Color3, highlight: Color3)
	for index = 0, 2 do
		local size = random:NextNumber(1.6, 3.6)
		PartKit.blob(
			folder,
			Vector3.new(size * 1.4, size * 1.2, size),
			CFrame.new(x + index * 2.2, y + size * 0.25, z + random:NextNumber(-1, 1)),
			if index == 1 then highlight else color
		)
	end
end

-- A tower of sandstone in stripes
local function buildHoodoo(folder: Instance, x: number, y: number, z: number, random: Random)
	local layers = random:NextInteger(3, 5)
	for layer = 0, layers - 1 do
		local width = 5.5 - layer * 0.6 + random:NextNumber(-0.6, 0.6)
		PartKit.block(
			folder,
			Vector3.new(width, 3, 4),
			CFrame.new(x + random:NextNumber(-0.4, 0.4), y + 1 + layer * 2.9, z),
			if layer % 2 == 0 then palette.stone else palette.earth
		)
	end
	PartKit.blob(folder, Vector3.new(7, 3, 5), CFrame.new(x, y + 1 + layers * 2.9, z), palette.turf)
end

local function buildMineCart(folder: Instance, x: number, y: number, z: number)
	PartKit.block(folder, Vector3.new(5.6, 2.8, 3.4), CFrame.new(x, y + 2.6, z), palette.extras.rust)
	PartKit.block(folder, Vector3.new(6.2, 0.5, 3.8), CFrame.new(x, y + 4, z), palette.stone)
	for _, side in { -1.7, 1.7 } do
		PartKit.disc(folder, 0.9, 0.5, Vector3.new(x + side, y + 0.8, z + 1.9), palette.woodDark)
	end
	PartKit.blob(folder, Vector3.new(4.6, 2, 2.6), CFrame.new(x, y + 4.4, z), Theme.UI.yellow)
end

local function buildRailSign(folder: Instance, x: number, y: number, z: number)
	PartKit.block(folder, Vector3.new(0.6, 8, 0.6), CFrame.new(x, y + 4, z), palette.woodDark)
	for _, turn in { 0.6, -0.6 } do
		PartKit.block(folder, Vector3.new(6, 1.1, 0.3), CFrame.new(x, y + 7, z + 0.5) * CFrame.Angles(0, 0, turn), Theme.UI.cream)
	end
	neon(PartKit.disc(folder, 0.6, 0.5, Vector3.new(x, y + 4.6, z + 0.5), palette.extras.hazard, PLAIN), palette.extras.hazard)
end

-- Frostbite Summit ----------------------------------------------------------------

local function buildPine(folder: Instance, x: number, y: number, z: number, random: Random)
	local size = random:NextNumber(0.85, 1.35)
	PartKit.block(folder, Vector3.new(1.1, 3, 1.1) * size, CFrame.new(x, y + size, z), palette.woodDark)
	for tier = 0, 2 do
		local half = (4 - tier) * size
		local low = y + (2 + tier * 2.7) * size
		PartKit.triangle(folder, Vector2.new(x - half, low), Vector2.new(x + half, low), Vector2.new(x, low + 4.4 * size), z, 1.6, palette.plant)
		PartKit.triangle(
			folder,
			Vector2.new(x - half * 0.42, low + 2.6 * size),
			Vector2.new(x + half * 0.42, low + 2.6 * size),
			Vector2.new(x, low + 4.5 * size),
			z + 0.1,
			1.7,
			palette.turf
		)
	end
end

local function buildSnowman(folder: Instance, x: number, y: number, z: number)
	for index, radius in { 1.9, 1.4, 1 } do
		PartKit.ball(folder, radius, Vector3.new(x, y + 1.4 + (index - 1) * 2.4, z), palette.turf)
	end
	PartKit.block(folder, Vector3.new(2.6, 0.3, 2.4), CFrame.new(x, y + 7, z), Theme.UI.navy)
	PartKit.block(folder, Vector3.new(1.6, 1.4, 1.6), CFrame.new(x, y + 7.8, z), Theme.UI.navy)
	PartKit.rod(folder, 0.18, Vector3.new(x, y + 6.2, z + 1), Vector3.new(x + 1.5, y + 6.1, z + 1), Theme.UI.orange, PLAIN)
	PartKit.block(folder, Vector3.new(2.4, 0.5, 2.2), CFrame.new(x, y + 5.1, z), Theme.UI.red)
end

local function buildCrystals(folder: Instance, x: number, y: number, z: number, random: Random)
	for index = -1, 1 do
		local height = random:NextNumber(3, 7) - math.abs(index)
		PartKit.triangle(
			folder,
			Vector2.new(x + index * 1.6 - 1, y - 0.3),
			Vector2.new(x + index * 1.6 + 1, y - 0.3),
			Vector2.new(x + index * 2.6, y + height),
			z + index * 0.4,
			1.2,
			if index == 0 then palette.extras.iceHighlight else palette.extras.ice
		)
	end
end

-- Turbo Works --------------------------------------------------------------------

local function buildTank(folder: Instance, x: number, y: number, z: number, random: Random)
	local height = random:NextNumber(7, 11)
	local color = if random:NextInteger(1, 2) == 1 then palette.extras.hazardOrange else palette.wood
	PartKit.block(folder, Vector3.new(6, height, 4), CFrame.new(x, y + height / 2, z), color)
	PartKit.blob(folder, Vector3.new(6, 3, 4), CFrame.new(x, y + height, z), color)
	for _, at in { 0.25, 0.75 } do
		PartKit.block(folder, Vector3.new(6.3, 0.6, 4.3), CFrame.new(x, y + height * at, z), palette.stone)
	end
	PartKit.disc(folder, 0.9, 0.4, Vector3.new(x, y + height * 0.5, z + 2.1), Theme.UI.cream, PLAIN)
	PartKit.block(folder, Vector3.new(0.2, 0.8, 0.5), CFrame.new(x + 0.2, y + height * 0.5 + 0.2, z + 2.2), palette.extras.hazard, PLAIN)
end

local function buildPipes(folder: Instance, x: number, y: number, z: number)
	for index = 0, 1 do
		local at, high = x + index * 2.6, y + 6 + index * 2.4
		local color = if index == 0 then palette.extras.cyan else palette.turfShadow
		PartKit.rod(folder, 0.7, Vector3.new(at, y - 0.5, z), Vector3.new(at, high, z), color)
		PartKit.ball(folder, 0.75, Vector3.new(at, high, z), color)
		PartKit.rod(folder, 0.7, Vector3.new(at, high, z), Vector3.new(x + 9, high, z), color)
		PartKit.ball(folder, 0.75, Vector3.new(x + 9, high, z), color)
		PartKit.rod(folder, 0.7, Vector3.new(x + 9 - index * 2.4, y - 0.5, z - 1), Vector3.new(x + 9 - index * 2.4, high, z - 1), color)
	end
end

local function buildLamp(folder: Instance, x: number, y: number, z: number)
	PartKit.block(folder, Vector3.new(0.6, 12, 0.6), CFrame.new(x, y + 6, z), palette.stone)
	PartKit.block(folder, Vector3.new(4.4, 0.6, 1.6), CFrame.new(x + 1.4, y + 12, z), palette.stone)
	neon(PartKit.block(folder, Vector3.new(3, 0.4, 1.2), CFrame.new(x + 1.8, y + 11.6, z), palette.extras.cyan, PLAIN), palette.extras.cyan)
end

local function buildBarrier(folder: Instance, x: number, y: number, z: number)
	for index = 0, 5 do
		PartKit.block(
			folder,
			Vector3.new(1.5, 1.6, 0.6),
			CFrame.new(x + index * 1.5, y + 2.6, z),
			if index % 2 == 0 then palette.turf else palette.extras.black
		)
	end
	for _, side in { 0.4, 7 } do
		PartKit.block(folder, Vector3.new(0.5, 3, 0.5), CFrame.new(x + side, y + 1.2, z - 0.3), palette.stone)
	end
end

-- Magma Ridge --------------------------------------------------------------------

local function buildSpikes(folder: Instance, x: number, y: number, z: number, random: Random)
	for index = -1, 1 do
		local height = random:NextNumber(4, 10) - math.abs(index) * 1.5
		PartKit.triangle(
			folder,
			Vector2.new(x + index * 2.4 - 1.9, y - 0.5),
			Vector2.new(x + index * 2.4 + 1.9, y - 0.5),
			Vector2.new(x + index * 3.2, y + height),
			z + index * 0.5,
			1.8,
			if index == 0 then palette.turfShadow else palette.earth
		)
	end
end

local function buildCracks(folder: Instance, x: number, y: number, z: number, random: Random)
	buildRocks(folder, x, y, z, random, palette.earth, palette.turfShadow)
	for index = 0, 2 do
		neon(
			PartKit.block(
				folder,
				Vector3.new(0.35, random:NextNumber(1.2, 2.2), 0.3),
				CFrame.new(x + index * 2.1, y + 0.9, z + 2) * CFrame.Angles(0, 0, random:NextNumber(-0.7, 0.7)),
				palette.extras.lava,
				PLAIN
			),
			palette.extras.lava
		)
	end
end

local function buildDeadTree(folder: Instance, x: number, y: number, z: number, random: Random)
	local height = random:NextNumber(7, 11)
	local top = Vector3.new(x + random:NextNumber(-1, 1), y + height, z)
	PartKit.rod(folder, 0.5, Vector3.new(x, y - 0.5, z), top, palette.plant)
	for index, side in { 1, -1, 1 } do
		local from = Vector3.new(x, y + height * (0.35 + index * 0.16), z)
		PartKit.rod(folder, 0.28, from, from + Vector3.new(side * random:NextNumber(2, 3.6), random:NextNumber(1.4, 2.8), 0), palette.plant)
	end
end

-- Which of these stand in which world, and how often --------------------------------

local function decorateOne(folder: Instance, track: Track, world: number, x: number, y: number, random: Random)
	local kind = random:NextInteger(1, 12)
	local back = random:NextNumber(-13, -9)
	if world == 1 then
		if kind <= 3 then
			buildPalm(folder, x, y, random:NextNumber(-13, -10), random)
		elseif kind <= 4 then
			buildBush(folder, x, y, random:NextNumber(-13, -6), random)
		elseif kind <= 7 then
			return
		elseif kind == 8 then
			buildUmbrella(folder, x, y, -10)
		elseif kind == 9 then
			buildSurfboard(folder, x, y, -10, random)
		elseif kind == 10 then
			buildShells(folder, x, y, -5, random)
		else
			buildFence(folder, track, x, -11)
		end
	elseif world == 2 then
		if kind <= 4 then
			buildCactus(folder, x, y, back, random)
		elseif kind <= 7 then
			buildRocks(folder, x, y, back, random, palette.stone, palette.earth)
		elseif kind <= 9 then
			buildHoodoo(folder, x, y, back, random)
		elseif kind == 10 then
			buildMineCart(folder, x, y, back)
		elseif kind == 11 then
			buildRailSign(folder, x, y, back)
		else
			buildFence(folder, track, x, -11)
		end
	elseif world == 3 then
		if kind <= 6 then
			buildPine(folder, x, y, back, random)
		elseif kind <= 8 then
			buildCrystals(folder, x, y, back, random)
		elseif kind == 9 then
			buildSnowman(folder, x, y, back)
		elseif kind <= 11 then
			buildRocks(folder, x, y, back, random, palette.stone, palette.turf)
		else
			buildFence(folder, track, x, -11)
		end
	elseif world == 4 then
		if kind <= 3 then
			buildTank(folder, x, y, back, random)
		elseif kind <= 6 then
			buildPipes(folder, x, y, back)
		elseif kind <= 9 then
			buildLamp(folder, x, y, back)
		else
			buildBarrier(folder, x, y, back)
		end
	else
		if kind <= 5 then
			buildSpikes(folder, x, y, back, random)
		elseif kind <= 9 then
			buildCracks(folder, x, y, back, random)
		else
			buildDeadTree(folder, x, y, back, random)
		end
	end
end

-- Big props ------------------------------------------------------------------------

local props: { [TrackBuilder.PropKind]: (Instance, TrackBuilder.Prop, Track) -> () } = {}

function props.lighthouse(folder: Instance, prop: TrackBuilder.Prop, track: Track)
	local z = -24
	local sections = 7
	local foot = prop.y - 30
	for section = 0, sections - 1 do
		local radius = 9 - section * 0.6
		PartKit.rod(
			folder,
			radius,
			Vector3.new(prop.x, foot + section * 11, z),
			Vector3.new(prop.x, foot + (section + 1) * 11, z),
			if section % 2 == 0 then Theme.UI.cream else Theme.UI.red
		)
	end
	local top = foot + sections * 11
	PartKit.rod(folder, 7.5, Vector3.new(prop.x, top, z), Vector3.new(prop.x, top + 1.2, z), Theme.UI.navy)
	neon(PartKit.rod(folder, 4, Vector3.new(prop.x, top + 1.2, z), Vector3.new(prop.x, top + 8, z), Theme.UI.yellow), Theme.UI.yellow)
	PartKit.blob(folder, Vector3.new(12, 7, 12), CFrame.new(prop.x, top + 9, z), Theme.UI.red)
end

function props.bigWheel(folder: Instance, prop: TrackBuilder.Prop)
	local z, radius = -30, 26
	local hub = Vector3.new(prop.x, prop.y + 8, z)
	local colors = { Theme.UI.red, Theme.UI.yellow, Theme.UI.lightBlue, Theme.UI.green }
	for index = 0, 11 do
		local turn = index * math.pi / 6
		local out = Vector3.new(math.cos(turn), math.sin(turn), 0) * radius
		local following = Vector3.new(math.cos(turn + math.pi / 6), math.sin(turn + math.pi / 6), 0) * radius
		PartKit.rod(folder, 0.5, hub, hub + out, Theme.UI.cream)
		PartKit.rod(folder, 0.7, hub + out, hub + following, Theme.UI.orange)
		PartKit.block(folder, Vector3.new(5, 4, 4), CFrame.new(hub + out - Vector3.new(0, 3, 0)), colors[index % 4 + 1])
	end
	PartKit.disc(folder, 3, 3, hub, Theme.UI.navy)
	for _, side in { -1, 1 } do
		PartKit.rod(folder, 1, hub, hub + Vector3.new(side * 16, -70, 0), palette.woodDark)
	end
end

-- A trestle with rails on it. Only for show: the train is what is ridden on.
function props.rails(folder: Instance, prop: TrackBuilder.Prop, track: Track)
	local top = prop.y - 1.4
	PartKit.block(folder, Vector3.new(prop.length, 0.6, 9), CFrame.new(prop.x + prop.length / 2, top - 0.8, -4), palette.wood)
	for _, z in { -7, -0.6 } do
		PartKit.block(folder, Vector3.new(prop.length, 0.5, 0.5), CFrame.new(prop.x + prop.length / 2, top - 0.25, z), palette.woodDark)
	end
	for along = 12, prop.length, 24 do
		local x = prop.x + along
		PartKit.block(folder, Vector3.new(1.4, 60, 1.4), CFrame.new(x, top - 31, -4), palette.woodDark)
		PartKit.rod(folder, 0.4, Vector3.new(x, top - 1, -3), Vector3.new(x + 12, top - 14, -3), palette.wood)
		PartKit.rod(folder, 0.4, Vector3.new(x, top - 1, -3), Vector3.new(x - 12, top - 14, -3), palette.wood)
	end
end

function props.tower(folder: Instance, prop: TrackBuilder.Prop)
	local z, width = -26, 26
	for floor = 0, 5 do
		local y = prop.y - 30 + floor * 20
		for _, side in { -1, 1 } do
			PartKit.block(folder, Vector3.new(2, 20, 2), CFrame.new(prop.x + side * width / 2, y, z), palette.turfShadow)
		end
		PartKit.block(folder, Vector3.new(width + 4, 1.6, 3), CFrame.new(prop.x, y + 10, z), palette.turf)
		local side = if floor % 2 == 0 then 1 else -1
		PartKit.rod(folder, 0.7, Vector3.new(prop.x - side * width / 2, y - 10, z), Vector3.new(prop.x + side * width / 2, y + 10, z), palette.wood)
		neon(PartKit.block(folder, Vector3.new(6, 3, 1), CFrame.new(prop.x, y + 4, z + 1), palette.extras.cyan), palette.extras.cyan)
	end
end

function props.volcano(folder: Instance, prop: TrackBuilder.Prop)
	local z = -46
	local foot, top = prop.y - 50, prop.y + 88
	PartKit.triangle(folder, Vector2.new(prop.x - 95, foot), Vector2.new(prop.x + 95, foot), Vector2.new(prop.x, top + 12), z, 8, palette.stone:Lerp(palette.plant, 0.75), PLAIN)
	neon(PartKit.blob(folder, Vector3.new(24, 10, 6), CFrame.new(prop.x, top - 4, z + 4), palette.extras.lavaYellow, PLAIN), palette.extras.lavaYellow)
	for index, lean in { -0.35, 0.05, 0.4 } do
		neon(
			PartKit.block(
				folder,
				Vector3.new(4, 50 - index * 6, 1),
				CFrame.new(prop.x, top - 4, z + 5) * CFrame.Angles(0, 0, lean) * CFrame.new(0, -26, 0),
				palette.extras.lava,
				PLAIN
			),
			palette.extras.lava
		)
	end
end

-- Away from anything that the rider needs to read.
local function isClear(track: Track, place: number): boolean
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
	for _, roof in track.roofs do
		if place > roof.points[1].x - 6 and place < roof.points[#roof.points].x + 6 then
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
	local finish = track.finish
	return finish == nil or place < finish.x - 8 or place > finish.x + 62
end

function DecorationBuilder.build(folder: Instance, track: Track, world: number, random: Random)
	palette = WorldTheme[world]
	for _, prop in track.props do
		props[prop.kind](folder, prop, track)
	end

	local x = track.chains[1].top[1].x + 6
	local last = track.chains[#track.chains].top
	local finish = last[#last].x - 6
	-- Long levels are spread more thinly, to keep the number of parts in hand.
	local spread = math.max(1, (finish - x) / 2600)
	while x < finish do
		local chain, y = TrackBuilder.surface(track, x)
		local ahead = TrackBuilder.surface(track, x + 9)
		if chain and ahead == chain and chain.style == "ground" and isClear(track, x) and isClear(track, x + 8) then
			decorateOne(folder, track, world, x, y, random)
		end
		x += random:NextNumber(9, 19) * spread
	end
end

return DecorationBuilder
