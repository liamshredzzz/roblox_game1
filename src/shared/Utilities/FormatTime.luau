--!strict
-- 32.84 -> "00:32.84"

return function(seconds: number): string
	local hundredths = math.floor(math.max(0, seconds) * 100 + 1e-6)
	return string.format("%02d:%02d.%02d", hundredths // 6000, hundredths // 100 % 60, hundredths % 100)
end
