--!strict
-- Tells the server how a run is going, and remembers what the server says back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local Settings = require(ReplicatedStorage.Shared.Rules.Settings)

local SessionController = {}

local runEvent: RemoteEvent
local shopEvent: RemoteEvent
-- A stand-in until the real one arrives
local profile: Net.Profile = {
	coins = 0,
	levels = {},
	bikes = {},
	bike = "rookie",
	settings = Settings.defaults(),
	passes = {},
	checked = false,
	worn = {},
	colors = { body = 1, trim = 1 },
	skips = 0,
	skipped = {},
	granted = {},
	receipts = {},
	saving = true,
}
local ready = false

-- Whether the player's saved progress has arrived.
function SessionController.isReady(): boolean
	return ready
end

function SessionController.profile(): Net.Profile
	return profile
end

function SessionController.send(kind: string, value: any?)
	runEvent:FireServer(kind, value)
end

-- Asks the server to change what is on, or to use a skip.
function SessionController.shop(kind: "wear" | "remove" | "colors" | "skip", value: any)
	shopEvent:FireServer(kind, value)
end

function SessionController.start(onProfile: () -> (), onResult: (Net.RunResult) -> ())
	for index = 1, #LevelRegistry do
		profile.levels[index] = { stars = 0, best = 0 }
	end
	local remotes = ReplicatedStorage:WaitForChild(Net.folder)
	runEvent = remotes:WaitForChild(Net.run) :: RemoteEvent
	shopEvent = remotes:WaitForChild(Net.shop) :: RemoteEvent
	local profileEvent = remotes:WaitForChild(Net.profile) :: RemoteEvent
	local resultEvent = remotes:WaitForChild(Net.result) :: RemoteEvent

	profileEvent.OnClientEvent:Connect(function(latest: Net.Profile)
		profile = latest
		ready = true
		onProfile()
	end)
	resultEvent.OnClientEvent:Connect(function(result: Net.RunResult)
		profile = result.profile
		onProfile()
		onResult(result)
	end)
	SessionController.send("hello")
end

return SessionController
