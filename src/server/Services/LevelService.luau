--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Levels = require(Shared:WaitForChild("Config"):WaitForChild("Levels"))
local DataService = require(script.Parent:WaitForChild("DataService"))

local LevelService = {}

local function getLevelForXP(xp: number): number
	return math.floor((1 + math.sqrt(1 + 8 * xp / Levels.XPPerLevel)) / 2)
end

local function syncAttributes(player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	data.Level = getLevelForXP(data.XP)
	player:SetAttribute("XP", data.XP)
	player:SetAttribute("Level", data.Level)
end

function LevelService.Init()
	DataService.DataLoaded:Connect(syncAttributes)
	DataService.DataReset:Connect(syncAttributes)
end

function LevelService.Start()
	for _, player in ipairs(Players:GetPlayers()) do
		syncAttributes(player)
	end
end

function LevelService:GetLevel(player: Player): number?
	local data = DataService:GetData(player)
	return if data then data.Level else nil
end

function LevelService:AddXP(player: Player, amount: number, reason: string): boolean
	local data = DataService:GetData(player)
	if data == nil then
		warn(string.format("[Level] Rejected XP for unloaded player %d", player.UserId))
		return false
	end
	if typeof(amount) ~= "number"
		or amount <= 0
		or amount ~= amount
		or amount == math.huge
		or amount ~= math.floor(amount)
		or typeof(reason) ~= "string"
		or #reason == 0
		or #reason > 80
	then
		warn(string.format("[Level] Rejected invalid XP for %d", player.UserId))
		return false
	end

	data.XP += amount
	data.Level = getLevelForXP(data.XP)
	syncAttributes(player)
	print(string.format("[Level] %d +%d XP (%s), level %d", player.UserId, amount, reason, data.Level))
	return true
end

function LevelService:IsCropUnlocked(player: Player, cropId: string): boolean
	local level = self:GetLevel(player)
	local requiredLevel = Levels.CropUnlocks[cropId]
	return level ~= nil and requiredLevel ~= nil and level >= requiredLevel
end

return LevelService
