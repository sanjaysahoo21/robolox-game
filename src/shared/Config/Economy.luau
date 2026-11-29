--!strict

local Economy = {
	StartingCoins = 100,
	StartingDiamonds = 10,
	MaxCoins = 1_000_000_000_000,
	MaxDiamonds = 1_000_000,
}

return table.freeze(Economy)
