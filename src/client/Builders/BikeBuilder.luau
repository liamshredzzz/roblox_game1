--!strict
-- The bike and its rider, built from parts. Coordinates are relative to the
-- bike's centre of mass: X forward, Y up, Z toward the camera.
--
-- The parts are anchored and moved every frame to match the simulation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local BikeConfig = require(ReplicatedStorage.Shared.Config.BikeConfig)
local PartKit = require(script.Parent.PartKit)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)

local WHEEL_RADIUS = PhysicsConfig.wheelRadius
local WHEEL_WIDTH = 0.65

local HIP = Vector3.new(-0.75, 1.05, 0)
local HAND = Vector3.new(1.08, 1.55, 0)
local FOOT = Vector3.new(0.05, -0.72, 0)
local TORSO = 1.4
local HEAD_REACH = 0.85
local ARM = 0.88
local LEG = 1.15
local SIDE = 0.5 -- how far arms and legs sit from the middle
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
	-- The paint covers the panels; the rest keeps its usual colours. The rider's
	-- helmet has a stripe to match.
	local usual, rider = Theme.Bike, Theme.Rider
	local colors = {
		body = paint.body,
		highlight = paint.highlight,
		shadow = paint.shadow,
		rim = paint.rim or usual.rim,
		frame = paint.frame or usual.frame,
		tire = usual.tire,
		tread = usual.tread,
		hub = usual.hub,
		seat = usual.seat,
		engine = usual.engine,
		grip = usual.grip,
	}
	local accent: PartKit.Options? = if paint.glow then { material = Enum.Material.Neon } else nil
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
		PartKit.disc(holder, WHEEL_RADIUS, WHEEL_WIDTH, Vector3.zero, colors.tire)
		PartKit.disc(holder, WHEEL_RADIUS - 0.33, WHEEL_WIDTH + 0.04, Vector3.zero, colors.rim)
		PartKit.disc(holder, WHEEL_RADIUS - 0.45, WHEEL_WIDTH + 0.06, Vector3.zero, colors.tread)
		for index = 0, 2 do
			local turn = CFrame.Angles(0, 0, math.pi / 3 * index)
			PartKit.block(holder, Vector3.new((WHEEL_RADIUS - 0.42) * 2, 0.1, WHEEL_WIDTH + 0.1), turn, colors.rim)
		end
		PartKit.disc(holder, 0.27, WHEEL_WIDTH + 0.2, Vector3.zero, colors.hub)
		-- Knobbly tread. The knobs stay inside the wheel's collision circle.
		for index = 0, 11 do
			local turn = CFrame.Angles(0, 0, math.pi / 6 * index)
			PartKit.block(
				holder,
				Vector3.new(0.16, 0.26, WHEEL_WIDTH + 0.08),
				turn * CFrame.new(0, WHEEL_RADIUS - 0.13, 0),
				colors.tread
			)
		end
	end
	local rear, front = group(buildWheel), group(buildWheel)

	local body = group(function(holder)
		local v = Vector2.new
		-- Frame, engine and exhaust
		PartKit.polygon(holder, { v(-0.75, -0.75), v(0.75, -0.75), v(1.05, 0.2), v(-0.9, 0.45) }, 0, 0.5, colors.frame)
		PartKit.disc(holder, 0.5, 0.8, Vector3.new(0.05, -0.32, 0), colors.engine)
		PartKit.disc(holder, 0.26, 0.9, Vector3.new(0.05, -0.32, 0), colors.hub)
		for index = 0, 2 do
			PartKit.block(
				holder,
				Vector3.new(0.75, 0.1, 0.78),
				CFrame.new(0.42, 0.12 + index * 0.17, 0) * CFrame.Angles(0, 0, 0.25),
				colors.engine
			)
		end
		PartKit.rod(holder, 0.11, Vector3.new(0.55, -0.1, 0.42), Vector3.new(-0.7, 0.02, 0.5), colors.rim)
		PartKit.rod(holder, 0.21, Vector3.new(-0.7, 0.05, 0.5), Vector3.new(-2.1, 0.62, 0.5), colors.rim)
		PartKit.rod(holder, 0.23, Vector3.new(-1.85, 0.52, 0.5), Vector3.new(-2.14, 0.64, 0.5), colors.hub)
		-- Tank and radiator shroud
		PartKit.polygon(holder, { v(-0.45, 0.55), v(1.25, 0.25), v(1.4, 1.1), v(0.55, 1.35), v(-0.2, 1.0) }, 0, 0.82, colors.body)
		PartKit.polygon(holder, { v(0.15, 0.62), v(1.45, -0.05), v(1.5, 0.8) }, 0, 0.98, colors.shadow)
		PartKit.polygon(holder, { v(0.1, 0.82), v(1.2, 0.95), v(0.62, 1.2) }, 0, 0.9, colors.highlight, accent)
		-- Seat, side panel and rear fender
		PartKit.polygon(holder, { v(-1.95, 0.98), v(-0.1, 0.72), v(0.15, 1.02), v(-1.9, 1.22) }, 0, 0.62, colors.seat)
		PartKit.polygon(holder, { v(-1.75, 0.95), v(-0.85, 0.25), v(-0.25, 0.75) }, 0, 0.9, colors.shadow)
		PartKit.polygon(holder, { v(-1.3, 0.72), v(-2.95, 1.12), v(-2.9, 1.26), v(-1.5, 1.05) }, 0, 0.7, colors.body)
		-- Front fender and number plate
		PartKit.polygon(holder, { v(1.2, 0.5), v(2.75, 0.62), v(3.25, 0.4), v(2.7, 0.82), v(1.3, 0.78) }, 0, 0.72, colors.body)
		PartKit.polygon(holder, { v(1.4, 0.85), v(1.72, 0.92), v(1.55, 1.6), v(1.25, 1.55) }, 0, 0.66, colors.highlight, accent)
		-- Handlebars and footpegs
		PartKit.rod(holder, 0.09, Vector3.new(1.28, 1.1, 0), Vector3.new(1.12, 1.58, 0), colors.frame)
		PartKit.rod(holder, 0.09, Vector3.new(1.1, 1.58, -0.8), Vector3.new(1.1, 1.58, 0.8), colors.grip)
		PartKit.rod(holder, 0.13, Vector3.new(1.1, 1.58, 0.45), Vector3.new(1.1, 1.58, 0.85), colors.grip)
		PartKit.block(holder, Vector3.new(0.4, 0.1, 1.5), CFrame.new(0.05, -0.85, 0), colors.hub)
	end)

	-- Rods that stretch between the body and the wheels
	local function link(radius: number, length: number, color: Color3): BasePart
		return PartKit.rod(model, radius, Vector3.zero, Vector3.new(length, 0, 0), color)
	end
	local forks = { link(0.14, 1.5, colors.highlight), link(0.14, 1.5, colors.highlight) }
	local forkTubes = { link(0.1, 1.5, colors.rim), link(0.1, 1.5, colors.rim) }
	local swingarms = { link(0.14, 1.6, colors.frame), link(0.14, 1.6, colors.frame) }

	-- Rider
	local torso = group(function(holder)
		local length = TORSO
		PartKit.blob(holder, Vector3.new(0.95, length + 0.5, 0.95), CFrame.new(0, length / 2, 0), rider.jersey)
		PartKit.blob(holder, Vector3.new(0.98, 0.42, 0.98), CFrame.new(0, length * 0.55, 0), rider.jerseyAccent)
		PartKit.ball(holder, 0.45, Vector3.zero, rider.pants)
	end)
	local head = group(function(holder)
		PartKit.blob(holder, Vector3.new(1.34, 1.3, 1.16), CFrame.identity, rider.helmet)
		-- Chin guard, goggles, stripe and peak
		PartKit.blob(holder, Vector3.new(1.05, 0.6, 1.0), CFrame.new(0.24, -0.34, 0) * CFrame.Angles(0, 0, 0.12), rider.helmet)
		PartKit.block(holder, Vector3.new(0.3, 0.12, 0.8), CFrame.new(0.62, -0.32, 0), paint.body)
		PartKit.blob(holder, Vector3.new(0.95, 0.5, 1.22), CFrame.new(0.3, 0.02, 0), rider.visor)
		PartKit.blob(holder, Vector3.new(0.34, 0.12, 1.28), CFrame.new(0.38, 0.1, 0) * CFrame.Angles(0, 0, -0.15), rider.visorShine)
		PartKit.blob(holder, Vector3.new(1.1, 0.26, 1.2), CFrame.new(-0.12, 0.33, 0) * CFrame.Angles(0, 0, 0.1), paint.body)
		PartKit.polygon(
			holder,
			{ Vector2.new(0.1, 0.5), Vector2.new(0.3, 0.26), Vector2.new(1.02, 0.36), Vector2.new(0.98, 0.46) },
			0,
			0.9,
			paint.body
		)
	end)

	type Limb = { upper: BasePart, lower: BasePart, middle: BasePart, tip: BasePart, side: number }
	local function limb(length: number, radius: number, upper: Color3, lower: Color3, tip: Color3, tipSize: Vector3, side: number): Limb
		local along = Vector3.new(length, 0, 0)
		return {
			upper = PartKit.rod(model, radius, Vector3.zero, along, upper),
			lower = PartKit.rod(model, radius * 0.92, Vector3.zero, along, lower),
			middle = PartKit.ball(model, radius, Vector3.zero, upper),
			tip = PartKit.blob(model, tipSize, CFrame.identity, tip),
			side = side,
		}
	end
	local gloveSize, bootSize = Vector3.new(0.46, 0.42, 0.44), Vector3.new(0.85, 0.42, 0.46)
	local arms, legs = {}, {}
	for _, side in { SIDE, -SIDE } do
		table.insert(arms, limb(ARM, 0.19, rider.jersey, rider.jersey, rider.gloves, gloveSize, side))
		table.insert(legs, limb(LEG, 0.25, rider.pants, rider.boots, rider.boots, bootSize, side))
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
		place(limbParts.tip, base * CFrame.new(b))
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
			place(forks[index], root * PartKit.between(axle, axle + direction * 1.5))
			place(forkTubes[index], root * PartKit.between(top, top - direction * 1.5))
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
