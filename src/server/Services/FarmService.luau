--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Crops = require(Shared:WaitForChild("Config"):WaitForChild("Crops"))
local FarmConfig = require(Shared:WaitForChild("Config"):WaitForChild("Farm"))
local Levels = require(Shared:WaitForChild("Config"):WaitForChild("Levels"))
local Water = require(Shared:WaitForChild("Config"):WaitForChild("Water"))
local Growth = require(Shared:WaitForChild("Farm"):WaitForChild("Growth"))
local Tags = require(Shared:WaitForChild("Tags"))
local SharedNet = require(Shared:WaitForChild("Net"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local LevelService = require(script.Parent:WaitForChild("LevelService"))
local Net = require(script.Parent.Parent:WaitForChild("Net"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local Types = require(Shared:WaitForChild("Types"))

local syncRemote = SharedNet.GetRemoteEvent("FarmSync")
local responseRemote = SharedNet.GetRemoteEvent("FarmResponse")
local tutorialEvent = Instance.new("BindableEvent")
tutorialEvent.Name = "FarmTutorialEvent"

local FarmService = {
	TutorialEvent = tutorialEvent.Event,
}

local warnedMissingTags: { [string]: boolean } = {}
local PLOT_HOE_TOOL_NAME = "PlotHoe"

type CropConfig = {
	SeedCost: number,
	DiamondSeedCost: number,
	GrowTime: number,
	SellPrice: number,
	MinYield: number,
	MaxYield: number,
}
type PlayerData = Types.PlayerData

local function getCropConfig(cropId: string): CropConfig?
	return Crops[cropId]
end

local function validPlotIndex(value: any): boolean
	return typeof(value) == "number"
		and value >= 1
		and value <= FarmConfig.MaxPlotCount
		and value == math.floor(value)
end

local function getPlotsOwned(): number
	return FarmConfig.MaxPlotCount
end

local function getPlotKey(slotId: number, plotIndex: number): string
	return string.format("%d:%d", slotId, plotIndex)
end

local function createPlotHoe(): Tool
	local tool = Instance.new("Tool")
	tool.Name = PLOT_HOE_TOOL_NAME
	tool.ToolTip = "Till grass to make a farm plot"
	tool.RequiresHandle = true
	tool.CanBeDropped = false

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.22, 3.2, 0.22)
	handle.Material = Enum.Material.Wood
	handle.Color = Color3.fromRGB(126, 83, 49)
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true
	handle.CastShadow = false
	handle.Parent = tool

	local blade = Instance.new("Part")
	blade.Name = "HoeHead"
	blade.Size = Vector3.new(0.24, 0.75, 1.15)
	blade.CFrame = handle.CFrame * CFrame.new(0, 1.2, 0)
	blade.Material = Enum.Material.Metal
	blade.Color = Color3.fromRGB(157, 170, 159)
	blade.CanCollide = false
	blade.CanTouch = false
	blade.CanQuery = false
	blade.Massless = true
	blade.CastShadow = false
	blade.Parent = tool

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = handle
	weld.Part1 = blade
	weld.Parent = handle

	return tool
end

local function ensurePlotHoe(player: Player)
	local data = DataService:GetData(player)
	if data == nil or data.Tools.PlotHoe < 1 then
		return
	end

	local starterGear = player:WaitForChild("StarterGear", 10)
	if starterGear == nil or not starterGear:IsA("Folder") then
		warn(string.format("[FarmService] StarterGear is unavailable for %d", player.UserId))
		return
	end

	local starterTool = starterGear:FindFirstChild(PLOT_HOE_TOOL_NAME)
	if starterTool == nil then
		starterTool = createPlotHoe()
		starterTool.Parent = starterGear
	end

	local character = player.Character
	if character ~= nil and character:FindFirstChild(PLOT_HOE_TOOL_NAME) ~= nil then
		return
	end
	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack == nil then
		local backpackInstance = player:WaitForChild("Backpack", 10)
		if backpackInstance ~= nil and backpackInstance:IsA("Backpack") then
			backpack = backpackInstance
		end
	end
	if backpack == nil then
		warn(string.format("[FarmService] Backpack is unavailable for %d", player.UserId))
		return
	end
	if backpack:FindFirstChild(PLOT_HOE_TOOL_NAME) == nil then
		starterTool:Clone().Parent = backpack
	end
end

local function hasPlotHoeEquipped(player: Player): boolean
	local character = player.Character
	local tool = if character ~= nil then character:FindFirstChild(PLOT_HOE_TOOL_NAME) else nil
	return tool ~= nil and tool:IsA("Tool")
end

local function isUnlocked(player: Player, cropId: string): boolean
	return LevelService:IsCropUnlocked(player, cropId)
end

local function getStage(player: Player, data: PlayerData, slotId: number, plotIndex: number): string
	local key = getPlotKey(slotId, plotIndex)
	local plotData = data.Farm.Plots[key]
	if plotData == nil then
		return "Empty"
	end
	if typeof(plotData) ~= "table" then
		warn(string.format(
			"[FarmService] Repaired invalid farm record for %d slot %d plot %d",
			player.UserId,
			slotId,
			plotIndex
		))
		data.Farm.Plots[key] = nil
		return "Empty"
	end

	local cropConfig = if typeof(plotData.CropId) == "string" then getCropConfig(plotData.CropId) else nil
	local stage, _, invalid = Growth.GetStage(
		plotData,
		os.time(),
		cropConfig
	)
	if invalid then
		warn(string.format(
			"[FarmService] Repaired invalid farm state for %d slot %d plot %d",
			player.UserId,
			slotId,
			plotIndex
		))
		data.Farm.Plots[key] = nil
		return "Empty"
	end
	return stage
end

local function updateTank(player: Player, data: PlayerData): number
	local tank = data.Farm.WaterTank
	local now = os.time()
	local units = tank.Units
	if typeof(units) ~= "number" or units ~= units or units == math.huge then
		warn(string.format("[FarmService] Repaired invalid water units for %d", player.UserId))
		units = 0
	end
	tank.Units = math.clamp(math.floor(units), 0, Water.TankCapacity)

	if typeof(tank.UpdatedAt) ~= "number"
		or tank.UpdatedAt ~= tank.UpdatedAt
		or tank.UpdatedAt < 0
		or tank.UpdatedAt == 0
		or tank.UpdatedAt > now + Water.FutureTimestampToleranceSeconds
	then
		if typeof(tank.UpdatedAt) == "number" and tank.UpdatedAt > now + Water.FutureTimestampToleranceSeconds then
			warn(string.format("[FarmService] Repaired future water timestamp for %d", player.UserId))
		end
		tank.UpdatedAt = now
		return tank.Units
	end

	if tank.Units >= Water.TankCapacity then
		tank.UpdatedAt = now
		return tank.Units
	end

	local elapsed = now - tank.UpdatedAt
	if elapsed >= Water.RefillIntervalSeconds then
		local refillCount = math.floor(elapsed / Water.RefillIntervalSeconds)
		tank.Units = math.min(Water.TankCapacity, tank.Units + refillCount * Water.RefillUnits)
		tank.UpdatedAt += refillCount * Water.RefillIntervalSeconds
		if tank.Units >= Water.TankCapacity then
			tank.UpdatedAt = now
		end
	end
	return tank.Units
end

local function makeSnapshot(player: Player): { [string]: any }?
	local data = DataService:GetData(player)
	local slotId = PlotService:GetSlotId(player)
	if data == nil or slotId == nil then
		return nil
	end

	for index = 1, getPlotsOwned() do
		local legacyKey = tostring(index)
		local legacyPlot = data.Farm.Plots[legacyKey]
		if legacyPlot ~= nil then
			local currentKey = getPlotKey(slotId, index)
			if data.Farm.Plots[currentKey] == nil then
				data.Farm.Plots[currentKey] = legacyPlot
			end
			data.Farm.Plots[legacyKey] = nil
		end
	end

	local now = os.time()
	local plots: { [string]: any } = {}
	local plotsOwned = getPlotsOwned()
	local slotIds = PlotService:GetSlotIds()
	for _, farmSlotId in ipairs(slotIds) do
		for index = 1, plotsOwned do
			local key = getPlotKey(farmSlotId, index)
			local plotData = data.Farm.Plots[key]
			if plotData ~= nil then
				local stage = getStage(player, data, farmSlotId, index)
				plotData = data.Farm.Plots[key]
				if plotData ~= nil then
					plots[key] = {
						State = plotData.State,
						CropId = plotData.CropId,
						PlantedAt = plotData.PlantedAt,
						WateredAt = plotData.WateredAt,
						ReadyAt = plotData.ReadyAt,
						PreparationStartedAt = plotData.PreparationStartedAt,
						PreparationReadyAt = plotData.PreparationReadyAt,
						Stage = stage,
					}
				end
			end
		end
	end

	return {
		SlotId = slotId,
		PlotsOwned = plotsOwned,
		Plots = plots,
		Seeds = table.clone(data.Inventory.Seeds),
		Crops = table.clone(data.Inventory.Crops),
		WaterUnits = updateTank(player, data),
		WaterCapacity = Water.TankCapacity,
		ServerTime = now,
		Level = data.Level,
	}
end

local function syncPlayer(player: Player)
	local snapshot = makeSnapshot(player)
	if snapshot ~= nil then
		syncRemote:FireClient(player, snapshot)
	end
end

local function respond(
	player: Player,
	action: string,
	success: boolean,
	message: string,
	plotIndex: number?,
	slotId: number?
)
	responseRemote:FireClient(player, {
		ok = success,
		reason = message,
		action = action,
		plotIndex = plotIndex,
		slotId = slotId,
	})
	if success then
		syncPlayer(player)
	end
end

local function validSlotId(value: any): boolean
	if typeof(value) ~= "number" or value < 1 or value ~= math.floor(value) then
		return false
	end
	for _, slotId in ipairs(PlotService:GetSlotIds()) do
		if slotId == value then
			return true
		end
	end
	return false
end

local function getFarmPlot(
	player: Player,
	slotId: number,
	plotIndex: number
): (BasePart?, PlayerData?, string?)
	if not validSlotId(slotId) or not validPlotIndex(plotIndex) then
		return nil, nil, "Invalid farm plot."
	end
	local data = DataService:GetData(player)
	if data == nil then
		return nil, nil, "Your data is still loading."
	end
	if plotIndex > getPlotsOwned() then
		return nil, nil, "This plot is locked."
	end
	local plot = PlotService:GetPlotBySlotId(slotId, plotIndex)
	if plot == nil then
		return nil, nil, "This farm plot is unavailable."
	end
	if not PlotService:IsNear(player, plot, FarmConfig.InteractionRange) then
		return nil, nil, "Move closer to this plot."
	end
	return plot, data, nil
end

local function handleTill(player: Player, slotId: number, plotIndex: number)
	local _, data, failure = getFarmPlot(player, slotId, plotIndex)
	if data == nil then
		respond(player, "Till", false, failure or "Could not till this plot.", plotIndex, slotId)
		return
	end
	if not hasPlotHoeEquipped(player) then
		respond(player, "Till", false, "Equip your Plot Hoe to till grass.", plotIndex, slotId)
		return
	end
	if getStage(player, data, slotId, plotIndex) ~= "Empty" then
		respond(player, "Till", false, "This plot is already in use.", plotIndex, slotId)
		return
	end

	data.Farm.Plots[getPlotKey(slotId, plotIndex)] = {
		State = "Tilled",
	}
	tutorialEvent:Fire(player, "Till")
	respond(player, "Till", true, "Soil tilled.", plotIndex, slotId)
end

local function handlePlant(player: Player, slotId: number, plotIndex: number, cropId: string)
	local _, data, failure = getFarmPlot(player, slotId, plotIndex)
	if data == nil then
		respond(player, "Plant", false, failure or "Could not plant this plot.", plotIndex, slotId)
		return
	end
	local config = getCropConfig(cropId)
	if config == nil then
		respond(player, "Plant", false, "That crop is not available.", plotIndex, slotId)
		return
	end
	if not isUnlocked(player, cropId) then
		respond(player, "Plant", false, "Reach the required level to plant this crop.", plotIndex, slotId)
		return
	end
	if getStage(player, data, slotId, plotIndex) ~= "Prepared" then
		respond(
			player,
			"Plant",
			false,
			"Water the tilled soil and wait for it to be ready before planting.",
			plotIndex,
			slotId
		)
		return
	end
	if not InventoryService:Remove(player, "Seeds", cropId, 1) then
		respond(player, "Plant", false, "You need a seed. Buy one at the Seed Shop.", plotIndex, slotId)
		return
	end

	local now = os.time()
	data.Farm.Plots[getPlotKey(slotId, plotIndex)] = {
		State = "Planted",
		CropId = cropId,
		PlantedAt = now,
	}
	tutorialEvent:Fire(player, "Plant")
	respond(player, "Plant", true, cropId .. " planted.", plotIndex, slotId)
end

local function handleWater(player: Player, slotId: number, plotIndex: number)
	local _, data, failure = getFarmPlot(player, slotId, plotIndex)
	if data == nil then
		respond(player, "Water", false, failure or "Could not water this plot.", plotIndex, slotId)
		return
	end
	local plotKey = getPlotKey(slotId, plotIndex)
	local stage = getStage(player, data, slotId, plotIndex)
	if stage == "Tilled" then
		if updateTank(player, data) < 1 then
			respond(
				player,
				"Water",
				false,
				"Your water tank is empty. Pump water at a Borewell.",
				plotIndex,
				slotId
			)
			return
		end
		local now = os.time()
		data.Farm.WaterTank.Units -= 1
		data.Farm.Plots[plotKey] = {
			State = "Preparing",
			PreparationStartedAt = now,
			PreparationReadyAt = now + FarmConfig.PlotPreparationTimeSeconds,
		}
		tutorialEvent:Fire(player, "Prepare")
		respond(player, "Water", true, "Soil watered. It will be ready to plant in 5 minutes.", plotIndex, slotId)
		return
	end
	if stage ~= "Planted" then
		local message = if stage == "Preparing"
			then "Soil is already watered. Wait for the preparation timer to finish."
			elseif stage == "Prepared" then "This plot is ready for planting."
			else "Till the soil or plant a seed before watering."
		respond(player, "Water", false, message, plotIndex, slotId)
		return
	end
	if updateTank(player, data) < 1 then
		respond(
			player,
			"Water",
			false,
			"Your water tank is empty. Pump water at a Borewell.",
			plotIndex,
			slotId
		)
		return
	end

	local plotData = data.Farm.Plots[plotKey]
	local cropId = plotData and plotData.CropId
	local cropConfig = if typeof(cropId) == "string" then getCropConfig(cropId) else nil
	if plotData == nil or cropConfig == nil then
		warn(string.format(
			"[FarmService] Repaired planted plot without crop config for %d slot %d plot %d",
			player.UserId,
			slotId,
			plotIndex
		))
		data.Farm.Plots[plotKey] = nil
		respond(player, "Water", false, "This crop data was invalid. The plot has been cleared.", plotIndex, slotId)
		return
	end

	local now = os.time()
	data.Farm.WaterTank.Units -= 1
	data.Farm.Plots[plotKey] = {
		State = "Growing",
		CropId = cropId,
		PlantedAt = plotData.PlantedAt,
		WateredAt = now,
		ReadyAt = now + cropConfig.GrowTime,
	}
	tutorialEvent:Fire(player, "Water")
	respond(player, "Water", true, "Watered. Your crop is growing.", plotIndex, slotId)
end

local function handleHarvest(player: Player, slotId: number, plotIndex: number)
	local _, data, failure = getFarmPlot(player, slotId, plotIndex)
	if data == nil then
		respond(player, "Harvest", false, failure or "Could not harvest this plot.", plotIndex, slotId)
		return
	end
	if getStage(player, data, slotId, plotIndex) ~= "Ready" then
		respond(player, "Harvest", false, "This crop is not ready yet.", plotIndex, slotId)
		return
	end

	local plotKey = getPlotKey(slotId, plotIndex)
	local plotData = data.Farm.Plots[plotKey]
	local cropId = plotData and plotData.CropId
	local cropConfig = if typeof(cropId) == "string" then getCropConfig(cropId) else nil
	if cropId == nil or cropConfig == nil then
		warn(string.format(
			"[FarmService] Repaired ready plot without crop config for %d slot %d plot %d",
			player.UserId,
			slotId,
			plotIndex
		))
		data.Farm.Plots[plotKey] = nil
		respond(player, "Harvest", false, "This crop data was invalid. The plot has been cleared.", plotIndex, slotId)
		return
	end

	local amount = math.random(cropConfig.MinYield, cropConfig.MaxYield)
	if InventoryService:GetFreeSpace(player, "Crops") < amount then
		respond(
			player,
			"Harvest",
			false,
			"Your crop inventory is full. Sell crops at the Trading Post to make room.",
			plotIndex,
			slotId
		)
		return
	end
	if not InventoryService:Add(player, "Crops", cropId, amount) then
		respond(
			player,
			"Harvest",
			false,
			"Your crop inventory is full. Sell crops at the Trading Post to make room.",
			plotIndex,
			slotId
		)
		return
	end

	data.Farm.Plots[plotKey] = nil
	data.Stats.CropsHarvested += amount
	LevelService:AddXP(player, Levels.XPPerHarvest, "Farm harvest")
	tutorialEvent:Fire(player, "Harvest")
	respond(player, "Harvest", true, string.format("Harvested %d %s.", amount, cropId), plotIndex, slotId)
end

local function handlePump(player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		respond(player, "Pump", false, "Your farm is not ready yet.", nil, nil)
		return
	end

	local nearWell = false
	for _, borewell in CollectionService:GetTagged(Tags.Borewell) do
		if PlotService:IsNear(player, borewell, FarmConfig.InteractionRange) then
			nearWell = true
			break
		end
	end
	if not nearWell then
		respond(player, "Pump", false, "Move closer to a Borewell.", nil, nil)
		return
	end

	updateTank(player, data)
	if data.Farm.WaterTank.Units >= Water.TankCapacity then
		respond(player, "Pump", false, "Your water tank is already full.", nil, nil)
		return
	end
	data.Farm.WaterTank.Units = Water.TankCapacity
	data.Farm.WaterTank.UpdatedAt = os.time()
	respond(player, "Pump", true, "Water tank filled.", nil, nil)
end

local function isNearSeedShop(player: Player): boolean
	for _, shop in CollectionService:GetTagged(Tags.SeedShop) do
		if PlotService:IsNear(player, shop, FarmConfig.InteractionRange) then
			return true
		end
	end
	return false
end

local function handleBuySeeds(player: Player, cropId: string, currencyName: string)
	local data = DataService:GetData(player)
	local cropConfig = getCropConfig(cropId)
	if data == nil or cropConfig == nil then
		respond(player, "BuySeeds", false, "That seed is not available.", nil, nil)
		return
	end
	if not isNearSeedShop(player) then
		respond(player, "BuySeeds", false, "Move closer to the Seed Shop.", nil, nil)
		return
	end
	if not isUnlocked(player, cropId) then
		respond(player, "BuySeeds", false, "Reach the required level to unlock this seed.", nil, nil)
		return
	end
	local cost = if currencyName == "Diamonds" then cropConfig.DiamondSeedCost else cropConfig.SeedCost
	local reason = string.format("Seed Shop %s (%s)", cropId, currencyName)
	local spent = if currencyName == "Diamonds"
		then CurrencyService:TrySpendDiamonds(player, cost, reason)
		else CurrencyService:TrySpendCoins(player, cost, reason)
	if not spent then
		local currencyLabel = if currencyName == "Diamonds" then "Diamonds" else "Coins"
		respond(player, "BuySeeds", false, "You do not have enough " .. currencyLabel .. ".", nil, nil)
		return
	end
	if not InventoryService:Add(player, "Seeds", cropId, 1) then
		local refunded = if currencyName == "Diamonds"
			then CurrencyService:AddDiamonds(player, cost, "Refund failed seed purchase")
			else CurrencyService:AddCoins(player, cost, "Refund failed seed purchase")
		if not refunded then
			warn(string.format("[FarmService] Could not refund failed %s seed purchase for %d", currencyName, player.UserId))
		end
		local message = if refunded
			then "The seed could not be stored. Your currency was refunded."
			else "The seed could not be stored and the refund failed. Please contact support."
		respond(player, "BuySeeds", false, message, nil, nil)
		return
	end

	respond(player, "BuySeeds", true, cropId .. " seed added to your seed pouch.", nil, nil)
end

local function addPrompt(target: Instance, promptType: string, actionText: string, objectText: string)
	local prompt: ProximityPrompt? = nil
	if target:IsA("BasePart") then
		prompt = target:FindFirstChildWhichIsA("ProximityPrompt")
	end
	if prompt == nil then
		prompt = target:FindFirstChildWhichIsA("ProximityPrompt", true)
	end

	if prompt == nil then
		local part: BasePart? = if target:IsA("BasePart") then target else target:FindFirstChildWhichIsA("BasePart", true)
		if part == nil then
			warn(string.format("[FarmService] Cannot add %s prompt; %s has no BasePart", promptType, target:GetFullName()))
			return
		end
		prompt = Instance.new("ProximityPrompt")
		prompt.Parent = part
	end

	prompt.Name = "FarmInteractionPrompt"
	prompt.ActionText = actionText
	prompt.ObjectText = objectText
	prompt.MaxActivationDistance = FarmConfig.InteractionRange
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("FarmPromptType", promptType)
end

local function warnIfMissing(tag: string)
	if warnedMissingTags[tag] then
		return
	end
	warnedMissingTags[tag] = true
	warn(string.format("[FarmService] No world objects tagged %s were found", tag))
end

local function registerWorldPrompts()
	local tagInfo = {
		{ Tag = Tags.FarmPlot, Type = "Plot", Action = "Farm", Object = "Plot" },
		{ Tag = Tags.Borewell, Type = "Borewell", Action = "Pump", Object = "Borewell" },
		{ Tag = Tags.SeedShop, Type = "SeedShop", Action = "Shop", Object = "Seed Shop" },
	}

	for _, info in ipairs(tagInfo) do
		local tagged = CollectionService:GetTagged(info.Tag)
		if #tagged == 0 then
			warnIfMissing(info.Tag)
		end
		for _, instance in ipairs(tagged) do
			addPrompt(instance, info.Type, info.Action, info.Object)
		end
	end

	CollectionService:GetInstanceAddedSignal(Tags.FarmPlot):Connect(function(instance)
		addPrompt(instance, "Plot", "Farm", "Plot")
	end)
	CollectionService:GetInstanceAddedSignal(Tags.Borewell):Connect(function(instance)
		addPrompt(instance, "Borewell", "Pump", "Borewell")
	end)
	CollectionService:GetInstanceAddedSignal(Tags.SeedShop):Connect(function(instance)
		addPrompt(instance, "SeedShop", "Shop", "Seed Shop")
	end)
end

local function noArguments(_player: Player, ...: any): boolean
	return select("#", ...) == 0
end

function FarmService.Init()
	registerWorldPrompts()

	local function trackPlayer(player: Player)
		player.CharacterAdded:Connect(function()
			task.defer(ensurePlotHoe, player)
		end)
	end
	Players.PlayerAdded:Connect(trackPlayer)
	for _, player in Players:GetPlayers() do
		trackPlayer(player)
	end

	DataService.DataLoaded:Connect(function(player: Player)
		task.defer(ensurePlotHoe, player)
		task.defer(syncPlayer, player)
	end)
	DataService.DataReset:Connect(function(player: Player)
		task.defer(syncPlayer, player)
	end)
	InventoryService.InventoryChanged:Connect(function(player: Player, category: string)
		if category == "Seeds" or category == "Crops" then
			syncPlayer(player)
		end
	end)

	Net.OnServerEvent("RequestFarmSync", function(player)
		syncPlayer(player)
	end, {
		ValidateArguments = noArguments,
	})
	Net.OnServerEvent("RequestTill", function(player, slotId, plotIndex)
		handleTill(player, slotId, plotIndex)
	end, {
		ValidateArguments = function(_player, slotId, plotIndex)
			return validSlotId(slotId) and validPlotIndex(plotIndex)
		end,
	})
	Net.OnServerEvent("RequestPlant", function(player, slotId, plotIndex, cropId)
		handlePlant(player, slotId, plotIndex, cropId)
	end, {
		ValidateArguments = function(_player, slotId, plotIndex, cropId)
			return validSlotId(slotId)
				and validPlotIndex(plotIndex)
				and typeof(cropId) == "string"
				and getCropConfig(cropId) ~= nil
		end,
	})
	Net.OnServerEvent("RequestWater", function(player, slotId, plotIndex)
		handleWater(player, slotId, plotIndex)
	end, {
		ValidateArguments = function(_player, slotId, plotIndex)
			return validSlotId(slotId) and validPlotIndex(plotIndex)
		end,
	})
	Net.OnServerEvent("RequestHarvest", function(player, slotId, plotIndex)
		handleHarvest(player, slotId, plotIndex)
	end, {
		ValidateArguments = function(_player, slotId, plotIndex)
			return validSlotId(slotId) and validPlotIndex(plotIndex)
		end,
	})
	Net.OnServerEvent("RequestPump", handlePump, {
		ValidateArguments = noArguments,
	})
	Net.OnServerEvent("RequestBuySeeds", function(player, cropId, currencyName)
		handleBuySeeds(player, cropId, currencyName)
	end, {
		ValidateArguments = function(_player, cropId, currencyName)
			return typeof(cropId) == "string"
				and getCropConfig(cropId) ~= nil
				and (currencyName == "Coins" or currencyName == "Diamonds")
		end,
	})
end

return FarmService
