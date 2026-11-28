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
		Wheat = 1,
		Carrot = 1,
		Potato = 1,
		Tomato = 1,
		Pumpkin = 1,
		GoldenMelon = 1,
	},
}

return table.freeze(Levels)
