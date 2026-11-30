--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Config"):WaitForChild("Economy"))
local DayCycle = require(Shared:WaitForChild("Config"):WaitForChild("DayCycle"))
local DairyConfig = require(Shared:WaitForChild("Config"):WaitForChild("Dairy"))
local FarmConfig = require(Shared:WaitForChild("Config"):WaitForChild("Farm"))
local InventoryConfig = require(Shared:WaitForChild("Config"):WaitForChild("Inventory"))
local TradingPost = require(Shared:WaitForChild("Config"):WaitForChild("TradingPost"))
local Water = require(Shared:WaitForChild("Config"):WaitForChild("Water"))
local Types = require(Shared:WaitForChild("Types"))
local Migrations = require(Shared:WaitForChild("Migrations"))
local ProfileStore = require(Shared:WaitForChild("Packages"):WaitForChild("ProfileStore"))

type PlayerData = Types.PlayerData
type Profile = ProfileStore.Profile<PlayerData>
type SessionStore = ProfileStore.ProfileStore<PlayerData>
type CapacityCategory = "Crops" | "Fish" | "Ore"

local DATA_STORE_NAME = "KingdomPlayerData_V1"
local DATA_WAIT_TIMEOUT = 15
local DATA_WAIT_INTERVAL = 0.1

local DataTemplate: PlayerData = Types.DataTemplate
local PlayerStore = ProfileStore.New(DATA_STORE_NAME, DataTemplate)
local profiles: { [Player]: Profile } = {}
local loadingPlayers: { [Player]: boolean } = {}
local fallbackWarningIssued = false

local dataLoadedEvent = Instance.new("BindableEvent")
dataLoadedEvent.Name = "DataLoaded"
local dataResetEvent = Instance.new("BindableEvent")
dataResetEvent.Name = "DataReset"

local DataService = {
	DataLoaded = dataLoadedEvent.Event,
	DataReset = dataResetEvent.Event,
}

local function selectStore(player: Player): SessionStore?
	if not RunService:IsStudio() then
		return PlayerStore
	end

	while ProfileStore.DataStoreState == "NotReady" and player.Parent == Players do
		task.wait(DATA_WAIT_INTERVAL)
	end

	if player.Parent ~= Players then
		return nil
	end

	if ProfileStore.DataStoreState ~= "Access" then
		if not fallbackWarningIssued then
			fallbackWarningIssued = true
			warn(string.format(
				"[DataService] STUDIO ONLY: ProfileStore state is %s; using the in-memory mock store. Data will not persist between Studio sessions.",
				ProfileStore.DataStoreState
			))
		end
		return PlayerStore.Mock
	end

	return PlayerStore
end

local function sanitizeCurrency(value: any, defaultValue: number, maximum: number, fieldName: string, userId: number): number
	if typeof(value) ~= "number" or value ~= value or value < 0 or value == math.huge then
		warn(string.format("[DataService] Repaired invalid %s for %d", fieldName, userId))
		return defaultValue
	end

	return math.clamp(math.floor(value), 0, maximum)
end

local function sanitizeCountTable(items: { [string]: number }, label: string, userId: number)
	local maximum = 2 ^ 53 - 1
	for itemId, amount in pairs(items) do
		if typeof(itemId) ~= "string"
			or #itemId == 0
			or #itemId > 64
			or typeof(amount) ~= "number"
			or amount ~= amount
			or amount <= 0
			or amount == math.huge
		then
			warn(string.format("[DataService] Removed invalid %s entry for %d", label, userId))
			items[itemId] = nil
		else
			items[itemId] = math.floor(math.min(amount, maximum))
		end
	end
end

local function countStoredItems(items: { [string]: number }): number
	local total = 0
	local maximum = 2 ^ 53 - 1
	for _, amount in pairs(items) do
		total += math.min(amount, maximum - total)
	end
	return total
end

