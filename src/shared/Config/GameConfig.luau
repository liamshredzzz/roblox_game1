--!strict
-- Settings for the camera, the controls and the pace of the game. How the bike
-- itself rides is in PhysicsConfig.

return table.freeze({
	Camera = table.freeze({
		fieldOfView = 35,
		distance = 75,
		-- Move back on narrow screens until this much of the track is visible.
		visibleWidth = 80,
		leadSlow = 8,
		leadFast = 15,
		leadMenu = -13,
		-- With something close behind, look back far enough to see it
		leadChased = -3,
		zoomChased = 0.32,
		dropChased = 9, -- how far to look down at rising lava
		chasedSpeed = 1.6,
		height = 4.5,
		followSpeed = 8, -- how quickly it catches up vertically
		leadSpeed = 2.5,
		zoomOut = 0.16, -- extra distance at top speed or in a big jump
		zoomSpeed = 1.8,
		-- High above the track, back away and look down enough to see the landing
		highStart = 14, -- studs above the track
		highZoom = 0.016, -- extra distance for each stud above that
		highZoomMost = 0.75,
		highDrop = 0.22, -- how far to look down for each stud above that
		shakeSize = 0.7, -- studs, at the first moment of a crash
		shakeFade = 3,
	}),

	Ride = table.freeze({
		restartSeconds = 1, -- from a crash to riding again
	}),

	Touch = table.freeze({
		smallest = 66,
		largest = 124,
		screenShare = 0.155, -- of the screen's shorter side
		goScale = 1.18, -- GO is held the most, so it is bigger
		gap = 14,
		sizes = table.freeze({ 0.82, 1, 1.2 }), -- small, medium, large
		slideMargin = 26, -- how far a thumb may slip off a button and still hold it
	}),
})
