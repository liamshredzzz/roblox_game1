--!strict
-- How moving obstacles move. Each motion is a pure function of the ride's clock,
-- and for some of the moment they were set off, so an obstacle always does the
-- same thing at the same moment of every try.
--
-- To add a kind of obstacle, add its settings to Motion and its pose to pose().

-- Slides back and forth between its place and (dx, dy) away.
export type Slide = { kind: "slide", dx: number, dy: number, period: number, phase: number? }
-- Hangs from its pivot like a pendulum. degrees is how far it swings each way.
export type Swing = { kind: "swing", degrees: number, period: number, phase: number? }
-- Turns steadily about its pivot. A negative period turns clockwise.
export type Spin = { kind: "spin", period: number, phase: number? }
-- Drops a moment after a wheel first touches it.
export type Collapse = { kind: "collapse", delay: number }
export type Still = { kind: "still" }
-- Rests, gives a warning, then strikes dy away, holds, and goes slowly back.
export type Stamp = { kind: "stamp", dy: number, period: number, phase: number? }
-- Hangs until the rider is within `ahead` studs, shakes for a moment, then falls.
export type Drop = { kind: "drop", ahead: number, delay: number, height: number }
-- Lights its fuse when the rider is within `ahead` studs, then blows up.
export type Blast = { kind: "blast", ahead: number, fuse: number }
-- Rolls down from behind the track, across it, and off the front.
export type Cross = { kind: "cross", period: number, phase: number? }
-- Drives off when the rider is within `ahead` studs, and stops further along.
export type Run = { kind: "run", ahead: number, speed: number, distance: number }

-- A seesaw: rests at `from` degrees, and tips over to `to` once it is ridden on.
export type Tip = { kind: "tip", from: number, to: number, seconds: number }

export type Motion = Slide | Swing | Spin | Collapse | Still | Stamp | Drop | Blast | Cross | Run | Tip

local COLLAPSE_GRAVITY = 70
local DROP_GRAVITY = 110
local BLAST_SECONDS = 0.28
local RUN_ACCELERATION = 30

-- The parts of a stamp's period, as shares of it
local STAMP_WARN = 0.36
local STAMP_STRIKE = 0.54
local STAMP_HIT = 0.6
local STAMP_LIFT = 0.72

-- Seconds before and after crossing the track that a rolling ball exists for
local CROSS_BEFORE = 2
local CROSS_AFTER = 1.1
local CROSS_SOLID = 0.15
local CROSS_DEPTH_SPEED = 20

local ObstacleMotion = {}

local function cycle(time: number, period: number, phase: number?): number
	return (time / period + (phase or 0)) % 1
end

-- Seconds until (negative) or since a rolling ball is on the track
local function sinceCrossing(motion: Cross, time: number): number
	local since = cycle(time, motion.period, motion.phase) * motion.period
	return if since > motion.period - CROSS_BEFORE then since - motion.period else since
end

local function runDistance(motion: Run, seconds: number): number
	local speeding = motion.speed / RUN_ACCELERATION
	local cruise = motion.distance / motion.speed -- until it starts to brake
	if seconds <= speeding then
		return RUN_ACCELERATION / 2 * seconds * seconds
	elseif seconds <= cruise then
		return motion.speed * (seconds - speeding / 2)
	end
	local left = math.max(0, cruise + speeding - seconds)
	return motion.distance - RUN_ACCELERATION / 2 * left * left
end

-- How close the rider must come to set this off, if that is how it works.
function ObstacleMotion.trigger(motion: Motion): number?
	if motion.kind == "drop" or motion.kind == "blast" or motion.kind == "run" then
		return motion.ahead
	end
	return nil
end

-- Whether the bike can touch it now. Some things are only there for a moment.
function ObstacleMotion.isSolid(motion: Motion, time: number, touchedAt: number?): boolean
	if motion.kind == "drop" then
		if not touchedAt then
			return true
		end
		local falling = time - touchedAt - motion.delay
		return falling <= 0 or DROP_GRAVITY / 2 * falling * falling < motion.height
	elseif motion.kind == "blast" then
		return touchedAt ~= nil and time >= touchedAt + motion.fuse and time < touchedAt + motion.fuse + BLAST_SECONDS
	elseif motion.kind == "cross" then
		return math.abs(sinceCrossing(motion, time)) < CROSS_SOLID
	end
	return true
