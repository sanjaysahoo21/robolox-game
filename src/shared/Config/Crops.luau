--!strict

export type CropConfig = {
	SeedCost: number,
	GrowTime: number,
	SellPrice: number,
	MinYield: number,
	MaxYield: number,
}

local Crops: { [string]: CropConfig } = {
	Radish = {
		SeedCost = 5,
		GrowTime = 2 * 60,
		SellPrice = 9,
		MinYield = 1,
		MaxYield = 3,
	},
	Wheat = {
		SeedCost = 12,
		GrowTime = 10 * 60,
		SellPrice = 25,
		MinYield = 1,
		MaxYield = 3,
	},
	Carrot = {
		SeedCost = 30,
		GrowTime = 45 * 60,
		SellPrice = 75,
		MinYield = 1,
		MaxYield = 3,
	},
	Potato = {
		SeedCost = 80,
		GrowTime = 3 * 60 * 60,
		SellPrice = 220,
		MinYield = 1,
		MaxYield = 3,
	},
	Tomato = {
		SeedCost = 200,
		GrowTime = 8 * 60 * 60,
		SellPrice = 560,
		MinYield = 1,
		MaxYield = 3,
	},
	Pumpkin = {
		SeedCost = 500,
		GrowTime = 14 * 60 * 60,
		SellPrice = 1450,
		MinYield = 1,
		MaxYield = 3,
	},
	GoldenMelon = {
		SeedCost = 1500,
		GrowTime = 24 * 60 * 60,
		SellPrice = 4800,
		MinYield = 1,
		MaxYield = 3,
	},
}

return table.freeze(Crops)
