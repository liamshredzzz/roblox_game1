--!strict
-- Everything behind the track: sky, sun, clouds, and each world's own hills. The
-- layers stand at different distances, so they slide past at different speeds
-- on their own as the camera moves.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartKit = require(script.Parent.PartKit)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local TrackBuilder = require(ReplicatedStorage.Shared.Levels.TrackBuilder)
local WorldTheme = require(ReplicatedStorage.Shared.Config.WorldTheme)

-- Kept fairly close, because Roblox may stop drawing distant parts on tablets
-- and phones when it lowers the graphics quality.
local SKY_DISTANCE = 480
local FAR: PartKit.Options = { shadow = false }

local GULLS = 5
local GULL_SPREAD = 150 -- they reappear on the far side after drifting this far off

-- Hills on a level that falls a long way need not reach the bottom of it.
local HILL_DEPTH = 150

local palette = WorldTheme[1] -- of the world being built

export type Environment = {
	folder: Folder,
	-- Keeps the sky and sea around the camera, however long the level is.
	-- dt moves the birds along.
	follow: (x: number, y: number, dt: number) -> (),
}

local EnvironmentBuilder = {}

-- Distance washes colours out toward the sky.
local function faded(color: Color3, amount: number): Color3
	return color:Lerp(palette.skyBottom, amount)
end

-- The nearest layer stands dark against the ones behind it, which makes the track
-- in front of it easy to read.
local function silhouette(color: Color3): Color3
	return color:Lerp(Theme.UI.outline, 0.66)
end

local function buildSky(folder: Instance): Part
	local sky = PartKit.block(folder, Vector3.new(1140, 620, 1), CFrame.new(0, 0, -SKY_DISTANCE), palette.skyBottom, FAR)
	sky.Name = "Sky"
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(190, 110)
	gui.LightInfluence = 0
	gui.MaxDistance = 0 -- no limit

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, palette.skyTop),
		ColorSequenceKeypoint.new(0.24, palette.skyTop),
		ColorSequenceKeypoint.new(0.52, palette.skyBottom),
		ColorSequenceKeypoint.new(1, palette.skyBottom),
	})
	gradient.Parent = fill
	fill.Parent = gui
	gui.Parent = sky
	return sky
end

local function buildCloud(folder: Instance, x: number, y: number, z: number, scale: number, random: Random)
	local puffs = random:NextInteger(3, 5)
	local width = puffs * 11 * scale
	PartKit.blob(folder, Vector3.new(width * 1.15, 9 * scale, 14 * scale), CFrame.new(x, y, z), palette.cloud, FAR)
	for index = 1, puffs do
		local across = (index - 0.5) / puffs - 0.5
		local size = (22 - math.abs(across) * 20) * scale * random:NextNumber(0.85, 1.1)
		PartKit.blob(
			folder,
			Vector3.new(size * 1.15, size, size),
			CFrame.new(x + across * width * 0.85, y + size * 0.24, z),
			palette.cloud,
			FAR
		)
	end
end

local function buildIsland(folder: Instance, x: number, sea: number, z: number, random: Random)
	local width = random:NextNumber(75, 135)
	PartKit.blob(folder, Vector3.new(width * 1.25, 14, 60), CFrame.new(x, sea, z), faded(palette.extras.sand, 0.35), FAR)
	PartKit.blob(folder, Vector3.new(width, width * 0.42, 60), CFrame.new(x, sea, z - 8), faded(palette.turfShadow, 0.5), FAR)
	PartKit.blob(
		folder,
		Vector3.new(width * 0.55, width * 0.62, 50),
		CFrame.new(x + width * 0.16, sea, z - 14),
		faded(palette.plant, 0.58),
		FAR
	)
end

