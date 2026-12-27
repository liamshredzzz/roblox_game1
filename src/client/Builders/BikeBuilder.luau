--!strict
-- The bike and its rider, built from parts. Coordinates are relative to the
-- bike's centre of mass: X forward, Y up, Z toward the camera.
--
-- The parts are anchored and moved every frame to match the simulation. All the
-- numbers here are for a bike of size 1; `place` and the end of `build` make it
-- as big as PhysicsConfig says.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BikeConfig = require(ReplicatedStorage.Shared.Config.BikeConfig)
local BikeParts = require(script.Parent.BikeParts)
local PartKit = require(script.Parent.PartKit)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)
local RiderParts = require(script.Parent.RiderParts)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local SIZE = PhysicsConfig.size
local HIP = Vector3.new(-1.32, 1.66, 0)
local HAND = Vector3.new(0.58, 2.14, 0)
local FOOT = Vector3.new(-0.55, -0.14, 0)
local TORSO = 1.0
local HEAD_REACH = 0.9
local ARM = 0.82
local LEG = 1.04
local SIDE = 0.42 -- how far arms and legs sit from the middle
local FAR_SHADE = 0.35 -- how much darker the far arm and leg are, to tell them apart
local RIDER_CENTRE = CFrame.new(PhysicsConfig.riderX, PhysicsConfig.riderY, 0)

-- Suspension. The front has a sprung fork on each side; the back has a swinging
-- arm on each side and a coil spring that stands on it.
local FORK_TOP = Vector3.new(0.84, 1.98, 0)
local FORK_TUBE = 1.4
local FORK_LEG = 1.05
local ARM_PIVOT = Vector3.new(-0.86, -0.32, 0)
local ARM_LENGTH = 1.72
local SHOCK_TOP = Vector3.new(-1.08, 0.72, 0)
local SHOCK_FOOT = 0.45 -- how far along the arm it stands
local REAR_HOME = Vector3.new(-PhysicsConfig.wheelX, PhysicsConfig.wheelY, 0) / SIZE
local FRONT_HOME = Vector3.new(PhysicsConfig.wheelX, PhysicsConfig.wheelY, 0) / SIZE
local LOOSE = 1.3 -- a wheel this far from its place has come off
local FRONT_SPROCKET = Vector3.new(-0.86, -0.3, 0)
local CHAIN = 1.72

export type RiderPose = {
	lean: number, -- radians the rider's back tips from its usual angle
	limbs: number, -- 0 holding on, 1 flailing
	thrown: CFrame?, -- where the rider is after coming off
	stunt: number?, -- which of STUNTS the rider is doing
	flair: number?, -- how far into it, 0 to 1
}

-- Where the rider's hips, hands and feet go in a stunt, and how far the back tips.
-- Hands and feet are the near one and then the far one.
type Stunt = { hip: Vector3, lean: number, hands: { Vector3 }, feet: { Vector3 } }

export type Bike = {
	model: Model,
	move: (body: CFrame, rear: Vector3, rearSpin: number, front: Vector3, frontSpin: number, rider: RiderPose) -> (),
}

local STUNTS: { Stunt } = {
	{ -- Superman: lying flat out behind the handlebars
		hip = Vector3.new(-1.15, 2.75, 0),
		lean = -0.95,
		hands = { HAND, HAND },
		feet = { Vector3.new(-3.15, 3.0, 0), Vector3.new(-3.05, 2.6, 0) },
	},
	{ -- No hander: arms thrown wide
		hip = HIP,
		lean = 0.4,
		hands = { Vector3.new(-0.2, 4.1, 0), Vector3.new(-2.3, 3.9, 0) },
		feet = { FOOT, FOOT },
	},
	{ -- Heel clicker: feet up over the bars, outside the arms
		hip = Vector3.new(-1.3, 1.85, 0),
		lean = 0.3,
		hands = { HAND, HAND },
		feet = { Vector3.new(0.6, 2.75, 0), Vector3.new(0.45, 2.55, 0) },
	},
	{ -- One foot kicked back, one hand in the air
		hip = Vector3.new(-1.2, 2.05, 0),
		lean = -0.1,
		hands = { Vector3.new(-1.2, 4.3, 0), HAND },
		feet = { Vector3.new(-3.0, 2.5, 0), FOOT },
	},
}

type Follower = { part: BasePart, offset: CFrame }

local BikeBuilder = {}

BikeBuilder.stunts = #STUNTS

-- The same place on a bike of size 1
local function small(cframe: CFrame): CFrame
	return cframe - cframe.Position * (1 - 1 / SIZE)
