--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SharedNet = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local FishConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fish"))
local IconFactory = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("IconFactory"))
local player = Players.LocalPlayer

type CountMap = { [string]: number }
type ToolCounts = {
	Pickaxe: number,
	Rod: number,
	Bicycle: number,
	PlotHoe: number,
}
type InventorySnapshot = {
	Crops: CountMap,
	Seeds: CountMap,
	Fish: CountMap,
	FishingCollection: { [string]: boolean },
	Ore: CountMap,
	Materials: CountMap,
	Capacity: {
		Crops: number,
		Fish: number,
		Ore: number,
	},
	Tools: ToolCounts,
}

local InventoryController = {}
local inventoryRemote = SharedNet.GetRemoteEvent("InventorySync")
local requestSyncRemote = SharedNet.GetRemoteEvent("RequestInventorySync")
local bicycleRemote = SharedNet.GetRemoteEvent("RequestRideBicycle")

local snapshot: InventorySnapshot? = nil
local panel: Frame? = nil
local itemList: ScrollingFrame? = nil
local sectionLayout: UIListLayout? = nil
local gui: ScreenGui? = nil
local plotHoeQuickSlot: ImageButton? = nil
local connectedPlotHoeTools: { [Tool]: boolean } = {}
local GRID_COLUMNS = 2
local GRID_TILE_HEIGHT = 82
local GRID_GAP = 8
local cropColors: { [string]: Color3 } = {
	Radish = Color3.fromRGB(221, 78, 82),
	Wheat = Color3.fromRGB(224, 180, 78),
	Carrot = Color3.fromRGB(235, 134, 57),
	Potato = Color3.fromRGB(154, 111, 73),
	Tomato = Color3.fromRGB(207, 63, 54),
	Pumpkin = Color3.fromRGB(223, 126, 48),
	GoldenMelon = Color3.fromRGB(234, 194, 66),
}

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

local function parseCollection(value: any): { [string]: boolean }?
	if typeof(value) ~= "table" then
		return nil
	end
	local parsed: { [string]: boolean } = {}
	for fishId, discovered in pairs(value) do
		if typeof(fishId) ~= "string" or typeof(discovered) ~= "boolean" then
			return nil
		end
		parsed[fishId] = discovered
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
	local fishingCollection = parseCollection(value.FishingCollection)
	local ore = parseCountMap(value.Ore)
	local materials = parseCountMap(value.Materials)
	local capacity = value.Capacity
	local tools = value.Tools
	if crops == nil
		or seeds == nil
		or fish == nil
		or fishingCollection == nil
		or ore == nil
		or materials == nil
	then
		return nil
	end

	if not isNonNegativeInteger(capacity.Crops)
		or not isNonNegativeInteger(capacity.Fish)
		or not isNonNegativeInteger(capacity.Ore)
		or not isNonNegativeInteger(tools.Pickaxe)
		or not isNonNegativeInteger(tools.Rod)
		or not isNonNegativeInteger(tools.Bicycle)
		or not isNonNegativeInteger(tools.PlotHoe)
	then
		return nil
	end

	return {
		Crops = crops,
		Seeds = seeds,
		Fish = fish,
		FishingCollection = fishingCollection,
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
			Bicycle = tools.Bicycle,
			PlotHoe = tools.PlotHoe,
		},
	}
end

local function createGridSection(title: string): (Frame, Frame)
	assert(itemList ~= nil, "Inventory grid is not initialized")

	local section = Instance.new("Frame")
	section.Name = "InventorySection"
	section.Size = UDim2.new(1, -8, 0, 0)
	section.BackgroundTransparency = 1
	section.LayoutOrder = #itemList:GetChildren()
	section.Parent = itemList

	local header = Instance.new("TextLabel")
	header.Name = "SectionHeader"
	header.Size = UDim2.new(1, -8, 0, 24)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBold
	header.Text = title
	header.TextColor3 = Color3.fromRGB(255, 227, 159)
	header.TextSize = 13
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextTruncate = Enum.TextTruncate.AtEnd
	header.Parent = section

	local grid = Instance.new("Frame")
	grid.Name = "ItemGrid"
	grid.Position = UDim2.new(0, 4, 0, 30)
	grid.Size = UDim2.new(1, -8, 0, 0)
	grid.BackgroundTransparency = 1
	grid.Parent = section

	local layout = Instance.new("UIGridLayout")
	layout.Name = "GridLayout"
	layout.CellSize = UDim2.new(1 / GRID_COLUMNS, -8, 0, GRID_TILE_HEIGHT)
	layout.CellPadding = UDim2.fromOffset(GRID_GAP, GRID_GAP)
	layout.FillDirectionMaxCells = GRID_COLUMNS
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	return section, grid
end

