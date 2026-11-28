--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SharedNet = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local player = Players.LocalPlayer

type CountMap = { [string]: number }
type InventorySnapshot = {
	Crops: CountMap,
	Seeds: CountMap,
	Fish: CountMap,
	Ore: CountMap,
	Materials: CountMap,
	Capacity: {
		Crops: number,
		Fish: number,
		Ore: number,
	},
	Tools: {
		Pickaxe: number,
		Rod: number,
		Tractor: number,
		Bicycle: number,
		Implements: CountMap,
	},
}

local InventoryController = {}
local inventoryRemote = SharedNet.GetRemoteEvent("InventorySync")
local requestSyncRemote = SharedNet.GetRemoteEvent("RequestInventorySync")
local bicycleRemote = SharedNet.GetRemoteEvent("RequestRideBicycle")

local snapshot: InventorySnapshot? = nil
local panel: Frame? = nil
local itemList: ScrollingFrame? = nil
local listLayout: UIListLayout? = nil
local gui: ScreenGui? = nil

local function countItems(items: CountMap): number
	local total = 0
	for _, amount in pairs(items) do
		total += amount
	end
	return total
end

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
	local parsed: CountMap = {}
	for itemId, amount in pairs(value) do
		if typeof(itemId) ~= "string"
			or typeof(amount) ~= "number"
			or amount < 0
			or amount ~= amount
			or amount == math.huge
			or amount ~= math.floor(amount)
		then
			return nil
		end
		parsed[itemId] = amount
	end
	return parsed
end

local function parseSnapshot(value: any): InventorySnapshot?
	if typeof(value) ~= "table" or typeof(value.Capacity) ~= "table" or typeof(value.Tools) ~= "table" then
		return nil
	end
	local crops = parseCountMap(value.Crops)
	local seeds = parseCountMap(value.Seeds)
	local fish = parseCountMap(value.Fish)
	local ore = parseCountMap(value.Ore)
	local materials = parseCountMap(value.Materials)
	local implements = parseCountMap(value.Tools.Implements)
	local capacity = value.Capacity
	local tools = value.Tools
	if crops == nil or seeds == nil or fish == nil or ore == nil or materials == nil or implements == nil then
		return nil
	end

	if not isNonNegativeInteger(capacity.Crops)
		or not isNonNegativeInteger(capacity.Fish)
		or not isNonNegativeInteger(capacity.Ore)
		or not isNonNegativeInteger(tools.Pickaxe)
		or not isNonNegativeInteger(tools.Rod)
		or not isNonNegativeInteger(tools.Tractor)
		or not isNonNegativeInteger(tools.Bicycle)
	then
		return nil
	end

	return {
		Crops = crops,
		Seeds = seeds,
		Fish = fish,
		Ore = ore,
		Materials = materials,
		Capacity = {
			Crops = capacity.Crops,
			Fish = capacity.Fish,
			Ore = capacity.Ore,
		},
		Tools = {
			Pickaxe = tools.Pickaxe,
			Rod = tools.Rod,
			Tractor = tools.Tractor,
			Bicycle = tools.Bicycle,
			Implements = implements,
		},
	}
end

local function addRow(text: string, isHeader: boolean)
	if itemList == nil then
		return
	end

	local row = Instance.new("TextLabel")
	row.Name = if isHeader then "SectionHeader" else "InventoryItem"
	row.Size = UDim2.new(1, -8, 0, if isHeader then 30 else 26)
	row.BackgroundTransparency = 1
	row.Font = if isHeader then Enum.Font.GothamBold else Enum.Font.Gotham
	row.Text = text
	row.TextColor3 = if isHeader then Color3.fromRGB(255, 227, 159) else Color3.fromRGB(245, 245, 236)
	row.TextSize = if isHeader then 16 else 14
	row.TextXAlignment = Enum.TextXAlignment.Left
	row.TextTruncate = Enum.TextTruncate.AtEnd
	row.Parent = itemList
end

local function addSection(title: string, items: CountMap, capacity: number?)
	local heading = title
	if capacity ~= nil then
		heading = string.format("%s  (%d / %d)", title, countItems(items), capacity)
	end
	addRow(heading, true)

	local itemIds: { string } = {}
	for itemId in pairs(items) do
		table.insert(itemIds, itemId)
	end
	table.sort(itemIds)

	if #itemIds == 0 then
		addRow("  Empty", false)
		return
	end
	for _, itemId in ipairs(itemIds) do
		addRow(string.format("  %s  x %d", itemId, items[itemId]), false)
	end
end

local function addToolRow(text: string)
	addRow(text, false)
end

local function addBicycleButton()
	if itemList == nil then
		return
	end

	local riding = player:GetAttribute("RidingBicycle") == true
	local button = Instance.new("TextButton")
	button.Name = "BicycleToggle"
	button.Size = UDim2.new(1, -8, 0, 42)
	button.BackgroundColor3 = Color3.fromRGB(70, 145, 92)
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.Text = if riding then "Walk (dismount bicycle)" else "Ride bicycle"
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.TextSize = 14
	button.Parent = itemList

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = button

	button.Activated:Connect(function()
		bicycleRemote:FireServer(not riding)
	end)
