--!strict
-- Each player's coins, stars and best times. For now they last only until the
-- player leaves; saving them is Phase 4.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)

local ProfileService = {}

local profiles: { [Player]: Net.Profile } = {}

function ProfileService.get(player: Player): Net.Profile
	local profile = profiles[player]
	if not profile then
		local levels: { Net.LevelRecord } = {}
		for index = 1, #LevelRegistry do
			levels[index] = { stars = 0, best = 0 }
		end
		profile = { coins = 0, levels = levels }
		profiles[player] = profile
	end
	return profile
end

function ProfileService.forget(player: Player)
	profiles[player] = nil
end

return ProfileService
