--!strict
-- The picture on each card in the shop. Anything that can be worn is drawn with the
-- same parts as in the ride, in a small still scene of its own.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BikeBuilder = require(script.Parent.BikeBuilder)
local BikeConfig = require(ReplicatedStorage.Shared.Config.BikeConfig)
local CrashEffect = require(script.Parent.CrashEffect)
local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)
local RiderParts = require(script.Parent.RiderParts)
local Shop = require(ReplicatedStorage.Shared.Rules.Shop)
local ShopConfig = require(ReplicatedStorage.Shared.Config.ShopConfig)
local SkinConfig = require(ReplicatedStorage.Shared.Config.SkinConfig)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local TrailEffect = require(script.Parent.TrailEffect)
local UI = require(script.Parent.Parent.UI.UIComponents)

local VIEW_ANGLE = 15
local SIZE = PhysicsConfig.size
-- How long after the crash each picture is taken
local MOMENTS: { [string]: number } = { confettiCrash = 0.32, lightningCrash = 0.03, pixelCrash = 0.42, fireworksCrash = 0.72 }

local ShopArt = {}

-- A still scene, seen from straight ahead: its middle, and how much of it shows from
-- top to bottom.
local function scene(parent: GuiObject, middle: Vector3, height: number, build: (Instance) -> ())
	local view = Instance.new("ViewportFrame")
	view.Name = "Scene"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.new(0.78, 0.8, 0.86)
	view.LightColor = Color3.new(1, 0.97, 0.9)
	view.LightDirection = Vector3.new(-0.4, -1, -0.9)
	local camera = Instance.new("Camera")
	camera.FieldOfView = VIEW_ANGLE
	local distance = height / (2 * math.tan(math.rad(VIEW_ANGLE) / 2))
	camera.CFrame = CFrame.new(middle + Vector3.new(0, 0, distance))
	camera.Parent = view
	view.CurrentCamera = camera
	build(view)
	view.Parent = parent
end

local function stand(bike: BikeBuilder.Bike, stunt: number?)
	local rear = Vector3.new(-PhysicsConfig.wheelX, PhysicsConfig.wheelY, 0)
	local front = Vector3.new(PhysicsConfig.wheelX, PhysicsConfig.wheelY, 0)
	bike.move(CFrame.identity, rear, 0.2, front, 0.5, { lean = 0, limbs = 0, stunt = stunt, flair = if stunt then 1 else 0 })
end

local function bikeScene(parent: GuiObject, item: string?, stunt: number?)
	local bike = if item then Shop.bikeOf(item) else nil
	scene(parent, Vector3.new(0, 1.3 * SIZE, 0), 6.7 * SIZE, function(view)
		stand(BikeBuilder.build(view, (bike or BikeConfig[1]).paint), stunt)
	end)
end

local function skinScene(parent: GuiObject, skin: string)
	scene(parent, Vector3.new(-0.15, 1.35, 0), 2.9, function(view)
		local colors: any = table.clone(SkinConfig[skin])
		colors.outline = Theme.UI.outline
		local body, head = Instance.new("Folder"), Instance.new("Folder")
		RiderParts.torso(body, colors, 1, skin)
		RiderParts.head(head, colors, skin)
		for _, part in head:GetChildren() do
			if part:IsA("BasePart") then
				part.CFrame = CFrame.new(0.1, 1.72, 0) * part.CFrame
			end
		end
		body.Parent = view
		head.Parent = view
	end)
end

local function trailScene(parent: GuiObject, kind: string)
	scene(parent, Vector3.new(-9.5, 0.4, 0), 9, function(view)
		local trail = TrailEffect.build(view, kind)
		for step = 1, 60 do
			trail.update(0, 1.5 * math.sin(step / 8 + 0.8), 1 / 60, 36)
		end
	end)
end

local function crashScene(parent: GuiObject, kind: string)
	local fireworks, lightning = kind == "fireworksCrash", kind == "lightningCrash"
	local middle = if fireworks then Vector3.new(0, 15.5, 0) elseif lightning then Vector3.new(2, 7, 0) else Vector3.new(0, 3, 0)
	scene(parent, middle, if fireworks then 21 elseif lightning then 20 else 15, function(view)
		local effect = CrashEffect.build(view, kind)
		effect.play(0, 0, 0, { bike = "rookie", paint = BikeConfig[1].paint, stunts = false, tag = false, key = "" })
		effect.update(MOMENTS[kind])
	end)
