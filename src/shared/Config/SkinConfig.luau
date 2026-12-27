--!strict
-- What each rider skin wears. The shapes of the head and body are in RiderParts.
-- A skin is worn instead of the gear that matches the bike.

local hex = Color3.fromHex

export type Skin = {
	helmet: Color3,
	helmetAccent: Color3,
	visor: Color3,
	visorShine: Color3,
	jersey: Color3,
	jerseyAccent: Color3,
	pants: Color3,
	gloves: Color3,
	boots: Color3,
	limbs: number, -- how thick the arms and legs are; 1 is usual
}

local skins: { [string]: Skin } = {
	ninjaSkin = {
		helmet = hex("#23252E"),
		helmetAccent = hex("#E0312B"),
		visor = hex("#17181D"),
		visorShine = hex("#F2C9A0"),
		jersey = hex("#23252E"),
		jerseyAccent = hex("#E0312B"),
		pants = hex("#2D303B"),
		gloves = hex("#17181D"),
		boots = hex("#17181D"),
		limbs = 0.95,
	},
	skeletonSkin = {
		helmet = hex("#F3EFE0"),
		helmetAccent = hex("#D9D2BC"),
		visor = hex("#17181D"),
		visorShine = hex("#62F0FF"),
		jersey = hex("#26232E"),
		jerseyAccent = hex("#F3EFE0"),
		pants = hex("#F3EFE0"),
		gloves = hex("#F3EFE0"),
		boots = hex("#F3EFE0"),
		limbs = 0.55,
	},
	robotSkin = {
		helmet = hex("#AEBBC8"),
		helmetAccent = hex("#F28B25"),
		visor = hex("#1D2733"),
		visorShine = hex("#3BF5D0"),
		jersey = hex("#8C9BAA"),
		jerseyAccent = hex("#F28B25"),
		pants = hex("#6B7886"),
		gloves = hex("#F28B25"),
		boots = hex("#4B5663"),
		limbs = 0.85,
	},
	astronautSkin = {
		helmet = hex("#F7F9FC"),
		helmetAccent = hex("#3E7BE0"),
		visor = hex("#F2A71B"),
		visorShine = hex("#FFE08A"),
		jersey = hex("#EEF1F6"),
		jerseyAccent = hex("#C3CCD8"),
		pants = hex("#E1E6EE"),
		gloves = hex("#3E7BE0"),
		boots = hex("#8794A5"),
		limbs = 1.15,
	},
}

return table.freeze(skins)
