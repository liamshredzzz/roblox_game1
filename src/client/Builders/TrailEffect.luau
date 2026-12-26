--!strict
-- The trails sold in the shop. Each remembers where the back of the bike has just
-- been and draws something along that line, which loops round when the bike flips.

local PiecePool = require(script.Parent.PiecePool)

export type Trail = {
	-- Where the back of the bike is now. A drift slides everything left at that many
	-- studs a second, for a bike that is riding on the spot.
	update: (x: number, y: number, dt: number, drift: number?) -> (),
	-- Lets what is there die away, with nothing new
	fade: (dt: number) -> (),
	clear: () -> (),
	destroy: () -> (),
}

type Point = { x: number, y: number, age: number }
-- Draws a line of points, newest first. Fresh is 1 for a new point and 0 for one
-- about to go.
type Draw = (points: { Point }, fresh: { number }, clock: number) -> ()
type Style = (parent: Instance) -> Draw

local LIFE = 0.6 -- seconds
local SPACING = 1.5 -- studs
local MOST = 24
local JUMP = 14 -- studs in one step: the bike has been put somewhere else
local Z = -0.9 -- behind the bike
local NEON = Enum.Material.Neon

local hex = Color3.fromHex
local p = Vector3.new

local TrailEffect = {}

-- The direction across the line at a point
local function across(points: { Point }, index: number): Vector3
	local a, b = points[math.max(index - 1, 1)], points[math.min(index + 1, #points)]
	local along = p(a.x - b.x, a.y - b.y, 0)
	return if along.Magnitude > 0.01 then p(-along.Y, along.X, 0).Unit else Vector3.yAxis
end

local styles: { [string]: Style } = {
	fireTrail = function(parent)
		local flames = PiecePool(parent, "blob", MOST * 2, NEON)
		local cores = PiecePool(parent, "blob", MOST, NEON)
		local hot, warm, cool, core = hex("#FFB21A"), hex("#FF6A14"), hex("#C4240F"), hex("#FFF0A0")
		return function(points: { Point }, fresh: { number }, clock: number)
			flames.begin()
			cores.begin()
			for index, point in points do
				local f = fresh[index]
				local flicker = math.sin(clock * 27 + index * 2.3)
				local color = if f > 0.5 then warm:Lerp(hot, f * 2 - 1) else cool:Lerp(warm, f * 2)
				local rise = (1 - f) * 2.2
				local size = 0.5 + 1.7 * math.sqrt(f)
				-- Two tongues to each point, licking up and away
				for tongue = -1, 1, 2 do
					local sway = flicker * 0.35 * tongue
					flames.put(
						CFrame.new(point.x - sway, point.y + rise * (1 + 0.35 * tongue) + sway, Z - 0.2 * tongue) * CFrame.Angles(0, 0, 0.5 * tongue + flicker * 0.3),
						p(size * 1.25, size * (0.8 + 0.2 * flicker), 0.7),
						color,
						(1 - f) * 0.75
					)
				end
				if f > 0.45 then
					cores.put(CFrame.new(point.x, point.y + rise * 0.6, Z + 0.55), p(size * 0.8, size * 0.45, 0.4), core, 0.1)
				end
			end
			flames.finish()
			cores.finish()
		end
	end,

	lightningTrail = function(parent)
		local bolts = PiecePool(parent, "rod", MOST * 2, NEON)
		local glow = PiecePool(parent, "rod", MOST * 2, NEON)
		local blue, white = hex("#2F8BFF"), hex("#F2FBFF")
		-- The same crooked line for a moment, and then another
		local function jag(seed: number): number
			return (math.sin(seed * 78.233) * 43758.5453) % 1 * 2 - 1
		end
		return function(points: { Point }, fresh: { number }, clock: number)
			bolts.begin()
			glow.begin()
			local flash = math.floor(clock * 20)
			for strand = 1, 2 do
				local last: Vector3? = nil
				for index = 1, #points, 2 do
					local point, f = points[index], fresh[index]
					local reach = if index == 1 then 0 else 0.5 + 0.9 * (1 - f)
					local off = across(points, index) * jag(index * 3.1 + flash * 1.7 + strand * 11) * reach
					local at = p(point.x, point.y, Z) + off
					if last then
						local width = 0.12 + 0.2 * f
						bolts.line(last + p(0, 0, 0.3), at + p(0, 0, 0.3), width, white, (1 - f) * 0.5)
						glow.line(last, at, width * 2.6, blue, 0.35 + (1 - f) * 0.5)
						-- A short fork now and then
						if jag(index + flash * 2.3 + strand) > 0.35 then
							bolts.line(at, at + p(jag(index + flash) * 1.4, jag(index * 2 + flash) * 1.8, 0), width * 0.6, white, 0.2)
						end
					end
					last = at
				end
			end
			bolts.finish()
			glow.finish()
		end
	end,

	rainbowTrail = function(parent)
		local colors = { hex("#FF3B3B"), hex("#FF9A2E"), hex("#FFE23D"), hex("#3EDB66"), hex("#37A6FF"), hex("#A24DFF") }
		local band = 0.34
		local ribbons = PiecePool(parent, "block", (MOST // 2 + 1) * #colors, Enum.Material.SmoothPlastic)
		return function(points: { Point }, fresh: { number })
			ribbons.begin()
			for index = 1, #points - 1, 2 do
				local after = math.min(index + 2, #points)
				local a, b = points[index], points[after]
				local from, to = across(points, index), across(points, after)
				for number, color in colors do
					local side = (3.5 - number) * band
					ribbons.line(
						p(a.x, a.y, Z) + from * side,
						p(b.x, b.y, Z) + to * side,
						band * 1.06,
						color,
						(1 - fresh[after]) * 0.7
					)
				end
			end
			ribbons.finish()
		end
	end,

	lavaTrail = function(parent)
		local core = PiecePool(parent, "rod", MOST, NEON)
		local crust = PiecePool(parent, "blob", MOST * 2, Enum.Material.Slate)
		local drips = PiecePool(parent, "blob", MOST, NEON)
		local bright, deep, rock = hex("#FFC02E"), hex("#E8380D"), hex("#3A1A14")
		return function(points: { Point }, fresh: { number }, clock: number)
			core.begin()
			crust.begin()
			drips.begin()
			for index, point in points do
				local f = fresh[index]
				local before = points[index - 1]
				local width = 0.35 + 1.05 * f
				if before then
					core.line(p(before.x, before.y, Z), p(point.x, point.y, Z), width, deep:Lerp(bright, f * f), (1 - f) * 0.3)
				end
				-- Lumps of rock forming along both edges as it cools
				local side = across(points, index)
				for edge = -1, 1, 2 do
					local wobble = math.sin(index * 2.7 + edge)
					local at = p(point.x, point.y, Z + 0.35) + side * edge * width * 0.52
					local size = (0.45 + 0.2 * wobble) * (0.5 + 0.7 * (1 - f))
					crust.put(CFrame.new(at) * CFrame.Angles(0, 0, wobble), p(size * 1.7, size, 0.7), rock, math.max(0, 0.6 - f) * 1.3)
				end
				if index % 3 == 0 then
					local fall = (1 - f) ^ 2 * 6.5
					local size = 0.5 * (0.4 + f)
					drips.put(CFrame.new(point.x, point.y - 0.5 - fall, Z + 0.2), p(size * 0.8, size * 1.7, size * 0.8), deep:Lerp(bright, 0.5 + 0.5 * math.sin(clock * 9 + index)), (1 - f) * 0.5)
				end
			end
			core.finish()
			crust.finish()
			drips.finish()
		end
	end,

	galaxyTrail = function(parent)
		local ribbon = PiecePool(parent, "rod", MOST * 2, Enum.Material.SmoothPlastic)
		local stars = PiecePool(parent, "block", MOST * 2, NEON)
		local violet, blue, night = hex("#8A3FFC"), hex("#2D6BFF"), hex("#1B1450")
		local lights = { hex("#FFFFFF"), hex("#6FF2FF"), hex("#FF8DF0"), hex("#FFE79A") }
		return function(points: { Point }, fresh: { number }, clock: number)
			ribbon.begin()
			stars.begin()
			for index, point in points do
				local f = fresh[index]
				local before = points[index - 1]
				if before then
					local a, b = p(before.x, before.y, Z - 0.6), p(point.x, point.y, Z - 0.6)
					ribbon.line(a, b, 0.5 + 1.7 * f, night:Lerp(violet, f), 0.15 + (1 - f) * 0.7)
					ribbon.line(a + p(0, 0, 1.2), b + p(0, 0, 1.2), 0.2 + 0.55 * f, violet:Lerp(blue, 0.5 + 0.5 * math.sin(index * 0.8)), 0.1 + (1 - f) * 0.6)
				end
				-- Two stars winding round each other, and twinkling
				local side = across(points, index)
				local turn = clock * 5 + index * 0.9
				for star = -1, 1, 2 do
					local twinkle = 0.5 + 0.5 * math.sin(clock * 13 + index * 4.1 + star)
					local size = (0.16 + 0.32 * twinkle) * (0.5 + 0.5 * f)
					local at = p(point.x, point.y, Z + 1) + side * star * math.sin(turn) * (0.7 + 1.1 * (1 - f))
					stars.put(CFrame.new(at) * CFrame.Angles(0, 0, math.pi / 4), p(size, size, size), lights[(index + star) % #lights + 1], (1 - f) * 0.6)
				end
			end
			ribbon.finish()
			stars.finish()
		end
	end,
}

function TrailEffect.exists(kind: string): boolean
	return styles[kind] ~= nil
end

-- A calm trail is half as long.
function TrailEffect.build(parent: Instance, kind: string, calm: boolean?): Trail
	local life = if calm then LIFE / 2 else LIFE
	local folder = Instance.new("Folder")
	folder.Name = "Trail"
	local draw = styles[kind](folder)
	folder.Parent = parent

	local points: { Point } = {}
	local fresh: { number } = {}
	local clock = 0

	local function age(dt: number, drift: number)
		clock += dt
		for _, point in points do
			point.age += dt
			point.x -= drift * dt
		end
	end
	local function show()
		while #points > MOST or #points > 0 and points[#points].age >= life do
			table.remove(points)
		end
		table.clear(fresh)
		for index, point in points do
			fresh[index] = math.clamp(1 - point.age / life, 0, 1)
		end
		draw(points, fresh, clock)
	end

	return {
		update = function(x: number, y: number, dt: number, drift: number?)
			local newest = points[1]
			if newest and (newest.x - x) ^ 2 + (newest.y - y) ^ 2 > JUMP ^ 2 then
				table.clear(points)
			end
			age(dt, drift or 0)
			newest = points[1]
			-- The newest point stays with the bike until the next is far enough away.
			local second = points[2]
			if newest and second and (second.x - x) ^ 2 + (second.y - y) ^ 2 < SPACING ^ 2 then
				newest.x, newest.y, newest.age = x, y, 0
			else
				table.insert(points, 1, { x = x, y = y, age = 0 })
			end
			show()
		end,
		fade = function(dt: number)
			if #points > 0 then
				age(dt, 0)
				show()
			end
		end,
		clear = function()
			table.clear(points)
			show()
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

return TrailEffect
