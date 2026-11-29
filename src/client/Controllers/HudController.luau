--!strict

local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Economy = require(Shared:WaitForChild("Config"):WaitForChild("Economy"))
local Products = require(Shared:WaitForChild("Config"):WaitForChild("Products"))
local Format = require(Shared:WaitForChild("Format"))
local IconFactory = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("IconFactory"))
local player = Players.LocalPlayer

local HudController = {}

type DiamondOffer = {
	Pack: Products.DiamondPack,
	Button: TextButton,
	Label: TextLabel,
}

local diamondOffers: { DiamondOffer } = {}

local function addTextConstraint(label: TextLabel, minimum: number, maximum: number)
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minimum
	constraint.MaxTextSize = maximum
	constraint.Parent = label
end

local function createCard(parent: Frame, name: string, title: string, iconKind: string, color: Color3): TextLabel
	local card = Instance.new("Frame")
	card.Name = name
	card.Size = UDim2.new(0.5, -4, 1, 0)
	card.BackgroundColor3 = color
	card.BorderSizePixel = 0
	card.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 15)
	corner.Parent = card

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.16), color)
	gradient.Rotation = 90
	gradient.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.new(1, 1, 1)
	stroke.Transparency = 0.7
	stroke.Thickness = 1
	stroke.Parent = card

	local icon = IconFactory.Create(card, iconKind, 28)
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 7, 0.5, 0)

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Position = UDim2.new(0, 42, 0, 6)
	titleLabel.Size = UDim2.new(1, -47, 0, 15)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.Text = title
	titleLabel.TextColor3 = Color3.fromRGB(237, 247, 255)
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextScaled = true
	titleLabel.Parent = card
	addTextConstraint(titleLabel, 9, 11)

	local valueLabel = Instance.new("TextLabel")
	valueLabel.Name = "Value"
	valueLabel.Position = UDim2.new(0, 42, 0, 22)
	valueLabel.Size = UDim2.new(1, -47, 0, 26)
	valueLabel.BackgroundTransparency = 1
	valueLabel.Font = Enum.Font.GothamBold
	valueLabel.Text = "0"
	valueLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	valueLabel.TextXAlignment = Enum.TextXAlignment.Left
	valueLabel.TextScaled = true
	valueLabel.Parent = card
	addTextConstraint(valueLabel, 13, 19)

	return valueLabel
end

local function refreshDiamondOffers()
	local balance = player:GetAttribute("Diamonds")
	local currentDiamonds = if typeof(balance) == "number" then balance else 0
	for _, offer in ipairs(diamondOffers) do
		local configured = offer.Pack.ProductId > 0
		local canFit = currentDiamonds + offer.Pack.Diamonds <= Economy.MaxDiamonds
		offer.Button.Active = configured and canFit
		offer.Button.AutoButtonColor = configured and canFit
		offer.Button.BackgroundColor3 = if configured and canFit
			then Color3.fromRGB(67, 117, 181)
			else Color3.fromRGB(94, 103, 113)
		offer.Label.Text = if not configured
			then string.format("%d Diamonds - Setup needed", offer.Pack.Diamonds)
			else if canFit
				then string.format("%d Diamonds - Robux", offer.Pack.Diamonds)
				else "Diamond balance full"
	end
end

