--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Crops = require(Shared:WaitForChild("Config"):WaitForChild("Crops"))
local FarmConfig = require(Shared:WaitForChild("Config"):WaitForChild("Farm"))
local Levels = require(Shared:WaitForChild("Config"):WaitForChild("Levels"))
local Water = require(Shared:WaitForChild("Config"):WaitForChild("Water"))
local Growth = require(Shared:WaitForChild("Farm"):WaitForChild("Growth"))
local Tags = require(Shared:WaitForChild("Tags"))
local SharedNet = require(Shared:WaitForChild("Net"))

local player = Players.LocalPlayer
local FarmController = {}

local remotes = {
	FarmSync = SharedNet.GetRemoteEvent("FarmSync"),
	FarmResponse = SharedNet.GetRemoteEvent("FarmResponse"),
	RequestFarmSync = SharedNet.GetRemoteEvent("RequestFarmSync"),
	RequestTill = SharedNet.GetRemoteEvent("RequestTill"),
	RequestPlant = SharedNet.GetRemoteEvent("RequestPlant"),
	RequestWater = SharedNet.GetRemoteEvent("RequestWater"),
	RequestHarvest = SharedNet.GetRemoteEvent("RequestHarvest"),
	RequestPump = SharedNet.GetRemoteEvent("RequestPump"),
	RequestBuySeeds = SharedNet.GetRemoteEvent("RequestBuySeeds"),
}

type View = "Closed" | "Plot" | "SeedShop" | "Borewell"
type Visual = {
	Signature: string,
	Model: Model,
}

local snapshot: any = nil
local activeView: View = "Closed"
local selectedPlotIndex: number? = nil
local lastMessage = ""
local plotAccessMessage: string? = nil
local serverTimeOffset = 0
local screenGui: ScreenGui? = nil
local panel: Frame? = nil
local titleLabel: TextLabel? = nil
local statusLabel: TextLabel? = nil
local actionList: ScrollingFrame? = nil
local connectedPrompts: { [ProximityPrompt]: boolean } = {}
local visuals: { [number]: Visual } = {}

local function closeMenu()
	activeView = "Closed"
	selectedPlotIndex = nil
	plotAccessMessage = nil
	if panel ~= nil then
		panel.Visible = false
	end
end

local function clearButtons()
	if actionList == nil then
		return
	end
	for _, child in actionList:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	actionList.CanvasPosition = Vector2.zero
end

local function makeButton(text: string, enabled: boolean, callback: (() -> ())?)
	if actionList == nil then
		return
	end
	local button = Instance.new("TextButton")
	button.Name = "FarmAction"
	button.Size = UDim2.new(1, -8, 0, 48)
	button.BackgroundColor3 = if enabled then Color3.fromRGB(70, 145, 92) else Color3.fromRGB(79, 91, 83)
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.Text = text
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.TextSize = 16
	button.TextWrapped = true
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.Parent = actionList

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = button

	if enabled and callback ~= nil then
		button.Activated:Connect(callback)
	end

	local layout = actionList:FindFirstChildOfClass("UIListLayout")
	if layout ~= nil then
		actionList.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 8)
	end
end

local function updateStatus()
	if statusLabel == nil then
		return
	end
	statusLabel.Text = lastMessage
end

local function currentPlotData(plotIndex: number): any
	if snapshot == nil then
		return nil
	end
	return snapshot.Plots[tostring(plotIndex)]
end

local function getLocalStage(plotData: any): (string, number)
	if plotData == nil then
		return "Empty", 0
	end
	local cropId = plotData.CropId
	local cropConfig = if typeof(cropId) == "string" then Crops[cropId] else nil
	local stage, progress, invalid = Growth.GetStage(
		plotData,
		os.time() + serverTimeOffset,
		cropConfig
	)
	if invalid then
		return "Invalid", 0
	end
	return stage, progress
end

local function sendPlotAction(stage: string, plotIndex: number)
	if stage == "Empty" then
		remotes.RequestTill:FireServer(plotIndex)
	elseif stage == "Planted" then
		remotes.RequestWater:FireServer(plotIndex)
	elseif stage == "Ready" then
		remotes.RequestHarvest:FireServer(plotIndex)
	end
