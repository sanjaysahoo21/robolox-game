--!strict

local Water = require(script.Parent.Parent.Config.Water)
local Farm = require(script.Parent.Parent.Config.Farm)
local Growth = {}

export type PlotInput = {
	State: string,
	CropId: string?,
	PlantedAt: number?,
	WateredAt: number?,
	ReadyAt: number?,
	PreparationStartedAt: number?,
	PreparationReadyAt: number?,
}

export type CropInput = {
	GrowTime: number,
}

function Growth.GetStage(
	plotData: PlotInput?,
	now: number,
	cropConfig: CropInput?,
	futureToleranceSeconds: number?
): (string, number, boolean)
	if plotData == nil then
		return "Empty", 0, false
	end

	if plotData.State == "Tilled" then
		return "Tilled", 0, false
	elseif plotData.State == "Preparing" then
		local startedAt = plotData.PreparationStartedAt
		local readyAt = plotData.PreparationReadyAt
		local tolerance = futureToleranceSeconds or Water.FutureTimestampToleranceSeconds
		if typeof(startedAt) ~= "number"
			or typeof(readyAt) ~= "number"
			or startedAt < 0
			or readyAt < startedAt
			or startedAt == math.huge
			or readyAt == math.huge
			or now ~= now
			or tolerance < 0
			or startedAt > now + tolerance
			or math.abs(readyAt - (startedAt + Farm.PlotPreparationTimeSeconds)) > tolerance
		then
			return "Invalid", 0, true
		end
		if now >= readyAt then
			return "Prepared", 1, false
		end
		local progress = math.clamp((now - startedAt) / Farm.PlotPreparationTimeSeconds, 0, 1)
		return "Preparing", progress, false
	elseif plotData.State == "Planted" then
		return "Planted", 0, false
	elseif plotData.State ~= "Growing" then
		return "Invalid", 0, true
	end

	local wateredAt = plotData.WateredAt
	local readyAt = plotData.ReadyAt
	local tolerance = futureToleranceSeconds or Water.FutureTimestampToleranceSeconds
	if cropConfig == nil
		or typeof(wateredAt) ~= "number"
		or typeof(readyAt) ~= "number"
		or cropConfig.GrowTime <= 0
		or now ~= now
		or tolerance < 0
	then
		return "Invalid", 0, true
	end

	local expectedReadyAt = wateredAt + cropConfig.GrowTime
	if wateredAt > now + tolerance
		or readyAt < wateredAt
		or math.abs(readyAt - expectedReadyAt) > tolerance
	then
		return "Invalid", 0, true
	end

	if now >= readyAt then
		return "Ready", 1, false
	end

	local progress = math.clamp((now - wateredAt) / cropConfig.GrowTime, 0, 1)
	return "Growing", progress, false
end

return table.freeze(Growth)
