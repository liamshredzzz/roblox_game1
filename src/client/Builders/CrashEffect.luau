--!strict
-- The crash effects sold in the shop. One is played where the rider crashed, and
-- carries on there after the bike has gone back to the checkpoint.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BikeConfig = require(ReplicatedStorage.Shared.Config.BikeConfig)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)
local PiecePool = require(script.Parent.PiecePool)
local Shop = require(ReplicatedStorage.Shared.Rules.Shop)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

export type Crash = {
	play: (x: number, y: number, angle: number, look: Shop.Look) -> (),
	update: (dt: number) -> (),
	hidesBike: boolean, -- the bike itself is what breaks up
	destroy: () -> (),
}

-- Draws the effect at so many seconds after the crash
type Draw = (time: number) -> ()
type Style = {
	seconds: number,
	hidesBike: boolean?,
	-- Makes the parts, and gives back what works out where they go for one crash
	build: (parent: Instance) -> ({ PiecePool.Pool }, (x: number, y: number, angle: number, look: Shop.Look) -> Draw),
}

local NEON = Enum.Material.Neon
local SIZE = PhysicsConfig.size
local Z = 2.5 -- in front of the wreck

local hex = Color3.fromHex
local p = Vector3.new
local random = math.random

local CrashEffect = {}

local function between(low: number, high: number): number
	return low + (high - low) * random()
end

