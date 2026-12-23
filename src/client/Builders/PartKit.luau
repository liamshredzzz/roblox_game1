--!strict
-- Small building blocks for making models out of parts. Nothing made here
-- collides: the physics has its own outline of the level.

local PartKit = {}

export type Options = {
	material: Enum.Material?,
	shadow: boolean?,
	name: string?,
	transparency: number?,
}

local function setUp(part: BasePart, size: Vector3, cframe: CFrame, color: Color3, options: Options?)
	local settings: Options = options or {}
	part.Name = settings.name or "Part"
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = settings.shadow ~= false
	part.Material = settings.material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Transparency = settings.transparency or 0
	part.Color = color
	part.Size = size
	part.CFrame = cframe
end

function PartKit.block(parent: Instance?, size: Vector3, cframe: CFrame, color: Color3, options: Options?): Part
	local part = Instance.new("Part")
	setUp(part, size, cframe, color, options)
	part.Parent = parent
	return part
end

function PartKit.ball(parent: Instance?, radius: number, position: Vector3, color: Color3, options: Options?): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	setUp(part, Vector3.one * radius * 2, CFrame.new(position), color, options)
	part.Parent = parent
	return part
end

-- A disc facing the camera: its flat sides point along Z.
function PartKit.disc(
	parent: Instance?,
	radius: number,
	depth: number,
	position: Vector3,
	color: Color3,
	options: Options?
): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder -- a cylinder's axis is its X axis
	setUp(
		part,
		Vector3.new(depth, radius * 2, radius * 2),
		CFrame.new(position) * CFrame.Angles(0, math.pi / 2, 0),
		color,
		options
	)
	part.Parent = parent
	return part
end

-- A squashed ball. Ball parts are always round, so this stretches one with a mesh.
function PartKit.blob(parent: Instance?, size: Vector3, cframe: CFrame, color: Color3, options: Options?): Part
	local part = Instance.new("Part")
	setUp(part, size, cframe, color, options)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = parent
	return part
end

-- The CFrame of a rod whose X axis runs from a to b.
function PartKit.between(a: Vector3, b: Vector3): CFrame
	local along = b - a
	local angle = math.atan2(along.Y, along.X)
	local flat = math.sqrt(along.X * along.X + along.Y * along.Y)
	return CFrame.new((a + b) / 2) * CFrame.Angles(0, 0, angle) * CFrame.Angles(0, -math.atan2(along.Z, flat), 0)
end

function PartKit.rod(
	parent: Instance?,
	radius: number,
	a: Vector3,
	b: Vector3,
	color: Color3,
	options: Options?
): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	setUp(part, Vector3.new((b - a).Magnitude, radius * 2, radius * 2), PartKit.between(a, b), color, options)
	part.Parent = parent
	return part
end

-- A flat triangle standing in the XY plane, made from two wedges.
function PartKit.triangle(
	parent: Instance?,
	a: Vector2,
	b: Vector2,
	c: Vector2,
	z: number,
	depth: number,
	color: Color3,
	options: Options?
): { BasePart }
	-- Rest the triangle on its longest side, with the third corner above it.
	local ab, bc, ca = (b - a).Magnitude, (c - b).Magnitude, (a - c).Magnitude
	if ab >= bc and ab >= ca then
		a, b, c = c, a, b
	elseif ca >= bc and ca >= ab then
		a, b, c = b, c, a
	end

	local base = (c - b).Unit
	local up = Vector2.new(-base.Y, base.X)
	if up:Dot(a - b) < 0 then
		b, c = c, b
		base = -base
		up = -up
	end
	local height = (a - b):Dot(up)
	local reach = (a - b):Dot(base)
	local width = (c - b).Magnitude

	local parts: { BasePart } = {}
	-- A wedge's upright face is at its back (+Z) and its slope faces the front.
	local function wedge(from: Vector2, length: number, back: Vector2)
		if length < 0.01 or height < 0.01 then
			return
		end
		local part = Instance.new("WedgePart")
		local middle = (from + a) / 2
		local backAxis = Vector3.new(back.X, back.Y, 0)
		local upAxis = Vector3.new(up.X, up.Y, 0)
		setUp(
			part,
			Vector3.new(depth, height, length),
			CFrame.fromMatrix(Vector3.new(middle.X, middle.Y, z), upAxis:Cross(backAxis), upAxis, backAxis),
			color,
			options
		)
		part.Parent = parent
		table.insert(parts, part)
	end
	wedge(b, reach, base)
	wedge(c, width - reach, -base)
	return parts
end

-- A flat shape whose corners all bulge outward.
function PartKit.polygon(
	parent: Instance?,
	corners: { Vector2 },
	z: number,
	depth: number,
	color: Color3,
	options: Options?
): { BasePart }
	local parts: { BasePart } = {}
	for index = 2, #corners - 1 do
		for _, part in PartKit.triangle(parent, corners[1], corners[index], corners[index + 1], z, depth, color, options) do
			table.insert(parts, part)
		end
	end
	return parts
end

return PartKit