-- A hill rising out of the sea to a given height
local function buildHill(folder: Instance, x: number, base: number, top: number, z: number, fade: number, random: Random, near: boolean?)
	local function paint(color: Color3): Color3
		return if near then silhouette(color) else faded(color, fade)
	end
	local height = (top - base) * 2 -- the lower half is under water
	local width = math.max(random:NextNumber(75, 125), height * random:NextNumber(1, 1.25))
	PartKit.blob(folder, Vector3.new(width, height, 50), CFrame.new(x, base, z), paint(palette.turfShadow), FAR)
	PartKit.blob(
		folder,
		Vector3.new(width * 0.72, height * 0.82, 50),
		CFrame.new(x - width * 0.34, base, z + 8),
		paint(palette.turf),
		FAR
	)
	-- A few round trees along the ridge
	for index = 1, 3 do
		local across = (index - 2) * 0.22 + random:NextNumber(-0.05, 0.05)
		local ridge = height / 2 * math.sqrt(1 - (across * 2) ^ 2)
		local size = random:NextNumber(6, 9)
		local place = Vector3.new(x + across * width, base + ridge + size * 0.4, z + 2)
		PartKit.block(folder, Vector3.new(1.2, size, 1.2), CFrame.new(place - Vector3.new(0, size * 0.4, 0)), paint(palette.woodDark), FAR)
		PartKit.blob(folder, Vector3.new(size, size * 0.95, size), CFrame.new(place), paint(palette.plant), FAR)
	end
end

local function buildSailboat(folder: Instance, x: number, sea: number, z: number, sail: Color3)
	PartKit.blob(folder, Vector3.new(17, 5, 6), CFrame.new(x, sea + 1.2, z), faded(Theme.UI.cream, 0.15), FAR)
	PartKit.block(folder, Vector3.new(0.6, 19, 0.6), CFrame.new(x, sea + 11, z), faded(palette.woodDark, 0.25), FAR)
	PartKit.triangle(folder, Vector2.new(x + 0.8, sea + 4), Vector2.new(x + 9, sea + 4), Vector2.new(x + 0.8, sea + 20), z, 0.5, faded(sail, 0.2), FAR)
	PartKit.triangle(folder, Vector2.new(x - 0.8, sea + 5), Vector2.new(x - 6, sea + 5), Vector2.new(x - 0.8, sea + 17), z, 0.5, faded(Theme.UI.cream, 0.1), FAR)
end

type Gull = { body: BasePart, left: BasePart, right: BasePart, x: number, y: number, z: number, speed: number, beat: number }

local function buildGulls(folder: Instance, random: Random): (x: number, y: number, dt: number) -> ()
	local gulls: { Gull } = {}
	for index = 1, GULLS do
		gulls[index] = {
			body = PartKit.blob(folder, Vector3.new(2.6, 0.9, 0.9), CFrame.identity, palette.cloud, FAR),
			left = PartKit.block(folder, Vector3.new(2.6, 0.18, 0.8), CFrame.identity, palette.cloud, FAR),
			right = PartKit.block(folder, Vector3.new(2.6, 0.18, 0.8), CFrame.identity, palette.cloud, FAR),
			x = random:NextNumber(-GULL_SPREAD, GULL_SPREAD),
			y = random:NextNumber(14, 30),
			z = random:NextNumber(-130, -60),
			speed = random:NextNumber(5, 11),
			beat = random:NextNumber(0, 6),
		}
	end
	return function(cameraX: number, cameraY: number, dt: number)
		for _, gull in gulls do
			gull.x += gull.speed * dt
			gull.beat += dt * 7
			-- Seen from the side, the wings rise and fall behind and in front.
			local x = cameraX + (gull.x - cameraX + GULL_SPREAD) % (2 * GULL_SPREAD) - GULL_SPREAD
			local place = CFrame.new(x, cameraY + gull.y + math.sin(gull.beat * 0.2) * 2, gull.z)
			local flap = 0.35 + 0.4 * math.sin(gull.beat)
			gull.body.CFrame = place
			gull.left.CFrame = place * CFrame.Angles(0, 0, -flap) * CFrame.new(-1.5, 0.2, 0)
			gull.right.CFrame = place * CFrame.Angles(0, 0, flap) * CFrame.new(1.5, 0.2, 0)
		end
	end
end

-- Hills need to sit on the horizon near the height of the track beside them.
local function averageHeight(track: TrackBuilder.Track, x: number): number
	local total, count = 0, 0
	for _, chain in track.chains do
		for _, point in chain.top do
			if math.abs(point.x - x) < 90 then
				total += point.y
				count += 1
			end
		end
	end
	return if count > 0 then total / count else track.lowest
end

