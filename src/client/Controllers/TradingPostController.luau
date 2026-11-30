--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Crops = require(Shared:WaitForChild("Config"):WaitForChild("Crops"))
local Dairy = require(Shared:WaitForChild("Config"):WaitForChild("Dairy"))
local Fish = require(Shared:WaitForChild("Config"):WaitForChild("Fish"))
local TradingPost = require(Shared:WaitForChild("Config"):WaitForChild("TradingPost"))
local Format = require(Shared:WaitForChild("Format"))
local Tags = require(Shared:WaitForChild("Tags"))
local SharedNet = require(Shared:WaitForChild("Net"))
local IconFactory = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("IconFactory"))

local player = Players.LocalPlayer
local inventoryRemote = SharedNet.GetRemoteEvent("InventorySync")
local requestSyncRemote = SharedNet.GetRemoteEvent("RequestInventorySync")
local sellAllRemote = SharedNet.GetRemoteEvent("RequestSellAll")
local sellFishRemote = SharedNet.GetRemoteEvent("RequestSellFish")
local sellMilkRemote = SharedNet.GetRemoteEvent("RequestSellMilk")
local upgradeRemote = SharedNet.GetRemoteEvent("RequestCropCapacityUpgrade")
local responseRemote = SharedNet.GetRemoteEvent("TradingPostResponse")

type CountMap = { [string]: number }
type TradingSnapshot = {
	Crops: CountMap,
	Fish: CountMap,
	Materials: CountMap,
	Capacity: number,
	UpgradeLevel: number,
}

local TradingPostController = {}
local snapshot: TradingSnapshot? = nil
local panel: Frame? = nil
local cropGrid: Frame? = nil
local storageCount: TextLabel? = nil
local storageFill: Frame? = nil
local sellButton: TextButton? = nil
local sellTitle: TextLabel? = nil
local sellValue: TextLabel? = nil
local fishSellButton: TextButton? = nil
local fishSellTitle: TextLabel? = nil
local fishSellValue: TextLabel? = nil
local milkSellButton: TextButton? = nil
local milkSellTitle: TextLabel? = nil
local milkSellValue: TextLabel? = nil
local upgradeButton: TextButton? = nil
local upgradeTitle: TextLabel? = nil
local upgradeCost: TextLabel? = nil
local statusLabel: TextLabel? = nil
local pending = false
local statusMessage = "Bring your harvest here."
local connectedPrompts: { [ProximityPrompt]: boolean } = {}
local watchingPrompts: { [ProximityPrompt]: boolean } = {}

local cropColors: { [string]: Color3 } = {
	Radish = Color3.fromRGB(221, 78, 82),
	Wheat = Color3.fromRGB(224, 180, 78),
	Carrot = Color3.fromRGB(235, 134, 57),
	Potato = Color3.fromRGB(154, 111, 73),
	Tomato = Color3.fromRGB(207, 63, 54),
	Pumpkin = Color3.fromRGB(223, 126, 48),
	GoldenMelon = Color3.fromRGB(234, 194, 66),
}

local function isNonNegativeInteger(value: any): boolean
	return typeof(value) == "number"
		and value >= 0
		and value == value
		and value < math.huge
		and value == math.floor(value)
end

local function parseCountMap(value: any): CountMap?
	if typeof(value) ~= "table" then
		return nil
	end
	local result: CountMap = {}
	for itemId, amount in pairs(value) do
		if typeof(itemId) ~= "string" or not isNonNegativeInteger(amount) then
			return nil
		end
		result[itemId] = amount
	end
	return result
end

local function parseSnapshot(value: any): TradingSnapshot?
	if typeof(value) ~= "table" or typeof(value.Capacity) ~= "table" then
		return nil
	end
	local crops = parseCountMap(value.Crops)
	local fish = parseCountMap(value.Fish)
	local materials = parseCountMap(value.Materials)
	if crops == nil
		or fish == nil
		or materials == nil
		or not isNonNegativeInteger(value.Capacity.Crops)
		or not isNonNegativeInteger(value.CropCapacityUpgradeLevel)
	then
		return nil
	end

	return {
		Crops = crops,
		Fish = fish,
		Materials = materials,
		Capacity = value.Capacity.Crops,
		UpgradeLevel = value.CropCapacityUpgradeLevel,
	}
