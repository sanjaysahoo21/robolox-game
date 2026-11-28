--!strict

local Economy = require(script.Parent.Config.Economy)

export type PlayerData = {
	Version: number,
	Coins: number,
	Diamonds: number,
	CreatedAt: number,
	LastLogin: number,
}

local DataTemplate: PlayerData = {
	Version = 1,
	Coins = Economy.StartingCoins,
	Diamonds = Economy.StartingDiamonds,
	CreatedAt = 0,
	LastLogin = 0,
}

return table.freeze({
	DataTemplate = table.freeze(DataTemplate),
})
