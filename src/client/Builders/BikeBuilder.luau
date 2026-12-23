--!strict
-- The bike and its rider, built from parts. Coordinates are relative to the
-- bike's centre of mass: X forward, Y up, Z toward the camera.
--
-- The parts are anchored and moved every frame to match the simulation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BikeConfig = require(ReplicatedStorage.Shared.Config.BikeConfig)
local BikeParts = require(script.Parent.BikeParts)
local PartKit = require(script.Parent.PartKit)
local RiderParts = require(script.Parent.RiderParts)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local HIP = Vector3.new(-0.75, 1.05, 0)
local HAND = Vector3.new(1.08, 1.55, 0)
local FOOT = Vector3.new(0.05, -0.72, 0)
local TORSO = 1.4
local HEAD_REACH = 0.85
local ARM = 0.88
local LEG = 1.15
local SIDE = 0.5 -- how far arms and legs sit from the middle
local FAR_SHADE = 0.35 -- how much darker the far arm and leg are, to tell them apart
local RIDER_CENTRE = CFrame.new(-0.2, 1.6, 0)

export type RiderPose = {
	lean: number, -- radians the rider's back tips from its usual angle
	limbs: number, -- 0 holding on, 1 flailing
	thrown: CFrame?, -- where the rider is after coming off
}

export type Bike = {
	model: Model,
	move: (body: CFrame, rear: Vector3, rearSpin: number, front: Vector3, frontSpin: number, rider: RiderPose) -> (),
}

type Follower = { part: BasePart, offset: CFrame }

local BikeBuilder = {}

-- Bends an elbow or knee so that a limb reaches from a to b.
local function joint(a: Vector3, b: Vector3, length: number, side: number): Vector3
	local along = b - a
	local distance = math.min(along.Magnitude, length * 2 - 0.01)
	local bend = math.sqrt(length * length - distance * distance / 4)
	local direction = along.Unit
	return a + direction * distance / 2 + Vector3.new(-direction.Y, direction.X, 0) * bend * side
end

function BikeBuilder.build(parent: Instance, paint: BikeConfig.Paint): Bike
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
		tire = usual.tire,
		tread = usual.tread,
		hub = usual.hub,
		seat = usual.seat,
		engine = usual.engine,
		grip = usual.grip,
		outline = Theme.UI.outline,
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
	local glow: PartKit.Options? = if paint.glow then { material = Enum.Material.Neon } else nil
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

	local function buildWheel(holder: Instance)
		BikeParts.wheel(holder, colors)
	end
	local rear, front = group(buildWheel), group(buildWheel)
	local body = group(function(holder)
		BikeParts.body(holder, colors, paint.graphic, glow)
	end)

	-- Rods that stretch between the body and the wheels
	local function link(radius: number, length: number, color: Color3): BasePart
		return PartKit.rod(model, radius, Vector3.zero, Vector3.new(length, 0, 0), color)
	end
	local forks = { link(0.15, 1.1, colors.shadow), link(0.15, 1.1, colors.shadow) }
	local forkTubes = { link(0.11, 1.9, colors.rim), link(0.11, 1.9, colors.rim) }
	local swingarms = { link(0.15, 1.6, colors.frame), link(0.15, 1.6, colors.frame) }

	-- Rider
	local torso = group(function(holder)
		RiderParts.torso(holder, rider, TORSO)
	end)
	local head = group(function(holder)
		RiderParts.head(holder, rider)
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
			local part = PartKit.rod(model, radius, Vector3.zero, Vector3.new(width, 0, 0), color)
			table.insert(to.bands, { part = part, lower = lower, at = at })
		end
		local arm = limb(ARM, 0.21, wear.jersey, wear.jersey)
		band(arm, false, 0.55, 0.225, 0.16, wear.jerseyAccent)
		arm.tip = group(function(holder)
			RiderParts.glove(holder, wear)
		end)
		local leg = limb(LEG, 0.27, wear.pants, wear.boots)
		band(leg, true, 0.24, 0.29, 0.12, wear.helmetAccent)
		band(leg, true, 0.5, 0.265, 0.08, wear.helmetAccent)
		leg.tip = group(function(holder)
			RiderParts.boot(holder, wear)
		end)
		table.insert(arms, arm)
		table.insert(legs, leg)
	end

	local function place(part: BasePart, cframe: CFrame)
		table.insert(parts, part)
		table.insert(cframes, cframe)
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
		root: CFrame,
		rearAxle: Vector3,
		rearSpin: number,
		frontAxle: Vector3,
		frontSpin: number,
		pose: RiderPose
	)
		table.clear(parts)
		table.clear(cframes)

		follow(body, root)
		follow(rear, root * CFrame.new(rearAxle) * CFrame.Angles(0, 0, rearSpin))
		follow(front, root * CFrame.new(frontAxle) * CFrame.Angles(0, 0, frontSpin))

		for index, side in { 0.42, -0.42 } do
			local z = Vector3.new(0, 0, side)
			-- The lower fork leg stays with the wheel and the tube with the body,
			-- so the suspension can be seen working.
			local top = Vector3.new(1.32, 1.15, 0) + z
			local axle = frontAxle + z
			local direction = (top - axle).Unit
			place(forks[index], root * PartKit.between(axle, axle + direction * 1.1))
			place(forkTubes[index], root * PartKit.between(top, top - direction * 1.9))
			local pivot = Vector3.new(-0.55, -0.5, 0) + z
			place(swingarms[index], root * PartKit.between(rearAxle + z, rearAxle + z + (pivot - rearAxle - z).Unit * 1.6))
		end

		local base = pose.thrown or root * RIDER_CENTRE
		base *= RIDER_CENTRE:Inverse()
		local back = CFrame.new(HIP) * CFrame.Angles(0, 0, -0.42 + pose.lean)
		local shoulder = (back * CFrame.new(0, TORSO, 0)).Position
		follow(torso, base * back)
		follow(head, base * CFrame.new(shoulder) * CFrame.Angles(0, 0, -0.45 + pose.lean * 0.6) * CFrame.new(0, HEAD_REACH, 0) * CFrame.Angles(0, 0, 0.45 - pose.lean * 0.5))

		local flail = pose.limbs
		for index, arm in arms do
			local loose = shoulder + Vector3.new(0.9, 1.2 - index * 0.7, 0)
			placeLimb(arm, base, shoulder - Vector3.new(0, 0.12, 0), HAND:Lerp(loose, flail), ARM, -1)
		end
		for index, leg in legs do
			local loose = HIP + Vector3.new(1.2 - index * 0.9, -1.9, 0)
			placeLimb(leg, base, HIP, FOOT:Lerp(loose, flail), LEG, 1)
		end

		Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end

	-- A cartoon outline round the whole bike
	local outline = Instance.new("Highlight")
	outline.FillTransparency = 1
	outline.OutlineColor = Theme.UI.outline
	outline.OutlineTransparency = 0.15
	outline.DepthMode = Enum.HighlightDepthMode.Occluded
	outline.Parent = model

	model.Parent = parent
	return { model = model, move = move }
end

return BikeBuilder
