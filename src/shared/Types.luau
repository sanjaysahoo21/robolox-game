--!strict

local Economy = require(script.Parent.Config.Economy)
local FarmConfig = require(script.Parent.Config.Farm)
local InventoryConfig = require(script.Parent.Config.Inventory)

export type ItemCounts = { [string]: number }

export type InventoryData = {
	Crops: ItemCounts,
	Seeds: ItemCounts,
	Fish: ItemCounts,
	Ore: ItemCounts,
	Materials: ItemCounts,
	Capacity: {
		Crops: number,
		Fish: number,
		Ore: number,
	},
}

export type FarmPlotData = {
	State: "Tilled" | "Preparing" | "Planted" | "Growing",
	CropId: string?,
	PlantedAt: number?,
	WateredAt: number?,
	ReadyAt: number?,
	PreparationStartedAt: number?,
	PreparationReadyAt: number?,
}

export type PlayerData = {
	Version: number,
	Coins: number,
	Diamonds: number,
	CreatedAt: number,
	LastLogin: number,
	XP: number,
	Level: number,
	Inventory: InventoryData,
	Tools: {
		Pickaxe: number,
		Rod: number,
		Bicycle: number,
		PlotHoe: number,
	},
	Farm: {
		PlotsOwned: number,
		Plots: { [string]: FarmPlotData },
		CropCapacityUpgradeLevel: number,
		WaterTank: {
			Units: number,
			UpdatedAt: number,
		},
	},
	Fishing: {
		Collection: { [string]: number | boolean },
		Bait: ItemCounts,
		Tub: ItemCounts,
	},
	Dairy: {
		LastMilkedDay: { [string]: number },
		OwnedCowCount: number,
	},
	Mining: {
		DailyDiamondsFound: number,
		DailyResetAt: number,
	},
	Island: {
		Slot: number?,
		CastleStyle: string,
		CastleStage: number,
		LayoutVersion: number,
	},
	Retention: {
		DailyStreak: number,
		LastDailyClaim: number,
		Quests: { [string]: number },
		TutorialStep: number,
	},
	Season: {
		Id: number,
		League: string,
		Score: number,
	},
	Purchases: {
		Passes: { [string]: boolean },
		Receipts: { [string]: boolean },
	},
	Settings: {
		Music: boolean,
		Sfx: boolean,
	},
	Stats: {
		CropsHarvested: number,
		FishCaught: number,
		BlocksMined: number,
		PiecesPlaced: number,
	},
}

local DataTemplate: PlayerData = {
	Version = 7,
	Coins = Economy.StartingCoins,
	Diamonds = Economy.StartingDiamonds,
	CreatedAt = 0,
	LastLogin = 0,
	XP = 0,
	Level = 1,
	Inventory = {
		Crops = {},
		Seeds = {},
		Fish = {},
		Ore = {},
		Materials = {},
		Capacity = InventoryConfig.Capacity,
	},
	Tools = {
		Pickaxe = 1,
		Rod = 1,
		Bicycle = 1,
		PlotHoe = 1,
	},
	Farm = {
		PlotsOwned = FarmConfig.StartingPlots,
		Plots = {},
		CropCapacityUpgradeLevel = 0,
		WaterTank = {
			Units = 0,
			UpdatedAt = 0,
		},
	},
	Fishing = {
		Collection = {},
		Bait = {},
		Tub = {},
	},
	Dairy = {
		LastMilkedDay = {},
		OwnedCowCount = 0,
	},
	Mining = {
		DailyDiamondsFound = 0,
		DailyResetAt = 0,
	},
	Island = {
		Slot = nil,
		CastleStyle = "Stone",
		CastleStage = 0,
		LayoutVersion = 0,
	},
	Retention = {
		DailyStreak = 0,
		LastDailyClaim = 0,
		Quests = {},
		TutorialStep = 0,
	},
	Season = {
		Id = 0,
		League = "Bronze",
		Score = 0,
	},
	Purchases = {
		Passes = {},
		Receipts = {},
	},
	Settings = {
		Music = true,
		Sfx = true,
	},
	Stats = {
		CropsHarvested = 0,
		FishCaught = 0,
		BlocksMined = 0,
		PiecesPlaced = 0,
	},
}

return table.freeze({
	DataTemplate = table.freeze(DataTemplate),
})
