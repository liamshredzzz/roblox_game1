--!strict
-- Obstacles, chases, conveyor arrows and coins: how each kind looks, and keeping it
-- where the physics says it is. Only what is near the camera is moved.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CollisionGeometry = require(ReplicatedStorage.Shared.Physics.CollisionGeometry)
local MotorcycleSimulation = require(ReplicatedStorage.Shared.Physics.MotorcycleSimulation)
local ObstacleMotion = require(ReplicatedStorage.Shared.Physics.ObstacleMotion)
local PartKit = require(script.Parent.PartKit)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local TrackBuilder = require(ReplicatedStorage.Shared.Levels.TrackBuilder)
local WorldTheme = require(ReplicatedStorage.Shared.Config.WorldTheme)

local FRONT = 1.8
local BACK = -11
local MIDDLE = (FRONT + BACK) / 2
local DEPTH = FRONT - BACK
local NEAR = 110 -- studs either side of the camera that are kept up to date
local GONE = 45 -- a collapsed plank is hidden after falling this far

local SAW_TURN = 9 -- radians a second, for show
local STEEL = Color3.fromHex("#737A82") -- of saws
local ARROW_SPACING = 9
local LAVA_WIDTH = 150

-- Of the level being built
local palette = WorldTheme[1]
local world = 1

local PLAIN: PartKit.Options = { shadow = false }

type Obstacle = TrackBuilder.Obstacle
type Moving = {
	obstacle: Obstacle,
	number: number,
	parts: { BasePart },
	offsets: { CFrame },
	hidden: boolean,
	lamps: { BasePart }, -- turn from green to red as a warning
	warned: boolean,
}
-- A row of arrows that slides along a conveyor
type Arrows = { parts: { BasePart }, offsets: { CFrame }, left: number, y: number, length: number, flow: number }
type Pursuer = { parts: { BasePart }, offsets: { CFrame }, chase: CollisionGeometry.Chase, number: number, shown: boolean }
type Coin = { parts: { BasePart }, offsets: { CFrame }, x: number, y: number, taken: boolean }

export type Obstacles = {
	-- touched and chases are the simulation's own: see MotorcycleSimulation
	update: (cameraX: number, time: number, touched: { [number]: number }, chases: { [number]: number }) -> (),
	takeCoin: (index: number) -> (),
	resetCoins: () -> (),
}

-- Called when something falls to bits or blows up
export type Burst = (look: TrackBuilder.Look, x: number, y: number) -> ()

local ObstacleBuilder = {}

local GLOW: PartKit.Options = { shadow = false, material = Enum.Material.Neon }

local function extent(obstacle: Obstacle): (number, number, number, number)
	local left, right = math.huge, -math.huge
	local bottom, top = math.huge, -math.huge
	for _, point in obstacle.points do
		left = math.min(left, point.x)
		right = math.max(right, point.x)
		bottom = math.min(bottom, point.y)
		top = math.max(top, point.y)
	end
	return left, right, bottom, top
end

-- Each of these draws an obstacle around (0, 0); it is moved into place after.
local draw: { [TrackBuilder.Look]: (Instance, Obstacle) -> () } = {}

