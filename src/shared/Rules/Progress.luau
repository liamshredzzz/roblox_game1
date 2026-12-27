--!strict
-- What a player has unlocked. The server decides with these; the menus use the
-- same rules to show it.

local Shared = script.Parent.Parent
local BikeConfig = require(Shared.Config.BikeConfig)
local EconomyConfig = require(Shared.Config.EconomyConfig)
local Net = require(Shared.Net)
local ShopConfig = require(Shared.Config.ShopConfig)

local Progress = {}

function Progress.finished(profile: Net.Profile, level: number): boolean
	local record = profile.levels[level]
	return record ~= nil and record.best > 0
end

-- The first level is open; each of the others opens when the one before it is
-- finished or skipped.
function Progress.isOpen(profile: Net.Profile, level: number): boolean
	return level == 1 or Progress.finished(profile, level - 1) or table.find(profile.skipped, level - 1) ~= nil
end

-- The level that a skip would be used on: the first that still has to be ridden.
-- Nil if skipping would open nothing.
function Progress.skippable(profile: Net.Profile): number?
	for level = 1, #profile.levels - 1 do
		if not Progress.isOpen(profile, level + 1) then
			return level
		end
	end
	return nil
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

-- Whether any pass that a player owns gives an item from the shop.
function Progress.ownsItem(profile: Net.Profile, item: string): boolean
	for _, pass in profile.passes do
		if pass == item or table.find(ShopConfig.gives[pass] or {}, item) then
			return true
		end
	end
	return false
end

function Progress.ownsBike(profile: Net.Profile, bike: BikeConfig.Bike): boolean
	if bike.price == 0 or table.find(profile.bikes, bike.id) then
		return true
	elseif bike.world then
		return Progress.worldFinished(profile, bike.world)
	elseif bike.level then
		return Progress.finished(profile, bike.level)
	elseif bike.shop then
		return Progress.ownsItem(profile, bike.shop)
	end
	return false
end

-- The bike being ridden: the one chosen, or the first one while that is not theirs.
function Progress.riding(profile: Net.Profile): BikeConfig.Bike
	local chosen = Progress.findBike(profile.bike)
	return if chosen and Progress.ownsBike(profile, chosen) then chosen else BikeConfig[1]
end

return Progress