local styles: { [string]: Style } = {
	confettiCrash = {
		seconds = 1.9,
		build = function(parent)
			local count = 54
			local paper = PiecePool(parent, "block", count)
			local colors = { hex("#FF4D5E"), hex("#FFD23A"), hex("#3EDB76"), hex("#3FA9FF"), hex("#B45CFF"), hex("#FF8A2B"), hex("#FFFFFF") }
			return { paper }, function(x: number, y: number)
				local bits = {}
				for index = 1, count do
					local angle = between(0.12, 0.88) * math.pi
					local speed = between(16, 46)
					bits[index] = {
						vx = math.cos(angle) * speed,
						vy = math.sin(angle) * speed,
						z = Z + between(-1.5, 2),
						turn = between(0, 6),
						spin = between(-9, 9),
						size = p(between(0.5, 0.95), between(0.35, 0.6), 0.08),
						color = colors[index % #colors + 1],
					}
				end
				return function(time: number)
					-- Shot out fast, then held up by the air and fluttering down
					local slowed = (1 - math.exp(-3 * time)) / 3
					for _, bit in bits do
						local sway = math.sin(time * 5 + bit.turn) * 0.8 * math.min(time, 1)
						paper.put(
							CFrame.new(x + bit.vx * slowed * 1.5 + sway, y + bit.vy * slowed * 1.7 - 7 * time * time, bit.z)
								* CFrame.Angles(bit.turn + time * bit.spin, bit.turn, time * bit.spin * 0.6),
							bit.size,
							bit.color,
							math.clamp((time - 1.4) / 0.5, 0, 1)
						)
					end
				end
			end
		end,
	},

	lightningCrash = {
		seconds = 0.95,
		build = function(parent)
			local bolts = PiecePool(parent, "rod", 60, NEON)
			local flashes = PiecePool(parent, "blob", 24, NEON)
			local white, blue, gold = hex("#FFFFFF"), hex("#4FA8FF"), hex("#FFE45C")
			local strikes = { { at = 0, reach = 0 }, { at = 0.2, reach = -5 }, { at = 0.42, reach = 4 } }
			local STEPS, HEIGHT = 8, 44
			return { bolts, flashes }, function(x: number, y: number)
				local paths: { { Vector3 } } = {}
				for number, strike in strikes do
					local path = { p(x + strike.reach, y - 1, Z) }
					for step = 1, STEPS do
						local side = if step % 2 == 0 then 1 else -1
						path[step + 1] = p(x + strike.reach + side * between(0.6, 2.6) + step * 0.9, y - 1 + HEIGHT * step / STEPS, Z)
					end
					paths[number] = path
				end
				local sparks = {}
				for index = 1, 18 do
					sparks[index] = { angle = between(0.05, 0.95) * math.pi, speed = between(14, 34) }
				end
				return function(time: number)
					for number, strike in strikes do
						local since = time - strike.at
						if since >= 0 and since < 0.17 then
							local fade = since / 0.17
							local path = paths[number]
							for step = 1, STEPS do
								bolts.line(path[step], path[step + 1], 1.5 * (1 - fade * 0.6), blue, 0.3 + fade * 0.6)
								bolts.line(path[step] + p(0, 0, 0.8), path[step + 1] + p(0, 0, 0.8), 0.55 * (1 - fade * 0.5), white, fade * 0.7)
							end
							for _, fork in { 3, 5 } do
								bolts.line(path[fork], path[fork] + p(if fork == 3 then 4.5 else -4, -5, 0), 0.4, white, fade)
							end
							local ball = 3 + 9 * fade
							flashes.put(CFrame.new(path[1]), p(ball, ball * 0.7, 1), blue:Lerp(white, 1 - fade), 0.25 + fade * 0.75)
						end
					end
					for _, spark in sparks do
						local out = spark.speed * time
						local size = 0.6 * (1 - time / 0.95)
						flashes.put(CFrame.new(x + math.cos(spark.angle) * out, y + math.sin(spark.angle) * out - 34 * time * time, Z + 0.5), p(size, size, size), gold)
					end
				end
			end
		end,
	},

	pixelCrash = {
		seconds = 1.35,
		hidesBike = true,
		build = function(parent)
			-- Which cells of a grid are filled, from the top: rider, bike and wheels
			local picture = {
				"...rrr.....",
				"...rrrr....",
				"...jjj.....",
				"..jjjj..h..",
				"b.sjjjbbh..",
				"bbbssbbbbbb",
				".whhbbbb.ww",
				"wwwfffb.www",
				"w.wffff.w.w",
				"www.....www",
			}
			local cells = {}
			for row, line in picture do
				for column = 1, #line do
					local kind = line:sub(column, column)
					if kind ~= "." then
						table.insert(cells, { x = (column - 6) * 0.62 * SIZE, y = (6.6 - row) * 0.62 * SIZE, kind = kind })
					end
				end
			end
			local cubes = PiecePool(parent, "block", #cells)
			return { cubes }, function(x: number, y: number, angle: number, look: Shop.Look)
				local paint = look.paint
				local gear: BikeConfig.Gear = if look.skin then SkinConfig[look.skin] :: any else paint.gear or {}
				local colors = {
					r = gear.helmet or Theme.Rider.helmet,
					j = gear.jersey or Theme.Rider.jersey,
					b = paint.body,
					h = paint.highlight,
					s = Theme.Bike.seat,
					f = paint.shadow,
					w = Theme.Bike.tire,
				}
				local cos, sin = math.cos(angle), math.sin(angle)
				local bits = {}
				for index, cell in cells do
					bits[index] = {
						x = x + cell.x * cos - cell.y * sin,
						y = y + cell.x * sin + cell.y * cos,
						-- It crumbles from the front to the back.
						wait = 0.12 + (1 - (cell.x / SIZE + 3.2) / 6.4) * 0.45 + between(0, 0.1),
						vx = between(-9, 3),
						vy = between(7, 19),
						spin = between(-6, 6),
						color = (colors :: any)[cell.kind] :: Color3,
					}
				end
				return function(time: number)
					for _, bit in bits do
						local since = math.max(0, time - bit.wait)
						local left = 1 - since / 0.75
						if left > 0 then
							local size = 0.62 * SIZE * (0.2 + 0.8 * left) * (if since > 0 then 0.9 else 1)
							local turn = CFrame.Angles(since * bit.spin, since * bit.spin, angle)
							cubes.put(
								CFrame.new(bit.x + bit.vx * since, bit.y + bit.vy * since, since * 3) * turn,
								p(size, size, size),
								if since > 0 then bit.color:Lerp(hex("#8CF3FF"), 0.6 * (1 - left)) else bit.color,
								math.clamp(0.5 - left, 0, 0.5)
							)
						end
					end
				end
			end
		end,
	},

	fireworksCrash = {
		seconds = 1.7,
		build = function(parent)
			local RAYS = 14
			local rockets = {
				{ at = 0, dx = -7, dy = 15, color = hex("#FF4D7D") },
				{ at = 0.14, dx = 6, dy = 19, color = hex("#FFD23A") },
				{ at = 0.3, dx = -1, dy = 23, color = hex("#4FE0FF") },
				{ at = 0.45, dx = 11, dy = 13, color = hex("#8DFF6A") },
			}
			local RISE, BURN = 0.32, 0.85
			local lights = PiecePool(parent, "rod", #rockets * (RAYS * 2 + 1), NEON)
			local flashes = PiecePool(parent, "blob", #rockets, NEON)
			local white = hex("#FFFFFF")
			return { lights, flashes }, function(x: number, y: number)
				return function(time: number)
					for _, rocket in rockets do
						local since = time - rocket.at
						local top = p(x + rocket.dx, y + rocket.dy, Z)
						if since >= 0 and since < RISE then
							local from, to = p(x, y, Z), top
							local along = 1 - (1 - since / RISE) ^ 2
							lights.line(from:Lerp(to, math.max(0, along - 0.25)), from:Lerp(to, along), 0.45, white:Lerp(rocket.color, 0.4))
						elseif since >= RISE and since < RISE + BURN then
							local burn = (since - RISE) / BURN
							local out = 1 - (1 - burn) ^ 3
							local sink = p(0, -5 * burn * burn, 0)
							for ray = 1, RAYS do
								local angle = 2 * math.pi * ray / RAYS
								local way = p(math.cos(angle), math.sin(angle), 0)
								-- A ring of long sparks, with a smaller white one inside it
								lights.line(top + way * (8.5 * out * 0.72) + sink, top + way * 8.5 * out + sink, 0.42 * (1 - burn * 0.6), rocket.color, math.max(0, burn * 1.6 - 0.6))
								lights.line(top + way * (4 * out * 0.7) + sink, top + way * 4 * out + sink, 0.28, white:Lerp(rocket.color, burn), math.max(0, burn * 1.6 - 0.6))
							end
							if burn < 0.2 then
								local size = 2 + 12 * burn
								flashes.put(CFrame.new(top), p(size, size, 1), white, 0.2 + burn * 4)
							end
						end
					end
				end
			end
		end,
	},
}

function CrashEffect.exists(kind: string): boolean
	return styles[kind] ~= nil
end

-- How long an effect lasts, in seconds
function CrashEffect.seconds(kind: string): number
	return styles[kind].seconds
end

function CrashEffect.build(parent: Instance, kind: string): Crash
	local style = styles[kind]
	local folder = Instance.new("Folder")
	folder.Name = "CrashEffect"
	local pools, start = style.build(folder)
	folder.Parent = parent
	local draw: Draw? = nil
	local time = 0

	local function show()
		for _, pool in pools do
			pool.begin()
		end
		if draw then
			draw(time)
		end
		for _, pool in pools do
			pool.finish()
		end
	end

	return {
		hidesBike = style.hidesBike == true,
		play = function(x: number, y: number, angle: number, look: Shop.Look)
			draw = start(x, y, angle, look)
			time = 0
			show()
		end,
		update = function(dt: number)
			if draw then
				time += dt
				if time >= style.seconds then
					draw = nil
				end
				show()
			end
		end,
		destroy = function()
			folder:Destroy()
		end,
	}
end

return CrashEffect
