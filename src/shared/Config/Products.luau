--!strict

export type DiamondPack = {
	Name: string,
	ProductId: number,
	Diamonds: number,
}

local Products = {
	DiamondPacks = {
		-- Replace ProductId = 0 with IDs created for this experience in Creator Dashboard.
		{ Name = "Small", ProductId = 0, Diamonds = 50 },
		{ Name = "Medium", ProductId = 0, Diamonds = 250 },
		{ Name = "Large", ProductId = 0, Diamonds = 600 },
		{ Name = "Value", ProductId = 0, Diamonds = 1500 },
	},
}

return table.freeze(Products)
