--!strict
-- How moving obstacles move. Each motion is a pure function of the ride's clock,
-- so an obstacle is always in the same place at the same moment of every try.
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

export type Motion = Slide | Swing | Spin | Collapse | Still

local COLLAPSE_GRAVITY = 70

local ObstacleMotion = {}

-- Where the obstacle is, as an offset from its pivot and a turn in radians.
-- touchedAt is when a wheel first touched it, if one has.
function ObstacleMotion.pose(motion: Motion, time: number, touchedAt: number?): (number, number, number)
	if motion.kind == "slide" then
		local along = (1 - math.cos(2 * math.pi * (time / motion.period + (motion.phase or 0)))) / 2
		return motion.dx * along, motion.dy * along, 0
	elseif motion.kind == "swing" then
		return 0, 0, math.rad(motion.degrees) * math.sin(2 * math.pi * (time / motion.period + (motion.phase or 0)))
	elseif motion.kind == "spin" then
		return 0, 0, 2 * math.pi * (time / motion.period + (motion.phase or 0))
	elseif motion.kind == "collapse" then
		if touchedAt then
			local falling = math.max(0, time - touchedAt - motion.delay)
			return 0, -COLLAPSE_GRAVITY / 2 * falling * falling, 0
		end
	end
	return 0, 0, 0
end

return ObstacleMotion