end

local function words(parent: GuiObject, text: string, size: number, x: number, y: number, color: Color3): TextLabel
	local label = UI.label(parent, text, size, UDim2.fromOffset(120, size + 6), UDim2.fromScale(x, y))
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Font = Theme.Font.title
	label.TextColor3 = color
	label.ZIndex = 3
	UI.outlineText(label, 3)
	return label
end

-- A square in the middle to draw in
local function canvas(parent: GuiObject): Frame
	return UI.icon(parent, 84, UDim2.fromScale(0.5, 0.5))
end

local drawings: { [string]: (parent: GuiObject) -> () } = {
	vip = function(parent)
		bikeScene(parent, "vipBike")
		words(parent, "VIP", 30, 0.8, 0.2, Theme.UI.yellow)
	end,
	starterPack = function(parent)
		bikeScene(parent, "starterBike")
		words(parent, "+500", 24, 0.78, 0.18, Theme.UI.yellow)
	end,
	doubleCoins = function(parent)
		local icon = canvas(parent)
		for index, spot in { { 0.28, 0.6 }, { 0.62, 0.42 } } do
			UI.dot(icon, spot[1], spot[2], 0.72, Theme.UI.darkOrange).ZIndex = index
			UI.dot(icon, spot[1], spot[2], 0.6, Theme.UI.yellow).ZIndex = index
		end
		words(parent, "2X", 46, 0.5, 0.5, Theme.UI.white)
	end,
	bikeColors = function(parent)
		local icon = canvas(parent)
		for index = 1, 10 do
			local turn = 2 * math.pi * index / 10
			UI.dot(icon, 0.5 + 0.42 * math.sin(turn), 0.5 - 0.42 * math.cos(turn), 0.25, ShopConfig.palette[index].color)
		end
		UI.dot(icon, 0.5, 0.5, 0.4, Theme.UI.white)
	end,
	stuntMoves = function(parent)
		bikeScene(parent, nil, 1)
	end,
	allTrails = function(parent)
		for index, kind in { "fireTrail", "lightningTrail", "rainbowTrail", "lavaTrail", "galaxyTrail" } do
			local strip = Instance.new("Frame")
			strip.BackgroundTransparency = 1
			strip.Position = UDim2.fromScale(0, (index - 1) * 0.17 - 0.07)
			strip.Size = UDim2.fromScale(1, 0.45)
			strip.Parent = parent
			trailScene(strip, kind)
		end
	end,
	allCosmetics = function(parent)
		for index, item in { "ghostBike", "cyberBike", "galaxyBike" } do
			local spot = Instance.new("Frame")
			spot.BackgroundTransparency = 1
			spot.Position = UDim2.fromScale(({ 0, 0.42, 0.18 })[index], ({ 0, 0.04, 0.36 })[index])
			spot.Size = UDim2.fromScale(0.6, 0.62)
			spot.Parent = parent
			bikeScene(spot, item)
		end
	end,
	skipLevel = function(parent)
		local icon = canvas(parent)
		UI.triangle(icon, 0.26, 0.5, 0.52, 90, Theme.UI.orange)
		UI.triangle(icon, 0.64, 0.5, 0.52, 90, Theme.UI.yellow)
		UI.bar(icon, 0.93, 0.5, 0.12, 0.56, 0, Theme.UI.cream)
	end,
}

function ShopArt.draw(parent: GuiObject, entry: ShopConfig.Entry)
	local drawing = drawings[entry.id]
	if drawing then
		drawing(parent)
	elseif entry.slot == "bike" then
		bikeScene(parent, entry.id)
	elseif entry.slot == "skin" then
		skinScene(parent, entry.id)
	elseif entry.slot == "trail" then
		trailScene(parent, entry.id)
	elseif entry.slot == "crash" then
		crashScene(parent, entry.id)
	end
end

return ShopArt
