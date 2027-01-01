--!strict
-- Plays every sound by name. A sound without an ID is skipped, so the game runs
-- the same whether or not its audio has been uploaded.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)

local MUSIC_FADE = TweenInfo.new(0.8, Enum.EasingStyle.Linear)
local ENGINE_RESPONSE = 9 -- how quickly the engine note follows the throttle
-- The speed each gear runs out at, as a share of top speed.
local GEARS = { 0.2, 0.36, 0.54, 0.76, 1.1 }
local SHIFT_DOWN = 0.5 -- of the gear's own top speed

local SoundController = {}

local groups: { [string]: SoundGroup } = {}
local sounds: { [string]: Sound } = {}
local catalogue: SoundConfig.Sounds = SoundConfig.sounds
local music: string? = nil
local engineLevel = 0 -- 0 switched off, 1 running
local enginePull = 0 -- 0 coasting, 1 on the throttle
local engineRevs = 0.2 -- 1 is as high as the engine goes on the ground
local gear = 1

function SoundController.start(entries: SoundConfig.Sounds?)
	catalogue = entries or SoundConfig.sounds
	for name, volume in SoundConfig.volumes do
		local group = Instance.new("SoundGroup")
		group.Name = name
		group.Volume = volume
		group.Parent = SoundService
		groups[name] = group
	end
	for name, entry in catalogue do
		if entry.id ~= "" then
			local sound = Instance.new("Sound")
			sound.Name = name
			sound.SoundId = `rbxassetid://{entry.id}`
			sound.Looped = entry.looped == true
			sound.Volume = if entry.looped then 0 else entry.volume
			sound.SoundGroup = groups[entry.group]
			sound.Parent = SoundService
			sounds[name] = sound
		end
	end
end

function SoundController.setVolume(group: SoundConfig.Group, volume: number)
	groups[group].Volume = math.clamp(volume, 0, 1)
end

-- Starts a short sound. pitch 1 is as recorded.
function SoundController.play(name: string, pitch: number?)
	local sound = sounds[name]
	if not sound then
		return
	end
	local variety = catalogue[name].variety or 0
	sound.PlaybackSpeed = (pitch or 1) * (1 + (math.random() * 2 - 1) * variety)
	sound:Play()
end

-- Fades from whatever is playing to another piece of music.
function SoundController.playMusic(name: string)
	if music == name then
		return
	end
	local last = if music then sounds[music] else nil
	if last then
		TweenService:Create(last, MUSIC_FADE, { Volume = 0 }):Play()
		task.delay(MUSIC_FADE.Time, function()
			if last.Volume == 0 then
				last:Stop()
			end
		end)
	end
	music = name
	local sound = sounds[name]
	if sound then
		sound:Play()
		TweenService:Create(sound, MUSIC_FADE, { Volume = catalogue[name].volume }):Play()
	end
end

local function hold(name: string, volume: number, pitch: number)
	local sound = sounds[name]
	if not sound then
		return
	end
	sound.Volume = volume * catalogue[name].volume
	sound.PlaybackSpeed = pitch
	local audible = volume > 0.01
	if sound.Playing ~= audible then
		sound.Playing = audible
	end
end

-- Every frame. The engine climbs through its gears with speed, growls on the
-- throttle, burbles off it, and revs freely in the air. With running false it
-- dies away.
function SoundController.engine(running: boolean, speed: number, throttle: boolean, airborne: boolean, dt: number)
	local pace = math.clamp(math.abs(speed) / PhysicsConfig.maxSpeed, 0, 1)
	local blend = 1 - math.exp(-ENGINE_RESPONSE * dt)
	local revs
	if airborne then
		revs = if throttle then 1.15 else 0.35
	else
		if pace > GEARS[gear] and gear < #GEARS then
			gear += 1
			enginePull *= 0.3 -- the moment without drive that a change of gear takes
		elseif gear > 1 and pace < GEARS[gear] * SHIFT_DOWN then
			gear -= 1
		end
		revs = math.max(pace / GEARS[gear], if throttle then 0.5 else 0.15)
	end
	engineRevs += (revs - engineRevs) * blend
	enginePull += ((if throttle then 1 else 0) - enginePull) * blend
	engineLevel += ((if running then 1 else 0) - engineLevel) * blend
	hold("engine", engineLevel * enginePull, 0.5 + 0.8 * engineRevs)
	hold("idle", engineLevel * (1 - enginePull) * (0.6 + 0.4 * engineRevs), 0.8 + 1.3 * engineRevs)
	hold("tires", if running and not airborne then pace * pace else 0, 0.8 + 0.4 * pace)
end

return SoundController
