--!strict
-- A fixed set of parts for an effect that is drawn afresh every frame: `begin`, then
-- `put` as many pieces as are wanted, then `finish`, which hides the rest. No parts
-- are made or destroyed while the effect runs, and it works on a button's picture
-- as well as in the world.

local PartKit = require(script.Parent.PartKit)

export type Shape = "block" | "blob" | "rod"

export type Pool = {
	begin: () -> (),
	put: (cframe: CFrame, size: Vector3, color: Color3, transparency: number?) -> (),
	line: (a: Vector3, b: Vector3, width: number, color: Color3, transparency: number?) -> (),
	finish: () -> (),
}

local ONE = Vector3.one

return function(parent: Instance, shape: Shape, count: number, material: Enum.Material?): Pool
	local options: PartKit.Options = { material = material, shadow = false, transparency = 1, name = "Piece" }
	local pieces: { Part } = {}
	for index = 1, count do
		pieces[index] = if shape == "blob"
			then PartKit.blob(parent, ONE, CFrame.identity, Color3.new(), options)
			elseif shape == "rod" then PartKit.rod(parent, 0.5, Vector3.zero, Vector3.xAxis, Color3.new(), options)
			else PartKit.block(parent, ONE, CFrame.identity, Color3.new(), options)
	end
	local used, shown = 0, 0

	local function put(cframe: CFrame, size: Vector3, color: Color3, transparency: number?)
		if used >= count then
			return
		end
		used += 1
		local piece = pieces[used]
		piece.Size = size
		piece.CFrame = cframe
		piece.Color = color
		piece.Transparency = transparency or 0
	end

	return {
		begin = function()
			used = 0
		end,
		put = put,
		-- A bar or rod from one place to another
		line = function(a: Vector3, b: Vector3, width: number, color: Color3, transparency: number?)
			local length = (b - a).Magnitude
			if length > 0.01 then
				put(PartKit.between(a, b), Vector3.new(length, width, width), color, transparency)
			end
		end,
		finish = function()
			for index = used + 1, shown do
				pieces[index].Transparency = 1
			end
			shown = used
		end,
	}
end
