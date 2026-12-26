--!strict
-- Talks to Roblox about the shop: what things cost, and opening its purchase window.
-- Nothing is handed out here. The server finds out from Roblox what was bought.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MonetizationConfig = require(ReplicatedStorage.Shared.Config.MonetizationConfig)
local Net = require(ReplicatedStorage.Shared.Net)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)

-- unset: it has no ID yet. closed: it is not on sale at Roblox.
export type Price = { state: "unset" | "loading" | "ready" | "closed" | "failed", robux: number }
-- paying: Roblox's window is open. unlocking: paid, and the server is checking.
export type Stage = "paying" | "unlocking"

local ASK_AT_ONCE = 4
local PATIENCE = 90 -- seconds to wait for the server after a purchase

local ShopController = {}

local prices: { [string]: Price } = {}
local buying: string? = nil
local stage: Stage? = nil
local attempt = 0
local skipWanted = false
local changed: () -> ()

local function idOf(key: string): (number, boolean)
	local pass = MonetizationConfig.passes[key]
	return pass or MonetizationConfig.products[key] or 0, pass ~= nil
end

function ShopController.price(key: string): Price
	local known = prices[key]
	if known then
		return known
	end
	return { state = if idOf(key) == 0 then "unset" else "loading", robux = 0 }
end

-- Asks Roblox for one price, which can differ from player to player.
local function fetch(key: string)
	local id, isPass = idOf(key)
	prices[key] = { state = "loading", robux = 0 }
	local ok, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(id, if isPass then Enum.InfoType.GamePass else Enum.InfoType.Product)
	end)
	if not ok or type(info) ~= "table" then
		prices[key] = { state = "failed", robux = 0 }
	elseif info.IsForSale == false or type(info.PriceInRobux) ~= "number" then
		prices[key] = { state = "closed", robux = 0 }
	else
		prices[key] = { state = "ready", robux = info.PriceInRobux }
	end
	changed()
end

function ShopController.retryPrice(key: string)
	task.spawn(fetch, key)
	changed()
end

-- Finds out every price that is not known yet. Called when the shop opens.
function ShopController.fetchPrices()
	local wanted: { string } = {}
	for _, keys in { MonetizationConfig.passes, MonetizationConfig.products } do
		for key, id in keys do
			local known = prices[key]
			if id ~= 0 and (not known or known.state == "failed") then
				prices[key] = { state = "loading", robux = 0 }
				table.insert(wanted, key)
			end
		end
	end
	local nextIndex = 1
	for _ = 1, ASK_AT_ONCE do
		task.spawn(function()
			while nextIndex <= #wanted do
				local key = wanted[nextIndex]
				nextIndex += 1
				fetch(key)
			end
		end)
	end
end

-- What is being bought at the moment, and how far it has got
function ShopController.buying(): (string?, Stage?)
	return buying, stage
end

local function stop()
	buying, stage = nil, nil
	attempt += 1
	changed()
end

-- Opens Roblox's purchase window.
function ShopController.buy(key: string)
	local id, isPass = idOf(key)
	if id == 0 or buying then
		return
	end
	buying, stage = key, "paying"
	attempt += 1
	skipWanted = key == "skipLevel"
	changed()
	local ok = pcall(function()
		if isPass then
			MarketplaceService:PromptGamePassPurchase(Players.LocalPlayer, id)
		else
			MarketplaceService:PromptProductPurchase(Players.LocalPlayer, id)
		end
	end)
	if not ok then
		stop()
	end
end

local function closed(key: string, bought: boolean)
	if buying ~= key then
		return
	elseif not bought then
		skipWanted = false
		stop()
		return
	end
	stage = "unlocking"
	changed()
	local mine = attempt
	task.delay(PATIENCE, function()
		if attempt == mine and buying == key then
			stop()
		end
	end)
end

-- Called with every new profile. Returns the level to use a skip on, if one has
-- just been bought for it.
function ShopController.refresh(profile: Net.Profile): number?
	local key = buying
	local skipping = nil
	if skipWanted and profile.skips > 0 then
		skipWanted = false
		skipping = Progress.skippable(profile)
	end
	if key and (table.find(profile.passes, key) or key == "skipLevel" and profile.skips > 0) then
		stop()
	end
	return skipping
end

function ShopController.start(onChange: () -> ())
	changed = onChange
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(_, id: number, bought: boolean)
		for key, known in MonetizationConfig.passes do
			if known == id and id ~= 0 then
				closed(key, bought)
			end
		end
	end)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(_, id: number, bought: boolean)
		for key, known in MonetizationConfig.products do
			if known == id and id ~= 0 then
				closed(key, bought)
			end
		end
	end)
end

return ShopController
