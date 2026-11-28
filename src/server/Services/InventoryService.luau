--!strict

local DataService = require(script.Parent:WaitForChild("DataService"))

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

function InventoryService.Init()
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

return InventoryService