end

local function renderPlotMenu()
	if panel == nil or titleLabel == nil then
		return
	end
	panel.Visible = true
	activeView = "Plot"
	clearButtons()

	local plotIndex = selectedPlotIndex
	if plotIndex == nil then
		closeMenu()
		return
	end
	titleLabel.Text = string.format("Farm Plot %d", plotIndex)

	if plotAccessMessage ~= nil then
		makeButton(plotAccessMessage, false, nil)
	else
		local plotData = currentPlotData(plotIndex)
		local stage = getLocalStage(plotData)
		if stage == "Empty" then
			makeButton("Till soil", true, function()
				sendPlotAction(stage, plotIndex)
			end)
		elseif stage == "Tilled" then
			makeButton("Choose a seed to plant", false, nil)
			local seeds = if snapshot ~= nil then snapshot.Seeds else {}
			for cropId, cropConfig in pairs(Crops) do
				local requiredLevel = Levels.CropUnlocks[cropId]
				local unlocked = typeof(requiredLevel) == "number"
					and snapshot ~= nil
					and snapshot.Level >= requiredLevel
				local count = seeds[cropId] or 0
				local text = string.format("%s  ·  Seeds: %d", cropId, count)
				if not unlocked then
					text = string.format("%s  ·  Unlocks at level %d", cropId, requiredLevel or 1)
				end
				makeButton(text, unlocked and count > 0, function()
					remotes.RequestPlant:FireServer(plotIndex, cropId)
				end)
			end
		elseif stage == "Planted" then
			makeButton("Water crop", true, function()
				sendPlotAction(stage, plotIndex)
			end)
		elseif stage == "Growing" then
			makeButton("Growing — come back when ready", false, nil)
		elseif stage == "Ready" then
			makeButton("Harvest crop", true, function()
				sendPlotAction(stage, plotIndex)
			end)
		else
			makeButton("Plot data needs refreshing", false, nil)
		end
	end

	makeButton("Close", true, closeMenu)
	updateStatus()
end

local function renderSeedShop()
	if panel == nil or titleLabel == nil then
		return
	end
	panel.Visible = true
	activeView = "SeedShop"
	selectedPlotIndex = nil
	clearButtons()
	titleLabel.Text = "Seed Shop"

	for cropId, cropConfig in pairs(Crops) do
		local requiredLevel = Levels.CropUnlocks[cropId]
		local unlocked = snapshot ~= nil
			and typeof(requiredLevel) == "number"
			and snapshot.Level >= requiredLevel
		local seedCount = if snapshot ~= nil then snapshot.Seeds[cropId] or 0 else 0
		local text = if unlocked
			then string.format("%s seed  ·  %d Coins  ·  Owned: %d", cropId, cropConfig.SeedCost, seedCount)
			else string.format("%s seed  ·  Unlocks at level %d", cropId, requiredLevel or 1)
		makeButton(text, unlocked, function()
			remotes.RequestBuySeeds:FireServer(cropId)
		end)
	end

	makeButton("Close", true, closeMenu)
	updateStatus()
end

local function renderBorewell()
	if panel == nil or titleLabel == nil then
		return
	end
	panel.Visible = true
	activeView = "Borewell"
	selectedPlotIndex = nil
	clearButtons()
	titleLabel.Text = "Borewell"

	local units = if snapshot ~= nil then snapshot.WaterUnits else 0
	local capacity = if snapshot ~= nil then snapshot.WaterCapacity else Water.TankCapacity
	makeButton(string.format("Pump water  ·  %d / %d", units, capacity), units < capacity, function()
		remotes.RequestPump:FireServer()
	end)
	makeButton("Close", true, closeMenu)
	updateStatus()
end

local function renderActiveView()
	if activeView == "Plot" then
		renderPlotMenu()
	elseif activeView == "SeedShop" then
		renderSeedShop()
	elseif activeView == "Borewell" then
		renderBorewell()
	end
