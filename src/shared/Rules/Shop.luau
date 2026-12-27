--!strict
-- Who owns what, and what they have on. The server decides with these; the shop,
-- the garage and the ride use the same rules to show it.

local Shared = script.Parent.Parent
local BikeConfig = require(Shared.Config.BikeConfig)
local Net = require(Shared.Net)
local Progress = require(script.Parent.Progress)
local ShopConfig = require(Shared.Config.ShopConfig)

-- Everything about a bike and rider that is only for show
export type Look = {
	bike: string,
	paint: BikeConfig.Paint,
	skin: string?,
	trail: string?,
	crash: string?,
	stunts: boolean,
	tag: boolean,
	key: string, -- the same for looks that are built from the same parts
}

local BLACK = Color3.new()

local Shop = {}

local byId: { [string]: ShopConfig.Entry } = {}
for _, entry in ShopConfig.entries do
	byId[entry.id] = entry
end

function Shop.find(id: string): ShopConfig.Entry?
	return byId[id]
end

-- The pass or product that an entry is bought with
function Shop.sold(entry: ShopConfig.Entry): string
	return entry.sold or entry.id
end

function Shop.gives(pass: string): { string }
	return ShopConfig.gives[pass] or { pass }
end

Shop.owns = Progress.ownsItem

-- Whether buying an entry would give nothing new.
function Shop.has(profile: Net.Profile, entry: ShopConfig.Entry): boolean
	if entry.sold then
		return Shop.owns(profile, entry.id)
	end
	for _, item in Shop.gives(entry.id) do
		if not Shop.owns(profile, item) then
			return false
		end
	end
	return true
end

local function bikeOf(item: string): BikeConfig.Bike?
	for _, bike in BikeConfig do
		if bike.shop == item then
			return bike
		end
	end
	return nil
end
Shop.bikeOf = bikeOf

-- Whether an entry is on at the moment. Only what is owned can be on.
function Shop.isOn(profile: Net.Profile, entry: ShopConfig.Entry): boolean
	local slot, item = entry.slot, entry.wears or entry.id
	if not slot or not Shop.owns(profile, item) then
		return false
	elseif slot == "bike" then
		return Progress.riding(profile).shop == item
	end
	return profile.worn[slot] == item
end

-- Puts an entry on or takes it off. Returns false if that is not allowed.
function Shop.wear(profile: Net.Profile, entry: ShopConfig.Entry, on: boolean): boolean
	local slot, item = entry.slot, entry.wears or entry.id
	if not slot or not Shop.owns(profile, item) or Shop.isOn(profile, entry) == on then
		return false
	end
	if slot == "bike" then
		local bike = bikeOf(item)
		profile.bike = if on and bike then bike.id else BikeConfig[1].id
	else
		profile.worn[slot] = if on then item else nil
	end
	return true
end

-- Keeps a choice of colours only if both are in the palette.
function Shop.cleanColors(value: unknown): Net.Colors?
	if type(value) ~= "table" then
		return nil
	end
	local body, trim = (value :: any).body, (value :: any).trim
	if type(body) ~= "number" or type(trim) ~= "number" or not ShopConfig.palette[body] or not ShopConfig.palette[trim] then
		return nil
	end
	return { body = body, trim = trim }
end

-- A bike's paint, in a player's own colours
local function recolor(paint: BikeConfig.Paint, body: Color3, trim: Color3): BikeConfig.Paint
	local own = table.clone(paint)
	own.body = body
	own.highlight = trim
	own.graphicColor = trim
	own.shadow = body:Lerp(BLACK, 0.45)
	own.gear = {
		helmet = trim,
		helmetAccent = body,
		jersey = body,
		jerseyAccent = trim,
		pants = body:Lerp(BLACK, 0.6),
	}
	return own
end

-- How a player looks now, or would look with something from the shop on as well, or
-- on another bike.
function Shop.look(profile: Net.Profile, trying: ShopConfig.Entry?, other: BikeConfig.Bike?): Look
	local worn: { [string]: string } = {}
	for slot, item in profile.worn do
		if Shop.owns(profile, item) then
			worn[slot] = item
		end
	end
	local bike = other or Progress.riding(profile)
	if trying and trying.slot then
		local item = trying.wears or trying.id
		if trying.slot == "bike" then
			bike = bikeOf(item) or bike
			worn.colors = nil -- show it as it comes
		else
			worn[trying.slot] = item
		end
	end

	local paint, key = bike.paint, bike.id
	if worn.colors then
		local palette, colors = ShopConfig.palette, profile.colors
		paint = recolor(paint, palette[colors.body].color, palette[colors.trim].color)
		key ..= ` {colors.body} {colors.trim}`
	end
	return {
		bike = bike.id,
		paint = paint,
		skin = worn.skin,
		trail = worn.trail,
		crash = worn.crash,
		stunts = worn.stunts ~= nil,
		tag = worn.tag ~= nil,
		key = `{key} {worn.skin or "gear"}`,
	}
end

return Shop
