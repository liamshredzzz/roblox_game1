--!strict
-- What everything is worth, in coins. The server does the adding up.

return table.freeze({
	firstFinish = 50, -- the first time a level is finished
	perNewStar = 20, -- for each star not earned on that level before
	replay = 10,
	worldComplete = 150,
	levelsPerWorld = 10,
	pickup = 1, -- each coin collected on the track

	stunts = table.freeze({
		frontFlip = 5,
		backFlip = 5,
		doubleFlip = 15,
		wheelie = 3,
		bigAir = 5,
	}),
	stuntCap = 40, -- the most that stunts can earn in one run
})