local function addTile(
	grid: Frame,
	iconKind: string,
	title: string,
	detail: string,
	order: number,
	accent: Color3?,
	onActivated: (() -> ())?
)
	local tile: GuiObject
	if onActivated ~= nil then
		local button = Instance.new("TextButton")
		button.Name = "ItemTile"
		button.Text = ""
		button.AutoButtonColor = true
		button.Activated:Connect(onActivated)
		tile = button
	else
		local frame = Instance.new("Frame")
		frame.Name = "ItemTile"
		tile = frame
	end

	tile.LayoutOrder = order
	tile.BackgroundColor3 = if onActivated ~= nil
		then Color3.fromRGB(63, 117, 75)
		else Color3.fromRGB(49, 88, 66)
	tile.BorderSizePixel = 0
	tile.Parent = grid

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 11)
	corner.Parent = tile

	local stroke = Instance.new("UIStroke")
	stroke.Color = accent or Color3.fromRGB(126, 158, 111)
	stroke.Thickness = 1
	stroke.Transparency = 0.72
	stroke.Parent = tile

	local icon = IconFactory.Create(tile, iconKind, 34, accent)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 5)

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "ItemName"
	nameLabel.Position = UDim2.new(0, 4, 0, 42)
	nameLabel.Size = UDim2.new(1, -8, 0, 18)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamSemibold
	nameLabel.Text = title
	nameLabel.TextColor3 = Color3.fromRGB(249, 246, 232)
	nameLabel.TextSize = 11
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.TextXAlignment = Enum.TextXAlignment.Center
	nameLabel.Parent = tile

	local detailLabel = Instance.new("TextLabel")
	detailLabel.Name = "ItemDetail"
	detailLabel.Position = UDim2.new(0, 4, 0, 61)
	detailLabel.Size = UDim2.new(1, -8, 0, 15)
	detailLabel.BackgroundTransparency = 1
	detailLabel.Font = Enum.Font.Gotham
	detailLabel.Text = detail
	detailLabel.TextColor3 = if onActivated ~= nil
		then Color3.fromRGB(226, 239, 195)
		else Color3.fromRGB(219, 225, 203)
	detailLabel.TextSize = 10
	detailLabel.TextTruncate = Enum.TextTruncate.AtEnd
	detailLabel.TextXAlignment = Enum.TextXAlignment.Center
	detailLabel.Parent = tile
end

local function finishGridSection(section: Frame, grid: Frame, tileCount: number)
	local rows = math.max(1, math.ceil(tileCount / GRID_COLUMNS))
	local gridHeight = rows * GRID_TILE_HEIGHT + (rows - 1) * GRID_GAP
	grid.Size = UDim2.new(1, -8, 0, gridHeight)
	section.Size = UDim2.new(1, -8, 0, 34 + gridHeight)
end

