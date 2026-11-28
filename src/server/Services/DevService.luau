--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextChatService = game:GetService("TextChatService")

local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))
local DataService = require(script.Parent:WaitForChild("DataService"))

type CommandHandler = (player: Player, fullText: string) -> ()

local DevService = {}

local function getPlayer(textSource: TextSource): Player?
	return Players:GetPlayerByUserId(textSource.UserId)
end

local function registerCommand(name: string, alias: string, handler: CommandHandler)
	local existing = TextChatService:FindFirstChild(name)
	local command: TextChatCommand

	if existing ~= nil then
		if not existing:IsA("TextChatCommand") then
			warn(string.format("[DevService] Cannot create %s; a different instance already uses that name", alias))
			return
		end
		command = existing
	else
		command = Instance.new("TextChatCommand")
		command.Name = name
		command.PrimaryAlias = alias
		command.Parent = TextChatService
	end

	command.Triggered:Connect(function(textSource: TextSource, fullText: string)
		if not RunService:IsStudio() then
			return
		end

		local player = getPlayer(textSource)
		if player ~= nil then
			handler(player, fullText)
		end
	end)
end

local function parseAmount(fullText: string, command: string): number?
	local argument = string.match(fullText, "^%S+%s+([^%s]+)%s*$")
	local amount = if argument then tonumber(argument) else nil
	if amount == nil then
		warn(string.format("[DevService] Usage: %s <positive integer>", command))
	end
	return amount
end

function DevService.Init()
	if not RunService:IsStudio() then
		return
	end

	if TextChatService.ChatVersion ~= Enum.ChatVersion.TextChatService then
		warn("[DevService] Studio commands require TextChatService")
		return
	end

	registerCommand("KingdomDevCoins", "/coins", function(player, fullText)
		local amount = parseAmount(fullText, "/coins")
		if amount ~= nil then
			CurrencyService:AddCoins(player, amount, "Studio /coins")
		end
	end)

	registerCommand("KingdomDevDiamonds", "/diamonds", function(player, fullText)
		local amount = parseAmount(fullText, "/diamonds")
		if amount ~= nil then
			CurrencyService:AddDiamonds(player, amount, "Studio /diamonds")
		end
	end)

	registerCommand("KingdomDevSpend", "/spend", function(player, fullText)
		local amount = parseAmount(fullText, "/spend")
		if amount ~= nil then
			CurrencyService:TrySpendCoins(player, amount, "Studio /spend")
		end
	end)

	registerCommand("KingdomDevReset", "/reset", function(player, fullText)
		if string.match(fullText, "^%S+%s*$") == nil then
			warn("[DevService] Usage: /reset")
			return
		end

		if DataService:ResetData(player) then
			CurrencyService:SyncAttributes(player)
			print(string.format("[DevService] Reset data for %d", player.UserId))
		end
	end)
end

return DevService
