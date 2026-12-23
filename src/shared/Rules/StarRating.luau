--!strict
-- How many stars a time is worth. Finishing is always worth one.

return function(threeStars: number, twoStars: number, time: number): number
	if time <= threeStars then
		return 3
	elseif time <= twoStars then
		return 2
	end
	return 1
end
