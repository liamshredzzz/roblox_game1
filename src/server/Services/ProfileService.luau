--!strict
-- Each player's coins, stars, best times, bikes and settings while they are
-- here. Everything else changes the profile in memory; only this module saves.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
local SaveData = require(script.Parent.SaveData)
local SaveStore = require(script.Parent.SaveStore)

local STORE = "FlipRushPlayers"
local AUTOSAVE_SECONDS = 60
local SHUTDOWN_SECONDS = 25 -- Roblox allows 30

type Session = {
	userId: number,
	visit: string,
	profile: Net.Profile?, -- nil until loaded
	temporary: boolean, -- true if the real save could not be read
}

local ProfileService = {}

local sessions: { [Player]: Session } = {}
local store: SaveStore.Store? = nil
local leaving = 0 -- final saves still under way
local onLoaded: (Player, Net.Profile) -> ()
local onChanged: (Player, Net.Profile) -> ()

-- Nil while the player's save is still loading.
function ProfileService.get(player: Player): Net.Profile?
	local session = sessions[player]
	return if session then session.profile else nil
end

-- Waits for the player's save. Nil if they leave first, or if it could not be read,
-- in which case nothing that was paid for may be put in it.
function ProfileService.await(player: Player): Net.Profile?
	local session = sessions[player]
	while session and not session.profile and sessions[player] == session do
		task.wait(0.25)
	end
	if not session or sessions[player] ~= session then
		return nil
	end
	return if session.temporary and not RunService:IsStudio() then nil else session.profile
end

-- Saves at once. Returns true only when everything in the profile is safely stored.
-- Studio has no saves, and its purchases are not real, so there it always is.
function ProfileService.persist(player: Player): boolean
	if RunService:IsStudio() then
		return true
	end
	local session, target = sessions[player], store
	if not session or not session.profile or session.temporary or not target then
		return false
	end
	return SaveStore.save(target, session.userId, session.visit, session.profile, false)
end

local function autosave(player: Player, session: Session, profile: Net.Profile, target: SaveStore.Store)
	while true do
		task.wait(AUTOSAVE_SECONDS)
		if sessions[player] ~= session then
			return
		end
		local saved = SaveStore.save(target, session.userId, session.visit, profile, false)
		if saved ~= profile.saving and sessions[player] == session then
			profile.saving = saved -- so that the player can be told
			onChanged(player, profile)
		end
	end
end

local function finalSave(session: Session, profile: Net.Profile, target: SaveStore.Store)
	leaving += 1
	SaveStore.save(target, session.userId, session.visit, profile, true)
	leaving -= 1
end

local function join(player: Player)
	if sessions[player] then
		return
	end
	local session: Session = { userId = player.UserId, visit = HttpService:GenerateGUID(false), profile = nil, temporary = false }
	sessions[player] = session

	local target = store
	local profile = if target then SaveStore.load(target, session.userId, session.visit) else nil
	if sessions[player] ~= session then
		-- Left while it was loading: hand the save straight back.
		if target and profile then
			finalSave(session, profile, target)
		end
		return
	end
	if target and profile then
		session.profile = profile
		task.spawn(autosave, player, session, profile, target)
		onLoaded(player, profile)
	else
		-- Let them ride, but never write this over the real save.
		local temporary = SaveData.read({})
		temporary.saving = false
		session.temporary = true
		session.profile = temporary
		onLoaded(player, temporary)
	end
end

local function leave(player: Player)
	local session = sessions[player]
	sessions[player] = nil
	local target = store
	if session and session.profile and not session.temporary and target then
		finalSave(session, session.profile, target)
	end
end

local function shutDown()
	for player in table.clone(sessions) do
		task.spawn(leave, player)
	end
	local waited = 0
	while leaving > 0 and waited < SHUTDOWN_SECONDS do
		waited += task.wait(0.1)
	end
end

-- loaded is called once a profile is ready, and changed when its saving status is
-- no longer the same.
function ProfileService.start(loaded: (Player, Net.Profile) -> (), changed: (Player, Net.Profile) -> ())
	onLoaded, onChanged = loaded, changed
	-- Testing in Studio must never touch real saves, so it has none.
	if not RunService:IsStudio() then
		local ok, found = pcall(function()
			return DataStoreService:GetDataStore(STORE)
		end)
		if ok then
			store = found :: any
		else
			warn(`Saving is not available: {found}`)
		end
	end

	Players.PlayerAdded:Connect(join)
	Players.PlayerRemoving:Connect(leave)
	for _, player in Players:GetPlayers() do
		task.spawn(join, player)
	end
	game:BindToClose(shutDown)
end

return ProfileService
