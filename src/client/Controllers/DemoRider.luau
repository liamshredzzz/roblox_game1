--!strict
-- Rides by itself behind the menus: full throttle, and level with the ground it
-- is about to land on.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MotorcycleSimulation = require(ReplicatedStorage.Shared.Physics.MotorcycleSimulation)
local TrackBuilder = require(ReplicatedStorage.Shared.Levels.TrackBuilder)

local LOOK_AHEAD = 0.45 -- seconds
local CLOSE_ENOUGH = 0.12 -- radians

return function(track: TrackBuilder.Track, state: MotorcycleSimulation.State): MotorcycleSimulation.Input
	local lean = 0
	if state.airTime > 0.05 then
		local x = state.x + state.vx * LOOK_AHEAD
		local chain, y = TrackBuilder.surface(track, x)
		local ahead, nextY = TrackBuilder.surface(track, x + 2)
		local slope = if chain and chain == ahead then math.atan2(nextY - y, 2) else 0
		local off = (slope - state.angle - 0.25 * state.spin + math.pi) % (2 * math.pi) - math.pi
		if math.abs(off) > CLOSE_ENOUGH then
			lean = if off > 0 then -1 else 1
		end
	end
	return { throttle = true, brake = false, lean = lean }
end