end

local function getTaggedSlot(instance: Instance): Instance?
	local current: Instance? = instance
	while current ~= nil do
		if CollectionService:HasTag(current, Tags.FarmPlotSlot) then
			return current
		end
		current = current.Parent
	end
	return nil
end

local function getOwnedPlot(index: number): BasePart?
	local slotId = player:GetAttribute("FarmSlotId")
	if typeof(slotId) ~= "number" then
		return nil
	end
	for _, instance in CollectionService:GetTagged(Tags.FarmPlot) do
		if instance:IsA("BasePart") and instance:GetAttribute("PlotIndex") == index then
			local slot = getTaggedSlot(instance)
			if slot ~= nil and slot:GetAttribute("SlotId") == slotId then
				return instance
			end
		end
	end
	return nil
end

local function removeVisual(index: number)
	local visual = visuals[index]
	if visual ~= nil then
		visual.Model:Destroy()
		visuals[index] = nil
	end
end

local function addPlantPart(
	model: Model,
	name: string,
	size: Vector3,
	position: Vector3,
	color: Color3,
	shape: Enum.PartType
)
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Position = position
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Parent = model
end

local function createVisual(index: number, plot: BasePart, stage: string, cropId: string?)
	removeVisual(index)
	if stage == "Empty" or stage == "Invalid" then
		return
	end

	local assets = ReplicatedStorage:FindFirstChild("Assets")
	local cropAssets = assets and assets:FindFirstChild("Crops")
	local cropFolder = cropAssets and cropAssets:FindFirstChild(cropId or "")
	local stageFolder = cropFolder and cropFolder:FindFirstChild(stage)
	local template: Model? = nil
	if stageFolder ~= nil then
		template = if stageFolder:IsA("Model") then stageFolder else stageFolder:FindFirstChildWhichIsA("Model")
	end
	if template ~= nil then
		local cropModel = template:Clone()
		cropModel.Name = "LocalFarmVisual"
		local _, originalBounds = cropModel:GetBoundingBox()
		if originalBounds.Y > 0 then
			local scaleFactor = math.clamp(
				plot.Size.X * FarmConfig.TargetPlantHeightRatio / originalBounds.Y,
				FarmConfig.MinAssetScale,
				FarmConfig.MaxAssetScale
			)
			cropModel:ScaleTo(cropModel:GetScale() * scaleFactor)
		end
		for _, descendant in cropModel:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.Anchored = true
				descendant.CanCollide = false
				descendant.CanTouch = false
				descendant.CanQuery = false
			end
		end
		local pivot = cropModel:GetPivot()
		local boundsCFrame, boundsSize = cropModel:GetBoundingBox()
		local bottomOffset = boundsCFrame.Position.Y - boundsSize.Y * 0.5 - pivot.Position.Y
		local targetPivotY = plot.Position.Y + plot.Size.Y * 0.5 + 0.06 - bottomOffset
		cropModel:PivotTo(CFrame.new(plot.Position.X, targetPivotY, plot.Position.Z) * pivot.Rotation)
		cropModel.Parent = Workspace
		visuals[index] = {
			Signature = stage .. ":" .. tostring(cropId),
			Model = cropModel,
		}
		return
	end

	local model = Instance.new("Model")
	model.Name = "LocalFarmVisual"
	local surfaceY = plot.Position.Y + plot.Size.Y * 0.5

	addPlantPart(
		model,
		"Soil",
		Vector3.new(plot.Size.X * 0.86, 0.08, plot.Size.Z * 0.86),
		Vector3.new(plot.Position.X, surfaceY + 0.05, plot.Position.Z),
		Color3.fromRGB(105, 70, 48),
		Enum.PartType.Block
	)

	if stage == "Planted" then
		addPlantPart(
			model,
			"Seed",
			Vector3.new(0.16, 0.12, 0.16),
			Vector3.new(plot.Position.X, surfaceY + 0.16, plot.Position.Z),
			Color3.fromRGB(84, 58, 38),
			Enum.PartType.Ball
		)
	elseif stage == "Seedling" then
		local center = Vector3.new(plot.Position.X, surfaceY + 0.23, plot.Position.Z)
		addPlantPart(
			model,
			"SeedlingLeft",
			Vector3.new(0.28, 0.14, 0.18),
			center + Vector3.new(-0.1, 0.06, 0),
			Color3.fromRGB(95, 173, 78),
			Enum.PartType.Ball
		)
		addPlantPart(
			model,
			"SeedlingRight",
			Vector3.new(0.28, 0.14, 0.18),
			center + Vector3.new(0.1, 0.06, 0),
			Color3.fromRGB(115, 188, 80),
			Enum.PartType.Ball
		)
	elseif stage == "Growing" or stage == "Ready" then
		local center = Vector3.new(plot.Position.X, surfaceY + 0.42, plot.Position.Z)
		local stemHeight = if stage == "Ready" then 1.15 else 0.75
		addPlantPart(
			model,
			"Stem",
			Vector3.new(0.18, stemHeight, 0.18),
			center + Vector3.new(0, stemHeight * 0.5, 0),
			Color3.fromRGB(66, 143, 73),
			Enum.PartType.Block
		)
		addPlantPart(
			model,
			"LeafLeft",
			Vector3.new(0.58, 0.2, 0.32),
			center + Vector3.new(-0.2, stemHeight * 0.55, 0),
			Color3.fromRGB(90, 177, 80),
			Enum.PartType.Ball
		)
		addPlantPart(
			model,
			"LeafRight",
			Vector3.new(0.58, 0.2, 0.32),
			center + Vector3.new(0.2, stemHeight * 0.72, 0),
			Color3.fromRGB(112, 190, 83),
			Enum.PartType.Ball
		)
		if stage == "Ready" then
			local fruitColor = if cropId == "Radish" then Color3.fromRGB(225, 83, 91) else Color3.fromRGB(236, 181, 65)
			addPlantPart(
				model,
				"Crop",
				Vector3.new(0.5, 0.5, 0.5),
				center + Vector3.new(0, 0.3, 0),
				fruitColor,
				Enum.PartType.Ball
			)
		end
	end

	model.Parent = Workspace
	visuals[index] = {
		Signature = stage .. ":" .. tostring(cropId),
		Model = model,
	}