type Follow = (x: number, y: number, dt: number) -> ()
type Scene = {
	folder: Instance,
	track: TrackBuilder.Track,
	random: Random,
	first: number,
	last: number,
	floor: number, -- the height of the sea, or whatever lies at the bottom
}

-- Calls place(x, height of the track near x) along the level and past its ends.
local function along(scene: Scene, margin: number, near: number, far: number, place: (x: number, height: number) -> ())
	local x = scene.first - margin
	while x < scene.last + margin do
		place(x, averageHeight(scene.track, x))
		x += scene.random:NextNumber(near, far)
	end
end

local function buildSun(folder: Instance, color: Color3): Follow
	local sun = PartKit.disc(folder, 25, 1, Vector3.zero, color, FAR)
	sun.Material = Enum.Material.Neon
	local glow = PartKit.disc(folder, 33, 1, Vector3.zero, Theme.UI.cream, { shadow = false, transparency = 0.55 })
	return function(cameraX: number, cameraY: number)
		local place = Vector3.new(cameraX + 115, cameraY + 100, -SKY_DISTANCE + 12)
		local facing = CFrame.Angles(0, math.pi / 2, 0)
		sun.CFrame = CFrame.new(place) * facing
		glow.CFrame = CFrame.new(place - Vector3.new(0, 0, 4)) * facing
	end
end

local function buildClouds(scene: Scene, scale: number)
	local random = scene.random
	along(scene, 450, 75 / scale, 130 / scale, function(x: number, height: number)
		buildCloud(scene.folder, x, height + random:NextNumber(48, 150), random:NextNumber(-440, -340), random:NextNumber(0.95, 1.6), random)
	end)
	along(scene, 300, 120 / scale, 210 / scale, function(x: number, height: number)
		buildCloud(scene.folder, x, height + random:NextNumber(32, 58), random:NextNumber(-250, -205), random:NextNumber(0.55, 0.9), random)
	end)
end

-- Two bands of whatever lies below: bright close by, deeper toward the horizon
local function buildFloor(scene: Scene, near: Color3, far: Color3, material: Enum.Material?): Follow
	local options: PartKit.Options = { shadow = false, material = material }
	local nearFloor = PartKit.block(scene.folder, Vector3.new(1000, 1, 190), CFrame.new(0, scene.floor, -100), near, options)
	local farFloor = PartKit.block(scene.folder, Vector3.new(1140, 1, 285), CFrame.new(0, scene.floor, -337), far, options)
	return function(cameraX: number)
		nearFloor.CFrame = CFrame.new(cameraX, scene.floor, -100)
		farFloor.CFrame = CFrame.new(cameraX, scene.floor - 0.4, -337)
	end
end

local scenes: { (Scene) -> { Follow } } = {}

