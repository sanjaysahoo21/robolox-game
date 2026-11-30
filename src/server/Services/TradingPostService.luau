--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Crops = require(Shared:WaitForChild("Config"):WaitForChild("Crops"))
local Dairy = require(Shared:WaitForChild("Config"):WaitForChild("Dairy"))
local Economy = require(Shared:WaitForChild("Config"):WaitForChild("Economy"))
local Fish = require(Shared:WaitForChild("Config"):WaitForChild("Fish"))
local TradingPost = require(Shared:WaitForChild("Config"):WaitForChild("TradingPost"))
local Tags = require(Shared:WaitForChild("Tags"))
local SharedNet = require(Shared:WaitForChild("Net"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local Net = require(script.Parent.Parent:WaitForChild("Net"))

local responseRemote = SharedNet.GetRemoteEvent("TradingPostResponse")

type CropAmounts = { [string]: number }

local TradingPostService = {}

local function respond(
	player: Player,
	action: string,
	success: boolean,
	message: string,
	coinsAdded: number?,
	capacity: number?
)
	responseRemote:FireClient(player, {
		Action = action,
		Success = success,
		Message = message,
		CoinsAdded = coinsAdded,
		CropCapacity = capacity,
	})
end

local function validPositiveInteger(value: any): boolean
	return typeof(value) == "number"
		and value > 0
		and value == value
		and value < math.huge
		and value == math.floor(value)
		and value <= 2 ^ 53 - 1
end

local function isNearCounter(player: Player): boolean
	for _, counter in CollectionService:GetTagged(Tags.SellCounter) do
		if PlotService:IsNear(player, counter, TradingPost.InteractionRange) then
			return true
		end
	end
	return false
end

local function isNearFishMarket(player: Player): boolean
	local markets = CollectionService:GetTagged(Tags.FishMarket)
	if #markets == 0 then
		markets = CollectionService:GetTagged(Tags.SellCounter)
	end
	for _, market in markets do
		if PlotService:IsNear(player, market, TradingPost.InteractionRange) then
			return true
		end
	end
	return false
end

local function calculateSaleValue(player: Player, items: CropAmounts): (number?, string?)
	local coins = CurrencyService:GetCoins(player)
	if coins == nil then
		return nil, "Your data is still loading."
	end

	local room = Economy.MaxCoins - coins
	local total = 0
	for cropId, amount in pairs(items) do
		local crop = Crops[cropId]
		if crop == nil or not validPositiveInteger(amount) then
			return nil, "This crop sale could not be completed."
		end
		if amount > math.floor(room / crop.SellPrice) then
			return nil, "Your Coins balance is too close to its limit to sell this amount."
		end
		local value = amount * crop.SellPrice
		total += value
		room -= value
	end

	if total <= 0 then
		return nil, "You do not have any crops to sell."
	end
	return total, nil
end

local function calculateFishSaleValue(player: Player, items: CropAmounts): (number?, string?)
	local coins = CurrencyService:GetCoins(player)
	if coins == nil then
		return nil, "Your data is still loading."
	end

	local room = Economy.MaxCoins - coins
	local total = 0
	for fishId, amount in pairs(items) do
		local fish = Fish.Species[fishId]
		if fish == nil or not validPositiveInteger(amount) then
			return nil, "This fish sale could not be completed."
		end
		if amount > math.floor(room / fish.SellPrice) then
			return nil, "Your Coins balance is too close to its limit to sell this amount."
		end
		local value = amount * fish.SellPrice
		total += value
		room -= value
	end

	if total <= 0 then
		return nil, "You do not have any fish to sell."
	end
	return total, nil
end

local function calculateMilkSaleValue(player: Player, amount: number): (number?, string?)
	if not validPositiveInteger(amount) then
		return nil, "You do not have any milk to sell."
	end

	local price = TradingPost.MilkSellPrice
	if not validPositiveInteger(price) then
		warn("[TradingPost] Invalid configured milk sell price")
		return nil, "Milk cannot be sold right now."
	end

	local coins = CurrencyService:GetCoins(player)
	if coins == nil then
		return nil, "Your data is still loading."
	end

	local room = Economy.MaxCoins - coins
	if amount > math.floor(room / price) then
		return nil, "Your Coins balance is too close to its limit to sell this amount."
	end
	return amount * price, nil
end

local function completeSale(player: Player, action: string, items: CropAmounts, total: number)
	if not InventoryService:RemoveMany(player, "Crops", items) then
		respond(player, action, false, "Your crop inventory changed. Please try again.")
		return
	end

	if not CurrencyService:AddCoins(player, total, "Sell") then
		if not InventoryService:AddMany(player, "Crops", items) then
			warn(string.format("[TradingPost] Could not restore crop sale for %d", player.UserId))
		end
		respond(player, action, false, "The sale could not be credited. Your crops were restored if space allowed.")
		return
	end

	print(string.format("[TradingPost] %d sold crops for %d Coins", player.UserId, total))
	respond(player, action, true, string.format("Sale complete: +%d Coins.", total), total)
end

local function completeFishSale(player: Player, items: CropAmounts, total: number)
	if not InventoryService:RemoveMany(player, "Fish", items) then
		respond(player, "SellFish", false, "Your fish inventory changed. Please try again.")
		return
	end

	if not CurrencyService:AddCoins(player, total, "Sell Fish") then
		if not InventoryService:AddMany(player, "Fish", items) then
			warn(string.format("[TradingPost] Could not restore fish sale for %d", player.UserId))
		end
		respond(player, "SellFish", false, "The sale could not be credited. Your fish were restored if space allowed.")
		return
	end

	print(string.format("[TradingPost] %d sold fish for %d Coins", player.UserId, total))
	respond(player, "SellFish", true, string.format("Fish sale complete: +%d Coins.", total), total)
end

local function completeMilkSale(player: Player, amount: number, total: number)
	local items: CropAmounts = { [Dairy.MilkItemId] = amount }
	if not InventoryService:RemoveMany(player, "Materials", items) then
		respond(player, "SellMilk", false, "Your Milk inventory changed. Please try again.")
		return
	end

	if not CurrencyService:AddCoins(player, total, "Sell Milk") then
		if not InventoryService:AddMany(player, "Materials", items) then
			warn(string.format("[TradingPost] Could not restore Milk sale for %d", player.UserId))
		end
		respond(player, "SellMilk", false, "The sale could not be credited. Your Milk was restored if space allowed.")
		return
	end

	print(string.format("[TradingPost] %d sold %d Milk for %d Coins", player.UserId, amount, total))
	respond(player, "SellMilk", true, string.format("Milk sale complete: +%d Coins.", total), total)
end

local function handleSellAll(player: Player)
	if not isNearCounter(player) then
		respond(player, "SellAll", false, "Move closer to the Trading Post to sell crops.")
		return
	end

	local data = DataService:GetData(player)
	if data == nil then
		respond(player, "SellAll", false, "Your data is still loading.")
		return
	end

	local items: CropAmounts = {}
	for cropId, amount in pairs(data.Inventory.Crops) do
		if Crops[cropId] ~= nil and amount > 0 then
			items[cropId] = amount
		elseif amount > 0 then
			warn(string.format("[TradingPost] Ignoring unpriced crop %q for %d", cropId, player.UserId))
		end
	end

	local total, failure = calculateSaleValue(player, items)
	if total == nil then
		respond(player, "SellAll", false, failure or "The sale could not be completed.")
		return
	end
	completeSale(player, "SellAll", items, total)
end

local function handleSellFish(player: Player)
	if not isNearFishMarket(player) then
		respond(player, "SellFish", false, "Move closer to the Fish Market to sell fish.")
		return
	end

	local data = DataService:GetData(player)
	if data == nil then
		respond(player, "SellFish", false, "Your data is still loading.")
		return
	end

	local items: CropAmounts = {}
	for fishId, amount in pairs(data.Inventory.Fish) do
		if Fish.Species[fishId] ~= nil and amount > 0 then
			items[fishId] = amount
		elseif amount > 0 then
			warn(string.format("[TradingPost] Ignoring unpriced fish %q for %d", fishId, player.UserId))
		end
	end

	local total, failure = calculateFishSaleValue(player, items)
	if total == nil then
		respond(player, "SellFish", false, failure or "The fish sale could not be completed.")
		return
	end
	completeFishSale(player, items, total)
end

local function handleSellMilk(player: Player)
	if not isNearCounter(player) then
		respond(player, "SellMilk", false, "Move closer to the Trading Post to sell Milk.")
		return
	end

	local data = DataService:GetData(player)
	if data == nil then
		respond(player, "SellMilk", false, "Your data is still loading.")
		return
	end

	local amount = data.Inventory.Materials[Dairy.MilkItemId] or 0
	local total, failure = calculateMilkSaleValue(player, amount)
	if total == nil then
		respond(player, "SellMilk", false, failure or "The Milk sale could not be completed.")
		return
	end
	completeMilkSale(player, amount, total)
end

local function handleSell(player: Player, cropId: string, amount: number)
	if not isNearCounter(player) then
		respond(player, "Sell", false, "Move closer to the Trading Post to sell crops.")
		return
	end
	if Crops[cropId] == nil then
		respond(player, "Sell", false, "That crop cannot be sold.")
		return
	end
	if not InventoryService:Has(player, "Crops", cropId, amount) then
		respond(player, "Sell", false, "You do not have that many crops.")
		return
	end

	local items: CropAmounts = { [cropId] = amount }
	local total, failure = calculateSaleValue(player, items)
	if total == nil then
		respond(player, "Sell", false, failure or "The sale could not be completed.")
		return
	end
	completeSale(player, "Sell", items, total)
end

local function getUpgradeCost(level: number): number
	return TradingPost.CropCapacityUpgradeBaseCost * TradingPost.CropCapacityUpgradeCostMultiplier ^ level
end

local function handleCapacityUpgrade(player: Player)
	if not isNearCounter(player) then
		respond(player, "Upgrade", false, "Move closer to the Trading Post to upgrade storage.")
		return
	end

	local data = DataService:GetData(player)
	if data == nil then
		respond(player, "Upgrade", false, "Your data is still loading.")
		return
	end

	local level = data.Farm.CropCapacityUpgradeLevel
	if level >= TradingPost.MaxCropCapacityUpgrades then
		respond(player, "Upgrade", false, "Your crop storage is fully upgraded.")
		return
	end

	local cost = getUpgradeCost(level)
	local coins = CurrencyService:GetCoins(player)
	if coins == nil then
		respond(player, "Upgrade", false, "Your data is still loading.")
		return
	elseif coins < cost then
		respond(player, "Upgrade", false, string.format("You need %d Coins for the next storage upgrade.", cost))
		return
	end

	if not CurrencyService:TrySpendCoins(player, cost, "Crop Storage Upgrade") then
		respond(player, "Upgrade", false, "The upgrade could not be purchased.")
		return
	end

	data.Farm.CropCapacityUpgradeLevel = level + 1
	if not InventoryService:IncreaseCropCapacity(player, TradingPost.CropCapacityIncrease) then
		data.Farm.CropCapacityUpgradeLevel = level
		if not CurrencyService:AddCoins(player, cost, "Crop Storage Upgrade Refund") then
			warn(string.format("[TradingPost] Could not refund failed storage upgrade for %d", player.UserId))
		end
		respond(player, "Upgrade", false, "The storage upgrade failed. Your Coins were refunded if possible.")
		return
	end

	local capacity = data.Inventory.Capacity.Crops
	print(string.format("[TradingPost] %d upgraded crop storage to tier %d", player.UserId, data.Farm.CropCapacityUpgradeLevel))
	respond(
		player,
		"Upgrade",
		true,
		string.format("Crop storage upgraded to %d slots.", capacity),
		nil,
		data.Inventory.Capacity.Crops
	)
end

local function addPrompt(target: Instance)
	local part: BasePart? = if target:IsA("BasePart") then target else target:FindFirstChildWhichIsA("BasePart", true)
	local prompt: ProximityPrompt? = nil
	if target:IsA("BasePart") then
		prompt = target:FindFirstChildWhichIsA("ProximityPrompt")
	end
	if prompt == nil then
		prompt = target:FindFirstChildWhichIsA("ProximityPrompt", true)
	end
	if prompt == nil then
		if part == nil then
			warn(string.format("[TradingPost] Market %s has no BasePart", target:GetFullName()))
			return
		end
		prompt = Instance.new("ProximityPrompt")
		prompt.Parent = part
	end
	prompt.Name = "TradingPostPrompt"
	prompt.ActionText = "Trade"
	prompt.ObjectText = "Trading Post"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = TradingPost.InteractionRange
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("TradingPostPrompt", true)
end

function TradingPostService.Init()
	for _, counter in CollectionService:GetTagged(Tags.SellCounter) do
		addPrompt(counter)
	end
	CollectionService:GetInstanceAddedSignal(Tags.SellCounter):Connect(addPrompt)
	for _, market in CollectionService:GetTagged(Tags.FishMarket) do
		addPrompt(market)
	end
	CollectionService:GetInstanceAddedSignal(Tags.FishMarket):Connect(addPrompt)

	Net.OnServerEvent("RequestSellAll", handleSellAll, {
		RateLimit = 5,
		ValidateArguments = function(_player, ...)
			return select("#", ...) == 1 and select(1, ...) == "Crops"
		end,
	})
	Net.OnServerEvent("RequestSellFish", handleSellFish, {
		RateLimit = 5,
		ValidateArguments = function(_player, ...)
			return select("#", ...) == 0
		end,
	})
	Net.OnServerEvent("RequestSellMilk", handleSellMilk, {
		RateLimit = 5,
		ValidateArguments = function(_player, ...)
			return select("#", ...) == 0
		end,
	})
	Net.OnServerEvent("RequestSell", handleSell, {
		RateLimit = 8,
		ValidateArguments = function(_player, ...)
			if select("#", ...) ~= 2 then
				return false
			end
			local cropId, amount = ...
			return typeof(cropId) == "string"
				and #cropId > 0
				and #cropId <= 64
				and validPositiveInteger(amount)
		end,
	})
	Net.OnServerEvent("RequestCropCapacityUpgrade", handleCapacityUpgrade, {
		RateLimit = 3,
		ValidateArguments = function(_player, ...)
			return select("#", ...) == 0
		end,
	})
end

return TradingPostService
