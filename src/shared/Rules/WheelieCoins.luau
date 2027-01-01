--!strict
-- A wheelie is worth coins for every second it is held. The device counts them
-- up as it goes, and the server will not pay for more seconds than the ride had.

local EconomyConfig = require(script.Parent.Parent.Config.EconomyConfig)

return function(seconds: number): number
	return math.floor(seconds * EconomyConfig.wheeliePerSecond + 1e-6)
end
