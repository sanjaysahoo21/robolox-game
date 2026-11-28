--!strict

export type LevelConfig = {
	XPPerHarvest: number,
	XPPerLevel: number,
	CropUnlocks: { [string]: number },
}

local Levels: LevelConfig = {
	XPPerHarvest = 100,
	XPPerLevel = 100,
	CropUnlocks = {
		Radish = 1,
		Wheat = 2,
		Carrot = 3,
		Potato = 5,
		Tomato = 7,
		Pumpkin = 10,
		GoldenMelon = 14,
	},
}

return table.freeze(Levels)
