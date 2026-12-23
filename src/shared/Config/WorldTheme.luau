--!strict
-- The colours of the five worlds, in order. Every world names the same basic
-- things, so that the builders can work in any of them; what only one world has
-- is under extras.

local hex = Color3.fromHex

export type Palette = {
	skyTop: Color3,
	skyBottom: Color3,
	cloud: Color3,
	turf: Color3, -- the top of the ground
	turfHighlight: Color3,
	turfShadow: Color3,
	earth: Color3,
	stone: Color3,
	wood: Color3, -- boardwalks, bridges and signs
	woodDark: Color3,
	dust: Color3,
	far: Color3, -- the furthest hills
	plant: Color3,
	extras: { [string]: Color3 },
}

local worlds: { Palette } = {
	{ -- Sunshine Shores
		skyTop = hex("#62C9F5"),
		skyBottom = hex("#C5F2FF"),
		cloud = hex("#F9FDFF"),
		turf = hex("#65B83E"),
		turfHighlight = hex("#A3DF52"),
		turfShadow = hex("#377A36"),
		earth = hex("#D69D59"),
		stone = hex("#A86B39"),
		wood = hex("#BF824B"),
		woodDark = hex("#79502E"),
		dust = hex("#F5D990"),
		far = hex("#45C9D9"),
		plant = hex("#308C52"),
		extras = {
			oceanLight = hex("#45C9D9"),
			oceanDark = hex("#258BAA"),
			sand = hex("#F5D990"),
		},
	},
	{ -- Rustrock Canyon
		skyTop = hex("#76CAE8"),
		skyBottom = hex("#FFE2A2"),
		cloud = hex("#FFF4DC"),
		turf = hex("#DD8950"),
		turfHighlight = hex("#F7C46E"),
		turfShadow = hex("#8F492D"),
		earth = hex("#C77D43"),
		stone = hex("#8F492D"),
		wood = hex("#A97445"),
		woodDark = hex("#6E4527"),
		dust = hex("#F7C46E"),
		far = hex("#D49A75"),
		plant = hex("#55965A"),
		extras = {
			rust = hex("#A85C42"),
			hazard = hex("#D8433C"),
		},
	},
	{ -- Frostbite Summit
		skyTop = hex("#829FEA"),
		skyBottom = hex("#DFEEFF"),
		cloud = hex("#F9FDFF"),
		turf = hex("#F1FAFF"),
		turfHighlight = hex("#FFFFFF"),
		turfShadow = hex("#B6D1EE"),
		earth = hex("#8FA6CC"),
		stone = hex("#6276A3"),
		wood = hex("#96684B"),
		woodDark = hex("#5E3F2E"),
		dust = hex("#FFFFFF"),
		far = hex("#6276A3"),
		plant = hex("#285E70"),
		extras = {
			iceHighlight = hex("#A7EBFF"),
			ice = hex("#5FC9EA"),
			iceShadow = hex("#357CB3"),
		},
	},
	{ -- Turbo Works
		skyTop = hex("#273B58"),
		skyBottom = hex("#405B78"),
		cloud = hex("#A5B5C5"),
		turf = hex("#F5C845"),
		turfHighlight = hex("#FFE28A"),
		turfShadow = hex("#667D92"),
		earth = hex("#667D92"),
		stone = hex("#36495A"),
		wood = hex("#A5B5C5"),
		woodDark = hex("#36495A"),
		dust = hex("#A5B5C5"),
		far = hex("#405B78"),
		plant = hex("#42D7EC"),
		extras = {
			hazardOrange = hex("#F28C3B"),
			hazard = hex("#D94B48"),
			cyan = hex("#42D7EC"),
			rubber = hex("#27303B"),
			black = hex("#17202B"),
		},
	},
	{ -- Magma Ridge
		skyTop = hex("#392B55"),
		skyBottom = hex("#E87A51"),
		cloud = hex("#6B5168"),
		turf = hex("#A99BA8"),
		turfHighlight = hex("#C9BDC8"),
		turfShadow = hex("#716676"),
		earth = hex("#49424F"),
		stone = hex("#AA4534"),
		wood = hex("#A98A7C"),
		woodDark = hex("#5B4650"),
		dust = hex("#B8A4AC"),
		far = hex("#574054"),
		plant = hex("#2D2834"),
		extras = {
			lavaGlow = hex("#F45124"),
			lava = hex("#FF8425"),
			lavaYellow = hex("#FFD449"),
			rockHighlight = hex("#716676"),
		},
	},
}

return table.freeze(worlds)