function draw.plank(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	local width = right - left
	if world == 3 then
		local ice = palette.extras
		PartKit.block(folder, Vector3.new(width - 0.2, 0.6, DEPTH), CFrame.new(0, top - 0.3, MIDDLE), ice.iceHighlight)
		PartKit.block(folder, Vector3.new(width - 0.5, top - bottom - 0.6, DEPTH - 1), CFrame.new(0, (top - 0.6 + bottom) / 2, MIDDLE), ice.ice)
		-- Cracks
		for _, turn in { 0.5, -0.7 } do
			PartKit.block(folder, Vector3.new(0.16, 1.1, 0.2), CFrame.new(turn * 1.6, top - 0.6, FRONT + 0.05) * CFrame.Angles(0, 0, turn), ice.iceShadow, PLAIN)
		end
		return
	end
	PartKit.block(folder, Vector3.new(width - 0.25, 0.6, DEPTH), CFrame.new(0, top - 0.3, MIDDLE), palette.wood)
	PartKit.block(folder, Vector3.new(width - 0.7, top - bottom - 0.6, DEPTH - 1), CFrame.new(0, (top - 0.6 + bottom) / 2, MIDDLE), palette.woodDark)
	-- A pale stripe on the edge marks planks that will not last.
	PartKit.block(folder, Vector3.new(width - 0.25, 0.3, 0.2), CFrame.new(0, top - 0.3, FRONT + 0.05), Theme.UI.yellow, PLAIN)
end

-- Two cables up out of sight
local function hang(folder: Instance, width: number, from: number)
	for _, x in { -width / 2 + 2, width / 2 - 2 } do
		PartKit.block(folder, Vector3.new(0.35, 60, 0.35), CFrame.new(x, from + 30, MIDDLE - 3), palette.woodDark, PLAIN)
	end
end

-- Yellow and black, along the front edge
local function stripes(folder: Instance, left: number, right: number, y: number, height: number, z: number)
	local count = math.max(2, math.floor((right - left) / 2.2))
	local width = (right - left) / count
	for index = 0, count - 1 do
		PartKit.block(
			folder,
			Vector3.new(width, height, 0.2),
			CFrame.new(left + (index + 0.5) * width, y, z),
			if index % 2 == 0 then Theme.UI.yellow else Theme.UI.outline,
			PLAIN
		)
	end
end

function draw.platform(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	local width = right - left
	local middle = (top - 0.6 + bottom) / 2
	if world == 5 then
		-- A slab of rock on a pillar of it
		PartKit.block(folder, Vector3.new(width, 0.6, DEPTH), CFrame.new(0, top - 0.3, MIDDLE), palette.turfHighlight)
		PartKit.block(folder, Vector3.new(width - 0.6, 3, DEPTH - 0.6), CFrame.new(0, top - 2.1, MIDDLE), palette.turfShadow)
		PartKit.block(folder, Vector3.new(width - 8, 40, DEPTH - 2), CFrame.new(0, top - 23, MIDDLE), palette.earth)
		PartKit.block(folder, Vector3.new(width - 9, 0.5, 0.2), CFrame.new(0, top - 4, FRONT - 0.8), palette.extras.lava, GLOW)
		return
	end
	PartKit.block(folder, Vector3.new(width, 0.6, DEPTH), CFrame.new(0, top - 0.3, MIDDLE), if world == 4 then palette.turf elseif world <= 2 then palette.wood else Theme.UI.lightBlue)
	PartKit.block(folder, Vector3.new(width - 0.8, top - bottom - 0.6, DEPTH - 1), CFrame.new(0, middle, MIDDLE), Theme.UI.slate)
	if world > 1 then
		hang(folder, width, top)
	else
		-- A raft, on barrels
		for _, x in { -width * 0.36, 0, width * 0.36 } do
			PartKit.blob(folder, Vector3.new(width * 0.26, 3, 4), CFrame.new(x, bottom - 1, FRONT - 2.4), Theme.UI.orange)
		end
	end
end

function draw.seesaw(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	local width = right - left
	PartKit.block(folder, Vector3.new(width, 0.6, DEPTH), CFrame.new(0, top - 0.3, MIDDLE), Theme.UI.muted)
	PartKit.block(folder, Vector3.new(width - 0.4, top - bottom - 0.6, DEPTH - 0.6), CFrame.new(0, (top - 0.6 + bottom) / 2, MIDDLE), Theme.UI.slate)
	-- Blocks of stone, and a bolt through the middle
	local count = math.floor(width / 6)
	for index = 1, count - 1 do
		PartKit.block(folder, Vector3.new(0.3, top - bottom - 0.6, 0.2), CFrame.new(left + index * width / count, (top - 0.6 + bottom) / 2, FRONT - 0.25), Theme.UI.outline, PLAIN)
	end
	PartKit.disc(folder, 0.9, 0.5, Vector3.new(0, (top + bottom) / 2, FRONT - 0.1), Theme.UI.yellow, PLAIN)
end

function draw.boat(folder: Instance, obstacle: Obstacle)
	local left, right = extent(obstacle)
	local z, depth = MIDDLE, DEPTH - 1
	PartKit.block(folder, Vector3.new(right - left, 0.7, DEPTH), CFrame.new(0, -0.35, MIDDLE), palette.wood)
	-- A hull that narrows to a keel, with a stripe round it
	PartKit.block(folder, Vector3.new(right - left - 1, 2.2, depth), CFrame.new(0, -1.8, z), Theme.UI.red)
	PartKit.block(folder, Vector3.new(right - left - 0.6, 0.7, 0.3), CFrame.new(0, -2.3, FRONT - 0.4), Theme.UI.cream, PLAIN)
	PartKit.block(folder, Vector3.new(right - left - 13, 5, depth), CFrame.new(0, -5.4, z), Theme.UI.navy)
	for _, side in { left + 0.5, right - 0.5 } do
		local inner = side - math.sign(side) * 6
		PartKit.triangle(folder, Vector2.new(side, -2.9), Vector2.new(inner, -2.9), Vector2.new(inner, -7.9), z, depth, Theme.UI.navy)
	end
	-- A cabin and a mast, behind the riding line
	PartKit.block(folder, Vector3.new(9, 6, 3), CFrame.new(left + 9, 3, BACK + 2), Theme.UI.cream)
	PartKit.block(folder, Vector3.new(10.4, 0.8, 4), CFrame.new(left + 9, 6.3, BACK + 2), Theme.UI.red)
	PartKit.disc(folder, 1.1, 0.4, Vector3.new(left + 9, 3.4, BACK + 3.6), Theme.UI.lightBlue, PLAIN)
	PartKit.block(folder, Vector3.new(0.7, 18, 0.7), CFrame.new(2, 9, BACK + 2), palette.woodDark)
	PartKit.triangle(folder, Vector2.new(2.6, 17.5), Vector2.new(2.6, 13.5), Vector2.new(8.5, 15.5), BACK + 2, 0.3, Theme.UI.orange)
end

function draw.lift(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	local width = right - left
	PartKit.block(folder, Vector3.new(width, 0.6, DEPTH), CFrame.new(0, top - 0.3, MIDDLE), Theme.UI.cream)
	PartKit.block(folder, Vector3.new(width - 0.8, top - bottom + 0.6, DEPTH - 1), CFrame.new(0, bottom, MIDDLE), Theme.UI.red)
	stripes(folder, left, right, top - 0.4, 0.5, FRONT + 0.05)
	hang(folder, width, top)
	-- Arrows up its cables show which way it goes
	for _, x in { -width / 2 + 2, width / 2 - 2 } do
		PartKit.block(folder, Vector3.new(1.4, 2.2, 1), CFrame.new(x, top + 6, MIDDLE - 3), Theme.UI.lightBlue, PLAIN)
	end
end

function draw.cart(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	local width = right - left
	PartKit.block(folder, Vector3.new(width, 0.7, DEPTH), CFrame.new(0, top - 0.35, MIDDLE), palette.wood)
	PartKit.block(folder, Vector3.new(width - 1.6, 4, DEPTH - 1.6), CFrame.new(0, bottom - 1, MIDDLE), palette.extras.rust)
	PartKit.block(folder, Vector3.new(width - 1, 0.5, DEPTH - 1.2), CFrame.new(0, bottom - 0.4, MIDDLE), palette.stone)
	for _, x in { -width * 0.34, width * 0.34 } do
		PartKit.disc(folder, 1.8, 0.6, Vector3.new(x, bottom - 3.6, FRONT - 0.6), palette.woodDark)
		PartKit.disc(folder, 0.8, 0.8, Vector3.new(x, bottom - 3.6, FRONT - 0.6), Theme.UI.muted)
	end
end

function draw.piston(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	local width = right - left
	PartKit.block(folder, Vector3.new(width, 0.7, DEPTH), CFrame.new(0, top - 0.35, MIDDLE), palette.turf)
	PartKit.block(folder, Vector3.new(width - 0.4, 2.6, DEPTH - 0.4), CFrame.new(0, bottom - 0.6, MIDDLE), palette.wood)
	stripes(folder, left + 0.4, right - 0.4, bottom - 0.4, 1.1, FRONT)
	PartKit.block(folder, Vector3.new(width * 0.4, 60, DEPTH - 5), CFrame.new(0, bottom - 32, MIDDLE), palette.turfShadow)
	PartKit.block(folder, Vector3.new(width * 0.12, 60, 0.3), CFrame.new(-width * 0.1, bottom - 32, FRONT - 2.3), palette.wood, PLAIN)
end

function draw.gear(folder: Instance, obstacle: Obstacle)
	local radius = obstacle.points[1].y
	PartKit.disc(folder, radius, DEPTH - 3, Vector3.new(0, 0, MIDDLE), palette.extras.hazardOrange)
	PartKit.disc(folder, radius * 0.78, 0.4, Vector3.new(0, 0, FRONT - 1.4), palette.stone, PLAIN)
	PartKit.disc(folder, radius * 0.3, 0.8, Vector3.new(0, 0, FRONT - 1.3), palette.turf, PLAIN)
	for index = 0, 2 do
		local turn = CFrame.Angles(0, 0, index * math.pi / 3)
		PartKit.block(folder, Vector3.new(radius * 1.6, radius * 0.13, 0.6), CFrame.new(0, 0, FRONT - 1.3) * turn, palette.extras.hazardOrange, PLAIN)
	end
	-- Teeth, just inside the rim that the wheels ride on
	for index = 0, 11 do
		local turn = CFrame.Angles(0, 0, index * math.pi / 6)
		PartKit.block(folder, Vector3.new(radius * 0.17, radius * 0.24, 0.6), turn * CFrame.new(0, radius * 0.87, FRONT - 1.1), palette.turf, PLAIN)
	end
end

local carriageColors = { Theme.UI.red, Theme.UI.lightBlue, Theme.UI.green, Theme.UI.orange }

function draw.carriage(folder: Instance, obstacle: Obstacle)
	local points = obstacle.points
	local left, right, bottom = extent(obstacle)
	local color = carriageColors[math.floor(math.abs(obstacle.x) / 60) % #carriageColors + 1]
	PartKit.block(folder, Vector3.new(right - left, -bottom, DEPTH - 1), CFrame.new((left + right) / 2, bottom / 2, MIDDLE), color)
	-- The roof, and the ramp at the front of it
	for index = 2, 5 do
		local a, b = points[index - 1], points[index]
		local dx, dy = b.x - a.x, b.y - a.y
		if dy > 0 then
			PartKit.triangle(folder, Vector2.new(a.x, a.y), Vector2.new(b.x, a.y), Vector2.new(b.x, b.y), MIDDLE, DEPTH - 1, color)
			if a.y > 0.1 then
				PartKit.block(folder, Vector3.new(dx, a.y, DEPTH - 1), CFrame.new((a.x + b.x) / 2, a.y / 2, MIDDLE), color)
			end
		end
		PartKit.block(
			folder,
			Vector3.new(math.sqrt(dx * dx + dy * dy) + 0.1, 0.7, DEPTH),
			CFrame.new((a.x + b.x) / 2, (a.y + b.y) / 2, MIDDLE) * CFrame.Angles(0, 0, math.atan2(dy, dx)) * CFrame.new(0, -0.35, 0),
			Theme.UI.cream
		)
	end
	for x = left + 5, right - 5, 8 do
		PartKit.block(folder, Vector3.new(4.6, 3, 0.3), CFrame.new(x, -3.4, FRONT - 0.5), Theme.UI.navy, PLAIN)
	end
	PartKit.block(folder, Vector3.new(right - left, 0.7, 0.4), CFrame.new((left + right) / 2, -6.2, FRONT - 0.5), Theme.UI.yellow, PLAIN)
	for _, x in { left + 6, left + 11, right - 11, right - 6 } do
		PartKit.disc(folder, 1.9, 0.8, Vector3.new(x, bottom - 0.6, FRONT - 0.8), Theme.UI.outline)
		PartKit.disc(folder, 0.9, 1, Vector3.new(x, bottom - 0.6, FRONT - 0.8), Theme.UI.muted, PLAIN)
	end
end

function draw.booster(folder: Instance, obstacle: Obstacle)
	local points = obstacle.points
	local a, b = points[1], points[4]
	local frame = CFrame.new((a.x + b.x) / 2, (a.y + b.y) / 2, 0) * CFrame.Angles(0, 0, math.atan2(b.y - a.y, b.x - a.x))
	local length = math.sqrt((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2)
	PartKit.block(folder, Vector3.new(length, 0.3, DEPTH), frame * CFrame.new(0, 0.1, MIDDLE), Theme.UI.navy)
	local function corner(x: number, y: number): Vector2
		local place = (frame * CFrame.new(x, y, 0)).Position
		return Vector2.new(place.X, place.Y)
	end
	for index = -1, 1 do
		-- An arrow lying across the strip, and one glowing on its edge
		local x = index * 3.2
		PartKit.block(folder, Vector3.new(1.1, 0.12, DEPTH - 1), frame * CFrame.new(x, 0.26, MIDDLE), Theme.UI.lightBlue, GLOW)
		PartKit.triangle(folder, corner(x - 0.7, -1.4), corner(x - 0.7, 0.4), corner(x + 1, -0.5), FRONT + 0.4, 0.3, Theme.UI.yellow, GLOW)
	end
end

function draw.spring(folder: Instance, obstacle: Obstacle)
	local left, right = extent(obstacle)
	local width = right - left
	PartKit.block(folder, Vector3.new(width - 1.4, 0.35, DEPTH - 4), CFrame.new(0, 0.52, MIDDLE), Theme.UI.red)
	PartKit.block(folder, Vector3.new(width - 1, 0.35, DEPTH - 3.6), CFrame.new(0, 0.17, MIDDLE), Theme.UI.navy)
	for _, x in { -width * 0.2, width * 0.2 } do
		PartKit.disc(folder, 0.3, 0.3, Vector3.new(x, 0.52, FRONT - 1.8), Theme.UI.yellow, PLAIN)
	end
end

function draw.ramp(folder: Instance, obstacle: Obstacle)
	local points = obstacle.points
	local last = points[#points - 1]
	for index = 2, #points - 1 do
		local a, b = points[index - 1], points[index]
		PartKit.triangle(
			folder,
			Vector2.new(a.x, a.y),
			Vector2.new(b.x, a.y),
			Vector2.new(b.x, b.y),
			MIDDLE,
			DEPTH - 2,
			palette.wood
		)
		if a.y > 0.05 then
			PartKit.block(folder, Vector3.new(b.x - a.x, a.y, DEPTH - 2), CFrame.new((a.x + b.x) / 2, a.y / 2, MIDDLE), palette.wood)
		end
		PartKit.block(
			folder,
			Vector3.new(0.18, math.max(0.2, b.y - 0.3), 0.2),
			CFrame.new(b.x - 0.4, b.y / 2 - 0.1, FRONT - 0.95),
			palette.woodDark,
			PLAIN
		)
	end
	PartKit.block(folder, Vector3.new(0.6, last.y, DEPTH - 1.6), CFrame.new(last.x + 0.3, last.y / 2, MIDDLE), Theme.UI.orange)
end

function draw.bumper(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	local middle = (top + bottom) / 2
	local radius = (right - left) / 2
	PartKit.rod(folder, 0.25, Vector3.new(0, 0, -0.5), Vector3.new(0, top, -0.5), palette.woodDark)
	PartKit.disc(folder, radius, 3.4, Vector3.new(0, middle, -0.4), Theme.UI.red)
	PartKit.disc(folder, radius * 0.7, 3.6, Vector3.new(0, middle, -0.4), Theme.UI.cream)
	PartKit.disc(folder, radius * 0.4, 3.8, Vector3.new(0, middle, -0.4), Theme.UI.red)
end

function draw.wreckingBall(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	local middle, radius = (top + bottom) / 2, (right - left) / 2
	for y = top, -1.5, 2.2 do
		PartKit.block(folder, Vector3.new(0.6, 1.8, 0.6), CFrame.new(0, y + 0.9, -0.5), palette.woodDark, PLAIN)
	end
	PartKit.ball(folder, radius, Vector3.new(0, middle, -0.4), Theme.UI.outline)
	PartKit.block(folder, Vector3.new(2, 1.2, 2), CFrame.new(0, top, -0.4), Theme.UI.muted)
	PartKit.disc(folder, radius * 0.5, 0.6, Vector3.new(0, middle, radius * 0.75), Theme.UI.red, PLAIN)
	PartKit.blob(folder, Vector3.new(radius * 0.6, radius * 0.4, 0.5), CFrame.new(-radius * 0.4, middle + radius * 0.5, radius * 0.6), Theme.UI.muted, PLAIN)
end

function draw.saw(folder: Instance, obstacle: Obstacle)
	local radius = obstacle.points[1].y
	for index = 0, 9 do
		local turn = index * math.pi / 5
		PartKit.triangle(
			folder,
			Vector2.new(math.cos(turn) * radius * 0.82, math.sin(turn) * radius * 0.82),
			Vector2.new(math.cos(turn + 0.5) * radius * 0.82, math.sin(turn + 0.5) * radius * 0.82),
			Vector2.new(math.cos(turn + 0.5) * radius * 1.08, math.sin(turn + 0.5) * radius * 1.08),
			0,
			0.7,
			STEEL:Lerp(Theme.UI.cream, 0.45)
		)
	end
	PartKit.disc(folder, radius * 0.88, 0.8, Vector3.zero, STEEL)
	PartKit.disc(folder, radius * 0.55, 1, Vector3.zero, STEEL:Lerp(Theme.UI.outline, 0.25))
	PartKit.disc(folder, radius * 0.2, 1.2, Vector3.zero, Theme.UI.outline)
end

function draw.crusher(folder: Instance, obstacle: Obstacle)
	local left, right, bottom = extent(obstacle)
	local width = right - left
	PartKit.block(folder, Vector3.new(width, 5, DEPTH - 1), CFrame.new(0, bottom + 2.5, MIDDLE), palette.extras.hazard or Theme.UI.red)
	stripes(folder, left, right, bottom + 0.8, 1.6, FRONT - 0.3)
	PartKit.block(folder, Vector3.new(width * 0.45, 46, DEPTH - 6), CFrame.new(0, bottom + 28, MIDDLE), palette.wood)
	PartKit.block(folder, Vector3.new(width + 1.4, 1.4, DEPTH), CFrame.new(0, bottom + 5.4, MIDDLE), palette.woodDark)
	PartKit.disc(folder, 1.1, 0.6, Vector3.new(0, bottom + 3.2, FRONT - 0.2), Theme.UI.green, GLOW).Name = "Lamp"
end

function draw.icicle(folder: Instance, _: Obstacle)
	local ice = palette.extras
	PartKit.triangle(folder, Vector2.new(-1.5, 8), Vector2.new(1.5, 8), Vector2.new(0, 0), 0, 2.4, ice.ice or Theme.UI.lightBlue)
	PartKit.triangle(folder, Vector2.new(-0.9, 7.6), Vector2.new(0.1, 7.6), Vector2.new(-0.1, 2.4), 0.3, 2.4, ice.iceHighlight or Theme.UI.cream, PLAIN)
end

function draw.rock(folder: Instance, _: Obstacle)
	local extras = palette.extras
	PartKit.ball(folder, 2.8, Vector3.zero, palette.earth)
	PartKit.blob(folder, Vector3.new(4.4, 3.6, 5.4), CFrame.new(-0.3, 0.6, 0.4), palette.turfShadow)
	for _, turn in { 0.3, 1.5, -0.8 } do
		PartKit.block(folder, Vector3.new(0.4, 3.4, 0.4), CFrame.new(0, 0, 2.9) * CFrame.Angles(0, 0, turn), extras.lava or Theme.UI.orange, GLOW)
	end
	-- Fire streaming up behind it
	PartKit.triangle(folder, Vector2.new(-2.2, 1.6), Vector2.new(2.2, 1.6), Vector2.new(0, 9), -0.6, 1.6, extras.lava or Theme.UI.orange, GLOW)
	PartKit.triangle(folder, Vector2.new(-1.2, 1.8), Vector2.new(1.2, 1.8), Vector2.new(0, 6.4), 0.4, 1.6, extras.lavaYellow or Theme.UI.yellow, GLOW)
end

function draw.tnt(folder: Instance, _: Obstacle)
	-- Its outline is the blast; the crate stands behind the riding line.
	local z = -5
	for index = -1, 1 do
		PartKit.rod(folder, 0.85, Vector3.new(index * 1.7, -2, z), Vector3.new(index * 1.7, 2, z), Theme.UI.red)
	end
	PartKit.block(folder, Vector3.new(5.6, 1.5, 2.2), CFrame.new(0, 0, z), Theme.UI.cream)
	for index = -1, 1 do
		-- T, N, T
		if index == 0 then
			PartKit.block(folder, Vector3.new(0.22, 0.9, 0.2), CFrame.new(-0.35, 0, z + 1.2), Theme.UI.outline, PLAIN)
			PartKit.block(folder, Vector3.new(0.22, 0.9, 0.2), CFrame.new(0.35, 0, z + 1.2), Theme.UI.outline, PLAIN)
			PartKit.block(folder, Vector3.new(0.2, 1, 0.2), CFrame.new(0, 0, z + 1.2) * CFrame.Angles(0, 0, 0.65), Theme.UI.outline, PLAIN)
		else
			PartKit.block(folder, Vector3.new(1, 0.22, 0.2), CFrame.new(index * 1.6, 0.35, z + 1.2), Theme.UI.outline, PLAIN)
			PartKit.block(folder, Vector3.new(0.22, 0.9, 0.2), CFrame.new(index * 1.6, 0, z + 1.2), Theme.UI.outline, PLAIN)
		end
	end
	PartKit.rod(folder, 0.12, Vector3.new(0, 2, z), Vector3.new(0.7, 3.4, z), Theme.UI.outline, PLAIN)
	PartKit.ball(folder, 0.6, Vector3.new(0.7, 3.6, z), Theme.UI.green, GLOW).Name = "Lamp"
end

-- A crate hung under a bridge
function draw.charge(folder: Instance, _: Obstacle)
	PartKit.block(folder, Vector3.new(4.4, 4.4, 4.4), CFrame.new(0, 0, -0.6) * CFrame.Angles(0, 0, 0.12), Theme.UI.red)
	PartKit.block(folder, Vector3.new(4.7, 1.5, 4.7), CFrame.new(0, 0, -0.6) * CFrame.Angles(0, 0, 0.12), Theme.UI.cream)
	for index = -1, 1 do
		PartKit.block(folder, Vector3.new(0.4, 0.9, 0.2), CFrame.new(index * 1.2, index * 0.14, 1.85) * CFrame.Angles(0, 0, 0.12), Theme.UI.outline, PLAIN)
	end
	PartKit.block(folder, Vector3.new(0.3, 5, 0.3), CFrame.new(0, 3, -0.6), palette.woodDark, PLAIN)
	PartKit.ball(folder, 0.6, Vector3.new(1.4, 2.8, 1.4), Theme.UI.green, GLOW).Name = "Lamp"
end

function draw.snowball(folder: Instance, _: Obstacle)
	PartKit.ball(folder, 3, Vector3.zero, palette.turf)
	for index = 0, 2 do
		local turn = index * 2.1
		PartKit.blob(folder, Vector3.new(2, 1.4, 1), CFrame.new(math.cos(turn) * 1.7, math.sin(turn) * 1.7, 2.1), palette.turfShadow, PLAIN)
	end
end

function draw.geyser(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	local width, height = right - left, top - bottom
	local extras = palette.extras
	PartKit.block(folder, Vector3.new(width, height, 5), CFrame.new(0, (top + bottom) / 2, -0.5), extras.lava or Theme.UI.orange, GLOW)
	PartKit.block(folder, Vector3.new(width * 0.45, height, 5.4), CFrame.new(0, (top + bottom) / 2, -0.5), extras.lavaYellow or Theme.UI.yellow, GLOW)
	for index = -1, 1 do
		PartKit.ball(folder, width * 0.42, Vector3.new(index * width * 0.42, top - 0.6 - math.abs(index), -0.5), extras.lava or Theme.UI.orange, GLOW)
	end
end

function draw.blade(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	PartKit.block(folder, Vector3.new(right - left, top - bottom, 2.4), CFrame.new((left + right) / 2, (top + bottom) / 2, 0), Theme.UI.red)
	PartKit.disc(folder, 1, 3, Vector3.zero, Theme.UI.yellow)
end

-- Things that stay put while the obstacle moves: marks on the ground where it will
-- land, and what it hangs from. Lamps among them turn red as a warning.
local function drawAround(folder: Instance, obstacle: Obstacle): { BasePart }
	local motion = obstacle.motion
	local lamps: { BasePart } = {}
	if motion.kind == "drop" then
		local ground = obstacle.y - motion.height
		if obstacle.look == "icicle" then
			PartKit.block(folder, Vector3.new(9, 3, 9), CFrame.new(obstacle.x, obstacle.y + 9, -3.5), palette.turf)
			PartKit.block(folder, Vector3.new(7, 2, 8), CFrame.new(obstacle.x, obstacle.y + 7.4, -4), palette.extras.ice or palette.stone)
			PartKit.block(folder, Vector3.new(3, motion.height + 12, 2), CFrame.new(obstacle.x + 2.5, ground + motion.height / 2 + 4, -9), palette.stone)
		end
		table.insert(lamps, PartKit.block(folder, Vector3.new(7, 0.25, 9), CFrame.new(obstacle.x, ground + 0.15, -2.6), Theme.UI.yellow, GLOW))
	elseif motion.kind == "cross" then
		table.insert(lamps, PartKit.block(folder, Vector3.new(7, 0.25, 9), CFrame.new(obstacle.x, obstacle.y - 2.85, -2.6), Theme.UI.yellow, GLOW))
	elseif obstacle.look == "cart" and motion.kind == "slide" then
		local left, right, bottom = extent(obstacle)
		local from, to = obstacle.x + left, obstacle.x + right + motion.dx
		if motion.dy == 0 then
			PartKit.block(folder, Vector3.new(to - from, 0.8, 5), CFrame.new((from + to) / 2, obstacle.y + bottom - 5.8, MIDDLE), palette.woodDark)
			for _, x in { from + 3, (from + to) / 2, to - 3 } do
				PartKit.block(folder, Vector3.new(1.4, 60, 1.4), CFrame.new(x, obstacle.y + bottom - 36, MIDDLE), palette.woodDark)
			end
		end
	elseif obstacle.look == "seesaw" then
		-- The trestle it tips on
		for _, side in { -1, 1 } do
			for _, z in { FRONT - 2, BACK + 2 } do
				PartKit.rod(
					folder,
					0.6,
					Vector3.new(obstacle.x, obstacle.y - 1, z),
					Vector3.new(obstacle.x + side * 9, obstacle.y - 40, z),
					palette.woodDark
				)
			end
		end
		PartKit.block(folder, Vector3.new(7.4, 0.9, DEPTH - 3), CFrame.new(obstacle.x, obstacle.y - 14, MIDDLE), palette.woodDark)
	elseif obstacle.look == "wreckingBall" or obstacle.look == "bumper" then
		PartKit.block(folder, Vector3.new(7, 1.2, 3), CFrame.new(obstacle.x, obstacle.y + 0.4, -3), palette.woodDark)
		PartKit.disc(folder, 0.9, 2, Vector3.new(obstacle.x, obstacle.y, -0.8), Theme.UI.yellow)
	end
	return lamps
end

-- What comes after the rider, drawn around the point where it touches the track
local function drawChase(folder: Instance, chase: CollisionGeometry.Chase, random: Random)
	if chase.kind == "boulder" then
		local radius = MotorcycleSimulation.BOULDER_RADIUS
		PartKit.ball(folder, radius, Vector3.zero, palette.earth)
		for index = 0, 6 do
			local turn = index * 0.9
			local out = radius * (0.3 + 0.45 * (index % 2))
			PartKit.blob(
				folder,
				Vector3.new(3.4, 2.6, 1.6),
				CFrame.new(math.cos(turn) * out, math.sin(turn) * out, math.sqrt(radius * radius - out * out) - 0.4),
				if index % 3 == 0 then palette.turfHighlight else palette.stone,
				PLAIN
			)
		end
	elseif chase.kind == "avalanche" then
		-- In the volcano it is a wave of ash and lava.
		local pale = if world == 5 then palette.dust else palette.turf
		local dark = if world == 5 then palette.extras.lavaGlow else palette.turfShadow
		PartKit.block(folder, Vector3.new(50, 60, 16), CFrame.new(-33, -8, -4), pale)
		for index = 0, 15 do
			local row = index % 4
			local size = random:NextNumber(9, 14)
			PartKit.ball(
				folder,
				size / 2,
				Vector3.new(-size / 2 - row * 2.6 + random:NextNumber(-1, 1), row * 6.4 + random:NextNumber(-3, 3), random:NextNumber(-7, 3)),
				if index % 3 == 2 then dark else pale
			)
		end
	else
		PartKit.block(folder, Vector3.new(LAVA_WIDTH, 60, DEPTH + 6), CFrame.new(0, -30, MIDDLE), palette.extras.lava or Theme.UI.orange, GLOW)
		PartKit.block(folder, Vector3.new(LAVA_WIDTH, 0.9, DEPTH + 6.4), CFrame.new(0, -0.4, MIDDLE), palette.extras.lavaYellow or Theme.UI.yellow, GLOW)
		for index = 0, 9 do
			PartKit.ball(folder, random:NextNumber(0.9, 2), Vector3.new((index / 9 - 0.5) * LAVA_WIDTH * 0.8, 0, FRONT + 1.6), palette.extras.lavaYellow or Theme.UI.yellow, GLOW)
		end
	end
end

local function collect(folder: Instance, holder: Instance): ({ BasePart }, { CFrame })
	local parts: { BasePart }, offsets: { CFrame } = {}, {}
	for _, child in holder:GetChildren() do
		if child:IsA("BasePart") then
			table.insert(parts, child)
			table.insert(offsets, child.CFrame)
			child.Parent = folder
		end
	end
	holder:Destroy()
	return parts, offsets
end

local function buildCoin(folder: Instance, marker: TrackBuilder.Marker): Coin
	local holder = Instance.new("Folder")
	PartKit.disc(holder, 1.05, 0.34, Vector3.zero, Theme.UI.orange, PLAIN)
	PartKit.disc(holder, 0.8, 0.42, Vector3.zero, Theme.UI.yellow, PLAIN)
	local parts, offsets = collect(folder, holder)
	return { parts = parts, offsets = offsets, x = marker.x, y = marker.y, taken = false }
end

-- Arrows for a conveyor, drawn once and then slid along it
local function buildArrows(folder: Instance, chain: TrackBuilder.Chain): Arrows?
	local flow = if chain.surface then chain.surface.flow else nil
	local first, last = chain.top[1], chain.top[#chain.top]
	if not flow or math.abs(last.y - first.y) > 0.1 then
		return nil
	end
	local holder = Instance.new("Folder")
	local length = last.x - first.x
	local count = math.max(1, math.floor(length / ARROW_SPACING))
	local side = if flow > 0 then 1 else -1
	local color = if flow > 0 then Theme.UI.green else Theme.UI.red
	for index = 0, count - 1 do
		local x = index * length / count
		PartKit.triangle(holder, Vector2.new(x - side, -0.05), Vector2.new(x - side, -1.75), Vector2.new(x + side * 1.6, -0.9), FRONT - 0.9, 0.5, color, GLOW)
		PartKit.block(holder, Vector3.new(1.2, 0.12, DEPTH - 5), CFrame.new(x, 0.06, MIDDLE), color, GLOW)
	end
	local parts, offsets = collect(folder, holder)
	return { parts = parts, offsets = offsets, left = first.x, y = first.y, length = length, flow = flow }
end

local function show(list: { BasePart }, visible: boolean)
	for _, part in list do
		part.Transparency = if visible then 0 else 1
	end
end

function ObstacleBuilder.build(track: TrackBuilder.Track, parent: Instance, worldNumber: number, burst: Burst): Obstacles
	world = worldNumber
	palette = WorldTheme[world]
	local folder = Instance.new("Folder")
	folder.Name = "Obstacles"

	local moving: { Moving } = {}
	for number, obstacle in track.obstacles do
		local holder = Instance.new("Folder")
		draw[obstacle.look](holder, obstacle)
		local parts, offsets = collect(folder, holder)
		local lamps = drawAround(folder, obstacle)
		for index, part in parts do
			part.CFrame = CFrame.new(obstacle.x, obstacle.y, 0) * offsets[index]
			if part.Name == "Lamp" then
				table.insert(lamps, part)
			end
		end
		if obstacle.motion.kind ~= "still" then
			table.insert(moving, {
				obstacle = obstacle,
				number = number,
				parts = parts,
				offsets = offsets,
				hidden = false,
				lamps = lamps,
				warned = false,
			})
		end
	end

	local belts: { Arrows } = {}
	for _, chain in track.chains do
		local arrows = buildArrows(folder, chain)
		if arrows then
			table.insert(belts, arrows)
		end
	end

	local pursuers: { Pursuer } = {}
	local random = Random.new(5)
	for number, chase in track.chases do
		local holder = Instance.new("Folder")
		drawChase(holder, chase, random)
		local parts, offsets = collect(folder, holder)
		show(parts, false)
		pursuers[number] = { parts = parts, offsets = offsets, chase = chase, number = number, shown = false }
	end

	local coins: { Coin } = {}
	for index, marker in track.coins do
		coins[index] = buildCoin(folder, marker)
	end
	folder.Parent = parent

	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	local spin = 0

	local function move(list: { BasePart }, offsets: { CFrame }, base: CFrame)
		for index, part in list do
			table.insert(parts, part)
			table.insert(cframes, base * offsets[index])
		end
	end

	local function updateObstacle(item: Moving, cameraX: number, time: number, touchedAt: number?)
		local obstacle, motion = item.obstacle, item.obstacle.motion
		local x, y, turn, z = ObstacleMotion.pose(motion, time, touchedAt)
		if math.abs(obstacle.x + x - cameraX) > NEAR then
			return
		end
		local hidden = ObstacleMotion.isGone(motion, time, touchedAt) or (y < -GONE and motion.kind == "collapse")
		if hidden ~= item.hidden then
			item.hidden = hidden
			show(item.parts, not hidden)
			if hidden and (motion.kind == "drop" or motion.kind == "blast") then
				burst(obstacle.look, obstacle.x, obstacle.y + y)
			end
		end
		-- Lamps blink quickly once there is something to warn about.
		local warned = ObstacleMotion.isWarning(motion, time, touchedAt) and time * 12 % 2 < 1.4
		if warned ~= item.warned then
			item.warned = warned
			local calm = if motion.kind == "stamp" or motion.kind == "blast" then Theme.UI.green else Theme.UI.yellow
			for _, lamp in item.lamps do
				lamp.Color = if warned then Theme.UI.red else calm
			end
		end
		if hidden then
			return
		end
		if touchedAt and motion.kind == "collapse" then
			-- Rattle before the drop, tumble during it
			x += 0.12 * math.sin(time * 70 + item.number)
			turn += y * 0.02 * (if item.number % 2 == 0 then 1 else -1)
		elseif touchedAt and motion.kind == "drop" and y == 0 then
			x += 0.18 * math.sin(time * 60)
		elseif obstacle.look == "saw" then
			turn -= time * SAW_TURN
		end
		move(item.parts, item.offsets, CFrame.new(obstacle.x + x, obstacle.y + y, z) * CFrame.Angles(0, 0, turn))
	end

	local function updateChase(pursuer: Pursuer, cameraX: number, time: number, at: number?)
		if (at ~= nil) ~= pursuer.shown then
			pursuer.shown = at ~= nil
			show(pursuer.parts, pursuer.shown)
		end
		if not at then
			return
		end
		local chase = pursuer.chase
		if chase.kind == "lava" then
			move(pursuer.parts, pursuer.offsets, CFrame.new(cameraX, at + 0.3 * math.sin(time * 3), 0))
		elseif chase.kind == "boulder" then
			local radius = MotorcycleSimulation.BOULDER_RADIUS
			local x = at - radius
			local y = CollisionGeometry.chaseHeight(chase, x) + radius + math.abs(math.sin(time * 7)) * 0.8
			move(pursuer.parts, pursuer.offsets, CFrame.new(x, y, -1) * CFrame.Angles(0, 0, -x / radius))
		else
			local y = CollisionGeometry.chaseHeight(chase, at)
			for index, part in pursuer.parts do
				-- Every lump heaves in its own time.
				local heave = if index == 1 then 0 else math.sin(time * 9 + index * 1.7)
				table.insert(parts, part)
				table.insert(cframes, CFrame.new(at + heave, y + heave * 0.8, 0) * pursuer.offsets[index])
			end
		end
	end

	local function update(cameraX: number, time: number, touched: { [number]: number }, chases: { [number]: number })
		table.clear(parts)
		table.clear(cframes)
		for _, item in moving do
			updateObstacle(item, cameraX, time, touched[item.number])
		end
		for _, pursuer in pursuers do
			updateChase(pursuer, cameraX, time, chases[pursuer.number])
		end
		for _, belt in belts do
			if belt.left < cameraX + NEAR and belt.left + belt.length > cameraX - NEAR then
				for index, part in belt.parts do
					local offset = belt.offsets[index]
					local along = (offset.X + belt.flow * time) % belt.length
					table.insert(parts, part)
					table.insert(cframes, CFrame.new(belt.left + along - offset.X, belt.y, 0) * offset)
				end
			end
		end

		spin = (spin + 0.06) % (2 * math.pi)
		for _, coin in coins do
			if not coin.taken and math.abs(coin.x - cameraX) < NEAR then
				-- Coins turn a little out of step, so that a row ripples.
				move(coin.parts, coin.offsets, CFrame.new(coin.x, coin.y, 0) * CFrame.Angles(0, 0.9 * math.sin(spin + coin.x * 0.05), 0))
			end
		end
		if #parts > 0 then
			Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end

	return {
		update = update,
		takeCoin = function(index: number)
			coins[index].taken = true
			show(coins[index].parts, false)
		end,
		resetCoins = function()
			for _, coin in coins do
				if coin.taken then
					coin.taken = false
					show(coin.parts, true)
				end
			end
		end,
	}
end

return ObstacleBuilder
