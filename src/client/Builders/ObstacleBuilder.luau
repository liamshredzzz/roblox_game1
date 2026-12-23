--!strict
-- Obstacles and coins: how each kind looks, and keeping it where the physics says
-- it is. Only what is near the camera is moved.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ObstacleMotion = require(ReplicatedStorage.Shared.Physics.ObstacleMotion)
local PartKit = require(script.Parent.PartKit)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local TrackBuilder = require(ReplicatedStorage.Shared.Levels.TrackBuilder)

local FRONT = 1.8
local BACK = -11
local MIDDLE = (FRONT + BACK) / 2
local DEPTH = FRONT - BACK
local NEAR = 90 -- studs either side of the camera that are kept up to date
local GONE = 45 -- a collapsed plank is hidden after falling this far

local palette = Theme.World.SunshineShores
local PLAIN: PartKit.Options = { shadow = false }

type Obstacle = TrackBuilder.Obstacle
type Moving = {
	obstacle: Obstacle,
	number: number,
	parts: { BasePart },
	offsets: { CFrame },
	hidden: boolean,
}
type Coin = { parts: { BasePart }, offsets: { CFrame }, x: number, y: number, taken: boolean }

export type Obstacles = {
	-- touched is when each collapsing plank was first ridden on
	update: (cameraX: number, time: number, touched: { [number]: number }) -> (),
	takeCoin: (index: number) -> (),
	resetCoins: () -> (),
}

local ObstacleBuilder = {}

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
	PartKit.block(folder, Vector3.new(width - 0.25, 0.6, DEPTH), CFrame.new(0, top - 0.3, MIDDLE), palette.wood)
	PartKit.block(folder, Vector3.new(width - 0.7, top - bottom - 0.6, DEPTH - 1), CFrame.new(0, (top - 0.6 + bottom) / 2, MIDDLE), palette.woodDark)
	-- A pale stripe on the edge marks planks that will not last.
	PartKit.block(folder, Vector3.new(width - 0.25, 0.3, 0.2), CFrame.new(0, top - 0.3, FRONT + 0.05), Theme.UI.yellow, PLAIN)
end

function draw.platform(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	local width = right - left
	PartKit.block(folder, Vector3.new(width, 0.6, DEPTH), CFrame.new(0, top - 0.3, MIDDLE), Theme.UI.lightBlue)
	PartKit.block(folder, Vector3.new(width - 0.8, top - bottom - 0.6, DEPTH - 1), CFrame.new(0, (top - 0.6 + bottom) / 2, MIDDLE), Theme.UI.slate)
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

function draw.blade(folder: Instance, obstacle: Obstacle)
	local left, right, bottom, top = extent(obstacle)
	PartKit.block(folder, Vector3.new(right - left, top - bottom, 2.4), CFrame.new((left + right) / 2, (top + bottom) / 2, 0), Theme.UI.red)
	PartKit.disc(folder, 1, 3, Vector3.zero, Theme.UI.yellow)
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

function ObstacleBuilder.build(track: TrackBuilder.Track, parent: Instance): Obstacles
	local folder = Instance.new("Folder")
	folder.Name = "Obstacles"

	local moving: { Moving } = {}
	for number, obstacle in track.obstacles do
		local holder = Instance.new("Folder")
		draw[obstacle.look](holder, obstacle)
		local parts, offsets = collect(folder, holder)
		for index, part in parts do
			part.CFrame = CFrame.new(obstacle.x, obstacle.y, 0) * offsets[index]
		end
		if obstacle.motion.kind ~= "still" then
			table.insert(moving, { obstacle = obstacle, number = number, parts = parts, offsets = offsets, hidden = false })
		end
	end
	local coins: { Coin } = {}
	for index, marker in track.coins do
		coins[index] = buildCoin(folder, marker)
	end
	folder.Parent = parent

	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}
	local spin = 0

	local function show(list: { BasePart }, visible: boolean)
		for _, part in list do
			part.Transparency = if visible then 0 else 1
		end
	end

	local function update(cameraX: number, time: number, touched: { [number]: number })
		table.clear(parts)
		table.clear(cframes)
		for _, item in moving do
			local obstacle = item.obstacle
			if math.abs(obstacle.x - cameraX) > NEAR then
				continue
			end
			local touchedAt = touched[item.number]
			local x, y, turn = ObstacleMotion.pose(obstacle.motion, time, touchedAt)
			local hidden = y < -GONE and obstacle.motion.kind == "collapse"
			if hidden ~= item.hidden then
				item.hidden = hidden
				show(item.parts, not hidden)
			end
			if hidden then
				continue
			end
			if touchedAt and obstacle.motion.kind == "collapse" then
				-- Rattle before the drop, tumble during it
				x += 0.12 * math.sin(time * 70 + item.number)
				turn += y * 0.02 * (if item.number % 2 == 0 then 1 else -1)
			end
			local base = CFrame.new(obstacle.x + x, obstacle.y + y, 0) * CFrame.Angles(0, 0, turn)
			for index, part in item.parts do
				table.insert(parts, part)
				table.insert(cframes, base * item.offsets[index])
			end
		end

		spin = (spin + 0.06) % (2 * math.pi)
		for _, coin in coins do
			if not coin.taken and math.abs(coin.x - cameraX) < NEAR then
				-- Coins turn a little out of step, so that a row ripples.
				local base = CFrame.new(coin.x, coin.y, 0) * CFrame.Angles(0, 0.9 * math.sin(spin + coin.x * 0.05), 0)
				for index, part in coin.parts do
					table.insert(parts, part)
					table.insert(cframes, base * coin.offsets[index])
				end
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
