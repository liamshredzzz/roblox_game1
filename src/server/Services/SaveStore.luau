--!strict
-- Reads and writes saves so that nothing is lost or copied.
--
-- One visit owns a save at a time: loading puts a lock on it, and a write goes
-- through only while that lock is still ours. A server that dies without letting
-- go leaves a lock that goes stale after a while.

local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
local SaveData = require(script.Parent.SaveData)

-- The one part of a DataStore that is used
export type Store = {
	UpdateAsync: (self: any, key: string, change: (any) -> ...any) -> ...any,
}

type Outcome = "loaded" | "busy" | "unreadable"

local STALE_SECONDS = 150 -- well over the time between autosaves
local LOAD_ATTEMPTS = 7
local LOAD_WAIT = 3
local SAVE_ATTEMPTS = 4

local SaveStore = {}

-- Tests replace these.
SaveStore.wait = task.wait :: (number) -> any
SaveStore.now = os.time :: () -> number

local function keyOf(userId: number): string
	return `player_{userId}`
end

-- Claims a player's save for a visit. Returns nil if it could not be read, in
-- which case nothing must ever be written over it.
function SaveStore.load(store: Store, userId: number, visit: string): Net.Profile?
	for attempt = 1, LOAD_ATTEMPTS do
		local outcome: Outcome? = nil
		local found: SaveData.Stored = {}
		-- Roblox may run the change more than once, so it starts afresh each time.
		local ok, problem = pcall(function()
			store:UpdateAsync(keyOf(userId), function(stored: any): ...any
				if stored ~= nil and (type(stored) ~= "table" or (stored.version or 1) > SaveData.version) then
					outcome = "unreadable"
					return nil
				end
				local save: SaveData.Stored = stored or {}
				local lock = save.lock
				if type(lock) == "table" and lock.visit ~= visit and SaveStore.now() - (lock.time or 0) < STALE_SECONDS then
					outcome = "busy"
					return nil
				end
				outcome = "loaded"
				found = save
				save.version = save.version or SaveData.version
				save.lock = { visit = visit, time = SaveStore.now() }
				return save, { userId }
			end)
		end)
		if ok and outcome == "loaded" then
			local read, profile = pcall(SaveData.read, found)
			if read then
				return profile
			end
			warn(`A save could not be read: {profile}`)
			return nil
		elseif outcome == "unreadable" then
			warn("A save is from a newer version of the game")
			return nil
		elseif not ok then
			warn(`Loading a save failed (try {attempt}): {problem}`)
		end
		if attempt < LOAD_ATTEMPTS then
			SaveStore.wait(LOAD_WAIT)
		end
	end
	return nil
end

-- Writes a profile, and lets go of the save if this is the end of the visit.
-- Returns false if it was not written.
function SaveStore.save(store: Store, userId: number, visit: string, profile: Net.Profile, leaving: boolean): boolean
	for attempt = 1, SAVE_ATTEMPTS do
		local ours = false
		local ok, problem = pcall(function()
			store:UpdateAsync(keyOf(userId), function(stored: any): ...any
				ours = type(stored) == "table" and type(stored.lock) == "table" and stored.lock.visit == visit
				if not ours then
					return nil -- someone newer has it
				end
				SaveData.write(stored, profile)
				stored.lock = if leaving then nil else { visit = visit, time = SaveStore.now() }
				return stored, { userId }
			end)
		end)
		if ok then
			return ours
		end
		warn(`Saving failed (try {attempt}): {problem}`)
		if attempt < SAVE_ATTEMPTS then
			SaveStore.wait(2 ^ (attempt - 1))
		end
	end
	return false
end

return SaveStore