local function sanitizeProfile(player: Player, data: PlayerData)
	if typeof(data.Purchases) ~= "table" then
		warn(string.format("[DataService] Repaired invalid purchases for %d", player.UserId))
		data.Purchases = { Passes = {}, Receipts = {} }
	else
		if typeof(data.Purchases.Passes) ~= "table" then
			warn(string.format("[DataService] Repaired invalid pass purchases for %d", player.UserId))
			data.Purchases.Passes = {}
		end
		if typeof(data.Purchases.Receipts) ~= "table" then
			warn(string.format("[DataService] Repaired invalid purchase receipts for %d", player.UserId))
			data.Purchases.Receipts = {}
		end
	end

	local xp = data.XP
	if typeof(xp) ~= "number" or xp ~= xp or xp < 0 or xp == math.huge then
		warn(string.format("[DataService] Repaired invalid XP for %d", player.UserId))
		data.XP = 0
	else
		data.XP = math.floor(math.min(xp, 2 ^ 53 - 1))
	end

	sanitizeCountTable(data.Inventory.Crops, "crop inventory", player.UserId)
	sanitizeCountTable(data.Inventory.Seeds, "seed inventory", player.UserId)
	sanitizeCountTable(data.Inventory.Fish, "fish inventory", player.UserId)
	sanitizeCountTable(data.Inventory.Ore, "ore inventory", player.UserId)
	sanitizeCountTable(data.Inventory.Materials, "material inventory", player.UserId)
	if typeof(data.Fishing.Collection) ~= "table" then
		warn(string.format("[DataService] Repaired invalid fishing collection for %d", player.UserId))
		data.Fishing.Collection = {}
	else
		for fishId, discovered in pairs(data.Fishing.Collection) do
			local validFishId = typeof(fishId) == "string" and #fishId > 0 and #fishId <= 64
			local validDiscovery = discovered == true
				or (typeof(discovered) == "number"
					and discovered == discovered
					and discovered > 0
					and discovered < math.huge)
			if not validFishId or not validDiscovery then
				warn(string.format("[DataService] Removed invalid fishing collection entry for %d", player.UserId))
				data.Fishing.Collection[fishId] = nil
			else
				data.Fishing.Collection[fishId] = true
			end
		end
	end
	if typeof(data.Fishing.Tub) ~= "table" then
		warn(string.format("[DataService] Repaired invalid fishing tub for %d", player.UserId))
		data.Fishing.Tub = {}
	end
	sanitizeCountTable(data.Fishing.Tub, "fishing tub", player.UserId)

	if typeof(data.Dairy) ~= "table" then
		warn(string.format("[DataService] Repaired invalid dairy data for %d", player.UserId))
		data.Dairy = {
			LastMilkedDay = {},
			OwnedCowCount = 0,
		}
	elseif typeof(data.Dairy.LastMilkedDay) ~= "table" then
		warn(string.format("[DataService] Repaired invalid dairy collection for %d", player.UserId))
		data.Dairy.LastMilkedDay = {}
	end
	if typeof(data.Dairy.LastMilkedDay) == "table" then
		local currentDayId = math.floor(os.time() / DayCycle.DayLengthSeconds)
		for cowId, dayId in pairs(data.Dairy.LastMilkedDay) do
			local validCowId = typeof(cowId) == "string" and #cowId > 0 and #cowId <= 64
			local validDayId = typeof(dayId) == "number"
				and dayId == dayId
				and dayId >= 0
				and dayId < math.huge
				and dayId == math.floor(dayId)
				and dayId <= currentDayId
			if not validCowId or not validDayId then
				warn(string.format("[DataService] Removed invalid dairy collection for %d", player.UserId))
				data.Dairy.LastMilkedDay[cowId] = nil
			end
		end
	end
	local ownedCowCount = data.Dairy.OwnedCowCount
	if typeof(ownedCowCount) ~= "number"
		or ownedCowCount ~= ownedCowCount
		or ownedCowCount == math.huge
	then
		warn(string.format("[DataService] Repaired invalid owned cow count for %d", player.UserId))
		ownedCowCount = 0
	end
	data.Dairy.OwnedCowCount = math.clamp(
		math.floor(ownedCowCount),
		0,
		DairyConfig.MaxPurchasedCowsPerPlayer
	)

	local upgradeLevel = data.Farm.CropCapacityUpgradeLevel
	if typeof(upgradeLevel) ~= "number" or upgradeLevel ~= upgradeLevel or upgradeLevel == math.huge then
		warn(string.format("[DataService] Repaired invalid crop capacity upgrade for %d", player.UserId))
		upgradeLevel = 0
	end
	data.Farm.CropCapacityUpgradeLevel = math.clamp(
		math.floor(upgradeLevel),
		0,
		TradingPost.MaxCropCapacityUpgrades
	)

	if typeof(data.Inventory.Capacity) ~= "table" then
		warn(string.format("[DataService] Repaired invalid inventory capacity for %d", player.UserId))
		data.Inventory.Capacity = table.clone(InventoryConfig.Capacity)
	end
	local capacity = data.Inventory.Capacity
	local categories: { CapacityCategory } = { "Crops", "Fish", "Ore" }
	for _, category in ipairs(categories) do
		local baseline = InventoryConfig.Capacity[category]
		local stored = capacity[category]
		if typeof(stored) ~= "number" or stored ~= stored or stored < 0 or stored == math.huge then
			warn(string.format("[DataService] Repaired invalid %s capacity for %d", category, player.UserId))
			stored = baseline
		end
		capacity[category] = math.max(baseline, math.floor(stored))
	end
	local cropCapacityFromUpgrades = InventoryConfig.Capacity.Crops
		+ data.Farm.CropCapacityUpgradeLevel * TradingPost.CropCapacityIncrease
	capacity.Crops = math.max(
		capacity.Crops,
		cropCapacityFromUpgrades,
		countStoredItems(data.Inventory.Crops)
	)
	capacity.Fish = math.max(capacity.Fish, countStoredItems(data.Inventory.Fish))
	capacity.Ore = math.max(capacity.Ore, countStoredItems(data.Inventory.Ore))

	local plotsOwned = data.Farm.PlotsOwned
	if typeof(plotsOwned) ~= "number" or plotsOwned ~= plotsOwned then
		warn(string.format("[DataService] Repaired invalid plot capacity for %d", player.UserId))
		plotsOwned = FarmConfig.StartingPlots
	end
	data.Farm.PlotsOwned = math.clamp(math.floor(plotsOwned), FarmConfig.StartingPlots, FarmConfig.MaxPlotCount)

	if typeof(data.Tools) ~= "table" then
		warn(string.format("[DataService] Repaired invalid tools for %d", player.UserId))
		data.Tools = {
			Pickaxe = 1,
			Rod = 1,
			Bicycle = 1,
			PlotHoe = 1,
		}
	elseif typeof(data.Tools.PlotHoe) ~= "number"
		or data.Tools.PlotHoe ~= data.Tools.PlotHoe
		or data.Tools.PlotHoe == math.huge
	then
		warn(string.format("[DataService] Repaired invalid Plot Hoe count for %d", player.UserId))
		data.Tools.PlotHoe = 1
	else
		data.Tools.PlotHoe = math.max(1, math.floor(data.Tools.PlotHoe))
	end

	local tankUnits = data.Farm.WaterTank.Units
	if typeof(tankUnits) ~= "number" or tankUnits ~= tankUnits or tankUnits == math.huge then
		warn(string.format("[DataService] Repaired invalid water tank for %d", player.UserId))
		tankUnits = 0
	end
	data.Farm.WaterTank.Units = math.clamp(math.floor(tankUnits), 0, Water.TankCapacity)

	if typeof(data.Stats.CropsHarvested) ~= "number"
		or data.Stats.CropsHarvested ~= data.Stats.CropsHarvested
		or data.Stats.CropsHarvested < 0
		or data.Stats.CropsHarvested == math.huge
	then
		data.Stats.CropsHarvested = 0
	else
		data.Stats.CropsHarvested = math.floor(data.Stats.CropsHarvested)
	end
