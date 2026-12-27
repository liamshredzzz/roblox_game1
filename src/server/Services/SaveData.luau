--!strict
-- Turns a player's profile into what is stored, and back. Anything odd in a save
-- is repaired here, and anything this version does not know is left alone, so an
-- older server cannot wipe what a newer one stored.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)
local Settings = require(ReplicatedStorage.Shared.Rules.Settings)
local Shop = require(ReplicatedStorage.Shared.Rules.Shop)
local ShopConfig = require(ReplicatedStorage.Shared.Config.ShopConfig)

export type Stored = { [string]: any }

local STARTER = "rookie"
-- Roblox asks again only about purchases it was not told about, so old ones can go.
local RECEIPTS_KEPT = 100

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

-- The text in a saved list, each only once
local function texts(value: unknown): { string }
	local found: { string } = {}
	if type(value) == "table" then
		for _, text in value :: { unknown } do
			if type(text) == "string" and not table.find(found, text) then
				table.insert(found, text)
			end
		end
	end
	return found
end

-- What was on in each slot. Whether it is owned is not known yet.
local function readWorn(value: unknown): { [string]: string }
	local worn: { [string]: string } = {}
	if type(value) == "table" then
		for _, entry in ShopConfig.entries do
			local item = entry.wears or entry.id
			if entry.slot and entry.slot ~= "bike" and (value :: any)[entry.slot] == item then
				worn[entry.slot] = item
			end
		end
	end
	return worn
end

local function readColors(value: unknown): Net.Colors
	return Shop.cleanColors(value) or { body = 1, trim = 11 }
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

	local skipped: { number } = {}
	if type(stored.skipped) == "table" then
		for _, level in stored.skipped do
			if whole(level) == level and LevelRegistry[level] and not table.find(skipped, level) then
				table.insert(skipped, level)
			end
		end
	end

	local profile: Net.Profile = {
		coins = whole(stored.coins),
		levels = levels,
		bikes = texts(stored.bikes),
		bike = STARTER,
		settings = Settings.clean(stored.settings),
		passes = {},
		checked = false,
		worn = readWorn(stored.worn),
		colors = readColors(stored.colors),
		skips = whole(stored.skips),
		skipped = skipped,
		granted = texts(stored.granted),
		receipts = texts(stored.receipts),
		saving = true,
	}
	local ridden = if type(stored.bike) == "string" then Progress.findBike(stored.bike) else nil
	-- Whether a bike from the shop is theirs is not known until Roblox has been asked.
	if ridden and (ridden.shop or Progress.ownsBike(profile, ridden)) then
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
	stored.worn = table.clone(profile.worn)
	stored.colors = table.clone(profile.colors)
	stored.skips = profile.skips
	stored.skipped = table.clone(profile.skipped)
	stored.granted = table.clone(profile.granted)
	local receipts = profile.receipts
	stored.receipts = table.move(receipts, math.max(1, #receipts - RECEIPTS_KEPT + 1), #receipts, 1, {})
end

return SaveData
