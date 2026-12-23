--!strict
-- Plays every sound by name. A sound that is not uploaded yet uses its stand-in,
-- and one without either is skipped.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local PhysicsConfig = require(ReplicatedStorage.Shared.Config.PhysicsConfig)
local SoundConfig = require(ReplicatedStorage.Shared.Config.SoundConfig)

local MUSIC_FADE = TweenInfo.new(0.8, Enum.EasingStyle.Linear)
local ENGINE_RESPONSE = 9 -- how quickly the engine note follows the throttle

local SoundController = {}

local groups: { [string]: SoundGroup } = {}
local sounds: { [string]: Sound } = {}
local pitches: { [string]: number } = {}
local catalogue: SoundConfig.Sounds = SoundConfig.sounds
local music: string? = nil
local engineLevel = 0
local engineNote = 0.6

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
		local standIn = if entry.id == "" then entry.standIn else nil
		if entry.id ~= "" or standIn then
			local sound = Instance.new("Sound")
			sound.Name = name
			sound.SoundId = if standIn then standIn.sound else `rbxassetid://{entry.id}`
			sound.Looped = entry.looped == true
			sound.Volume = if entry.looped then 0 else entry.volume
			sound.SoundGroup = groups[entry.group]
			sound.Parent = SoundService
			sounds[name] = sound
			pitches[name] = if standIn then standIn.pitch else 1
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
	sound.PlaybackSpeed = pitches[name] * (pitch or 1) * (1 + (math.random() * 2 - 1) * variety)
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
	sound.PlaybackSpeed = pitches[name] * pitch
	local audible = volume > 0.01
	if sound.Playing ~= audible then
		sound.Playing = audible
	end
end

-- Every frame. The engine rises with speed and throttle, and revs freely in the
-- air. With running false it dies away.
function SoundController.engine(running: boolean, speed: number, throttle: boolean, airborne: boolean, dt: number)
	local pace = math.clamp(math.abs(speed) / PhysicsConfig.maxSpeed, 0, 1)
	local note = 0.6 + 0.75 * pace + (if throttle then (if airborne then 0.4 else 0.15) else 0)
	local level = if not running then 0 elseif throttle then 1 else 0.45 + 0.25 * pace
	local blend = 1 - math.exp(-ENGINE_RESPONSE * dt)
	engineNote += (note - engineNote) * blend
	engineLevel += (level - engineLevel) * blend
	hold("engine", engineLevel, engineNote)
	hold("tires", if running and not airborne then pace * pace else 0, 0.8 + 0.4 * pace)
end

return SoundController