end

local function loadProfile(player: Player)
	local profile: Profile? = nil
	local succeeded, errorMessage = pcall(function()
		local store = selectStore(player)
		if store == nil then
			return
		end

		profile = store:StartSessionAsync("Player_" .. tostring(player.UserId), {})
		if profile == nil then
			if player.Parent == Players then
				warn(string.format("[DataService] Could not start profile session for %d", player.UserId))
				player:Kick("Your data could not be loaded. Please rejoin.")
			end
			return
		end

		if player.Parent ~= Players then
			profile:EndSession()
			profile = nil
			return
		end

		profile:Reconcile()
		profile:AddUserId(player.UserId)

		local data = profile.Data
		if typeof(data.Version) ~= "number" or data.Version > DataTemplate.Version then
			warn(string.format("[DataService] Unsupported profile version %s for %d", tostring(data.Version), player.UserId))
			profile:EndSession()
			profile = nil
			if player.Parent == Players then
				player:Kick("Your data needs an update. Please rejoin later.")
			end
			return
		end

		while data.Version < DataTemplate.Version do
			local migration = Migrations[data.Version + 1]
			if migration == nil then
				error(string.format("Missing migration from profile version %d", data.Version))
			end
			data = migration(data)
		end

		local now = os.time()
		data.Coins = sanitizeCurrency(data.Coins, Economy.StartingCoins, Economy.MaxCoins, "Coins", player.UserId)
		data.Diamonds = sanitizeCurrency(data.Diamonds, Economy.StartingDiamonds, Economy.MaxDiamonds, "Diamonds", player.UserId)
		sanitizeProfile(player, data)

		if typeof(data.CreatedAt) ~= "number"
			or data.CreatedAt ~= data.CreatedAt
			or data.CreatedAt <= 0
			or data.CreatedAt > now + 60
		then
			data.CreatedAt = now
		else
			data.CreatedAt = math.floor(data.CreatedAt)
		end
		data.LastLogin = now

		profiles[player] = profile
		profile.OnSessionEnd:Connect(function()
			if profiles[player] == profile then
				profiles[player] = nil
			end
			if player.Parent == Players then
				player:Kick("Your data session ended. Please rejoin.")
			end
		end)

		if not profile:IsActive() then
			profiles[player] = nil
			if player.Parent == Players then
				player:Kick("Your data session ended. Please rejoin.")
			end
			return
		end

		dataLoadedEvent:Fire(player)
	end)

	if not succeeded then
		if profile ~= nil then
			if profiles[player] == profile then
				profiles[player] = nil
			end
			if profile:IsActive() then
				profile:EndSession()
			end
		end
		warn(string.format("[DataService] Profile load failed for %d: %s", player.UserId, tostring(errorMessage)))
		if player.Parent == Players then
			player:Kick("Your data could not be loaded. Please rejoin.")
		end
	end
