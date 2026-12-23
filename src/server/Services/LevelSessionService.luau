--!strict
-- Listens to each player's run and answers when it is finished. Every message is
-- checked here or in RunJudge; the device decides nothing.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local GarageService = require(script.Parent.GarageService)
local ProfileService = require(script.Parent.ProfileService)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)
local RewardService = require(script.Parent.RewardService)
local RunJudge = require(script.Parent.RunJudge)
local Settings = require(ReplicatedStorage.Shared.Rules.Settings)

local MESSAGES_PER_SECOND = 8
local MESSAGE_BURST = 24

type Session = { run: RunJudge.Run?, allowance: number, lastMessage: number }

local LevelSessionService = {}

local sessions: { [Player]: Session } = {}

local function sessionOf(player: Player, now: number): Session
	local known = sessions[player]
	if known then
		return known
	end
	local session: Session = { run = nil, allowance = MESSAGE_BURST, lastMessage = now }
	sessions[player] = session
	return session
end

-- Each player may send a short burst, then only so many a second.
local function allow(session: Session, now: number): boolean
	session.allowance = math.min(MESSAGE_BURST, session.allowance + (now - session.lastMessage) * MESSAGES_PER_SECOND)
	session.lastMessage = now
	if session.allowance < 1 then
		return false
	end
	session.allowance -= 1
	return true
end

function LevelSessionService.start()
	local folder = Instance.new("Folder")
	folder.Name = Net.folder
	local function remote(name: string): RemoteEvent
		local event = Instance.new("RemoteEvent")
		event.Name = name
		event.Parent = folder
		return event
	end
	local runEvent, profileEvent, resultEvent = remote(Net.run), remote(Net.profile), remote(Net.result)

	local function finish(player: Player, profile: Net.Profile, run: RunJudge.Run, claim: unknown, now: number)
		local verdict = RunJudge.finish(run, claim, now)
		if verdict then
			resultEvent:FireClient(player, RewardService.award(profile, run.level, verdict))
			return
		end
		local refused: Net.RunResult = {
			accepted = false,
			level = run.level.number,
			time = 0,
			stars = 0,
			best = profile.levels[run.level.number].best,
			newBest = false,
			reward = { finish = 0, stars = 0, pickups = 0, stunts = 0, world = 0, total = 0 },
			profile = profile,
		}
		resultEvent:FireClient(player, refused)
	end

	runEvent.OnServerEvent:Connect(function(player: Player, kind: unknown, value: unknown)
		local now = os.clock()
		local session = sessionOf(player, now)
		if not allow(session, now) then
			return
		end

		local profile = ProfileService.get(player)
		if not profile then
			return -- sent as soon as it has loaded
		end
		if kind == "hello" then
			profileEvent:FireClient(player, profile)
			return
		elseif kind == "start" then
			local level = if type(value) == "number" then LevelRegistry[value] else nil
			local open = level ~= nil and Progress.isOpen(profile, level.number)
			session.run = if level and open then RunJudge.new(level) else nil
			return
		elseif kind == "buy" or kind == "equip" then
			local change = if kind == "buy" then GarageService.buy else GarageService.equip
			change(profile, value)
			-- Sent even if nothing changed, so that the device stops waiting.
			profileEvent:FireClient(player, profile)
			return
		elseif kind == "settings" then
			profile.settings = Settings.clean(value)
			return
		end

		local run = session.run
		if not run then
			return
		end
		if kind == "go" then
			RunJudge.go(run, now)
		elseif kind == "pause" then
			RunJudge.pause(run, now)
		elseif kind == "resume" then
			RunJudge.resume(run, now)
		elseif kind == "checkpoint" and type(value) == "number" then
			RunJudge.checkpoint(run, value, now)
		elseif kind == "finish" and not run.over then
			finish(player, profile, run, value, now)
		end
	end)

	Players.PlayerRemoving:Connect(function(player: Player)
		sessions[player] = nil
	end)

	ProfileService.start(function(player: Player, profile: Net.Profile)
		profileEvent:FireClient(player, profile)
	end)

	-- Last, so that a device that finds the folder finds everything in it.
	folder.Parent = ReplicatedStorage
end

return LevelSessionService
