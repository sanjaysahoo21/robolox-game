--!strict

export type CropConfig = {
	SeedCost: number,
	DiamondSeedCost: number,
	GrowTime: number,
	SellPrice: number,
	MinYield: number,
	MaxYield: number,
}

local Crops: { [string]: CropConfig } = {
	Radish = {
		SeedCost = 5,
		DiamondSeedCost = 1,
		GrowTime = 2 * 60,
		SellPrice = 9,
		MinYield = 1,
		MaxYield = 3,
	},
	Wheat = {
		SeedCost = 12,
		DiamondSeedCost = 2,
		GrowTime = 5 * 60,
		SellPrice = 25,
		MinYield = 1,
		MaxYield = 3,
	},
	Carrot = {
		SeedCost = 30,
		DiamondSeedCost = 3,
		GrowTime = 8 * 60,
		SellPrice = 75,
		MinYield = 1,
		MaxYield = 3,
	},
	Potato = {
		SeedCost = 80,
		DiamondSeedCost = 8,
		GrowTime = 12 * 60,
		SellPrice = 220,
		MinYield = 1,
		MaxYield = 3,
	},
	Tomato = {
		SeedCost = 200,
		DiamondSeedCost = 20,
		GrowTime = 16 * 60,
		SellPrice = 560,
		MinYield = 1,
		MaxYield = 3,
	},
	Pumpkin = {
		SeedCost = 500,
		DiamondSeedCost = 50,
		GrowTime = 22 * 60,
		SellPrice = 1450,
		MinYield = 1,
		MaxYield = 3,
	},
	GoldenMelon = {
		SeedCost = 1500,
		DiamondSeedCost = 150,
		GrowTime = 30 * 60,
		SellPrice = 4800,
		MinYield = 1,
		MaxYield = 3,
	},
}

return table.freeze(Crops)