end

local function beginLoad(player: Player)
	if loadingPlayers[player] or profiles[player] ~= nil then
		return
	end

	loadingPlayers[player] = true
	task.spawn(function()
		local succeeded, errorMessage = pcall(loadProfile, player)
		loadingPlayers[player] = nil

		if not succeeded then
			warn(string.format("[DataService] Unexpected load error for %d: %s", player.UserId, tostring(errorMessage)))
			if player.Parent == Players then
				player:Kick("Your data could not be loaded. Please rejoin.")
			end
		end
	end)
end

function DataService.Init()
end

function DataService.Start()
	Players.PlayerAdded:Connect(beginLoad)
	Players.PlayerRemoving:Connect(function(player)
		loadingPlayers[player] = nil
		local profile = profiles[player]
		profiles[player] = nil

		if profile ~= nil and profile:IsActive() then
			profile:EndSession()
		end
	end)

	for _, player in ipairs(Players:GetPlayers()) do
		beginLoad(player)
	end
end

function DataService:GetData(player: Player): PlayerData?
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		return nil
	end
	return profile.Data
end

function DataService:WaitForData(player: Player): PlayerData?
	local deadline = os.clock() + DATA_WAIT_TIMEOUT

	while player.Parent == Players and profiles[player] == nil and os.clock() < deadline do
		task.wait(DATA_WAIT_INTERVAL)
	end

	return self:GetData(player)
end

function DataService:IsLoaded(player: Player): boolean
	return self:GetData(player) ~= nil
end

function DataService:Save(player: Player): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		warn(string.format("[DataService] Cannot save unloaded profile for %d", player.UserId))
		return false
	end

	local succeeded, errorMessage = pcall(function()
		profile:Save()
	end)
	if not succeeded then
		warn(string.format("[DataService] Could not queue save for %d: %s", player.UserId, tostring(errorMessage)))
		return false
	end
	return true
end

function DataService:ResetData(player: Player): boolean
	local profile = profiles[player]
	if profile == nil or not profile:IsActive() then
		warn(string.format("[DataService] Cannot reset unloaded profile for %d", player.UserId))
		return false
	end

	local now = os.time()
	local function cloneTable(source: { [any]: any }): { [any]: any }
		local copy = {}
		for key, value in pairs(source) do
			copy[key] = if type(value) == "table" then cloneTable(value) else value
		end
		return copy
	end

	local resetData = cloneTable(DataTemplate) :: PlayerData
	resetData.CreatedAt = now
	resetData.LastLogin = now
	profile.Data = resetData
	dataResetEvent:Fire(player)
	return true
end

return DataService
