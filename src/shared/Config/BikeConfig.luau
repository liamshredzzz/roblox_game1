--!strict
-- Every motorcycle: its colours and how to get it. They all ride exactly the
-- same; only their looks differ.

local Theme = require(script.Parent.Theme)

local hex = Color3.fromHex

export type Paint = {
	body: Color3,
	highlight: Color3,
	shadow: Color3,
	rim: Color3?,
	frame: Color3?,
	glow: boolean?, -- the highlight panels light up
}

export type Bike = {
	id: string, -- saved with the player, so never change one
	name: string,
	paint: Paint,
	price: number?, -- in earned coins
	world: number?, -- or: free for finishing every level of this world
	level: number?, -- or: free for finishing this level
	premium: string?, -- or: sold for Robux later, with this shown instead of a price
}

local bikes: { Bike } = {
	{
		id = "rookie",
		name = "Rookie",
		paint = { body = Theme.Bike.body, highlight = Theme.Bike.highlight, shadow = Theme.Bike.shadow },
		price = 0,
	},
	{
		id = "bluebolt",
		name = "Bluebolt",
		paint = { body = hex("#1F8BFF"), highlight = hex("#F4FAFF"), shadow = hex("#1257B0") },
		price = 250,
	},
	{
		id = "limeRacer",
		name = "Lime Racer",
		paint = { body = hex("#7BE02F"), highlight = hex("#C9F77A"), shadow = hex("#1B2F4D"), frame = hex("#1B2F4D") },
		price = 500,
	},
	{
		id = "sunset",
		name = "Sunset",
		paint = { body = hex("#FF7F50"), highlight = hex("#FFD65C"), shadow = hex("#E2475B") },
		price = 800,
	},
	{
		id = "phantom",
		name = "Phantom",
		paint = { body = hex("#2A2433"), highlight = hex("#9B5BE8"), shadow = hex("#5A2F96"), rim = hex("#8A6FB5") },
		price = 1200,
	},
	{
		id = "frost",
		name = "Frost",
		paint = { body = hex("#A7E6FA"), highlight = hex("#FFFFFF"), shadow = hex("#6FB3D6"), rim = hex("#E3EDF5") },
		world = 3,
	},
	{
		id = "industrial",
		name = "Industrial",
		paint = { body = hex("#F5C845"), highlight = hex("#FFE28A"), shadow = hex("#33383F"), frame = hex("#33383F") },
		world = 4,
	},
	{
		id = "inferno",
		name = "Inferno",
		paint = { body = hex("#D92C27"), highlight = hex("#FF8425"), shadow = hex("#231A1C"), frame = hex("#231A1C") },
		world = 5,
	},
	{
		id = "goldenChampion",
		name = "Golden Champion",
		paint = { body = hex("#F2B71F"), highlight = hex("#FFF3CF"), shadow = hex("#B27A10"), rim = hex("#FFE08A") },
		level = 50,
	},
	{
		id = "galaxy",
		name = "Galaxy",
		paint = { body = hex("#5B35B8"), highlight = hex("#45DDF2"), shadow = hex("#1C2266"), rim = hex("#9C86E8") },
		premium = "Coming with the shop",
	},
	{
		id = "neonCircuit",
		name = "Neon Circuit",
		paint = { body = hex("#15191F"), highlight = hex("#2DF0FF"), shadow = hex("#242C36"), rim = hex("#2BB8C9"), glow = true },
		premium = "Coming with the shop",
	},
	{
		id = "royalFlame",
		name = "Royal Flame",
		paint = { body = hex("#B8202A"), highlight = hex("#FFC93C"), shadow = hex("#2B2A2E"), rim = hex("#E5B84A") },
		premium = "Coming with VIP",
	},
}

return table.freeze(bikes)
