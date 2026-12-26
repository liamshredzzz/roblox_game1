--!strict
-- What players have bought with Robux, and what they have on.
--
-- A device is never believed about a purchase. Roblox is asked who owns a pass, and
-- Roblox itself reports every product that was paid for. The device can only ask to
-- wear what is already owned.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local ProfileService = require(script.Parent.ProfileService)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)
local RateLimit = require(script.Parent.RateLimit)
local Shop = require(ReplicatedStorage.Shared.Rules.Shop)
local ShopConfig = require(ReplicatedStorage.Shared.Config.ShopConfig)

local ASK_AT_ONCE = 5 -- passes asked about at the same time
-- Seconds between tries when Roblox does not answer, or does not know yet
local ASK_AGAIN = { 2, 5, 15, 45, 120 }
local BOUGHT_AGAIN = { 1, 1, 2, 4, 8, 15, 30 }

type Push = (player: Player, profile: Net.Profile) -> ()

local ShopService = {}

local push: Push

local function isHere(player: Player, profile: Net.Profile): boolean
	return ProfileService.get(player) == profile
end

-- The Starter Pack's coins are given once, and only for a pass that was paid for
-- and not one on a free trial.
local function giveStarterCoins(player: Player, profile: Net.Profile)
	if not table.find(profile.granted, "starterPack") then
		table.insert(profile.granted, "starterPack")
		profile.coins += ShopConfig.starterCoins
		task.spawn(ProfileService.persist, player)
	end
end

-- Asks Roblox about one pass and notes the answer. Nil means there was none.
local function ask(player: Player, profile: Net.Profile, pass: string): boolean?
	local ok, found = pcall(function()
		return MarketplaceService:GetPassOwnershipAsync(player, MonetizationConfig.passes[pass])
	end)
	if not ok or type(found) ~= "table" then
		warn(`Could not ask about {pass}: {found}`)
		return nil
	elseif not isHere(player, profile) then
		return nil
	end
	local owned = found.Owned == true
	local active = owned or found.Active == true
	local at = table.find(profile.passes, pass)
	if active and not at then
		table.insert(profile.passes, pass)
	elseif not active and at then
		table.remove(profile.passes, at)
	end
	if owned and pass == "starterPack" then
		giveStarterCoins(player, profile)
	end
	return active
end

-- Asks about several passes. Returns those that Roblox did not answer about.
local function askAll(player: Player, profile: Net.Profile, passes: { string }): { string }
	local unanswered: { string } = {}
	local nextIndex, working = 1, 0
	for _ = 1, ASK_AT_ONCE do
		working += 1
		task.spawn(function()
			while nextIndex <= #passes and isHere(player, profile) do
				local pass = passes[nextIndex]
				nextIndex += 1
				if ask(player, profile, pass) == nil then
					table.insert(unanswered, pass)
				end
			end
			working -= 1
		end)
	end
	while working > 0 do
		task.wait()
	end
	return unanswered
end

-- Called whenever a player's save has loaded.
function ShopService.loaded(player: Player, profile: Net.Profile)
	local waiting: { string } = {}
	for pass, id in MonetizationConfig.passes do
		if id ~= 0 then
			table.insert(waiting, pass)
		end
	end
	for try = 1, #ASK_AGAIN + 1 do
		waiting = askAll(player, profile, waiting)
		if not isHere(player, profile) then
			return
		end
		profile.checked = true
		push(player, profile)
		if #waiting == 0 then
			return
		end
		task.wait(ASK_AGAIN[try] or 0)
	end
end

-- The prompt closing is only a hint to ask again: it can be faked, and it also
-- fires for a free trial.
local function promptFinished(player: Player, id: number, bought: boolean)
	if not bought then
		return
	end
	for pass, known in MonetizationConfig.passes do
		if known == id and id ~= 0 then
			local profile = ProfileService.await(player) or ProfileService.get(player)
			for try = 1, #BOUGHT_AGAIN + 1 do
				if not profile or not isHere(player, profile) then
					return
				elseif ask(player, profile, pass) then
					push(player, profile)
					return
				end
				task.wait(BOUGHT_AGAIN[try] or 0)
			end
		end
	end
end

-- Roblox calls this for every product that was paid for, and again on a later visit
-- until it hears that the purchase was granted. That is said only once the purchase
-- and its number are in the same save, so it can neither be lost nor given twice.
function ShopService.receive(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local notYet = Enum.ProductPurchaseDecision.NotProcessedYet
	local skip = MonetizationConfig.products.skipLevel
	if skip == 0 or receipt.ProductId ~= skip then
		warn(`Paid for a product that this game does not know: {receipt.ProductId}`)
		return notYet
	end
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	local profile = if player then ProfileService.await(player) else nil
	if not player or not profile then
		return notYet
	end
	local purchase = tostring(receipt.PurchaseId)
	if not table.find(profile.receipts, purchase) then
		table.insert(profile.receipts, purchase)
		profile.skips += 1
		push(player, profile)
	end
	return if ProfileService.persist(player) then Enum.ProductPurchaseDecision.PurchaseGranted else notYet
end

-- Uses up a skip that has been paid for. The level gets no stars, time or coins.
function ShopService.skip(profile: Net.Profile, level: unknown): boolean
	if profile.skips < 1 or type(level) ~= "number" or level ~= Progress.skippable(profile) then
		return false
	end
	profile.skips -= 1
	table.insert(profile.skipped, level)
	return true
end

function ShopService.setColors(profile: Net.Profile, value: unknown): boolean
	local colors = Shop.cleanColors(value)
	if not colors or not Shop.owns(profile, "bikeColors") then
		return false
	end
	profile.colors = colors
	return true
end

function ShopService.wear(profile: Net.Profile, id: unknown, on: boolean): boolean
	local entry = if type(id) == "string" then Shop.find(id) else nil
	return entry ~= nil and Shop.wear(profile, entry, on)
end

-- Makes the remote in a folder that devices cannot see yet.
function ShopService.start(folder: Folder, newPush: Push)
	push = newPush
	local allow = RateLimit(6, 18)
	local event = Instance.new("RemoteEvent")
	event.Name = Net.shop
	event.Parent = folder
	event.OnServerEvent:Connect(function(player: Player, kind: unknown, value: unknown)
		local profile = ProfileService.get(player)
		if not allow(player) or not profile then
			return
		end
		if kind == "wear" or kind == "remove" then
			ShopService.wear(profile, value, kind == "wear")
		elseif kind == "colors" then
			ShopService.setColors(profile, value)
		elseif kind == "skip" then
			ShopService.skip(profile, value)
		else
			return
		end
		-- Sent even if nothing changed, so that the device stops waiting.
		push(player, profile)
	end)

	MarketplaceService.PromptGamePassPurchaseFinished:Connect(promptFinished)
	MarketplaceService.ProcessReceipt = ShopService.receive
end

return ShopService
