--!strict
-- Everything behind the track: sky, sun, clouds, sea, islands and hills. The
-- layers stand at different distances, so they slide past at different speeds
-- on their own as the camera moves.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PartKit = require(script.Parent.PartKit)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local TrackBuilder = require(ReplicatedStorage.Shared.Levels.TrackBuilder)

-- Kept fairly close, because Roblox may stop drawing distant parts on tablets
-- and phones when it lowers the graphics quality.
local SKY_DISTANCE = 480
local FAR: PartKit.Options = { shadow = false }

local GULLS = 5
local GULL_SPREAD = 150 -- they reappear on the far side after drifting this far off

local palette = Theme.World.SunshineShores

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
	PartKit.blob(folder, Vector3.new(width * 1.25, 14, 60), CFrame.new(x, sea, z), faded(palette.sand, 0.35), FAR)
	PartKit.blob(folder, Vector3.new(width, width * 0.42, 60), CFrame.new(x, sea, z - 8), faded(palette.grassShadow, 0.5), FAR)
	PartKit.blob(
		folder,
		Vector3.new(width * 0.55, width * 0.62, 50),
		CFrame.new(x + width * 0.16, sea, z - 14),
		faded(palette.palm, 0.58),
		FAR
	)
end

-- A hill rising out of the sea to a given height
local function buildHill(folder: Instance, x: number, base: number, top: number, z: number, fade: number, random: Random)
	local height = (top - base) * 2 -- the lower half is under water
	local width = math.max(random:NextNumber(75, 125), height * random:NextNumber(1, 1.25))
	PartKit.blob(folder, Vector3.new(width, height, 50), CFrame.new(x, base, z), faded(palette.grassShadow, fade), FAR)
	PartKit.blob(
		folder,
		Vector3.new(width * 0.72, height * 0.82, 50),
		CFrame.new(x - width * 0.34, base, z + 8),
		faded(palette.grass, fade),
		FAR
	)
	-- A few round trees along the ridge
	for index = 1, 3 do
		local across = (index - 2) * 0.22 + random:NextNumber(-0.05, 0.05)
		local ridge = height / 2 * math.sqrt(1 - (across * 2) ^ 2)
		local size = random:NextNumber(6, 9)
		local place = Vector3.new(x + across * width, base + ridge + size * 0.4, z + 2)
		PartKit.block(folder, Vector3.new(1.2, size, 1.2), CFrame.new(place - Vector3.new(0, size * 0.4, 0)), faded(palette.woodDark, fade), FAR)
		PartKit.blob(folder, Vector3.new(size, size * 0.95, size), CFrame.new(place), faded(palette.palm, fade), FAR)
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

function EnvironmentBuilder.build(track: TrackBuilder.Track, parent: Instance): Environment
	local folder = Instance.new("Folder")
	folder.Name = "Environment"
	local random = Random.new(21)

	local sea = track.lowest - 16
	local first = track.chains[1].top[1].x
	local lastChain = track.chains[#track.chains].top
	local last = lastChain[#lastChain].x

	local sky = buildSky(folder)
	local sun = PartKit.disc(folder, 25, 1, Vector3.zero, Theme.UI.yellow, FAR)
	sun.Material = Enum.Material.Neon
	local glow = PartKit.disc(folder, 33, 1, Vector3.zero, Theme.UI.cream, { shadow = false, transparency = 0.55 })

	-- Two bands of sea: bright near the shore, deeper toward the horizon
	local nearSea = PartKit.block(folder, Vector3.new(1000, 1, 190), CFrame.new(0, sea, -100), palette.oceanLight, FAR)
	local farSea = PartKit.block(folder, Vector3.new(1140, 1, 285), CFrame.new(0, sea, -337), palette.oceanDark, FAR)

	local x = first - 450
	while x < last + 450 do
		buildCloud(folder, x, random:NextNumber(48, 150), random:NextNumber(-440, -340), random:NextNumber(0.95, 1.6), random)
		x += random:NextNumber(75, 130)
	end
	x = first - 300
	while x < last + 300 do
		buildCloud(folder, x, averageHeight(track, x) + random:NextNumber(32, 58), random:NextNumber(-250, -205), random:NextNumber(0.55, 0.9), random)
		x += random:NextNumber(120, 210)
	end
	x = first - 500
	while x < last + 500 do
		buildIsland(folder, x, sea, random:NextNumber(-390, -310), random)
		x += random:NextNumber(150, 240)
	end
	x = first - 160
	while x < last + 160 do
		buildHill(folder, x, sea, averageHeight(track, x) + random:NextNumber(-6, 8), random:NextNumber(-190, -160), 0.42, random)
		x += random:NextNumber(75, 125)
	end
	x = first - 100
	while x < last + 100 do
		buildHill(folder, x, sea, averageHeight(track, x) + random:NextNumber(-7, 3), random:NextNumber(-95, -80), 0.2, random)
		x += random:NextNumber(110, 190)
	end

	x = first - 200
	local sails = { Theme.UI.orange, Theme.UI.red, Theme.UI.yellow }
	local boats = 0
	while x < last + 200 do
		boats += 1
		buildSailboat(folder, x, sea, random:NextNumber(-270, -215), sails[boats % #sails + 1])
		x += random:NextNumber(220, 380)
	end
	local moveGulls = buildGulls(folder, random)

	folder.Parent = parent
	return {
		folder = folder,
		follow = function(cameraX: number, cameraY: number, dt: number)
			moveGulls(cameraX, cameraY, dt)
			sky.CFrame = CFrame.new(cameraX, cameraY, -SKY_DISTANCE)
			local sunPlace = Vector3.new(cameraX + 115, cameraY + 100, -SKY_DISTANCE + 12)
			local facing = CFrame.Angles(0, math.pi / 2, 0)
			sun.CFrame = CFrame.new(sunPlace) * facing
			glow.CFrame = CFrame.new(sunPlace - Vector3.new(0, 0, 4)) * facing
			nearSea.CFrame = CFrame.new(cameraX, sea, -100)
			farSea.CFrame = CFrame.new(cameraX, sea - 0.4, -337)
		end,
	}
end

return EnvironmentBuilder