-- Sunshine Shores: islands, green hills and sailing boats
scenes[1] = function(scene: Scene): { Follow }
	local folder, random = scene.folder, scene.random
	buildClouds(scene, 1)
	along(scene, 500, 150, 240, function(x: number)
		buildIsland(folder, x, scene.floor, random:NextNumber(-390, -310), random)
	end)
	along(scene, 160, 75, 125, function(x: number, height: number)
		local top = height + random:NextNumber(-6, 8)
		buildHill(folder, x, math.max(scene.floor, top - HILL_DEPTH), top, random:NextNumber(-190, -160), 0.42, random)
	end)
	along(scene, 100, 110, 190, function(x: number, height: number)
		local top = height + random:NextNumber(-7, 3)
		buildHill(folder, x, math.max(scene.floor, top - HILL_DEPTH), top, random:NextNumber(-95, -80), 0, random, true)
	end)
	local sails = { Theme.UI.orange, Theme.UI.red, Theme.UI.yellow }
	local boats = 0
	along(scene, 200, 220, 380, function(x: number)
		boats += 1
		buildSailboat(folder, x, scene.floor, random:NextNumber(-270, -215), sails[boats % #sails + 1])
	end)
	return {
		buildSun(folder, Theme.UI.yellow),
		buildFloor(scene, palette.extras.oceanLight, palette.extras.oceanDark),
		buildGulls(folder, random),
	}
end

-- A flat-topped rock in stripes, wider toward the bottom
local function buildMesa(folder: Instance, x: number, top: number, width: number, z: number, fade: number?)
	local y = top
	for layer = 0, 5 do
		local height = if layer == 0 then 7 elseif layer == 5 then 90 else 15
		local color = if layer == 0 and fade then palette.turfHighlight elseif layer == 0 then palette.stone elseif layer % 2 == 1 then palette.earth else palette.stone
		PartKit.block(folder, Vector3.new(width + layer * width * 0.09, height, 40), CFrame.new(x, y - height / 2, z - layer * 0.2), if fade then faded(color, fade) else silhouette(color), FAR)
		y -= height
	end
end

-- Rustrock Canyon: rows of mesas in the haze
scenes[2] = function(scene: Scene): { Follow }
	local folder, random = scene.folder, scene.random
	buildClouds(scene, 0.6)
	along(scene, 450, 90, 170, function(x: number, height: number)
		buildMesa(folder, x, height + random:NextNumber(20, 75), random:NextNumber(60, 120), random:NextNumber(-390, -330), 0.66)
	end)
	along(scene, 250, 95, 180, function(x: number, height: number)
		buildMesa(folder, x, height + random:NextNumber(0, 34), random:NextNumber(45, 90), random:NextNumber(-220, -180), 0.42)
	end)
	along(scene, 120, 120, 230, function(x: number, height: number)
		buildMesa(folder, x, height + random:NextNumber(-20, 6), random:NextNumber(40, 75), random:NextNumber(-105, -85))
	end)
	return { buildSun(folder, palette.turfHighlight), buildFloor(scene, faded(palette.turf, 0.2), faded(palette.far, 0.3)) }
end

local function buildPeak(folder: Instance, x: number, top: number, half: number, z: number, fade: number)
	local height = half * 1.25
	PartKit.triangle(folder, Vector2.new(x - half, top - height), Vector2.new(x + half, top - height), Vector2.new(x, top), z, 6, faded(palette.stone, fade), FAR)
	PartKit.block(folder, Vector3.new(half * 2, 120, 6), CFrame.new(x, top - height - 60, z), faded(palette.stone, fade), FAR)
	-- Snow on top, with a zigzag edge
	local snow = faded(palette.turf, fade * 0.5)
	local cap = height * 0.36
	PartKit.triangle(folder, Vector2.new(x - cap * 0.8, top - cap), Vector2.new(x + cap * 0.8, top - cap), Vector2.new(x, top + 0.5), z + 1, 6.5, snow, FAR)
	for side = -1, 1 do
		local at = x + side * cap * 0.53
		PartKit.triangle(folder, Vector2.new(at - cap * 0.27, top - cap), Vector2.new(at + cap * 0.27, top - cap), Vector2.new(at, top - cap * 1.5), z + 1, 6.5, snow, FAR)
	end
end

-- Frostbite Summit: mountains behind mountains, then snowy hills with pines
scenes[3] = function(scene: Scene): { Follow }
	local folder, random = scene.folder, scene.random
	buildClouds(scene, 0.8)
	along(scene, 450, 85, 150, function(x: number, height: number)
		buildPeak(folder, x, height + random:NextNumber(50, 120), random:NextNumber(80, 130), random:NextNumber(-400, -350), 0.6)
	end)
	along(scene, 260, 95, 170, function(x: number, height: number)
		buildPeak(folder, x, height + random:NextNumber(14, 48), random:NextNumber(60, 95), random:NextNumber(-230, -200), 0.36)
	end)
	along(scene, 120, 80, 140, function(x: number, height: number)
		local top = height + random:NextNumber(-14, 0)
		local z = random:NextNumber(-105, -85)
		local width = random:NextNumber(110, 160)
		PartKit.blob(folder, Vector3.new(width, HILL_DEPTH, 40), CFrame.new(x, top - HILL_DEPTH / 2, z), palette.stone:Lerp(Theme.UI.outline, 0.35), FAR)
		for index = -1, 1 do
			local size = random:NextNumber(5, 8)
			local at = x + index * width * 0.16
			PartKit.triangle(folder, Vector2.new(at - size * 0.5, top - 5), Vector2.new(at + size * 0.5, top - 5), Vector2.new(at, top + size * 1.3), z + 4, 2, silhouette(palette.plant), FAR)
		end
	end)
	return { buildSun(folder, palette.cloud), buildFloor(scene, palette.extras.iceHighlight, palette.extras.ice) }
end

type Cog = { parts: { BasePart }, offsets: { CFrame }, middle: CFrame, x: number, speed: number }

local function buildCog(folder: Instance, x: number, y: number, z: number, radius: number, color: Color3, speed: number): Cog
	local parts: { BasePart } = { PartKit.disc(folder, radius, 3, Vector3.zero, color, FAR), PartKit.disc(folder, radius * 0.45, 3.6, Vector3.zero, palette.skyTop, FAR) }
	for index = 0, 4 do
		local bar = CFrame.Angles(0, 0, index * math.pi / 5)
		table.insert(parts, PartKit.block(folder, Vector3.new(radius * 2.3, radius * 0.24, 2.6), bar, color, FAR))
	end
	local offsets = {}
	for index, part in parts do
		offsets[index] = part.CFrame
	end
	return { parts = parts, offsets = offsets, middle = CFrame.new(x, y, z), x = x, speed = speed }
end

-- Turbo Works: the inside of an enormous factory, with cogs that turn slowly
scenes[4] = function(scene: Scene): { Follow }
	local folder, random = scene.folder, scene.random
	local cyan, orange = palette.extras.cyan, palette.extras.hazardOrange
	-- Columns and girders
	along(scene, 420, 70, 110, function(x: number, height: number)
		local z = random:NextNumber(-330, -290)
		PartKit.block(folder, Vector3.new(16, 420, 10), CFrame.new(x, height, z), palette.far, FAR)
		PartKit.block(folder, Vector3.new(130, 9, 8), CFrame.new(x, height + random:NextNumber(-60, 90), z + 2), palette.far, FAR)
	end)
	-- Vats with lit windows
	along(scene, 260, 90, 170, function(x: number, height: number)
		local z = random:NextNumber(-215, -180)
		local width, top = random:NextNumber(34, 60), height + random:NextNumber(-10, 34)
		local color = palette.far:Lerp(palette.stone, 0.45)
		PartKit.block(folder, Vector3.new(width, 200, 20), CFrame.new(x, top - 100, z), color, FAR)
		PartKit.blob(folder, Vector3.new(width, 22, 20), CFrame.new(x, top, z), color, FAR)
		for index = -1, 1 do
			local window = PartKit.block(
				folder,
				Vector3.new(width * 0.16, 6, 1),
				CFrame.new(x + index * width * 0.28, top - 18, z + 11),
				if random:NextInteger(1, 3) == 1 then orange else cyan,
				FAR
			)
			window.Material = Enum.Material.Neon
			window.Transparency = 0.35
		end
	end)
	local cogs: { Cog } = {}
	along(scene, 200, 95, 170, function(x: number, height: number)
		local radius = random:NextNumber(14, 30)
		local z = random:NextNumber(-140, -95)
		local speed = 6 / radius * (if random:NextInteger(1, 2) == 1 then 1 else -1)
		table.insert(cogs, buildCog(folder, x, height + random:NextNumber(-14, 28), z, radius, palette.far:Lerp(palette.stone, 0.75), speed))
	end)
	-- Lamps hanging from far above
	along(scene, 150, 90, 150, function(x: number, height: number)
		local y, z = height + random:NextNumber(26, 44), random:NextNumber(-70, -45)
		PartKit.block(folder, Vector3.new(0.4, 90, 0.4), CFrame.new(x, y + 45, z), palette.stone, FAR)
		PartKit.block(folder, Vector3.new(9, 2, 4), CFrame.new(x, y, z), palette.stone, FAR)
		PartKit.block(folder, Vector3.new(7, 0.8, 3), CFrame.new(x, y - 1.3, z), palette.turfHighlight, { shadow = false, material = Enum.Material.Neon })
	end)
	local clock = 0
	return {
		function(cameraX: number, _: number, dt: number)
			clock += dt
			for _, cog in cogs do
				if math.abs(cog.x - cameraX) < 190 then
					local turned = cog.middle * CFrame.Angles(0, 0, clock * cog.speed)
					for index, part in cog.parts do
						part.CFrame = turned * cog.offsets[index]
					end
				end
			end
		end,
		buildFloor(scene, palette.extras.black, palette.skyTop),
	}
end

local function buildVolcano(folder: Instance, x: number, top: number, half: number, z: number, fade: number, random: Random)
	local height = half * 1.1
	PartKit.triangle(folder, Vector2.new(x - half, top - height), Vector2.new(x + half, top - height), Vector2.new(x, top + 10), z, 6, faded(palette.far, fade), FAR)
	PartKit.block(folder, Vector3.new(half * 2, 120, 6), CFrame.new(x, top - height - 60, z), faded(palette.far, fade), FAR)
	local hot: PartKit.Options = { shadow = false, material = Enum.Material.Neon }
	PartKit.blob(folder, Vector3.new(half * 0.34, half * 0.13, 5), CFrame.new(x, top - half * 0.02, z + 3), palette.extras.lavaYellow, hot)
	for index = -1, 1 do
		local length = height * random:NextNumber(0.35, 0.75)
		PartKit.block(
			folder,
			Vector3.new(half * 0.05, length, 1),
			CFrame.new(x, top, z + 4) * CFrame.Angles(0, 0, index * 0.42) * CFrame.new(0, -length / 2, 0),
			if index == 0 then palette.extras.lava else palette.extras.lavaGlow,
			hot
		)
	end
	-- Smoke
	for puff = 0, 2 do
		local size = half * (0.3 + puff * 0.14)
		PartKit.blob(folder, Vector3.new(size * 1.3, size, 8), CFrame.new(x + puff * half * 0.16, top + half * (0.16 + puff * 0.24), z - 4), faded(palette.cloud, 0.12 + puff * 0.1), FAR)
	end
end

-- Magma Ridge: volcanoes over a sea of lava
scenes[5] = function(scene: Scene): { Follow }
	local folder, random = scene.folder, scene.random
	buildClouds(scene, 0.6)
	along(scene, 450, 190, 330, function(x: number, height: number)
		buildVolcano(folder, x, height + random:NextNumber(40, 90), random:NextNumber(100, 150), random:NextNumber(-390, -340), 0.3, random)
	end)
	along(scene, 260, 60, 110, function(x: number, height: number)
		local half, top, z = random:NextNumber(40, 70), height + random:NextNumber(-6, 32), random:NextNumber(-215, -180)
		local color = faded(palette.far:Lerp(palette.plant, 0.4), 0.12)
		PartKit.triangle(folder, Vector2.new(x - half, top - 80), Vector2.new(x + half, top - 80), Vector2.new(x + random:NextNumber(-20, 20), top), z, 6, color, FAR)
		PartKit.block(folder, Vector3.new(half * 2, 110, 6), CFrame.new(x, top - 135, z), color, FAR)
	end)
	along(scene, 120, 70, 130, function(x: number, height: number)
		local half, top, z = random:NextNumber(26, 46), height + random:NextNumber(-26, -2), random:NextNumber(-100, -80)
		PartKit.triangle(folder, Vector2.new(x - half, top - 60), Vector2.new(x + half, top - 60), Vector2.new(x + random:NextNumber(-12, 12), top), z, 6, silhouette(palette.far), FAR)
		PartKit.block(folder, Vector3.new(half * 2, 90, 6), CFrame.new(x, top - 105, z), silhouette(palette.far), FAR)
	end)
	return { buildFloor(scene, palette.extras.lava, palette.extras.lavaGlow, Enum.Material.Neon) }
end

function EnvironmentBuilder.build(track: TrackBuilder.Track, parent: Instance, world: number): Environment
	palette = WorldTheme[world]
	local folder = Instance.new("Folder")
	folder.Name = "Environment"
	local lastChain = track.chains[#track.chains].top

	local sky = buildSky(folder)
	local followers = scenes[world]({
		folder = folder,
		track = track,
		random = Random.new(21),
		first = track.chains[1].top[1].x,
		last = lastChain[#lastChain].x,
		floor = track.lowest - 16,
	})

	folder.Parent = parent
	return {
		folder = folder,
		follow = function(cameraX: number, cameraY: number, dt: number)
			sky.CFrame = CFrame.new(cameraX, cameraY, -SKY_DISTANCE)
			for _, follow in followers do
				follow(cameraX, cameraY, dt)
			end
		end,
	}
end

return EnvironmentBuilder
