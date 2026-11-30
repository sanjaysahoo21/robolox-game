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

local function getStage(player: Player, data: PlayerData, plotIndex: number): string
	local key = tostring(plotIndex)
	local plotData = data.Farm.Plots[key]
	if plotData == nil then
		return "Empty"
	end
	if typeof(plotData) ~= "table" then
		warn(string.format("[FarmService] Repaired invalid farm record for %d plot %d", player.UserId, plotIndex))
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
		warn(string.format("[FarmService] Repaired invalid farm state for %d plot %d", player.UserId, plotIndex))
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

	local now = os.time()
	local plots: { [string]: any } = {}
	local plotsOwned = getPlotsOwned()
	for index = 1, plotsOwned do
		local key = tostring(index)
		local plotData = data.Farm.Plots[key]
		if plotData ~= nil then
			local stage = getStage(player, data, index)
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

local function respond(player: Player, action: string, success: boolean, message: string, plotIndex: number?)
	responseRemote:FireClient(player, {
		ok = success,
		reason = message,
		action = action,
		plotIndex = plotIndex,
	})
	if success then
		syncPlayer(player)
	end
end

local function getOwnedPlot(player: Player, plotIndex: number): (BasePart?, PlayerData?, string?)
	if not validPlotIndex(plotIndex) then
		return nil, nil, "Invalid plot."
	end
	local data = DataService:GetData(player)
	if data == nil then
		return nil, nil, "Your data is still loading."
	end
	if plotIndex > getPlotsOwned() then
		return nil, nil, "This plot is locked."
	end
	local plot = PlotService:GetPlot(player, plotIndex)
	if plot == nil then
		return nil, nil, "This farm plot is not yours."
	end
	if not PlotService:IsNear(player, plot, FarmConfig.InteractionRange) then
		return nil, nil, "Move closer to your plot."
	end
	return plot, data, nil
end

local function handleTill(player: Player, plotIndex: number)
	local _, data, failure = getOwnedPlot(player, plotIndex)
	if data == nil then
		respond(player, "Till", false, failure or "Could not till this plot.", plotIndex)
		return
	end
	if not hasPlotHoeEquipped(player) then
		respond(player, "Till", false, "Equip your Plot Hoe to till grass.", plotIndex)
		return
	end
	if getStage(player, data, plotIndex) ~= "Empty" then
		respond(player, "Till", false, "This plot is already in use.", plotIndex)
		return
	end

	data.Farm.Plots[tostring(plotIndex)] = {
		State = "Tilled",
	}
	tutorialEvent:Fire(player, "Till")
	respond(player, "Till", true, "Soil tilled.", plotIndex)
end

local function handlePlant(player: Player, plotIndex: number, cropId: string)
	local _, data, failure = getOwnedPlot(player, plotIndex)
	if data == nil then
		respond(player, "Plant", false, failure or "Could not plant this plot.", plotIndex)
		return
	end
	local config = getCropConfig(cropId)
	if config == nil then
		respond(player, "Plant", false, "That crop is not available.", plotIndex)
		return
	end
	if not isUnlocked(player, cropId) then
		respond(player, "Plant", false, "Reach the required level to plant this crop.", plotIndex)
		return
	end
	if getStage(player, data, plotIndex) ~= "Prepared" then
		respond(player, "Plant", false, "Water the tilled soil and wait for it to be ready before planting.", plotIndex)
		return
	end
	if not InventoryService:Remove(player, "Seeds", cropId, 1) then
		respond(player, "Plant", false, "You need a seed. Buy one at the Seed Shop.", plotIndex)
		return
	end

	local now = os.time()
	data.Farm.Plots[tostring(plotIndex)] = {
		State = "Planted",
		CropId = cropId,
		PlantedAt = now,
	}
	tutorialEvent:Fire(player, "Plant")
	respond(player, "Plant", true, cropId .. " planted.", plotIndex)
end

local function handleWater(player: Player, plotIndex: number)
	local _, data, failure = getOwnedPlot(player, plotIndex)
	if data == nil then
		respond(player, "Water", false, failure or "Could not water this plot.", plotIndex)
		return
	end
	local stage = getStage(player, data, plotIndex)
	if stage == "Tilled" then
		if updateTank(player, data) < 1 then
			respond(player, "Water", false, "Your water tank is empty. Pump water at your Borewell.", plotIndex)
			return
		end
		local now = os.time()
		data.Farm.WaterTank.Units -= 1
		data.Farm.Plots[tostring(plotIndex)] = {
			State = "Preparing",
			PreparationStartedAt = now,
			PreparationReadyAt = now + FarmConfig.PlotPreparationTimeSeconds,
		}
		tutorialEvent:Fire(player, "Prepare")
		respond(player, "Water", true, "Soil watered. It will be ready to plant in 5 minutes.", plotIndex)
		return
	end
	if stage ~= "Planted" then
		local message = if stage == "Preparing"
			then "Soil is already watered. Wait for the preparation timer to finish."
			elseif stage == "Prepared" then "This plot is ready for planting."
			else "Till the soil or plant a seed before watering."
		respond(player, "Water", false, message, plotIndex)
		return
	end
	if updateTank(player, data) < 1 then
		respond(player, "Water", false, "Your water tank is empty. Pump water at your Borewell.", plotIndex)
		return
	end

	local plotData = data.Farm.Plots[tostring(plotIndex)]
	local cropId = plotData and plotData.CropId
	local cropConfig = if typeof(cropId) == "string" then getCropConfig(cropId) else nil
	if plotData == nil or cropConfig == nil then
		warn(string.format("[FarmService] Repaired planted plot without crop config for %d plot %d", player.UserId, plotIndex))
		data.Farm.Plots[tostring(plotIndex)] = nil
		respond(player, "Water", false, "This crop data was invalid. The plot has been cleared.", plotIndex)
		return
	end

	local now = os.time()
	data.Farm.WaterTank.Units -= 1
	data.Farm.Plots[tostring(plotIndex)] = {
		State = "Growing",
		CropId = cropId,
		PlantedAt = plotData.PlantedAt,
		WateredAt = now,
		ReadyAt = now + cropConfig.GrowTime,
	}
	tutorialEvent:Fire(player, "Water")
	respond(player, "Water", true, "Watered. Your crop is growing.", plotIndex)
