--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Format"))
local player = Players.LocalPlayer

local HudController = {}

local function addTextConstraint(label: TextLabel, minimum: number, maximum: number)
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minimum
	constraint.MaxTextSize = maximum
	constraint.Parent = label
end

local function createCard(parent: Frame, name: string, title: string, iconText: string, color: Color3, accent: Color3): TextLabel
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

	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 9, 0.5, 0)
	icon.Size = UDim2.fromOffset(36, 36)
	icon.BackgroundColor3 = accent
	icon.BorderSizePixel = 0
	icon.Parent = card

	local iconCorner = Instance.new("UICorner")
	iconCorner.CornerRadius = UDim.new(1, 0)
	iconCorner.Parent = icon

	local iconLabel = Instance.new("TextLabel")
	iconLabel.Name = "Glyph"
	iconLabel.Size = UDim2.fromScale(1, 1)
	iconLabel.BackgroundTransparency = 1
	iconLabel.Font = Enum.Font.GothamBlack
	iconLabel.Text = iconText
	iconLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	iconLabel.TextScaled = true
	iconLabel.Parent = icon
	addTextConstraint(iconLabel, 16, 22)

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Position = UDim2.new(0, 53, 0, 8)
	titleLabel.Size = UDim2.new(1, -60, 0, 18)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.Text = title
	titleLabel.TextColor3 = Color3.fromRGB(237, 247, 255)
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.TextScaled = true
	titleLabel.Parent = card
	addTextConstraint(titleLabel, 10, 13)

	local valueLabel = Instance.new("TextLabel")
	valueLabel.Name = "Value"
	valueLabel.Position = UDim2.new(0, 53, 0, 27)
	valueLabel.Size = UDim2.new(1, -60, 0, 32)
	valueLabel.BackgroundTransparency = 1
	valueLabel.Font = Enum.Font.GothamBold
	valueLabel.Text = "0"
	valueLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	valueLabel.TextXAlignment = Enum.TextXAlignment.Left
	valueLabel.TextScaled = true
	valueLabel.Parent = card
	addTextConstraint(valueLabel, 15, 23)

	return valueLabel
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
	panel.Size = UDim2.new(0.42, 0, 0.1, 0)
	panel.BackgroundTransparency = 1
	panel.Parent = screenGui

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(280, 68)
	sizeConstraint.MaxSize = Vector2.new(500, 100)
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
		"C",
		Color3.fromRGB(33, 135, 94),
		Color3.fromRGB(241, 178, 57)
	)
	local diamondsValue = createCard(
		panel,
		"DiamondsCard",
		"DIAMONDS",
		"D",
		Color3.fromRGB(48, 96, 171),
		Color3.fromRGB(95, 205, 235)
	)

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