end

local function addCorner(instance: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = instance
end

local function makeLabel(
	parent: Instance,
	name: string,
	text: string,
	position: UDim2,
	size: UDim2,
	textSize: number,
	color: Color3,
	font: Enum.Font
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Position = position
	label.Size = size
	label.BackgroundTransparency = 1
	label.Font = font
	label.Text = text
	label.TextColor3 = color
	label.TextSize = textSize
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

local function addCropTile(cropGridFrame: Frame, cropId: string, amount: number)
	local tile = Instance.new("Frame")
	tile.Name = cropId
	tile.BackgroundColor3 = Color3.fromRGB(244, 238, 216)
	tile.BackgroundTransparency = 0.04
	tile.BorderSizePixel = 0
	tile.Parent = cropGridFrame
	addCorner(tile, 12)

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 255, 255)
	stroke.Transparency = 0.72
	stroke.Thickness = 1
	stroke.Parent = tile

	local icon = IconFactory.Create(tile, "Crop", 30, cropColors[cropId])
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 4)

	local name = makeLabel(
		tile,
		"CropName",
		cropId,
		UDim2.new(0, 4, 1, -22),
		UDim2.new(1, -8, 0, 16),
		10,
		Color3.fromRGB(74, 79, 54),
		Enum.Font.GothamBold
	)
	name.TextXAlignment = Enum.TextXAlignment.Center

	local badge = Instance.new("TextLabel")
	badge.Name = "Count"
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Position = UDim2.new(1, -3, 0, 3)
	badge.Size = UDim2.fromOffset(28, 17)
	badge.BackgroundColor3 = Color3.fromRGB(67, 96, 59)
	badge.BorderSizePixel = 0
	badge.Font = Enum.Font.GothamBold
	badge.Text = "x" .. Format.Compact(amount)
	badge.TextColor3 = Color3.new(1, 1, 1)
	badge.TextSize = 9
	badge.Parent = tile
	addCorner(badge, 8)
end

local function updateCropTiles()
	local grid = cropGrid
	if grid == nil then
		return
	end
	for _, child in grid:GetChildren() do
		if not child:IsA("UIGridLayout") then
			child:Destroy()
		end
	end

	local current = snapshot
	if current == nil then
		return
	end

	local cropIds: { string } = {}
	for cropId, amount in pairs(current.Crops) do
		if amount > 0 and Crops[cropId] ~= nil then
			table.insert(cropIds, cropId)
		end
	end
	table.sort(cropIds)

	for _, cropId in ipairs(cropIds) do
		addCropTile(grid, cropId, current.Crops[cropId])
	end
	if #cropIds == 0 then
		local emptyHint = Instance.new("Frame")
		emptyHint.Name = "EmptyHint"
		emptyHint.Size = UDim2.new(1, -8, 0, 58)
		emptyHint.BackgroundColor3 = Color3.fromRGB(244, 238, 216)
		emptyHint.BorderSizePixel = 0
		emptyHint.Parent = grid
		addCorner(emptyHint, 12)

		local seedIcon = IconFactory.Create(emptyHint, "Seed", 32)
		seedIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		seedIcon.Position = UDim2.fromScale(0.5, 0.5)
	end
end