end

local function refreshVisuals()
	if snapshot == nil then
		for index in pairs(visuals) do
			removeVisual(index)
		end
		return
	end

	for index = 1, snapshot.PlotsOwned do
		local plot = getOwnedPlot(index)
		if plot ~= nil then
			local plotData = currentPlotData(index)
			local stage, progress = getLocalStage(plotData)
			if stage == "Growing" then
				stage = if progress < 0.5 then "Seedling" else "Growing"
			end
			local cropId = if plotData ~= nil then plotData.CropId else nil
			local signature = stage .. ":" .. tostring(cropId)
			local current = visuals[index]
			if stage == "Empty" or stage == "Invalid" then
				removeVisual(index)
			elseif current == nil or current.Signature ~= signature then
				createVisual(index, plot, stage, cropId)
			end
		else
			removeVisual(index)
		end
	end
end

local function openPrompt(prompt: ProximityPrompt)
	local promptType = prompt:GetAttribute("FarmPromptType")
	if promptType == "Plot" then
		local plot = prompt.Parent
		while plot ~= nil and not CollectionService:HasTag(plot, Tags.FarmPlot) do
			plot = plot.Parent
		end
		local index = if plot then plot:GetAttribute("PlotIndex") else nil
		if typeof(index) == "number" then
			selectedPlotIndex = index
			local slot = if plot then getTaggedSlot(plot) else nil
			local farmSlotId = if snapshot ~= nil then snapshot.SlotId else player:GetAttribute("FarmSlotId")
			if typeof(farmSlotId) ~= "number" or snapshot == nil then
				plotAccessMessage = "Your farm is still loading."
			elseif slot == nil or slot:GetAttribute("SlotId") ~= farmSlotId then
				plotAccessMessage = "This plot belongs to another player's farm."
			elseif index > snapshot.PlotsOwned then
				plotAccessMessage = "This plot is locked."
			else
				plotAccessMessage = nil
			end
			lastMessage = ""
			renderPlotMenu()
		end
	elseif promptType == "SeedShop" then
		lastMessage = ""
		renderSeedShop()
	elseif promptType == "Borewell" then
		lastMessage = ""
		renderBorewell()
	end
