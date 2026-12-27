--!strict
-- Dust, crash puffs and the words that float up after a stunt. One emitter of
-- each kind is made at the start and moved to wherever it is needed.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local PartKit = require(script.Parent.Parent.Builders.PartKit)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local WorldTheme = require(ReplicatedStorage.Shared.Config.WorldTheme)

local WORDS_SECONDS = 0.8
local DUST_INTERVAL = 0.05

local WEATHER_HEIGHT = 46 -- above the middle of the view

local EffectsController = {}

type Source = { part: Part, emitter: ParticleEmitter }

local holder: Folder
local dust: Source
local puff: Source
local sparkle: Source
local splinter: Source
local glow: Source
local fire: Source
local flame: Source
local smoke: Source
local weather: Source
local sinceDust = 0
local share = 1 -- of the usual number of particles

local function createSource(name: string, color: Color3, size: number, speed: NumberRange, lifetime: NumberRange, texture: string): Source
	local part = PartKit.block(holder, Vector3.new(0.2, 0.2, 0.2), CFrame.identity, color, { name = name, transparency = 1, shadow = false })
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture = texture
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0
	emitter.LightInfluence = 0
	emitter.Lifetime = lifetime
	emitter.Speed = speed
	emitter.SpreadAngle = Vector2.new(50, 50)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.Drag = 2
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.5),
		NumberSequenceKeypoint.new(1, size),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = part
	return { part = part, emitter = emitter }
end

local function emit(source: Source, x: number, y: number, amount: number)
	source.part.CFrame = CFrame.new(x, y, 1)
	source.emitter:Emit(math.ceil(amount * share))
end

-- How many flakes of snow or ash fall each second in each world
local FALLING = { 0, 0, 34, 0, 16 }
local world = 1

local function setWeather()
	weather.emitter.Rate = FALLING[world] * share
	weather.emitter.Enabled = FALLING[world] > 0
end

-- Fewer particles, for a calmer picture.
function EffectsController.setReduced(on: boolean)
	share = if on then 0.35 else 1
	setWeather()
end

-- Dust the colour of the ground, and whatever falls from the sky there.
function EffectsController.setWorld(number: number)
	world = number
	local palette = WorldTheme[world]
	dust.emitter.Color = ColorSequence.new(palette.dust)
	splinter.emitter.Color = ColorSequence.new(palette.wood)
	weather.emitter.Color = ColorSequence.new(palette.dust)
	weather.emitter:Clear()
	setWeather()
end

-- Keeps the snow or ash falling where the camera is looking.
function EffectsController.follow(cameraX: number, cameraY: number)
	if FALLING[world] > 0 then
		weather.part.CFrame = CFrame.new(cameraX + 20, cameraY + WEATHER_HEIGHT, -14)
	end
end

function EffectsController.start(parent: Instance)
	holder = Instance.new("Folder")
	holder.Name = "Effects"
	holder.Parent = parent
	local cloud = "rbxasset://textures/particles/smoke_main.dds"
	local star = "rbxasset://textures/particles/sparkles_main.dds"
	dust = createSource("Dust", WorldTheme[1].dust, 1.8, NumberRange.new(2, 5), NumberRange.new(0.3, 0.55), cloud)
	puff = createSource("Puff", WorldTheme[1].cloud, 5, NumberRange.new(8, 16), NumberRange.new(0.4, 0.7), cloud)
	splinter = createSource("Splinter", WorldTheme[1].wood, 1.2, NumberRange.new(2, 5), NumberRange.new(0.25, 0.45), cloud)
	glow = createSource("Glow", Theme.Checkpoint.glow, 1.3, NumberRange.new(10, 20), NumberRange.new(0.4, 0.8), star)
	fire = createSource("Fire", Theme.UI.orange, 6, NumberRange.new(12, 26), NumberRange.new(0.3, 0.6), cloud)
	flame = createSource("Flame", Theme.UI.yellow, 4.5, NumberRange.new(6, 18), NumberRange.new(0.2, 0.45), cloud)
	flame.emitter.LightEmission = 0.6
	smoke = createSource("Smoke", Theme.UI.outline, 8, NumberRange.new(5, 12), NumberRange.new(0.7, 1.2), cloud)
	weather = createSource("Weather", WorldTheme[3].dust, 0.55, NumberRange.new(11, 17), NumberRange.new(5, 6), star)
	weather.part.Size = Vector3.new(170, 0.2, 40)
	weather.emitter.EmissionDirection = Enum.NormalId.Bottom
	weather.emitter.SpreadAngle = Vector2.new(14, 14)
	weather.emitter.Drag = 0
	weather.emitter.Transparency = NumberSequence.new(0.15)
	sparkle = createSource("Sparkle", Theme.UI.yellow, 1, NumberRange.new(14, 26), NumberRange.new(0.4, 0.8), star)
end

-- Called every frame while the back wheel is digging in.
function EffectsController.ride(x: number, y: number, wood: boolean, dt: number)
	sinceDust += dt
	if sinceDust >= DUST_INTERVAL / share then
		sinceDust = 0
		emit(if wood then splinter else dust, x, y, 1)
	end
end

function EffectsController.land(x: number, y: number, speed: number)
	emit(dust, x, y, math.clamp(math.floor(speed / 8), 2, 8))
end

function EffectsController.crash(x: number, y: number)
	emit(smoke, x, y, 6)
	emit(fire, x, y, 18)
	emit(flame, x, y, 12)
	emit(sparkle, x, y, 16)
end

-- Into the water, or down a hole
function EffectsController.splash(x: number, y: number)
	emit(puff, x, y, 14)
	emit(sparkle, x, y, 6)
end

-- Dynamite
function EffectsController.explode(x: number, y: number)
	emit(smoke, x, y, 5)
	emit(fire, x, y, 14)
	emit(flame, x, y, 10)
	emit(sparkle, x, y, 10)
end

-- Something that has hit the ground and broken
function EffectsController.shatter(x: number, y: number)
	emit(puff, x, y, 4)
	emit(dust, x, y, 6)
end

function EffectsController.coin(x: number, y: number)
	emit(sparkle, x, y, 4)
end

function EffectsController.checkpoint(x: number, y: number)
	emit(glow, x, y, 14)
end

function EffectsController.celebrate(x: number, y: number)
	emit(sparkle, x, y, 16)
end

function EffectsController.words(text: string, x: number, y: number, color: Color3?)
	local anchor = PartKit.block(holder, Vector3.new(0.2, 0.2, 0.2), CFrame.new(x, y, 3), WorldTheme[1].cloud, { transparency = 1, shadow = false })
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(22, 3.4) -- scale here is measured in studs
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0

	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Theme.Font.heavy
	label.Text = text
	label.TextScaled = true
	label.TextColor3 = color or Theme.UI.yellow
	label.Parent = gui
	local outline = Instance.new("UIStroke")
	outline.Color = Theme.UI.outline
	outline.Thickness = 3
	outline.Parent = label
	gui.Parent = anchor

	local rise = TweenInfo.new(WORDS_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local fade = TweenInfo.new(WORDS_SECONDS * 0.4, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, WORDS_SECONDS * 0.6)
	TweenService:Create(gui, rise, { StudsOffset = Vector3.new(0, 5, 0) }):Play()
	TweenService:Create(label, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(outline, fade, { Transparency = 1 }):Play()
	task.delay(WORDS_SECONDS + 0.05, function()
		anchor:Destroy()
	end)
end

return EffectsController
