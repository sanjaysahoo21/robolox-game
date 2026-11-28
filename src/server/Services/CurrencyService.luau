--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Config"):WaitForChild("Economy"))
local DataService = require(script.Parent:WaitForChild("DataService"))

type CurrencyName = "Coins" | "Diamonds"

local currencyChangedEvent = Instance.new("BindableEvent")
currencyChangedEvent.Name = "CurrencyChanged"

local CurrencyService = {
	CurrencyChanged = currencyChangedEvent.Event,
}

local function getValue(player: Player, currencyName: CurrencyName): number?
	local data = DataService:GetData(player)
	if data == nil then
		return nil
	end

	if currencyName == "Coins" then
		return data.Coins
	end
	return data.Diamonds
end

local function validAmount(amount: number, reason: string, player: Player): boolean
	if typeof(reason) ~= "string" or #reason == 0 or #reason > 80 then
		warn(string.format("[Currency] Rejected invalid reason for %d", player.UserId))
		return false
	end

	if typeof(amount) ~= "number"
		or amount <= 0
		or amount ~= amount
		or amount == math.huge
		or amount ~= math.floor(amount)
	then
		warn(string.format("[Currency] Rejected invalid amount for %d (%s)", player.UserId, reason))
		return false
	end

	return true
end

local function setValue(player: Player, currencyName: CurrencyName, value: number)
	local data = DataService:GetData(player)
	if data == nil then
		return false
	end

	if currencyName == "Coins" then
		data.Coins = value
	else
		data.Diamonds = value
	end

	player:SetAttribute(currencyName, value)
	currencyChangedEvent:Fire(player, currencyName, value)
	return true
end

local function changeCurrency(player: Player, currencyName: CurrencyName, amount: number, reason: string, spend: boolean): boolean
	if not validAmount(amount, reason, player) then
		return false
	end

	local currentValue = getValue(player, currencyName)
	if currentValue == nil then
		warn(string.format("[Currency] Rejected %s change for unloaded player %d (%s)", currencyName, player.UserId, reason))
		return false
	end

	local maximum = if currencyName == "Coins" then Economy.MaxCoins else Economy.MaxDiamonds
	local nextValue: number
	if spend then
		if currentValue < amount then
			warn(string.format("[Currency] %d cannot spend %s %s (%s)", player.UserId, tostring(amount), currencyName, reason))
			return false
		end
		nextValue = currentValue - amount
	else
		nextValue = math.min(maximum, currentValue + amount)
	end

	local difference = nextValue - currentValue
	if difference == 0 then
		warn(string.format("[Currency] %d is already at the %s limit (%s)", player.UserId, currencyName, reason))
		return false
	end

	if not setValue(player, currencyName, nextValue) then
		warn(string.format("[Currency] Failed to update %s for %d (%s)", currencyName, player.UserId, reason))
		return false
	end

	local sign = if difference > 0 then "+" else ""
	print(string.format("[Currency] %d %s%s %s (%s)", player.UserId, sign, tostring(difference), currencyName, reason))
	return true
end

function CurrencyService.Init()
	DataService.DataLoaded:Connect(function(player: Player)
		CurrencyService:SyncAttributes(player)
	end)
end

function CurrencyService.Start()
	for _, player in ipairs(Players:GetPlayers()) do
		if DataService:IsLoaded(player) then
			CurrencyService:SyncAttributes(player)
		end
	end
end

function CurrencyService:GetCoins(player: Player): number?
	return getValue(player, "Coins")
end

function CurrencyService:GetDiamonds(player: Player): number?
	return getValue(player, "Diamonds")
end

function CurrencyService:AddCoins(player: Player, amount: number, reason: string): boolean
	return changeCurrency(player, "Coins", amount, reason, false)
end

function CurrencyService:AddDiamonds(player: Player, amount: number, reason: string): boolean
	return changeCurrency(player, "Diamonds", amount, reason, false)
end

function CurrencyService:TrySpendCoins(player: Player, amount: number, reason: string): boolean
	return changeCurrency(player, "Coins", amount, reason, true)
end

function CurrencyService:TrySpendDiamonds(player: Player, amount: number, reason: string): boolean
	return changeCurrency(player, "Diamonds", amount, reason, true)
end

function CurrencyService:SyncAttributes(player: Player): boolean
	local data = DataService:GetData(player)
	if data == nil then
		warn(string.format("[Currency] Cannot sync unloaded player %d", player.UserId))
		return false
	end

	player:SetAttribute("Coins", data.Coins)
	player:SetAttribute("Diamonds", data.Diamonds)
	return true
end

return CurrencyService
