--!strict
-- Turns a player's profile into what is stored, and back. Anything odd in a save
-- is repaired here, and anything this version does not know is left alone, so an
-- older server cannot wipe what a newer one stored.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)
local Settings = require(ReplicatedStorage.Shared.Rules.Settings)

export type Stored = { [string]: any }

local STARTER = "rookie"

local SaveData = {}

-- Raise this when the layout changes, and add a step to MIGRATIONS.
SaveData.version = 1

-- MIGRATIONS[1] would turn a version 1 save into version 2, and so on.
local MIGRATIONS: { [number]: (Stored) -> () } = {}

local function whole(value: unknown): number
	if type(value) == "number" and value == value and value >= 0 and value < 2 ^ 53 then
		return math.floor(value)
	end
	return 0
end

-- An empty save gives a new player's profile.
function SaveData.read(stored: Stored): Net.Profile
	local version = stored.version or SaveData.version
	for step = version, SaveData.version - 1 do
		MIGRATIONS[step](stored)
	end

	local savedLevels: { [string]: any } = if type(stored.levels) == "table" then stored.levels :: any else {}
	local levels: { Net.LevelRecord } = {}
	for index = 1, #LevelRegistry do
		local saved = savedLevels[tostring(index)]
		local best, stars = 0, 0
		if type(saved) == "table" and type(saved.best) == "number" and saved.best > 0 and saved.best < math.huge then
			best = saved.best
			stars = math.clamp(whole(saved.stars), 1, 3)
		end
		levels[index] = { best = best, stars = stars }
	end

	local bikes: { string } = {}
	if type(stored.bikes) == "table" then
		for _, id in stored.bikes do
			if type(id) == "string" and not table.find(bikes, id) then
				table.insert(bikes, id)
			end
		end
	end

	local profile: Net.Profile = {
		coins = whole(stored.coins),
		levels = levels,
		bikes = bikes,
		bike = STARTER,
		settings = Settings.clean(stored.settings),
		saving = true,
	}
	local ridden = if type(stored.bike) == "string" then Progress.findBike(stored.bike) else nil
	if ridden and Progress.ownsBike(profile, ridden) then
		profile.bike = ridden.id
	end
	return profile
end

-- Writes a profile into a save, in place.
function SaveData.write(stored: Stored, profile: Net.Profile)
	stored.version = SaveData.version
	stored.coins = profile.coins
	-- Keyed by text, because a list with gaps would not survive being stored.
	local levels: { [string]: any } = if type(stored.levels) == "table" then stored.levels :: any else {}
	for index, record in profile.levels do
		if record.best > 0 then
			levels[tostring(index)] = { best = record.best, stars = record.stars }
		end
	end
	stored.levels = levels
	stored.bikes = table.clone(profile.bikes)
	stored.bike = profile.bike
	stored.settings = table.clone(profile.settings)
end

return SaveData