end

-- Whether it is about to strike, for warning lights and shaking.
function ObstacleMotion.isWarning(motion: Motion, time: number, touchedAt: number?): boolean
	if motion.kind == "stamp" then
		local at = cycle(time, motion.period, motion.phase)
		return at >= STAMP_WARN and at < STAMP_LIFT
	elseif motion.kind == "drop" then
		return touchedAt ~= nil and ObstacleMotion.isSolid(motion, time, touchedAt)
	elseif motion.kind == "blast" then
		return touchedAt ~= nil and time < touchedAt + motion.fuse
	elseif motion.kind == "cross" then
		local since = sinceCrossing(motion, time)
		return since > -1 and since < CROSS_SOLID
	end
	return false
end

-- Whether it has come and gone, and should not be drawn.
function ObstacleMotion.isGone(motion: Motion, time: number, touchedAt: number?): boolean
	if motion.kind == "drop" then
		return not ObstacleMotion.isSolid(motion, time, touchedAt)
	elseif motion.kind == "blast" then
		return touchedAt ~= nil and time >= touchedAt + motion.fuse
	elseif motion.kind == "cross" then
		return sinceCrossing(motion, time) > CROSS_AFTER
	end
	return false
end

-- Where the obstacle is, as an offset from its pivot, a turn in radians, and how
-- far it is in front of the track. touchedAt is when a wheel first touched it, or
-- when the rider set it off, if either has happened.
function ObstacleMotion.pose(motion: Motion, time: number, touchedAt: number?): (number, number, number, number)
	if motion.kind == "slide" then
		local along = (1 - math.cos(2 * math.pi * (time / motion.period + (motion.phase or 0)))) / 2
		return motion.dx * along, motion.dy * along, 0, 0
	elseif motion.kind == "swing" then
		return 0, 0, math.rad(motion.degrees) * math.sin(2 * math.pi * (time / motion.period + (motion.phase or 0))), 0
	elseif motion.kind == "spin" then
		return 0, 0, 2 * math.pi * (time / motion.period + (motion.phase or 0)), 0
	elseif motion.kind == "collapse" then
		if touchedAt then
			local falling = math.max(0, time - touchedAt - motion.delay)
			return 0, -COLLAPSE_GRAVITY / 2 * falling * falling, 0, 0
		end
	elseif motion.kind == "stamp" then
		local at = cycle(time, motion.period, motion.phase)
		local along = 0
		if at >= STAMP_LIFT then
			local t = (at - STAMP_LIFT) / (1 - STAMP_LIFT)
			along = 1 - t * t * (3 - 2 * t)
		elseif at >= STAMP_HIT then
			along = 1
		elseif at >= STAMP_STRIKE then
			local t = (at - STAMP_STRIKE) / (STAMP_HIT - STAMP_STRIKE)
			along = t * t
		end
		return 0, motion.dy * along, 0, 0
	elseif motion.kind == "drop" then
		if touchedAt then
			local falling = math.max(0, time - touchedAt - motion.delay)
			return 0, -math.min(motion.height, DROP_GRAVITY / 2 * falling * falling), 0, 0
		end
	elseif motion.kind == "cross" then
		local since = sinceCrossing(motion, time)
		local y = if since < 0 then -26 * since else -26 * since - 40 * since * since
		return 0, y, -5 * since, CROSS_DEPTH_SPEED * since
	elseif motion.kind == "tip" then
		local along = 0
		if touchedAt then
			local t = math.clamp((time - touchedAt) / motion.seconds, 0, 1)
			along = t * t * (3 - 2 * t)
		end
		return 0, 0, math.rad(motion.from + (motion.to - motion.from) * along), 0
	elseif motion.kind == "run" then
		if touchedAt then
			return runDistance(motion, math.max(0, time - touchedAt)), 0, 0, 0
		end
	end
	return 0, 0, 0, 0
end

return ObstacleMotion
