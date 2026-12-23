--!strict
-- Buying bikes with earned coins, and choosing which one to ride.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Net = require(ReplicatedStorage.Shared.Net)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)

local GarageService = {}

-- Both return whether anything changed.

function GarageService.equip(profile: Net.Profile, id: unknown): boolean
	local bike = if type(id) == "string" then Progress.findBike(id) else nil
	if not bike or not Progress.ownsBike(profile, bike) then
		return false
	end
	profile.bike = bike.id
	return true
end

-- A new bike is ridden straight away.
function GarageService.buy(profile: Net.Profile, id: unknown): boolean
	local bike = if type(id) == "string" then Progress.findBike(id) else nil
	if not bike or not bike.price or Progress.ownsBike(profile, bike) or profile.coins < bike.price then
		return false
	end
	profile.coins -= bike.price
	table.insert(profile.bikes, bike.id)
	profile.bike = bike.id
	return true
end

return GarageService