end

local function clearRows()
	if itemList == nil then
		return
	end
	for _, child in itemList:GetChildren() do
		if child ~= listLayout then
			child:Destroy()
		end
	end
end

local function render()
	if itemList == nil then
		return
	end
	clearRows()

	if snapshot == nil then
		addRow("Inventory", true)
		addRow("Loading inventory...", false)
		return
	end

	addSection("Harvested Crops", snapshot.Crops, snapshot.Capacity.Crops)
	addSection("Seeds", snapshot.Seeds, nil)
	addSection("Fish", snapshot.Fish, snapshot.Capacity.Fish)
	addSection("Ore", snapshot.Ore, snapshot.Capacity.Ore)
	addSection("Materials", snapshot.Materials, nil)

	addRow("Tools", true)
	addToolRow(string.format("  Pickaxe  x %d", snapshot.Tools.Pickaxe))
	addToolRow(string.format("  Fishing Rod  x %d", snapshot.Tools.Rod))
	addToolRow(string.format("  Tractor  x %d", snapshot.Tools.Tractor))
	if snapshot.Tools.Bicycle > 0 then
		addToolRow("  Bicycle - Owned")
		addBicycleButton()
	else
		addToolRow("  Bicycle - Not owned")
	end
	addSection("Implements", snapshot.Tools.Implements, nil)

	if listLayout ~= nil then
		itemList.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 12)
	end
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

function InventoryController.Init()
	local playerGui = player:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("KingdomInventoryGui")
	if existing ~= nil then
		existing:Destroy()
	end

	gui = Instance.new("ScreenGui")
	gui.Name = "KingdomInventoryGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 30
	gui.Parent = playerGui

	local openButton = Instance.new("TextButton")
	openButton.Name = "OpenInventory"
	openButton.AnchorPoint = Vector2.new(1, 0)
	openButton.Position = UDim2.new(0.98, 0, 0.035, 0)
	openButton.Size = UDim2.fromOffset(132, 42)
	openButton.BackgroundColor3 = Color3.fromRGB(65, 106, 79)
	openButton.BorderSizePixel = 0
	openButton.Font = Enum.Font.GothamBold
	openButton.Text = "Inventory"
	openButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	openButton.TextSize = 16
	openButton.Parent = gui
	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 12)
	buttonCorner.Parent = openButton

	local card = Instance.new("Frame")
	card.Name = "InventoryPanel"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.52)
	card.Size = UDim2.new(0.9, 0, 0.84, 0)
	card.BackgroundColor3 = Color3.fromRGB(38, 76, 57)
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	panel = card

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(270, 285)
	sizeConstraint.MaxSize = Vector2.new(520, 620)
	sizeConstraint.Parent = card
	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 18)
	cardCorner.Parent = card

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.new(0, 16, 0, 12)
	title.Size = UDim2.new(1, -80, 0, 32)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.Text = "Inventory"
	title.TextColor3 = Color3.fromRGB(255, 246, 221)
	title.TextSize = 21
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = card

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseInventory"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -12, 0, 10)
	closeButton.Size = UDim2.fromOffset(40, 40)
	closeButton.BackgroundColor3 = Color3.fromRGB(183, 91, 70)
	closeButton.BorderSizePixel = 0
	closeButton.Font = Enum.Font.GothamBold
	closeButton.Text = "X"
	closeButton.TextColor3 = Color3.new(1, 1, 1)
	closeButton.TextSize = 16
	closeButton.Parent = card
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 12)
	closeCorner.Parent = closeButton

	local list = Instance.new("ScrollingFrame")
	list.Name = "Items"
	list.Position = UDim2.new(0, 12, 0, 58)
	list.Size = UDim2.new(1, -24, 1, -70)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 5
	list.CanvasSize = UDim2.new()
	list.Parent = card
	itemList = list

	listLayout = Instance.new("UIListLayout")
	listLayout.Padding = UDim.new(0, 4)
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Parent = list
	listLayout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		list.CanvasSize = UDim2.new(0, 0, 0, listLayout.AbsoluteContentSize.Y + 12)
	end)

	openButton.Activated:Connect(function()
		setOpen(panel ~= nil and not panel.Visible)
	end)
	closeButton.Activated:Connect(function()
		setOpen(false)
	end)
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if not gameProcessed and input.KeyCode == Enum.KeyCode.I then
			setOpen(panel ~= nil and not panel.Visible)
		end
	end)

	inventoryRemote.OnClientEvent:Connect(function(newSnapshot)
		local parsed = parseSnapshot(newSnapshot)
		if parsed == nil then
			warn("[InventoryController] Ignored malformed inventory snapshot")
			return
		end
		snapshot = parsed
		render()
	end)
	player:GetAttributeChangedSignal("RidingBicycle"):Connect(render)
	render()
end

function InventoryController.Start()
	requestSyncRemote:FireServer()
end

return InventoryController
