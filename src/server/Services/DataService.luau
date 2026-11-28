--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Config"):WaitForChild("Economy"))
local FarmConfig = require(Shared:WaitForChild("Config"):WaitForChild("Farm"))
local Water = require(Shared:WaitForChild("Config"):WaitForChild("Water"))
local Types = require(Shared:WaitForChild("Types"))
local Migrations = require(Shared:WaitForChild("Migrations"))
local ProfileStore = require(Shared:WaitForChild("Packages"):WaitForChild("ProfileStore"))

type PlayerData = Types.PlayerData
type Profile = ProfileStore.Profile<PlayerData>
type SessionStore = ProfileStore.ProfileStore<PlayerData>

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
			items[itemId] = math.floor(amount)
		end
	end
end

local function sanitizeProfile(player: Player, data: PlayerData)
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

	local plotsOwned = data.Farm.PlotsOwned
	if typeof(plotsOwned) ~= "number" or plotsOwned ~= plotsOwned then
		warn(string.format("[DataService] Repaired invalid plot capacity for %d", player.UserId))
		plotsOwned = FarmConfig.StartingPlots
	end
	data.Farm.PlotsOwned = math.clamp(math.floor(plotsOwned), FarmConfig.StartingPlots, FarmConfig.MaxPlotCount)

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
