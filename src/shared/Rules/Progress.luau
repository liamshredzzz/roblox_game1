--!strict
-- What a player has unlocked. The server decides with these; the menus use the
-- same rules to show it.

local Shared = script.Parent.Parent
local BikeConfig = require(Shared.Config.BikeConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Net = require(Shared.Net)

local Progress = {}

function Progress.finished(profile: Net.Profile, level: number): boolean
	local record = profile.levels[level]
	return record ~= nil and record.best > 0
end

-- The first level is open; each of the others opens when the one before it is
-- finished.
function Progress.isOpen(profile: Net.Profile, level: number): boolean
	return level == 1 or Progress.finished(profile, level - 1)
end

function Progress.worldFinished(profile: Net.Profile, world: number): boolean
	local size = EconomyConfig.levelsPerWorld
	for level = (world - 1) * size + 1, world * size do
		if not Progress.finished(profile, level) then
			return false
		end
	end
	return true
end

function Progress.findBike(id: string): BikeConfig.Bike?
	for _, bike in BikeConfig do
		if bike.id == id then
			return bike
		end
	end
	return nil
end

function Progress.ownsBike(profile: Net.Profile, bike: BikeConfig.Bike): boolean
	if bike.price == 0 or table.find(profile.bikes, bike.id) then
		return true
	elseif bike.world then
		return Progress.worldFinished(profile, bike.world)
	elseif bike.level then
		return Progress.finished(profile, bike.level)
	end
	return false
end

return Progress