end

local function attachPrompts(instance: Instance)
	local function attach(prompt: Instance)
		if not prompt:IsA("ProximityPrompt") or connectedPrompts[prompt] then
			return
		end
		connectedPrompts[prompt] = true
		prompt.Triggered:Connect(function()
			openPrompt(prompt)
		end)
	end

	for _, descendant in instance:GetDescendants() do
		attach(descendant)
	end
	instance.DescendantAdded:Connect(attach)
	if instance:IsA("ProximityPrompt") then
		attach(instance)
	end
end

local function createInterface()
	local playerGui = player:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("KingdomFarmGui")
	if existing ~= nil then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "KingdomFarmGui"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.DisplayOrder = 20
	gui.Parent = playerGui
	screenGui = gui

	local card = Instance.new("Frame")
	card.Name = "FarmPanel"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 0.96, 0)
	card.Size = UDim2.new(0.88, 0, 0, 350)
	card.BackgroundColor3 = Color3.fromRGB(38, 76, 57)
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	panel = card

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(280, 300)
	sizeConstraint.MaxSize = Vector2.new(440, 460)
	sizeConstraint.Parent = card

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 18)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(236, 221, 175)
	stroke.Transparency = 0.35
	stroke.Thickness = 2
	stroke.Parent = card

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.new(0, 16, 0, 12)
	title.Size = UDim2.new(1, -32, 0, 32)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.Text = "Farm"
	title.TextColor3 = Color3.fromRGB(255, 246, 221)
	title.TextSize = 21
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = card
	titleLabel = title

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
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
	closeButton.Activated:Connect(closeMenu)

	local status = Instance.new("TextLabel")
	status.Name = "Status"
	status.Position = UDim2.new(0, 16, 0, 50)
	status.Size = UDim2.new(1, -32, 0, 28)
	status.BackgroundTransparency = 1
	status.Font = Enum.Font.Gotham
	status.Text = ""
	status.TextColor3 = Color3.fromRGB(242, 223, 175)
	status.TextSize = 14
	status.TextWrapped = true
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.Parent = card
	statusLabel = status

	local list = Instance.new("ScrollingFrame")
	list.Name = "ActionList"
	list.Position = UDim2.new(0, 12, 0, 84)
	list.Size = UDim2.new(1, -24, 1, -96)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 5
	list.CanvasSize = UDim2.new()
	list.Parent = card
	actionList = list

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		list.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 8)
	end)
end

function FarmController.Init()
	createInterface()

	remotes.FarmSync.OnClientEvent:Connect(function(newSnapshot)
		snapshot = newSnapshot
		serverTimeOffset = if typeof(snapshot.ServerTime) == "number" then snapshot.ServerTime - os.time() else 0
		refreshVisuals()
		renderActiveView()
	end)
	remotes.FarmResponse.OnClientEvent:Connect(function(response)
		if typeof(response) == "table" and typeof(response.reason) == "string" then
			lastMessage = response.reason
			updateStatus()
		end
	end)

	for _, tag in { Tags.FarmPlot, Tags.Borewell, Tags.SeedShop } do
		for _, instance in CollectionService:GetTagged(tag) do
			attachPrompts(instance)
		end
		CollectionService:GetInstanceAddedSignal(tag):Connect(attachPrompts)
	end
end

function FarmController.Start()
	remotes.RequestFarmSync:FireServer()
	task.spawn(function()
		while screenGui ~= nil and screenGui.Parent ~= nil do
			task.wait(FarmConfig.VisualRefreshSeconds)
			refreshVisuals()
		end
	end)
end

return FarmController