local function addCountSection(title: string, items: CountMap, capacity: number?, iconKind: string)
	local heading = title
	if capacity ~= nil then
		heading = string.format("%s  (%d / %d)", title, countItems(items), capacity)
	end
	local section, grid = createGridSection(heading)

	local itemIds: { string } = {}
	for itemId in pairs(items) do
		table.insert(itemIds, itemId)
	end
	table.sort(itemIds)

	if #itemIds == 0 then
		addTile(grid, iconKind, "Empty", "EMPTY", 1, nil, nil)
		finishGridSection(section, grid, 1)
		return
	end

	for order, itemId in ipairs(itemIds) do
		local accent = if iconKind == "Crop" then cropColors[itemId] else nil
		if iconKind == "Fish" then
			local definition = FishConfig.Species[itemId]
			if definition ~= nil then
				accent = definition.Color
			end
		end
		local itemIconKind = if iconKind == "Material" and itemId == "Milk" then "Milk" else iconKind
		addTile(grid, itemIconKind, itemId, string.format("x %d", items[itemId]), order, accent, nil)
	end
	finishGridSection(section, grid, #itemIds)
end

local function addCollectionLog(collection: { [string]: boolean })
	local speciesIds: { string } = {}
	local discoveredCount = 0
	for fishId in pairs(FishConfig.Species) do
		table.insert(speciesIds, fishId)
		if collection[fishId] == true then
			discoveredCount += 1
		end
	end
	table.sort(speciesIds)

	local section, grid = createGridSection(
		string.format("Fishing Log  (%d / %d)", discoveredCount, #speciesIds)
	)
	for order, fishId in ipairs(speciesIds) do
		local definition = FishConfig.Species[fishId]
		local isDiscovered = collection[fishId] == true
		addTile(
			grid,
			"Fish",
			if isDiscovered then fishId else "Undiscovered",
			if isDiscovered then "FOUND" else "LOCKED",
			order,
			if isDiscovered and definition ~= nil then definition.Color else nil,
			nil
		)
	end
	finishGridSection(section, grid, #speciesIds)
end

local function isPlotHoeEquipped(): boolean
	local character = player.Character
	local tool = if character ~= nil then character:FindFirstChild("PlotHoe") else nil
	return tool ~= nil and tool:IsA("Tool")
end

local function updatePlotHoeQuickSlot()
	if plotHoeQuickSlot == nil then
		return
	end
	local isOwned = snapshot ~= nil and snapshot.Tools.PlotHoe > 0
	local isEquipped = isPlotHoeEquipped()
	plotHoeQuickSlot.Visible = isOwned
	plotHoeQuickSlot.Active = isOwned
	plotHoeQuickSlot.AutoButtonColor = isOwned
	plotHoeQuickSlot.BackgroundColor3 = if isEquipped
		then Color3.fromRGB(82, 145, 92)
		else Color3.fromRGB(65, 106, 79)
end

local function togglePlotHoe()
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil or humanoid.Health <= 0 then
		return
	end

	if isPlotHoeEquipped() then
		humanoid:UnequipTools()
		if panel ~= nil then
			panel.Visible = false
		end
		updatePlotHoeQuickSlot()
		return
	end

	local backpack = player:FindFirstChildOfClass("Backpack")
	local tool = if backpack ~= nil then backpack:FindFirstChild("PlotHoe") else nil
	if tool == nil or not tool:IsA("Tool") then
		warn("[InventoryController] Plot Hoe is listed but missing from the Backpack")
		return
	end
	humanoid:EquipTool(tool)
	if panel ~= nil then
		panel.Visible = false
	end
	updatePlotHoeQuickSlot()
end

local function addToolsSection(tools: ToolCounts)
	local section, grid = createGridSection("Tools")
	addTile(grid, "Pickaxe", "Pickaxe", string.format("x %d", tools.Pickaxe), 1, nil, nil)
	addTile(grid, "Rod", "Fishing Rod", string.format("x %d", tools.Rod), 2, nil, nil)

	if tools.Bicycle > 0 then
		local riding = player:GetAttribute("RidingBicycle") == true
		addTile(
			grid,
			"Bicycle",
			"Bicycle",
			if riding then "WALK" else "RIDE",
			3,
			nil,
			function()
				bicycleRemote:FireServer(not riding)
			end
		)
	else
		addTile(grid, "Bicycle", "Bicycle", "NOT OWNED", 3, nil, nil)
	end
	if tools.PlotHoe > 0 then
		addTile(
			grid,
			"Till",
			"Plot Hoe",
			if isPlotHoeEquipped() then "UNEQUIP" else "EQUIP",
			4,
			nil,
			togglePlotHoe
		)
	else
		addTile(grid, "Till", "Plot Hoe", "NOT OWNED", 4, nil, nil)
	end
	finishGridSection(section, grid, 4)
end

local function clearSections()
	if itemList == nil then
		return
	end
	for _, child in itemList:GetChildren() do
		if child ~= sectionLayout then
			child:Destroy()
		end
	end
end

local function render()
	if itemList == nil then
		return
	end
	clearSections()

	if snapshot == nil then
		updatePlotHoeQuickSlot()
		local section, grid = createGridSection("Inventory")
		addTile(grid, "Backpack", "Loading inventory", "PLEASE WAIT", 1, nil, nil)
		finishGridSection(section, grid, 1)
		return
	end

	addCountSection("Harvested Crops", snapshot.Crops, snapshot.Capacity.Crops, "Crop")
	addCountSection("Materials", snapshot.Materials, nil, "Material")
	addCountSection("Seeds", snapshot.Seeds, nil, "Seed")
	addCountSection("Fish", snapshot.Fish, snapshot.Capacity.Fish, "Fish")
	addCollectionLog(snapshot.FishingCollection)
	addCountSection("Ore", snapshot.Ore, snapshot.Capacity.Ore, "Ore")
	addToolsSection(snapshot.Tools)
	updatePlotHoeQuickSlot()

	if sectionLayout ~= nil then
		itemList.CanvasSize = UDim2.new(0, 0, 0, sectionLayout.AbsoluteContentSize.Y + 12)
	end
end

local function connectPlotHoe(instance: Instance)
	if not instance:IsA("Tool") or instance.Name ~= "PlotHoe" or connectedPlotHoeTools[instance] then
		return
	end
	connectedPlotHoeTools[instance] = true
	instance.Equipped:Connect(render)
	instance.Unequipped:Connect(render)
end

local function watchToolContainer(container: Instance)
	for _, child in container:GetChildren() do
		connectPlotHoe(child)
	end
	container.ChildAdded:Connect(connectPlotHoe)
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

	local openButton = Instance.new("ImageButton")
	openButton.Name = "OpenInventory"
	openButton.AnchorPoint = Vector2.new(1, 0)
	openButton.Position = UDim2.new(0.98, 0, 0.035, 0)
	openButton.Size = UDim2.fromOffset(44, 44)
	openButton.BackgroundColor3 = Color3.fromRGB(65, 106, 79)
	openButton.BorderSizePixel = 0
	openButton.Image = ""
	openButton.Parent = gui
	local openIcon = IconFactory.Create(openButton, "Backpack", 32)
	openIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	openIcon.Position = UDim2.fromScale(0.5, 0.5)
	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0, 12)
	buttonCorner.Parent = openButton

	local quickSlot = Instance.new("ImageButton")
	quickSlot.Name = "PlotHoeQuickSlot"
	quickSlot.AnchorPoint = Vector2.new(1, 0)
	quickSlot.Position = UDim2.new(0.98, 0, 0.035, 96)
	quickSlot.Size = UDim2.fromOffset(44, 44)
	quickSlot.BackgroundColor3 = Color3.fromRGB(65, 106, 79)
	quickSlot.BorderSizePixel = 0
	quickSlot.Image = ""
	quickSlot.Visible = false
	quickSlot.Parent = gui
	plotHoeQuickSlot = quickSlot
	local hoeIcon = IconFactory.Create(quickSlot, "Till", 32)
	hoeIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	hoeIcon.Position = UDim2.fromScale(0.5, 0.5)
	local quickSlotCorner = Instance.new("UICorner")
	quickSlotCorner.CornerRadius = UDim.new(0, 12)
	quickSlotCorner.Parent = quickSlot

	local card = Instance.new("Frame")
	card.Name = "InventoryPanel"
	card.AnchorPoint = Vector2.new(0, 0.5)
	card.Position = UDim2.new(0.02, 0, 0.52, 0)
	card.Size = UDim2.new(0.34, 0, 0.58, 0)
	card.BackgroundColor3 = Color3.fromRGB(38, 76, 57)
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	panel = card

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(240, 280)
	sizeConstraint.MaxSize = Vector2.new(340, 400)
	sizeConstraint.Parent = card
	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 18)
	cardCorner.Parent = card

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.new(0, 12, 0, 8)
	title.Size = UDim2.new(1, -64, 0, 28)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.Text = "Inventory"
	title.TextColor3 = Color3.fromRGB(255, 246, 221)
	title.TextSize = 18
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = card

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseInventory"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -8, 0, 8)
	closeButton.Size = UDim2.fromOffset(32, 32)
	closeButton.BackgroundColor3 = Color3.fromRGB(183, 91, 70)
	closeButton.BorderSizePixel = 0
	closeButton.Font = Enum.Font.GothamBold
	closeButton.Text = "X"
	closeButton.TextColor3 = Color3.new(1, 1, 1)
	closeButton.TextSize = 14
	closeButton.Parent = card
	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(0, 12)
	closeCorner.Parent = closeButton

	local list = Instance.new("ScrollingFrame")
	list.Name = "Items"
	list.Position = UDim2.new(0, 10, 0, 46)
	list.Size = UDim2.new(1, -20, 1, -56)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 5
	list.CanvasSize = UDim2.new()
	list.Parent = card
	itemList = list

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, GRID_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	sectionLayout = layout
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		list.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 12)
	end)

	local backpack = player:WaitForChild("Backpack")
	watchToolContainer(backpack)
	if player.Character ~= nil then
		watchToolContainer(player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		watchToolContainer(character)
		task.defer(render)
	end)

	openButton.Activated:Connect(function()
		setOpen(panel ~= nil and not panel.Visible)
	end)
	quickSlot.Activated:Connect(togglePlotHoe)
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
