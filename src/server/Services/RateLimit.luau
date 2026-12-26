--!strict
-- Lets each player send a short burst of messages, then only so many a second.

local Players = game:GetService("Players")

export type Limit = (player: Player) -> boolean

return function(perSecond: number, burst: number): Limit
	local budgets: { [Player]: { left: number, last: number } } = {}
	Players.PlayerRemoving:Connect(function(player: Player)
		budgets[player] = nil
	end)
	return function(player: Player): boolean
		local now = os.clock()
		local budget = budgets[player]
		if not budget then
			budget = { left = burst, last = now }
			budgets[player] = budget
		end
		budget.left = math.min(burst, budget.left + (now - budget.last) * perSecond)
		budget.last = now
		if budget.left < 1 then
			return false
		end
		budget.left -= 1
		return true
	end
end