local function createDiamondShop(gui: ScreenGui)
	table.clear(diamondOffers)
	local openButton = Instance.new("TextButton")
	openButton.Name = "OpenDiamondShop"
	openButton.Position = UDim2.new(0.02, 0, 0.03, 78)
	openButton.Size = UDim2.fromOffset(122, 34)
	openButton.BackgroundColor3 = Color3.fromRGB(60, 109, 177)
	openButton.BorderSizePixel = 0
	openButton.Text = ""
	openButton.Parent = gui
	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 10)
	buttonCorner.Parent = openButton

	local buttonIcon = IconFactory.Create(openButton, "Diamond", 24)
	buttonIcon.AnchorPoint = Vector2.new(0, 0.5)
	buttonIcon.Position = UDim2.new(0, 5, 0.5, 0)

	local buttonLabel = Instance.new("TextLabel")
	buttonLabel.Position = UDim2.new(0, 33, 0, 0)
	buttonLabel.Size = UDim2.new(1, -38, 1, 0)
	buttonLabel.BackgroundTransparency = 1
	buttonLabel.Font = Enum.Font.GothamBold
	buttonLabel.Text = "BUY DIAMONDS"
	buttonLabel.TextColor3 = Color3.new(1, 1, 1)
	buttonLabel.TextSize = 10
	buttonLabel.TextTruncate = Enum.TextTruncate.AtEnd
	buttonLabel.Parent = openButton

	local panel = Instance.new("Frame")
	panel.Name = "DiamondShop"
	panel.Position = UDim2.new(0.02, 0, 0.03, 118)
	panel.Size = UDim2.fromOffset(228, 218)
	panel.BackgroundColor3 = Color3.fromRGB(38, 67, 111)
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui
	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0, 14)
	panelCorner.Parent = panel

	local title = Instance.new("TextLabel")
	title.Position = UDim2.new(0, 12, 0, 6)
	title.Size = UDim2.new(1, -52, 0, 28)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.Text = "DIAMOND PACKS"
	title.TextColor3 = Color3.fromRGB(238, 245, 255)
	title.TextSize = 13
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = panel

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseDiamondShop"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -7, 0, 7)
	closeButton.Size = UDim2.fromOffset(26, 26)
	closeButton.BackgroundColor3 = Color3.fromRGB(159, 78, 70)
	closeButton.BorderSizePixel = 0
	closeButton.Font = Enum.Font.GothamBold
	closeButton.Text = "X"
	closeButton.TextColor3 = Color3.new(1, 1, 1)
	closeButton.TextSize = 12
	closeButton.Parent = panel
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 8)
	closeCorner.Parent = closeButton

	for index, pack in ipairs(Products.DiamondPacks) do
		local button = Instance.new("TextButton")
		button.Name = "DiamondPack" .. pack.Name
		button.Position = UDim2.new(0, 8, 0, 40 + (index - 1) * 40)
		button.Size = UDim2.new(1, -16, 0, 34)
		button.BackgroundColor3 = Color3.fromRGB(67, 117, 181)
		button.BorderSizePixel = 0
		button.Text = ""
		button.Parent = panel
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 9)
		corner.Parent = button

		local icon = IconFactory.Create(button, "Diamond", 24)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 4, 0.5, 0)

		local label = Instance.new("TextLabel")
		label.Position = UDim2.new(0, 34, 0, 0)
		label.Size = UDim2.new(1, -38, 1, 0)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextSize = 11
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.Parent = button

		local offer: DiamondOffer = { Pack = pack, Button = button, Label = label }
		table.insert(diamondOffers, offer)
		button.Activated:Connect(function()
			if pack.ProductId <= 0 then
				return
			end
			local succeeded, errorMessage = pcall(function()
				MarketplaceService:PromptProductPurchase(player, pack.ProductId)
			end)
			if not succeeded then
				warn(string.format("[HudController] Could not prompt Diamond purchase: %s", tostring(errorMessage)))
			end
		end)
	end

	openButton.Activated:Connect(function()
		panel.Visible = not panel.Visible
		if panel.Visible then
			refreshDiamondOffers()
		end
	end)
	closeButton.Activated:Connect(function()
		panel.Visible = false
	end)
	player:GetAttributeChangedSignal("Diamonds"):Connect(refreshDiamondOffers)
	refreshDiamondOffers()
end

local function getAttributeValue(name: string): number
	local value = player:GetAttribute(name)
	if typeof(value) == "number" then
		return value
	end
	return 0
end

function HudController.Init()
	local playerGui = player:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("KingdomCurrencyHud")
	if existing ~= nil then
		existing:Destroy()
	end

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "KingdomCurrencyHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.DisplayOrder = 10
	screenGui.Parent = playerGui

	local panel = Instance.new("Frame")
	panel.Name = "CurrencyPanel"
	panel.Position = UDim2.new(0.02, 0, 0.035, 0)
	panel.Size = UDim2.new(0.36, 0, 0, 72)
	panel.BackgroundTransparency = 1
	panel.Parent = screenGui

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(260, 58)
	sizeConstraint.MaxSize = Vector2.new(420, 82)
	sizeConstraint.Parent = panel

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 8)
	layout.Parent = panel

	local coinsValue = createCard(
		panel,
		"CoinsCard",
		"COINS",
		"Coin",
		Color3.fromRGB(33, 135, 94)
	)
	local diamondsValue = createCard(
		panel,
		"DiamondsCard",
		"DIAMONDS",
		"Diamond",
		Color3.fromRGB(48, 96, 171)
	)
	createDiamondShop(screenGui)

	local function updateCoins()
		coinsValue.Text = Format.Compact(getAttributeValue("Coins"))
	end

	local function updateDiamonds()
		diamondsValue.Text = Format.Compact(getAttributeValue("Diamonds"))
	end

	updateCoins()
	updateDiamonds()
	player:GetAttributeChangedSignal("Coins"):Connect(updateCoins)
	player:GetAttributeChangedSignal("Diamonds"):Connect(updateDiamonds)
end

return HudController
