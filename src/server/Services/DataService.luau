--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Config"):WaitForChild("Economy"))
local Types = require(Shared:WaitForChild("Types"))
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

local DataService = {
	DataLoaded = dataLoadedEvent.Event,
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
		if data.Version ~= DataTemplate.Version then
			warn(string.format("[DataService] Unsupported profile version %s for %d", tostring(data.Version), player.UserId))
			profile:EndSession()
			profile = nil
			if player.Parent == Players then
				player:Kick("Your data needs an update. Please rejoin later.")
			end
			return
		end

		local now = os.time()
		data.Coins = sanitizeCurrency(data.Coins, Economy.StartingCoins, Economy.MaxCoins, "Coins", player.UserId)
		data.Diamonds = sanitizeCurrency(data.Diamonds, Economy.StartingDiamonds, Economy.MaxDiamonds, "Diamonds", player.UserId)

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
	local data = profile.Data
	data.Version = DataTemplate.Version
	data.Coins = DataTemplate.Coins
	data.Diamonds = DataTemplate.Diamonds
	data.CreatedAt = now
	data.LastLogin = now
	return true
end

return DataService
