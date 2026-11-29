--!strict

local DayCycle = {
	DayLengthSeconds = 20 * 60,
	DawnClockTime = 6,
	UpdateIntervalSeconds = 1,
}

return table.freeze(DayCycle)