end

-- Bends an elbow or knee so that a limb reaches from a to b.
local function joint(a: Vector3, b: Vector3, length: number, side: number): Vector3
	local along = b - a
	local distance = math.min(along.Magnitude, length * 2 - 0.01)
	local bend = math.sqrt(length * length - distance * distance / 4)
	local direction = along.Unit
	return a + direction * distance / 2 + Vector3.new(-direction.Y, direction.X, 0) * bend * side
end

-- A skin from the shop is worn instead of the gear that matches the paint.
function BikeBuilder.build(parent: Instance, paint: BikeConfig.Paint, skinName: string?): Bike
	local skin = if skinName then SkinConfig[skinName] else nil
	-- The paint and gear cover some parts; the rest keep their usual colours.
	local usual, usualGear = Theme.Bike, Theme.Rider
	local gear: BikeConfig.Gear = paint.gear or {}
	local colors: BikeParts.Colors = {
		body = paint.body,
		highlight = paint.highlight,
		shadow = paint.shadow,
		graphic = paint.graphicColor or paint.highlight,
		rim = paint.rim or usual.rim,
		frame = paint.frame or usual.frame,
		tire = paint.tire or usual.tire,
		tread = usual.tread,
		hub = usual.hub,
		seat = usual.seat,
		engine = usual.engine,
		grip = usual.grip,
		outline = paint.outline or Theme.UI.outline,
		spring = usual.spring,
		fork = usual.fork,
		light = usual.light,
		lamp = usual.lamp,
	}
	local rider: RiderParts.Colors = {
		helmet = gear.helmet or usualGear.helmet,
		helmetAccent = gear.helmetAccent or usualGear.helmetAccent,
		visor = usualGear.visor,
		visorShine = usualGear.visorShine,
		jersey = gear.jersey or usualGear.jersey,
		jerseyAccent = gear.jerseyAccent or usualGear.jerseyAccent,
		pants = gear.pants or usualGear.pants,
		gloves = usualGear.gloves,
		boots = usualGear.boots,
		outline = Theme.UI.outline,
	}
	local limbSize = 1
	if skin then
		rider = {
			helmet = skin.helmet,
			helmetAccent = skin.helmetAccent,
			visor = skin.visor,
			visorShine = skin.visorShine,
			jersey = skin.jersey,
			jerseyAccent = skin.jerseyAccent,
			pants = skin.pants,
			gloves = skin.gloves,
			boots = skin.boots,
			outline = Theme.UI.outline,
		}
		limbSize = skin.limbs
	end
	local neon: PartKit.Options = { material = Enum.Material.Neon }
	local glow = if paint.glow then neon else nil
	local rimGlow = if paint.rimGlow then neon else nil
	local model = Instance.new("Model")
	model.Name = "Bike"

	local parts: { BasePart } = {}
	local cframes: { CFrame } = {}

	local function group(build: (Instance) -> ()): { Follower }
		local holder = Instance.new("Folder")
		build(holder)
		local followers: { Follower } = {}
		for _, child in holder:GetChildren() do
			if child:IsA("BasePart") then
				table.insert(followers, { part = child, offset = child.CFrame })
				child.Parent = model
			end
		end
		holder:Destroy()
		return followers
	end

	local rear = group(function(holder)
		BikeParts.wheel(holder, colors, true, rimGlow)
	end)
	local front = group(function(holder)
		BikeParts.wheel(holder, colors, false, rimGlow)
	end)
	local caliper = group(function(holder)
		BikeParts.caliper(holder, colors)
	end)
	local body = group(function(holder)
		BikeParts.body(holder, colors, paint.graphic, glow, paint.tail)
	end)

	-- Rods that stretch between the body and the wheels
	local function link(radius: number, length: number, color: Color3): BasePart
		return PartKit.rod(model, radius, Vector3.zero, Vector3.new(length, 0, 0), color)
	end
	local forks = { link(0.115, FORK_LEG, colors.shadow), link(0.115, FORK_LEG, colors.shadow) }
	local forkTubes = { link(0.095, FORK_TUBE, colors.rim), link(0.095, FORK_TUBE, colors.rim) }
	local swingarms = { link(0.115, ARM_LENGTH, colors.rim), link(0.115, ARM_LENGTH, colors.rim) }
	local chain = { link(0.03, CHAIN, colors.outline), link(0.03, CHAIN, colors.outline) }

	-- A coil spring round a shiny rod. The coils spread out over whatever length
	-- there is, so it can be seen being squeezed.
	type Spring = { rod: BasePart, coils: { BasePart } }
	local function spring(radius: number, coils: number, longest: number): Spring
		local made: { BasePart } = {}
		for _ = 1, coils do
			table.insert(made, link(radius, 0.075, colors.spring))
		end
		return { rod = link(radius * 0.45, longest, colors.rim), coils = made }
	end
	-- Only on the near side, which hides the far one
	local forkSpring = spring(0.15, 6, 1.1)
	local shock = spring(0.17, 6, 1.15)
	local shockBody = link(0.13, 0.36, colors.hub)
	local shockFoot = link(0.14, 0.12, colors.hub)

	-- Rider
	local torso = group(function(holder)
		RiderParts.torso(holder, rider, TORSO, skinName)
	end)
	local head = group(function(holder)
		RiderParts.head(holder, rider, skinName)
	end)

	-- A stripe round the upper or lower half of a limb: a sleeve band or boot buckle
	type Band = { part: BasePart, lower: boolean, at: number }
	type Limb = {
		upper: BasePart,
		lower: BasePart,
		middle: BasePart,
		bands: { Band },
		tip: { Follower },
		side: number,
	}
	local arms: { Limb }, legs: { Limb } = {}, {}
	for _, side in { SIDE, -SIDE } do
		local wear = rider
		if side < 0 then
			wear = table.clone(rider)
			for name, color in wear :: any do
				(wear :: any)[name] = color:Lerp(rider.outline, FAR_SHADE)
			end
		end
		local function limb(length: number, radius: number, upper: Color3, lower: Color3): Limb
			local along = Vector3.new(length, 0, 0)
			radius *= limbSize
			return {
				upper = PartKit.rod(model, radius, Vector3.zero, along, upper),
				lower = PartKit.rod(model, radius * 0.9, Vector3.zero, along, lower),
				middle = PartKit.ball(model, radius, Vector3.zero, upper),
				bands = {},
				tip = {},
				side = side,
			}
		end
		local function band(to: Limb, lower: boolean, at: number, radius: number, width: number, color: Color3)
			local part = PartKit.rod(model, radius * limbSize, Vector3.zero, Vector3.new(width, 0, 0), color)
			table.insert(to.bands, { part = part, lower = lower, at = at })
		end
		local arm = limb(ARM, 0.16, wear.jersey, wear.jersey)
		band(arm, true, 0.45, 0.16, 0.34, wear.jerseyAccent)
		arm.tip = group(function(holder)
			RiderParts.glove(holder, wear)
		end)
		local leg = limb(LEG, 0.21, wear.pants, wear.boots)
		band(leg, true, 0.1, 0.225, 0.3, wear.helmetAccent)
		band(leg, true, 0.72, 0.21, 0.4, wear.helmetAccent)
		leg.tip = group(function(holder)
			RiderParts.boot(holder, wear)
		end)
		table.insert(arms, arm)
		table.insert(legs, leg)
	end

	local function place(part: BasePart, cframe: CFrame)
		table.insert(parts, part)
		table.insert(cframes, cframe + cframe.Position * (SIZE - 1))
	end

	local TILT = CFrame.Angles(0, 0, 0.22) -- of a coil, as if it wound round
	local function placeSpring(made: Spring, base: CFrame, from: Vector3, to: Vector3)
		place(made.rod, base * PartKit.between(from, to))
		local coils = made.coils
		for index, coil in coils do
			local at = from:Lerp(to, (index - 0.5) / #coils)
			place(coil, base * PartKit.between(at, at + (to - from)) * CFrame.new(-(to - from).Magnitude / 2, 0, 0) * TILT)
		end
	end

	local function follow(followers: { Follower }, base: CFrame)
		for _, follower in followers do
			place(follower.part, base * follower.offset)
		end
	end

	local function placeLimb(limbParts: Limb, base: CFrame, from: Vector3, to: Vector3, length: number, bend: number)
		local offset = Vector3.new(0, 0, limbParts.side)
		local a, b = from + offset, to + offset
		if (b - a).Magnitude > length * 1.98 then
			b = a + (b - a).Unit * length * 1.98
		end
		local middle = joint(a, b, length, bend)
		place(limbParts.upper, base * PartKit.between(a, middle))
		place(limbParts.lower, base * PartKit.between(middle, b))
		place(limbParts.middle, base * CFrame.new(middle))
		for _, band in limbParts.bands do
			local top, bottom = a, middle
			if band.lower then
				top, bottom = middle, b
			end
			local along = CFrame.new((band.at - 0.5) * (bottom - top).Magnitude, 0, 0)
			place(band.part, base * PartKit.between(top, bottom) * along)
		end
		follow(limbParts.tip, base * CFrame.new(b))
	end

	local function move(
		whole: CFrame,
		rearPlace: Vector3,
		rearSpin: number,
		frontPlace: Vector3,
		frontSpin: number,
		pose: RiderPose
	)
		table.clear(parts)
		table.clear(cframes)

		local root = small(whole)
		local rearAxle, frontAxle = rearPlace / SIZE, frontPlace / SIZE
		follow(body, root)
		follow(rear, root * CFrame.new(rearAxle) * CFrame.Angles(0, 0, rearSpin))
		follow(front, root * CFrame.new(frontAxle) * CFrame.Angles(0, 0, frontSpin))
		-- A wheel that has come off leaves its fork or arm behind.
		if (rearAxle - REAR_HOME).Magnitude > LOOSE then
			rearAxle = REAR_HOME
		end
		if (frontAxle - FRONT_HOME).Magnitude > LOOSE then
			frontAxle = FRONT_HOME
		end
		follow(caliper, root * CFrame.new(frontAxle))

		for index, side in { 0.33, -0.33 } do
			local z = Vector3.new(0, 0, side)
			-- The lower fork leg stays with the wheel and the tube with the body, and
			-- a spring fills the space between them.
			local top, axle = FORK_TOP + z, frontAxle + z
			local down = (axle - top).Unit
			local tubeEnd, legEnd = top + down * FORK_TUBE, axle - down * FORK_LEG
			place(forks[index], root * PartKit.between(axle, legEnd))
			place(forkTubes[index], root * PartKit.between(top, tubeEnd))

			local pivot, hub = ARM_PIVOT + z, rearAxle + z
			place(swingarms[index], root * PartKit.between(hub, pivot))
			if side > 0 then
				placeSpring(forkSpring, root, tubeEnd, legEnd)
				local out = Vector3.new(0, 0, side * 0.4)
				local head, foot = SHOCK_TOP + out, ARM_PIVOT:Lerp(rearAxle, SHOCK_FOOT) + out
				local along = (foot - head).Unit
				place(shockBody, root * PartKit.between(head, head + along * 0.36))
				place(shockFoot, root * PartKit.between(foot - along * 0.12, foot))
				placeSpring(shock, root, head + along * 0.2, foot - along * 0.08)
			end
		end
		for index, side in { 1, -1 } do
			local from = FRONT_SPROCKET + Vector3.new(0, 0.1 * side, 0.36)
			place(chain[index], root * PartKit.between(from, rearAxle + Vector3.new(0, 0.24 * side, 0.36)))
		end

		local base = if pose.thrown then small(pose.thrown) else root * RIDER_CENTRE
		base *= RIDER_CENTRE:Inverse()
		-- Part of the way from sitting on the bike to doing a stunt
		local stunt = STUNTS[pose.stunt or 1]
		local flair = if pose.thrown then 0 else pose.flair or 0
		local hip = HIP:Lerp(stunt.hip, flair)
		local back = CFrame.new(hip) * CFrame.Angles(0, 0, -0.44 + pose.lean + stunt.lean * flair)
		local shoulder = (back * CFrame.new(0, TORSO, 0)).Position
		follow(torso, base * back)
		follow(head, base * CFrame.new(shoulder) * CFrame.Angles(0, 0, -0.45 + pose.lean * 0.6) * CFrame.new(0, HEAD_REACH, 0) * CFrame.Angles(0, 0, 0.45 - pose.lean * 0.5))

		local flail = pose.limbs
		for index, arm in arms do
			local loose = shoulder + Vector3.new(0.9, 1.2 - index * 0.7, 0)
			placeLimb(arm, base, shoulder - Vector3.new(0, 0.12, 0), HAND:Lerp(stunt.hands[index], flair):Lerp(loose, flail), ARM, -1)
		end
		for index, leg in legs do
			local loose = HIP + Vector3.new(1.2 - index * 0.9, -1.9, 0)
			placeLimb(leg, base, hip, FOOT:Lerp(stunt.feet[index], flair):Lerp(loose, flail), LEG, 1)
		end

		if model:IsDescendantOf(Workspace) then
			Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		else
			for index, part in parts do -- in a picture on a button
				part.CFrame = cframes[index]
			end
		end
	end

	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.Size *= SIZE
		end
	end

	-- A cartoon outline round the whole bike
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = colors.outline
	outline.OutlineTransparency = 0.15
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = model

	model.Parent = parent
	return { model = model, move = move }
end

return BikeBuilder
