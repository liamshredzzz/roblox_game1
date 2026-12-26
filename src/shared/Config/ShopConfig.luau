--!strict
-- Everything in the shop: what it is called, where it is shown and what it gives.
-- The IDs are in MonetizationConfig, and the looks are in BikeConfig, SkinConfig,
-- TrailEffect and CrashEffect. Nothing here changes how a bike rides.

local hex = Color3.fromHex

-- What a player can have one of on at a time
export type Slot = "bike" | "trail" | "skin" | "crash" | "stunts" | "colors" | "tag"
export type Tab = "BIKES" | "TRAILS" | "RIDERS" | "CRASHES" | "PASSES"

export type Entry = {
	id: string,
	tab: Tab,
	name: string,
	about: string,
	slot: Slot?, -- nothing to put on, if left out
	wears: string?, -- the item that goes in the slot; the entry's own ID if left out
	sold: string?, -- the pass that it comes with; the entry's own ID if left out
}

local entries: { Entry } = {
	{ id = "goldenBike", tab = "BIKES", name = "Golden Bike", slot = "bike", about = "Black and gold from nose to tail, with glowing wings." },
	{ id = "neonBike", tab = "BIKES", name = "Neon Bike", slot = "bike", about = "Pitch black, with electric blue light in the wheels and bodywork." },
	{ id = "ghostBike", tab = "BIKES", name = "Ghost Bike", slot = "bike", about = "A pale bike from beyond, with a tattered tail and an icy glow." },
	{ id = "galaxyBike", tab = "BIKES", name = "Galaxy Bike", slot = "bike", about = "Deep space purple, dusted with bright stars." },
	{ id = "cyberBike", tab = "BIKES", name = "Cyber Bike", slot = "bike", about = "White armour, hot pink circuits and glowing rims from the future." },
	{ id = "vipBike", tab = "BIKES", name = "Royal Flame", slot = "bike", sold = "vip", about = "The VIP bike, in red and gold. It comes with VIP, along with the VIP name tag." },
	{ id = "starterBike", tab = "BIKES", name = "Trailblazer", slot = "bike", sold = "starterPack", about = "Only in the Starter Pack, along with the Fire Trail and 500 coins." },

	{ id = "fireTrail", tab = "TRAILS", name = "Fire Trail", slot = "trail", about = "Leaves a roaring line of flames behind you." },
	{ id = "lightningTrail", tab = "TRAILS", name = "Lightning Trail", slot = "trail", about = "Crackling bolts chase your back wheel." },
	{ id = "rainbowTrail", tab = "TRAILS", name = "Rainbow Trail", slot = "trail", about = "Six bright bands that loop when you flip." },
	{ id = "lavaTrail", tab = "TRAILS", name = "Lava Trail", slot = "trail", about = "A molten streak with a dark crust that drips as it cools." },
	{ id = "galaxyTrail", tab = "TRAILS", name = "Galaxy Trail", slot = "trail", about = "A ribbon of night sky, full of twinkling stars." },

	{ id = "ninjaSkin", tab = "RIDERS", name = "Ninja", slot = "skin", about = "A black hood and a red headband that streams out behind." },
	{ id = "skeletonSkin", tab = "RIDERS", name = "Skeleton", slot = "skin", about = "Nothing but bones, with a glow in the eyes." },
	{ id = "robotSkin", tab = "RIDERS", name = "Robot", slot = "skin", about = "Steel plates, a glowing visor and a blinking antenna." },
	{ id = "astronautSkin", tab = "RIDERS", name = "Astronaut", slot = "skin", about = "A space suit with a golden visor and an air pack." },

	{ id = "confettiCrash", tab = "CRASHES", name = "Confetti", slot = "crash", about = "Crash and it's a party. Paper everywhere!" },
	{ id = "lightningCrash", tab = "CRASHES", name = "Lightning", slot = "crash", about = "Bolts strike the spot where you crashed." },
	{ id = "pixelCrash", tab = "CRASHES", name = "Pixel Disintegration", slot = "crash", about = "Bike and rider break up into cubes and drift away." },
	{ id = "fireworksCrash", tab = "CRASHES", name = "Fireworks", slot = "crash", about = "Rockets shoot out of the wreck and burst overhead." },

	{ id = "starterPack", tab = "PASSES", name = "Starter Pack", about = "The Trailblazer bike, the Fire Trail and 500 coins. The coins are given once." },
	{ id = "vip", tab = "PASSES", name = "VIP", slot = "tag", wears = "vipTag", about = "The Royal Flame bike, and a gold VIP tag over your rider and by your name in chat." },
	{ id = "doubleCoins", tab = "PASSES", name = "2x Coins", about = "Every run pays double coins, for good. Star times stay the same." },
	{ id = "bikeColors", tab = "PASSES", name = "Custom Bike Colors", slot = "colors", about = "Pick your own body and trim colors. They go on any bike." },
	{ id = "stuntMoves", tab = "PASSES", name = "Exclusive Stunt Animations", slot = "stunts", about = "Your rider does a Superman, a No Hander and more in big jumps. Just for show." },
	{ id = "allTrails", tab = "PASSES", name = "All Trails Bundle", about = "All five trails: Fire, Lightning, Rainbow, Lava and Galaxy." },
	{ id = "allCosmetics", tab = "PASSES", name = "All Cosmetics Bundle", about = "5 bikes, 5 trails, 4 riders, 4 crashes, Bike Colors and Stunts. Not VIP, Starter Pack or 2x Coins." },
	{ id = "skipLevel", tab = "PASSES", name = "Skip Level", about = "Opens the level after the one you are on. No stars or coins, and you can still ride it later." },
}

-- What each pass gives. One that is not here gives only what it is named after.
local gives: { [string]: { string } } = {
	vip = { "vipTag", "vipBike" },
	starterPack = { "starterBike", "fireTrail" },
	allTrails = { "fireTrail", "lightningTrail", "rainbowTrail", "lavaTrail", "galaxyTrail" },
	allCosmetics = { "bikeColors", "stuntMoves" }, -- and the rest, below
}
for _, entry in entries do
	if entry.tab ~= "PASSES" and not entry.sold then
		table.insert(gives.allCosmetics, entry.id)
	end
end

-- For Custom Bike Colors. Saved by number, so only ever add to the end.
local palette = {
	{ name = "Red", color = hex("#E8322E") },
	{ name = "Orange", color = hex("#FF8420") },
	{ name = "Yellow", color = hex("#FFD23A") },
	{ name = "Lime", color = hex("#86E02F") },
	{ name = "Green", color = hex("#1FA85A") },
	{ name = "Teal", color = hex("#17C3B2") },
	{ name = "Sky", color = hex("#49C7F5") },
	{ name = "Blue", color = hex("#2563EB") },
	{ name = "Purple", color = hex("#8142E0") },
	{ name = "Pink", color = hex("#FF5CB0") },
	{ name = "White", color = hex("#F4F6FA") },
	{ name = "Black", color = hex("#22252B") },
}

return table.freeze({
	tabs = table.freeze({ "BIKES", "TRAILS", "RIDERS", "CRASHES", "PASSES" }) :: { Tab },
	entries = entries,
	gives = gives,
	palette = palette,
	starterCoins = 500, -- with the Starter Pack, once
})
