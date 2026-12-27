--!strict
-- The numbers that Roblox gives to each game pass and developer product.
--
-- 0 means "not made yet": the shop then shows that item as coming soon and nobody
-- can be charged for it. The "Create shop items" Action makes them all and prints
-- these lines filled in. To do it by hand, see docs/SHOP_SETUP.md.
--
-- Prices are not here. The shop asks Roblox for them.

return table.freeze({
	-- Game passes: bought once and kept for good
	passes = table.freeze({
		goldenBike = 0,
		neonBike = 0,
		ghostBike = 0,
		galaxyBike = 0,
		cyberBike = 0,

		fireTrail = 0,
		lightningTrail = 0,
		rainbowTrail = 0,
		lavaTrail = 0,
		galaxyTrail = 0,

		ninjaSkin = 0,
		skeletonSkin = 0,
		robotSkin = 0,
		astronautSkin = 0,

		confettiCrash = 0,
		lightningCrash = 0,
		pixelCrash = 0,
		fireworksCrash = 0,

		vip = 0,
		doubleCoins = 0,
		bikeColors = 0,
		stuntMoves = 0,
		allTrails = 0,
		allCosmetics = 0,
		starterPack = 0,
	}) :: { [string]: number },

	-- Developer products: can be bought again and again
	products = table.freeze({
		skipLevel = 0,
	}) :: { [string]: number },
})
