--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataService = require(script.Parent:WaitForChild("DataService"))
local SharedNet = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local Net = require(script.Parent.Parent:WaitForChild("Net"))

local inventorySyncRemote = SharedNet.GetRemoteEvent("InventorySync")

type Category = "Crops" | "Seeds" | "Fish" | "Ore" | "Materials"
type Inventory = {
	Crops: { [string]: number },
	Seeds: { [string]: number },
	Fish: { [string]: number },
	Ore: { [string]: number },
	Materials: { [string]: number },
	Capacity: {
		Crops: number,
		Fish: number,
		Ore: number,
	},
}

local inventoryChangedEvent = Instance.new("BindableEvent")
inventoryChangedEvent.Name = "InventoryChanged"

local InventoryService = {
	InventoryChanged = inventoryChangedEvent.Event,
}

local function syncPlayer(player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end

	inventorySyncRemote:FireClient(player, {
		Crops = table.clone(data.Inventory.Crops),
		Seeds = table.clone(data.Inventory.Seeds),
		Fish = table.clone(data.Inventory.Fish),
		Ore = table.clone(data.Inventory.Ore),
		Materials = table.clone(data.Inventory.Materials),
		FishingCollection = table.clone(data.Fishing.Collection),
		Capacity = table.clone(data.Inventory.Capacity),
		CropCapacityUpgradeLevel = data.Farm.CropCapacityUpgradeLevel,
		Tools = {
			Pickaxe = data.Tools.Pickaxe,
			Rod = data.Tools.Rod,
			Bicycle = data.Tools.Bicycle,
			PlotHoe = data.Tools.PlotHoe,
		},
	})
end

function InventoryService:SyncPlayer(player: Player)
	syncPlayer(player)
end

function InventoryService.Init()
	DataService.DataLoaded:Connect(syncPlayer)
	DataService.DataReset:Connect(syncPlayer)
	InventoryService.InventoryChanged:Connect(function(player: Player)
		syncPlayer(player)
	end)

	Net.OnServerEvent("RequestInventorySync", function(player)
		syncPlayer(player)
	end, {
		ValidateArguments = function(_player, ...)
			return select("#", ...) == 0
		end,
	})
end

local function getInventory(player: Player): Inventory?
	local data = DataService:GetData(player)
	if data == nil then
		return nil
	end
	return data.Inventory
end

local function isCategory(value: string): boolean
	return value == "Crops"
		or value == "Seeds"
		or value == "Fish"
		or value == "Ore"
		or value == "Materials"
end

local function countItems(items: { [string]: number }): number
	local total = 0
	for _, amount in pairs(items) do
		if typeof(amount) == "number" and amount > 0 then
			total += math.floor(amount)
		end
	end
	return total
end

local function validAmount(amount: number): boolean
	return typeof(amount) == "number"
		and amount > 0
		and amount == amount
		and amount < math.huge
		and amount == math.floor(amount)
end

function InventoryService:GetFreeSpace(player: Player, category: Category): number
	local inventory = getInventory(player)
	if inventory == nil then
		return 0
	end
	if not isCategory(category) then
		warn(string.format("[Inventory] Invalid category %s for %d", tostring(category), player.UserId))
		return 0
	end

	local capacity: number? = nil
	if category == "Crops" then
		capacity = inventory.Capacity.Crops
	elseif category == "Fish" then
		capacity = inventory.Capacity.Fish
	elseif category == "Ore" then
		capacity = inventory.Capacity.Ore
	end
	if capacity == nil then
		return math.huge
	end

	return math.max(0, capacity - countItems(inventory[category]))
end

function InventoryService:Has(player: Player, category: Category, itemId: string, amount: number): boolean
	local inventory = getInventory(player)
	if inventory == nil or not isCategory(category) then
		return false
	end
	if typeof(itemId) ~= "string" or #itemId == 0 or not validAmount(amount) then
		return false
	end
	return (inventory[category][itemId] or 0) >= amount
end

function InventoryService:Add(player: Player, category: Category, itemId: string, amount: number): boolean
	local inventory = getInventory(player)
	if inventory == nil then
		warn(string.format("[Inventory] Rejected add for unloaded player %d", player.UserId))
		return false
	end
	if not isCategory(category) or typeof(itemId) ~= "string" or #itemId == 0 or #itemId > 64 or not validAmount(amount) then
		warn(string.format("[Inventory] Rejected invalid add for %d", player.UserId))
		return false
	end

	local freeSpace = self:GetFreeSpace(player, category)
	if freeSpace < amount then
		return false
	end

	local items = inventory[category]
	local newCount = (items[itemId] or 0) + amount
	items[itemId] = newCount
	inventoryChangedEvent:Fire(player, category, itemId, newCount)
	return true
end

function InventoryService:Remove(player: Player, category: Category, itemId: string, amount: number): boolean
	local inventory = getInventory(player)
	if inventory == nil then
		warn(string.format("[Inventory] Rejected remove for unloaded player %d", player.UserId))
		return false
	end
	if not isCategory(category) or typeof(itemId) ~= "string" or #itemId == 0 or #itemId > 64 or not validAmount(amount) then
		warn(string.format("[Inventory] Rejected invalid remove for %d", player.UserId))
		return false
	end

	local items = inventory[category]
	local currentCount = items[itemId] or 0
	if currentCount < amount then
		return false
	end

	local newCount = currentCount - amount
	if newCount == 0 then
		items[itemId] = nil
	else
		items[itemId] = newCount
	end
	inventoryChangedEvent:Fire(player, category, itemId, newCount)
	return true
end

local function validateBatch(items: { [string]: number }): boolean
	if typeof(items) ~= "table" then
		return false
	end
	local foundItem = false
	for itemId, amount in pairs(items) do
		if typeof(itemId) ~= "string" or #itemId == 0 or #itemId > 64 or not validAmount(amount) then
			return false
		end
		foundItem = true
	end
	return foundItem
end

function InventoryService:AddMany(player: Player, category: Category, amounts: { [string]: number }): boolean
	local inventory = getInventory(player)
	if inventory == nil or not isCategory(category) or not validateBatch(amounts) then
		return false
	end

	local totalAmount = 0
	for _, amount in pairs(amounts) do
		if amount > 2 ^ 53 - 1 - totalAmount then
			return false
		end
		totalAmount += amount
	end
	if self:GetFreeSpace(player, category) < totalAmount then
		return false
	end

	local items = inventory[category]
	for itemId, amount in pairs(amounts) do
		items[itemId] = (items[itemId] or 0) + amount
	end
	inventoryChangedEvent:Fire(player, category)
	return true
end

function InventoryService:RemoveMany(player: Player, category: Category, amounts: { [string]: number }): boolean
	local inventory = getInventory(player)
	if inventory == nil or not isCategory(category) or not validateBatch(amounts) then
		return false
	end

	local items = inventory[category]
	for itemId, amount in pairs(amounts) do
		if (items[itemId] or 0) < amount then
			return false
		end
	end

	for itemId, amount in pairs(amounts) do
		local newCount = (items[itemId] or 0) - amount
		items[itemId] = if newCount == 0 then nil else newCount
	end
	inventoryChangedEvent:Fire(player, category)
	return true
end

function InventoryService:IncreaseCropCapacity(player: Player, amount: number): boolean
	local inventory = getInventory(player)
	if inventory == nil or not validAmount(amount) then
		return false
	end
	if inventory.Capacity.Crops > 2 ^ 53 - 1 - amount then
		return false
	end
	inventory.Capacity.Crops += amount
	inventoryChangedEvent:Fire(player, "Crops")
	return true
end

return InventoryService
