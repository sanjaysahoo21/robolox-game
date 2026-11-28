--!strict

local Water = {
	TankCapacity = 20,
	RefillUnits = 1,
	RefillIntervalSeconds = 60,
	FutureTimestampToleranceSeconds = 60,
}

return table.freeze(Water)
