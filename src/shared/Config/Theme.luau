--!strict
-- Every colour, font and spacing value in the game. Nothing else should name a
-- colour of its own.

local hex = Color3.fromHex

return table.freeze({
	UI = table.freeze({
		navy = hex("#17283D"),
		panel = hex("#22354B"),
		slate = hex("#344E68"),
		orange = hex("#FF943D"),
		darkOrange = hex("#C65316"),
		yellow = hex("#FFD24A"),
		cream = hex("#FFF8E8"),
		white = hex("#FFFFFF"),
		lightBlue = hex("#49C7F5"),
		green = hex("#42CD78"),
		red = hex("#E94E45"),
		muted = hex("#91A5B9"),
		outline = hex("#17212D"),
		levelLocked = hex("#253648"),
		levelDone = hex("#327B55"),
		emptyStar = hex("#647789"),
	}),

	Font = table.freeze({
		title = Enum.Font.LuckiestGuy,
		heavy = Enum.Font.GothamBlack,
		bold = Enum.Font.GothamBold,
	}),

	Layout = table.freeze({
		margin = 16,
		gap = 10,
		corner = 14,
		stroke = 3,
	}),

	Checkpoint = table.freeze({
		pole = hex("#44596C"),
		inactive = hex("#FFF8E8"),
		active = hex("#42CD78"),
		glow = hex("#54F2AC"),
	}),

	Bike = table.freeze({
		body = hex("#FF943D"),
		highlight = hex("#FFC168"),
		shadow = hex("#C65316"),
		tire = hex("#20252C"),
		tread = hex("#343D47"),
		rim = hex("#BCC7D1"),
		hub = hex("#637385"),
		seat = hex("#252A32"),
		frame = hex("#485B70"),
		engine = hex("#8295A5"),
		grip = hex("#303740"),
	}),

	Rider = table.freeze({
		helmet = hex("#FFF8E8"),
		helmetAccent = hex("#FF943D"),
		visor = hex("#263C50"),
		visorShine = hex("#75BBD5"),
		jersey = hex("#2B9ED8"),
		jerseyAccent = hex("#FFF8E8"),
		pants = hex("#27374A"),
		gloves = hex("#26303B"),
		boots = hex("#343B45"),
	}),

	World = table.freeze({
		SunshineShores = table.freeze({
			skyTop = hex("#62C9F5"),
			skyBottom = hex("#C5F2FF"),
			oceanLight = hex("#45C9D9"),
			oceanDark = hex("#258BAA"),
			grassHighlight = hex("#A3DF52"),
			grass = hex("#65B83E"),
			grassShadow = hex("#377A36"),
			ground = hex("#D69D59"),
			groundShadow = hex("#A86B39"),
			sand = hex("#F5D990"),
			wood = hex("#BF824B"),
			woodDark = hex("#79502E"),
			cloud = hex("#F9FDFF"),
			palm = hex("#308C52"),
		}),
	}),
})
