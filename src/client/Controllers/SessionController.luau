--!strict
-- Tells the server how a run is going, and remembers what the server says back.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)

local SessionController = {}

local runEvent: RemoteEvent
local profile: Net.Profile = { coins = 0, levels = {} }

function SessionController.profile(): Net.Profile
	return profile
end

function SessionController.send(kind: string, value: any?)
	runEvent:FireServer(kind, value)
end

function SessionController.start(onProfile: () -> (), onResult: (Net.RunResult) -> ())
	for index = 1, #LevelRegistry do
		profile.levels[index] = { stars = 0, best = 0 }
	end
	local remotes = ReplicatedStorage:WaitForChild(Net.folder)
	runEvent = remotes:WaitForChild(Net.run) :: RemoteEvent
	local profileEvent = remotes:WaitForChild(Net.profile) :: RemoteEvent
	local resultEvent = remotes:WaitForChild(Net.result) :: RemoteEvent

	profileEvent.OnClientEvent:Connect(function(latest: Net.Profile)
		profile = latest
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