local function render()
	local current = snapshot
	if statusLabel ~= nil then
		statusLabel.Text = statusMessage
	end
	if current == nil then
		if storageCount ~= nil then
			storageCount.Text = "-- / --"
		end
		if storageFill ~= nil then
			storageFill.Size = UDim2.new(0, 0, 1, 0)
		end
		if sellButton ~= nil then
			sellButton.Active = false
			sellButton.AutoButtonColor = false
		end
		if fishSellButton ~= nil then
			fishSellButton.Active = false
			fishSellButton.AutoButtonColor = false
		end
		if milkSellButton ~= nil then
			milkSellButton.Active = false
			milkSellButton.AutoButtonColor = false
		end
		return
	end

	local totalCrops = 0
	local sellableCrops = 0
	local totalValue = 0
	for cropId, amount in pairs(current.Crops) do
		totalCrops += amount
		local crop = Crops[cropId]
		if crop ~= nil then
			sellableCrops += amount
			totalValue += amount * crop.SellPrice
		end
	end
	local sellableFish = 0
	local totalFishValue = 0
	for fishId, amount in pairs(current.Fish) do
		local fish = Fish.Species[fishId]
		if fish ~= nil then
			sellableFish += amount
			totalFishValue += amount * fish.SellPrice
		end
	end
	local milkAmount = current.Materials[Dairy.MilkItemId] or 0
	local totalMilkValue = milkAmount * TradingPost.MilkSellPrice

	if storageCount ~= nil then
		storageCount.Text = string.format("%s / %s", Format.Compact(totalCrops), Format.Compact(current.Capacity))
	end
	if storageFill ~= nil then
		local fillRatio = if current.Capacity > 0 then math.clamp(totalCrops / current.Capacity, 0, 1) else 0
		storageFill.Size = UDim2.new(fillRatio, 0, 1, 0)
		storageFill.BackgroundColor3 = if fillRatio >= 0.9
			then Color3.fromRGB(222, 113, 71)
			else Color3.fromRGB(110, 178, 91)
	end
	if sellTitle ~= nil then
		sellTitle.Text = if pending then "SELLING..." else if sellableCrops > 0 then "SELL CROPS" else "NO CROPS"
	end
	if sellValue ~= nil then
		sellValue.Text = Format.Compact(totalValue)
	end
	if sellButton ~= nil then
		local canSell = not pending and sellableCrops > 0
		sellButton.Active = canSell
		sellButton.AutoButtonColor = canSell
		sellButton.BackgroundColor3 = if canSell
			then Color3.fromRGB(87, 155, 79)
			else Color3.fromRGB(103, 116, 87)
	end
	if fishSellTitle ~= nil then
		fishSellTitle.Text = if pending then "SELLING..." else if sellableFish > 0 then "SELL FISH" else "NO FISH"
	end
	if fishSellValue ~= nil then
		fishSellValue.Text = Format.Compact(totalFishValue)
	end
	if fishSellButton ~= nil then
		local canSell = not pending and sellableFish > 0
		fishSellButton.Active = canSell
		fishSellButton.AutoButtonColor = canSell
		fishSellButton.BackgroundColor3 = if canSell
			then Color3.fromRGB(72, 143, 166)
			else Color3.fromRGB(103, 116, 109)
	end
	if milkSellTitle ~= nil then
		milkSellTitle.Text = if pending
			then "SELLING..."
			else if milkAmount > 0 then string.format("SELL MILK x %d", milkAmount) else "NO MILK"
	end
	if milkSellValue ~= nil then
		milkSellValue.Text = Format.Compact(totalMilkValue)
	end
	if milkSellButton ~= nil then
		local canSell = not pending and milkAmount > 0
		milkSellButton.Active = canSell
		milkSellButton.AutoButtonColor = canSell
		milkSellButton.BackgroundColor3 = if canSell
			then Color3.fromRGB(83, 151, 174)
			else Color3.fromRGB(103, 116, 109)
	end

	local level = current.UpgradeLevel
	if upgradeTitle ~= nil and upgradeCost ~= nil and upgradeButton ~= nil then
		local canUpgrade = not pending and level < TradingPost.MaxCropCapacityUpgrades
		if level >= TradingPost.MaxCropCapacityUpgrades then
			upgradeTitle.Text = "BAG MAX"
			upgradeCost.Text = string.format("TIER %d", level)
		else
			local cost = TradingPost.CropCapacityUpgradeBaseCost * TradingPost.CropCapacityUpgradeCostMultiplier ^ level
			upgradeTitle.Text = string.format("+%d SLOTS", TradingPost.CropCapacityIncrease)
			upgradeCost.Text = Format.Compact(cost)
		end
		upgradeButton.Active = canUpgrade
		upgradeButton.AutoButtonColor = canUpgrade
		upgradeButton.BackgroundColor3 = if canUpgrade
			then Color3.fromRGB(233, 178, 83)
			else Color3.fromRGB(147, 132, 93)
	end

	updateCropTiles()
