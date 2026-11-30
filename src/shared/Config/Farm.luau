--!strict

local Farm = {
	MaxPlotCount = 24,
	StartingPlots = 24,
	InteractionRange = 12,
	PlotPreparationTimeSeconds = 300,
	VisualRefreshSeconds = 5,
	TargetPlantHeightRatio = 0.35,
	MinAssetScale = 0.75,
	MaxAssetScale = 4,
}

return table.freeze(Farm)
