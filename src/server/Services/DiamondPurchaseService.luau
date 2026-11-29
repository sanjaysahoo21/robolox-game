--!strict

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Config"):WaitForChild("Economy"))
local Products = require(Shared:WaitForChild("Config"):WaitForChild("Products"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))

type DiamondPack = Products.DiamondPack
type ReceiptInfo = {
	PlayerId: number,
	ProductId: number,
	PurchaseId: string,
}

local DiamondPurchaseService = {}
local productById: { [number]: DiamondPack } = {}
local warnedAtCapacity: { [string]: boolean } = {}

local function buildProductMap()
	table.clear(productById)
	for _, pack in ipairs(Products.DiamondPacks) do
		if pack.ProductId > 0 then
			assert(pack.ProductId == math.floor(pack.ProductId), "Diamond product IDs must be integers")
			assert(pack.Diamonds > 0 and pack.Diamonds == math.floor(pack.Diamonds), "Diamond pack amounts must be positive integers")
			assert(productById[pack.ProductId] == nil, "Diamond product IDs must be unique")
			productById[pack.ProductId] = pack
		end
	end
end

local function processReceipt(receiptInfo: ReceiptInfo): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
	if player == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local data = DataService:GetData(player)
	if data == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local purchaseId = receiptInfo.PurchaseId
	if typeof(purchaseId) ~= "string" or purchaseId == "" then
		warn(string.format("[DiamondPurchase] Rejected receipt with invalid purchase ID for %d", player.UserId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if data.Purchases.Receipts[purchaseId] then
		if not DataService:Save(player) then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end

	local pack = productById[receiptInfo.ProductId]
	if pack == nil then
		warn(string.format(
			"[DiamondPurchase] No configured Diamond pack for product %d (purchase %s)",
			receiptInfo.ProductId,
			purchaseId
		))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	local currentDiamonds = CurrencyService:GetDiamonds(player)
	if currentDiamonds == nil then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	if currentDiamonds + pack.Diamonds > Economy.MaxDiamonds then
		if not warnedAtCapacity[purchaseId] then
			warn(string.format("[DiamondPurchase] Purchase %s is waiting for Diamond balance capacity", purchaseId))
			warnedAtCapacity[purchaseId] = true
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	if not CurrencyService:AddDiamonds(player, pack.Diamonds, "Robux developer product " .. pack.Name) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.Purchases.Receipts[purchaseId] = true
	if not DataService:Save(player) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end

	warnedAtCapacity[purchaseId] = nil
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function DiamondPurchaseService.Init()
	buildProductMap()
	MarketplaceService.ProcessReceipt = processReceipt
end

return DiamondPurchaseService