end

local function setOpen(isOpen: boolean)
	if panel ~= nil then
		panel.Visible = isOpen
	end
	if isOpen then
		requestSyncRemote:FireServer()
		render()
	end
end

local function attachPrompt(prompt: Instance)
	if not prompt:IsA("ProximityPrompt") then
		return
	end
	if prompt:GetAttribute("TradingPostPrompt") ~= true then
		if not watchingPrompts[prompt] then
			watchingPrompts[prompt] = true
			prompt:GetAttributeChangedSignal("TradingPostPrompt"):Connect(function()
				watchingPrompts[prompt] = nil
				attachPrompt(prompt)
			end)
		end
		return
	end
	if connectedPrompts[prompt] then
		return
	end

	connectedPrompts[prompt] = true
	prompt.Triggered:Connect(function()
		setOpen(true)
	end)
end

local function attachCounter(counter: Instance)
	counter.DescendantAdded:Connect(attachPrompt)
	if counter:IsA("ProximityPrompt") then
		attachPrompt(counter)
	end
	for _, descendant in counter:GetDescendants() do
		attachPrompt(descendant)
	end
end

function TradingPostController.Init()
	local playerGui = player:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("KingdomTradingPostGui")
	if existing ~= nil then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "KingdomTradingPostGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 31
	gui.Parent = playerGui

	local openButton = Instance.new("ImageButton")
	openButton.Name = "OpenTradingPost"
	openButton.AnchorPoint = Vector2.new(1, 0)
	openButton.Position = UDim2.new(0.98, 0, 0.035, 48)
	openButton.Size = UDim2.fromOffset(44, 44)
	openButton.BackgroundColor3 = Color3.fromRGB(235, 187, 91)
	openButton.BorderSizePixel = 0
	openButton.Image = ""
	openButton.Parent = gui
	addCorner(openButton, 18)
	local openIcon = IconFactory.Create(openButton, "Market", 34)
	openIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	openIcon.Position = UDim2.fromScale(0.5, 0.5)

	local card = Instance.new("Frame")
	card.Name = "TradingPostPanel"
	card.AnchorPoint = Vector2.new(1, 0.5)
	card.Position = UDim2.new(0.98, 0, 0.52, 0)
	card.Size = UDim2.new(0.42, 0, 0, 460)
	card.BackgroundColor3 = Color3.fromRGB(44, 82, 57)
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	panel = card
	addCorner(card, 22)

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(Color3.fromRGB(73, 119, 72), Color3.fromRGB(36, 70, 53))
	gradient.Rotation = 90
	gradient.Parent = card

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Color = Color3.fromRGB(235, 204, 132)
	cardStroke.Transparency = 0.3
	cardStroke.Thickness = 2
	cardStroke.Parent = card

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(280, 460)
	sizeConstraint.MaxSize = Vector2.new(420, 480)
	sizeConstraint.Parent = card

	local headerIcon = IconFactory.Create(card, "Market", 36)
	headerIcon.Position = UDim2.new(0, 12, 0, 8)
	headerIcon.AnchorPoint = Vector2.zero
	makeLabel(
		card,
		"Title",
		"MARKET",
		UDim2.new(0, 56, 0, 8),
		UDim2.new(1, -112, 0, 34),
		19,
		Color3.fromRGB(255, 245, 210),
		Enum.Font.GothamBlack
	)

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "Close"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -9, 0, 8)
	closeButton.Size = UDim2.fromOffset(32, 32)
	closeButton.BackgroundColor3 = Color3.fromRGB(181, 84, 69)
	closeButton.BorderSizePixel = 0
	closeButton.Font = Enum.Font.GothamBold
	closeButton.Text = "X"
	closeButton.TextColor3 = Color3.new(1, 1, 1)
	closeButton.TextSize = 14
	closeButton.Parent = card
	addCorner(closeButton, 13)

	local storageCard = Instance.new("Frame")
	storageCard.Name = "Storage"
	storageCard.Position = UDim2.new(0, 12, 0, 52)
	storageCard.Size = UDim2.new(1, -24, 0, 50)
	storageCard.BackgroundColor3 = Color3.fromRGB(239, 230, 199)
	storageCard.BorderSizePixel = 0
	storageCard.Parent = card
	addCorner(storageCard, 14)

	local bagIcon = IconFactory.Create(storageCard, "Backpack", 32)
	bagIcon.Position = UDim2.new(0, 8, 0.5, 0)
	bagIcon.AnchorPoint = Vector2.new(0, 0.5)
	makeLabel(
		storageCard,
		"StorageTitle",
		"CROPS",
		UDim2.new(0, 54, 0, 7),
		UDim2.new(0.5, -54, 0, 18),
		12,
		Color3.fromRGB(83, 91, 62),
		Enum.Font.GothamBold
	)
	storageCount = makeLabel(
		storageCard,
		"StorageCount",
		"-- / --",
		UDim2.new(1, -92, 0, 6),
		UDim2.new(0, 78, 0, 20),
		14,
		Color3.fromRGB(59, 76, 52),
		Enum.Font.GothamBlack
	)
	storageCount.TextXAlignment = Enum.TextXAlignment.Right

	local barBack = Instance.new("Frame")
	barBack.Name = "CapacityBar"
	barBack.Position = UDim2.new(0, 48, 1, -13)
	barBack.Size = UDim2.new(1, -60, 0, 6)
	barBack.BackgroundColor3 = Color3.fromRGB(203, 199, 171)
	barBack.BorderSizePixel = 0
	barBack.Parent = storageCard
	addCorner(barBack, 4)

	storageFill = Instance.new("Frame")
	storageFill.Name = "Fill"
	storageFill.Size = UDim2.new(0, 0, 1, 0)
	storageFill.BackgroundColor3 = Color3.fromRGB(110, 178, 91)
	storageFill.BorderSizePixel = 0
	storageFill.Parent = barBack
	addCorner(storageFill, 4)

	local grid = Instance.new("Frame")
	grid.Name = "CropIcons"
	grid.Position = UDim2.new(0, 12, 0, 108)
	grid.Size = UDim2.new(1, -24, 0, 116)
	grid.BackgroundTransparency = 1
	grid.Parent = card
	cropGrid = grid

	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0.25, -5, 0, 54)
	gridLayout.CellPadding = UDim2.fromOffset(3, 3)
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = grid

	local sell = Instance.new("TextButton")
	sell.Name = "SellHarvest"
	sell.Position = UDim2.new(0, 12, 0, 230)
	sell.Size = UDim2.new(0.5, -18, 0, 64)
	sell.BackgroundColor3 = Color3.fromRGB(87, 155, 79)
	sell.BorderSizePixel = 0
	sell.Text = ""
	sell.Parent = card
	addCorner(sell, 16)
	sellButton = sell

	local sellIconFrame = IconFactory.Create(sell, "Harvest", 34)
	sellIconFrame.Position = UDim2.new(0, 4, 0.5, 0)
	sellIconFrame.AnchorPoint = Vector2.new(0, 0.5)
	sellTitle = makeLabel(
		sell,
		"Action",
		"SELL ALL",
		UDim2.new(0, 42, 0, 6),
		UDim2.new(1, -48, 0, 20),
		10,
		Color3.new(1, 1, 1),
		Enum.Font.GothamBlack
	)
	sellValue = makeLabel(
		sell,
		"Value",
		"0",
		UDim2.new(0, 42, 0, 33),
		UDim2.new(1, -70, 0, 22),
		13,
		Color3.fromRGB(255, 238, 172),
		Enum.Font.GothamBlack
	)
	sellValue.TextXAlignment = Enum.TextXAlignment.Right
	local coinIcon = IconFactory.Create(sell, "Coin", 18)
	coinIcon.Position = UDim2.new(1, -18, 0.5, 0)
	coinIcon.AnchorPoint = Vector2.new(0.5, 0.5)

	local sellFish = Instance.new("TextButton")
	sellFish.Name = "SellFish"
	sellFish.Position = UDim2.new(0.5, 6, 0, 230)
	sellFish.Size = UDim2.new(0.5, -18, 0, 64)
	sellFish.BackgroundColor3 = Color3.fromRGB(72, 143, 166)
	sellFish.BorderSizePixel = 0
	sellFish.Text = ""
	sellFish.Parent = card
	addCorner(sellFish, 16)
	fishSellButton = sellFish

	local fishIcon = IconFactory.Create(sellFish, "Fish", 34)
	fishIcon.Position = UDim2.new(0, 4, 0.5, 0)
	fishIcon.AnchorPoint = Vector2.new(0, 0.5)
	fishSellTitle = makeLabel(
		sellFish,
		"Action",
		"SELL FISH",
		UDim2.new(0, 42, 0, 6),
		UDim2.new(1, -48, 0, 20),
		10,
		Color3.new(1, 1, 1),
		Enum.Font.GothamBlack
	)
	fishSellValue = makeLabel(
		sellFish,
		"Value",
		"0",
		UDim2.new(0, 42, 0, 33),
		UDim2.new(1, -70, 0, 22),
		13,
		Color3.fromRGB(255, 238, 172),
		Enum.Font.GothamBlack
	)
	fishSellValue.TextXAlignment = Enum.TextXAlignment.Right
	local fishCoinIcon = IconFactory.Create(sellFish, "Coin", 18)
	fishCoinIcon.Position = UDim2.new(1, -18, 0.5, 0)
	fishCoinIcon.AnchorPoint = Vector2.new(0.5, 0.5)

	local sellMilk = Instance.new("TextButton")
	sellMilk.Name = "SellMilk"
	sellMilk.Position = UDim2.new(0, 12, 0, 300)
	sellMilk.Size = UDim2.new(1, -24, 0, 54)
	sellMilk.BackgroundColor3 = Color3.fromRGB(83, 151, 174)
	sellMilk.BorderSizePixel = 0
	sellMilk.Text = ""
	sellMilk.Parent = card
	addCorner(sellMilk, 15)
	milkSellButton = sellMilk

	local milkIcon = IconFactory.Create(sellMilk, "Milk", 34)
	milkIcon.Position = UDim2.new(0, 4, 0.5, 0)
	milkIcon.AnchorPoint = Vector2.new(0, 0.5)
	milkSellTitle = makeLabel(
		sellMilk,
		"Action",
		"NO MILK",
		UDim2.new(0, 42, 0, 6),
		UDim2.new(1, -48, 0, 20),
		10,
		Color3.new(1, 1, 1),
		Enum.Font.GothamBlack
	)
	milkSellValue = makeLabel(
		sellMilk,
		"Value",
		"0",
		UDim2.new(0, 42, 0, 31),
		UDim2.new(1, -70, 0, 18),
		13,
		Color3.fromRGB(232, 247, 252),
		Enum.Font.GothamBlack
	)
	milkSellValue.TextXAlignment = Enum.TextXAlignment.Right
	local milkCoinIcon = IconFactory.Create(sellMilk, "Coin", 18)
	milkCoinIcon.Position = UDim2.new(1, -18, 0.5, 0)
	milkCoinIcon.AnchorPoint = Vector2.new(0.5, 0.5)

	local upgrade = Instance.new("TextButton")
	upgrade.Name = "UpgradeBag"
	upgrade.Position = UDim2.new(0, 12, 0, 360)
	upgrade.Size = UDim2.new(1, -24, 0, 54)
	upgrade.BackgroundColor3 = Color3.fromRGB(233, 178, 83)
	upgrade.BorderSizePixel = 0
	upgrade.Text = ""
	upgrade.Parent = card
	addCorner(upgrade, 15)
	upgradeButton = upgrade

	local upgradeIcon = IconFactory.Create(upgrade, "Backpack", 36)
	upgradeIcon.Position = UDim2.new(0, 6, 0.5, 0)
	upgradeIcon.AnchorPoint = Vector2.new(0, 0.5)
	upgradeTitle = makeLabel(
		upgrade,
		"Upgrade",
		"+30 SLOTS",
		UDim2.new(0, 50, 0, 6),
		UDim2.new(0.6, -50, 0, 20),
		12,
		Color3.fromRGB(74, 67, 45),
		Enum.Font.GothamBlack
	)
	upgradeCost = makeLabel(
		upgrade,
		"Cost",
		"250",
		UDim2.new(1, -84, 0, 10),
		UDim2.new(0, 48, 0, 24),
		15,
		Color3.fromRGB(74, 67, 45),
		Enum.Font.GothamBlack
	)
	upgradeCost.TextXAlignment = Enum.TextXAlignment.Right
	local upgradeCoin = IconFactory.Create(upgrade, "Coin", 23)
	upgradeCoin.Position = UDim2.new(1, -27, 0.5, 0)
	upgradeCoin.AnchorPoint = Vector2.new(0.5, 0.5)

	statusLabel = makeLabel(
		card,
		"Status",
		statusMessage,
		UDim2.new(0, 14, 0, 418),
		UDim2.new(1, -28, 0, 34),
		12,
		Color3.fromRGB(255, 247, 218),
		Enum.Font.GothamBold
	)
	statusLabel.TextXAlignment = Enum.TextXAlignment.Center
	statusLabel.TextWrapped = true

	openButton.Activated:Connect(function()
		setOpen(panel ~= nil and not panel.Visible)
	end)
	closeButton.Activated:Connect(function()
		setOpen(false)
	end)
	sell.Activated:Connect(function()
		if pending or snapshot == nil then
			return
		end
		pending = true
		statusMessage = "Selling..."
		render()
		sellAllRemote:FireServer("Crops")
	end)
	sellFish.Activated:Connect(function()
		if pending or snapshot == nil then
			return
		end
		pending = true
		statusMessage = "Selling fish..."
		render()
		sellFishRemote:FireServer()
	end)
	sellMilk.Activated:Connect(function()
		if pending or snapshot == nil or (snapshot.Materials[Dairy.MilkItemId] or 0) <= 0 then
			return
		end
		pending = true
		statusMessage = "Selling Milk..."
		render()
		sellMilkRemote:FireServer()
	end)
	upgrade.Activated:Connect(function()
		if pending or snapshot == nil or snapshot.UpgradeLevel >= TradingPost.MaxCropCapacityUpgrades then
			return
		end
		pending = true
		statusMessage = "Upgrading..."
		render()
		upgradeRemote:FireServer()
	end)

	inventoryRemote.OnClientEvent:Connect(function(value)
		local parsed = parseSnapshot(value)
		if parsed == nil then
			warn("[TradingPostController] Ignored invalid inventory snapshot")
			return
		end
		snapshot = parsed
		render()
	end)
	responseRemote.OnClientEvent:Connect(function(value)
		if typeof(value) ~= "table" or typeof(value.Success) ~= "boolean" or typeof(value.Message) ~= "string" then
			warn("[TradingPostController] Ignored invalid Trading Post response")
			return
		end
		pending = false
		if value.Success and value.Action == "Upgrade" then
			statusMessage = "Bag upgraded!"
		elseif value.Success and typeof(value.CoinsAdded) == "number" then
			statusMessage = "Sold! +" .. Format.Compact(value.CoinsAdded)
		else
			statusMessage = value.Message
		end
		render()
	end)

	for _, counter in CollectionService:GetTagged(Tags.SellCounter) do
		attachCounter(counter)
	end
	CollectionService:GetInstanceAddedSignal(Tags.SellCounter):Connect(attachCounter)
	for _, market in CollectionService:GetTagged(Tags.FishMarket) do
		attachCounter(market)
	end
	CollectionService:GetInstanceAddedSignal(Tags.FishMarket):Connect(attachCounter)
	render()
end

return TradingPostController
