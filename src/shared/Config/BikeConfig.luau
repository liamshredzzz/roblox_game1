--!strict
-- Every motorcycle: its colours, painted graphics, the rider's matching gear and
-- how to get it. They all ride exactly the same; only their looks differ.

local hex = Color3.fromHex

-- The shapes are in BikeParts.
export type Graphic = "stripes" | "bolt" | "flames" | "stars" | "hazard" | "circuit" | "shards" | "crown"

-- What the rider wears. Anything left out keeps its usual colour from Theme.
export type Gear = {
	helmet: Color3?,
	helmetAccent: Color3?,
	jersey: Color3?,
	jerseyAccent: Color3?,
	pants: Color3?,
}

export type Paint = {
	body: Color3,
	highlight: Color3,
	shadow: Color3,
	rim: Color3?,
	frame: Color3?,
	graphic: Graphic,
	graphicColor: Color3?, -- the highlight colour, if left out
	glow: boolean?, -- the graphics light up
	gear: Gear?,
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
		paint = {
			body = hex("#E8391D"),
			highlight = hex("#F3F1EC"),
			shadow = hex("#A62413"),
			graphic = "stripes",
			graphicColor = hex("#FFF8E8"),
			gear = {
				helmet = hex("#EC4A20"),
				helmetAccent = hex("#8BE234"),
				jersey = hex("#EC4A20"),
				jerseyAccent = hex("#8D97A0"),
				pants = hex("#D93A18"),
			},
		},
		price = 0,
	},
	{
		id = "bluebolt",
		name = "Bluebolt",
		paint = {
			body = hex("#1F8BFF"),
			highlight = hex("#F4FAFF"),
			shadow = hex("#1257B0"),
			graphic = "bolt",
			graphicColor = hex("#FFFFFF"),
			gear = {
				helmet = hex("#F4FAFF"),
				helmetAccent = hex("#1F8BFF"),
				jersey = hex("#1A5FC4"),
				jerseyAccent = hex("#FFFFFF"),
				pants = hex("#1B2B4A"),
			},
		},
		price = 250,
	},
	{
		id = "limeRacer",
		name = "Lime Racer",
		paint = {
			body = hex("#7BE02F"),
			highlight = hex("#C9F77A"),
			shadow = hex("#1B2F4D"),
			frame = hex("#1B2F4D"),
			graphic = "stripes",
			graphicColor = hex("#1B2F4D"),
			gear = {
				helmet = hex("#1B2F4D"),
				helmetAccent = hex("#7BE02F"),
				jersey = hex("#7BE02F"),
				jerseyAccent = hex("#1B2F4D"),
				pants = hex("#1B2F4D"),
			},
		},
		price = 500,
	},
	{
		id = "sunset",
		name = "Sunset",
		paint = {
			body = hex("#FF7F50"),
			highlight = hex("#FFD65C"),
			shadow = hex("#E2475B"),
			graphic = "flames",
			graphicColor = hex("#FFD65C"),
			gear = {
				helmet = hex("#FFF1D6"),
				helmetAccent = hex("#E2475B"),
				jersey = hex("#FFB52E"),
				jerseyAccent = hex("#E2475B"),
				pants = hex("#6B2A4C"),
			},
		},
		price = 800,
	},
	{
		id = "phantom",
		name = "Phantom",
		paint = {
			body = hex("#2A2433"),
			highlight = hex("#9B5BE8"),
			shadow = hex("#5A2F96"),
			rim = hex("#8A6FB5"),
			graphic = "shards",
			graphicColor = hex("#9B5BE8"),
			gear = {
				helmet = hex("#2A2433"),
				helmetAccent = hex("#9B5BE8"),
				jersey = hex("#5A2F96"),
				jerseyAccent = hex("#C9A4FF"),
				pants = hex("#2A2433"),
			},
		},
		price = 1200,
	},
	{
		id = "frost",
		name = "Frost",
		paint = {
			body = hex("#A7E6FA"),
			highlight = hex("#FFFFFF"),
			shadow = hex("#6FB3D6"),
			rim = hex("#E3EDF5"),
			graphic = "shards",
			graphicColor = hex("#FFFFFF"),
			gear = {
				helmet = hex("#FFFFFF"),
				helmetAccent = hex("#6FB3D6"),
				jersey = hex("#7CC9EA"),
				jerseyAccent = hex("#FFFFFF"),
				pants = hex("#4B6C86"),
			},
		},
		world = 3,
	},
	{
		id = "industrial",
		name = "Industrial",
		paint = {
			body = hex("#F5C845"),
			highlight = hex("#FFE28A"),
			shadow = hex("#33383F"),
			frame = hex("#33383F"),
			graphic = "hazard",
			graphicColor = hex("#33383F"),
			gear = {
				helmet = hex("#F5C845"),
				helmetAccent = hex("#33383F"),
				jersey = hex("#4A515B"),
				jerseyAccent = hex("#F5C845"),
				pants = hex("#33383F"),
			},
		},
		world = 4,
	},
	{
		id = "inferno",
		name = "Inferno",
		paint = {
			body = hex("#D92C27"),
			highlight = hex("#FF8425"),
			shadow = hex("#231A1C"),
			frame = hex("#231A1C"),
			graphic = "flames",
			graphicColor = hex("#FF8425"),
			gear = {
				helmet = hex("#231A1C"),
				helmetAccent = hex("#FF8425"),
				jersey = hex("#D92C27"),
				jerseyAccent = hex("#FF8425"),
				pants = hex("#231A1C"),
			},
		},
		world = 5,
	},
	{
		id = "goldenChampion",
		name = "Golden Champion",
		paint = {
			body = hex("#F2B71F"),
			highlight = hex("#FFF3CF"),
			shadow = hex("#B27A10"),
			rim = hex("#FFE08A"),
			graphic = "crown",
			graphicColor = hex("#FFFFFF"),
			gear = {
				helmet = hex("#FFF3CF"),
				helmetAccent = hex("#F2B71F"),
				jersey = hex("#FFF3CF"),
				jerseyAccent = hex("#F2B71F"),
				pants = hex("#6E4C12"),
			},
		},
		level = 50,
	},
	{
		id = "galaxy",
		name = "Galaxy",
		paint = {
			body = hex("#5B35B8"),
			highlight = hex("#45DDF2"),
			shadow = hex("#1C2266"),
			rim = hex("#9C86E8"),
			graphic = "stars",
			graphicColor = hex("#45DDF2"),
			gear = {
				helmet = hex("#1C2266"),
				helmetAccent = hex("#45DDF2"),
				jersey = hex("#5B35B8"),
				jerseyAccent = hex("#45DDF2"),
				pants = hex("#1C2266"),
			},
		},
		premium = "Coming with the shop",
	},
	{
		id = "neonCircuit",
		name = "Neon Circuit",
		paint = {
			body = hex("#15191F"),
			highlight = hex("#2DF0FF"),
			shadow = hex("#242C36"),
			rim = hex("#2BB8C9"),
			glow = true,
			graphic = "circuit",
			graphicColor = hex("#2DF0FF"),
			gear = {
				helmet = hex("#15191F"),
				helmetAccent = hex("#2DF0FF"),
				jersey = hex("#242C36"),
				jerseyAccent = hex("#2DF0FF"),
				pants = hex("#15191F"),
			},
		},
		premium = "Coming with the shop",
	},
	{
		id = "royalFlame",
		name = "Royal Flame",
		paint = {
			body = hex("#B8202A"),
			highlight = hex("#FFC93C"),
			shadow = hex("#2B2A2E"),
			rim = hex("#E5B84A"),
			graphic = "flames",
			graphicColor = hex("#FFC93C"),
			gear = {
				helmet = hex("#FFC93C"),
				helmetAccent = hex("#B8202A"),
				jersey = hex("#B8202A"),
				jerseyAccent = hex("#FFC93C"),
				pants = hex("#2B2A2E"),
			},
		},
		premium = "Coming with VIP",
	},
}

return table.freeze(bikes)