end

local function handleHarvest(player: Player, plotIndex: number)
	local _, data, failure = getOwnedPlot(player, plotIndex)
	if data == nil then
		respond(player, "Harvest", false, failure or "Could not harvest this plot.", plotIndex)
		return
	end
	if getStage(player, data, plotIndex) ~= "Ready" then
		respond(player, "Harvest", false, "This crop is not ready yet.", plotIndex)
		return
	end

	local plotData = data.Farm.Plots[tostring(plotIndex)]
	local cropId = plotData and plotData.CropId
	local cropConfig = if typeof(cropId) == "string" then getCropConfig(cropId) else nil
	if cropId == nil or cropConfig == nil then
		warn(string.format("[FarmService] Repaired ready plot without crop config for %d plot %d", player.UserId, plotIndex))
		data.Farm.Plots[tostring(plotIndex)] = nil
		respond(player, "Harvest", false, "This crop data was invalid. The plot has been cleared.", plotIndex)
		return
	end

	local amount = math.random(cropConfig.MinYield, cropConfig.MaxYield)
	if InventoryService:GetFreeSpace(player, "Crops") < amount then
		respond(player, "Harvest", false, "Your crop inventory is full. Sell crops at the Trading Post to make room.", plotIndex)
		return
	end
	if not InventoryService:Add(player, "Crops", cropId, amount) then
		respond(player, "Harvest", false, "Your crop inventory is full. Sell crops at the Trading Post to make room.", plotIndex)
		return
	end

	data.Farm.Plots[tostring(plotIndex)] = nil
	data.Stats.CropsHarvested += amount
	LevelService:AddXP(player, Levels.XPPerHarvest, "Farm harvest")
	tutorialEvent:Fire(player, "Harvest")
	respond(player, "Harvest", true, string.format("Harvested %d %s.", amount, cropId), plotIndex)
end

local function handlePump(player: Player)
	local data = DataService:GetData(player)
	local slot = PlotService:GetSlot(player)
	if data == nil or slot == nil then
		respond(player, "Pump", false, "Your farm is not ready yet.", nil)
		return
	end

	local nearWell = false
	for _, borewell in CollectionService:GetTagged(Tags.Borewell) do
		if borewell:IsDescendantOf(slot) and PlotService:IsNear(player, borewell, FarmConfig.InteractionRange) then
			nearWell = true
			break
		end
	end
	if not nearWell then
		respond(player, "Pump", false, "Move closer to your Borewell.", nil)
		return
	end

	updateTank(player, data)
	if data.Farm.WaterTank.Units >= Water.TankCapacity then
		respond(player, "Pump", false, "Your water tank is already full.", nil)
		return
	end
	data.Farm.WaterTank.Units = Water.TankCapacity
	data.Farm.WaterTank.UpdatedAt = os.time()
	respond(player, "Pump", true, "Water tank filled.", nil)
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
		respond(player, "BuySeeds", false, "That seed is not available.", nil)
		return
	end
	if not isNearSeedShop(player) then
		respond(player, "BuySeeds", false, "Move closer to the Seed Shop.", nil)
		return
	end
	if not isUnlocked(player, cropId) then
		respond(player, "BuySeeds", false, "Reach the required level to unlock this seed.", nil)
		return
	end
	local cost = if currencyName == "Diamonds" then cropConfig.DiamondSeedCost else cropConfig.SeedCost
	local reason = string.format("Seed Shop %s (%s)", cropId, currencyName)
	local spent = if currencyName == "Diamonds"
		then CurrencyService:TrySpendDiamonds(player, cost, reason)
		else CurrencyService:TrySpendCoins(player, cost, reason)
	if not spent then
		local currencyLabel = if currencyName == "Diamonds" then "Diamonds" else "Coins"
		respond(player, "BuySeeds", false, "You do not have enough " .. currencyLabel .. ".", nil)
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
		respond(player, "BuySeeds", false, message, nil)
		return
	end

	respond(player, "BuySeeds", true, cropId .. " seed added to your seed pouch.", nil)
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
	Net.OnServerEvent("RequestTill", function(player, plotIndex)
		handleTill(player, plotIndex)
	end, {
		ValidateArguments = function(_player, plotIndex)
			return validPlotIndex(plotIndex)
		end,
	})
	Net.OnServerEvent("RequestPlant", function(player, plotIndex, cropId)
		handlePlant(player, plotIndex, cropId)
	end, {
		ValidateArguments = function(_player, plotIndex, cropId)
			return validPlotIndex(plotIndex) and typeof(cropId) == "string" and getCropConfig(cropId) ~= nil
		end,
	})
	Net.OnServerEvent("RequestWater", function(player, plotIndex)
		handleWater(player, plotIndex)
	end, {
		ValidateArguments = function(_player, plotIndex)
			return validPlotIndex(plotIndex)
		end,
	})
	Net.OnServerEvent("RequestHarvest", function(player, plotIndex)
		handleHarvest(player, plotIndex)
	end, {
		ValidateArguments = function(_player, plotIndex)
			return validPlotIndex(plotIndex)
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
