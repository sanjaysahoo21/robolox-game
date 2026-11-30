--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Crops = require(Shared:WaitForChild("Config"):WaitForChild("Crops"))
local FarmConfig = require(Shared:WaitForChild("Config"):WaitForChild("Farm"))
local Levels = require(Shared:WaitForChild("Config"):WaitForChild("Levels"))
local Water = require(Shared:WaitForChild("Config"):WaitForChild("Water"))
local Format = require(Shared:WaitForChild("Format"))
local Growth = require(Shared:WaitForChild("Farm"):WaitForChild("Growth"))
local Tags = require(Shared:WaitForChild("Tags"))
local SharedNet = require(Shared:WaitForChild("Net"))
local IconFactory = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("IconFactory"))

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

type View = "Closed" | "Plot" | "SeedShop"
type GuideAction = "None" | "Water" | "Pump" | "Harvest"
type Visual = {
	Signature: string,
	Model: Model,
}
type PlantTimer = {
	Gui: BillboardGui,
	Label: TextLabel,
	Plot: BasePart,
	SlotId: number,
	PlotIndex: number,
}
type PlotSurfaceStyle = {
	Material: Enum.Material,
	Color: Color3,
}
type AnimationJoint = Motor6D | AnimationConstraint

local snapshot: any = nil
local activeView: View = "Closed"
local selectedPlotIndex: number? = nil
local selectedPlotSlotId: number? = nil
local lastMessage = ""
local plotAccessMessage: string? = nil
local serverTimeOffset = 0
local screenGui: ScreenGui? = nil
local panel: Frame? = nil
local titleLabel: TextLabel? = nil
local statusLabel: TextLabel? = nil
local actionList: ScrollingFrame? = nil
local plotGuide: Frame? = nil
local plotGuideLabel: TextLabel? = nil
local plotGuideActionButton: TextButton? = nil
local plotHighlight: Highlight? = nil
local plotTargetMarker: BillboardGui? = nil
local plotTargetMarkerLabel: TextLabel? = nil
local guideAction: GuideAction = "None"
local guideActionSlotId: number? = nil
local guideActionPlotIndex: number? = nil
local transientGuideText = ""
local transientGuideExpiresAt = 0
local transientGuideTarget: BasePart? = nil
local guideFeedback = ""
local guideFeedbackExpiresAt = 0
local connectedPrompts: { [ProximityPrompt]: boolean } = {}
local connectedTools: { [Tool]: boolean } = {}
local visuals: { [string]: Visual } = {}
local plantTimers: { [string]: PlantTimer } = {}
local originalPlotSurfaces: { [BasePart]: PlotSurfaceStyle } = {}
local PLOT_HOE_TOOL_NAME = "PlotHoe"
local tillingConnection: RBXScriptConnection? = nil
local cropColors: { [string]: Color3 } = {
	Radish = Color3.fromRGB(221, 78, 82),
	Wheat = Color3.fromRGB(224, 180, 78),
	Carrot = Color3.fromRGB(235, 134, 57),
	Potato = Color3.fromRGB(154, 111, 73),
	Tomato = Color3.fromRGB(207, 63, 54),
	Pumpkin = Color3.fromRGB(223, 126, 48),
	GoldenMelon = Color3.fromRGB(234, 194, 66),
}

local function closeMenu()
	activeView = "Closed"
	selectedPlotIndex = nil
	selectedPlotSlotId = nil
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
		if child:IsA("TextButton") or child.Name == "SeedPurchaseRow" then
			child:Destroy()
		end
	end
	actionList.CanvasPosition = Vector2.zero
end

local function makeButton(text: string, enabled: boolean, callback: (() -> ())?, iconKind: string?, iconColor: Color3?)
	if actionList == nil then
		return
	end
	local button = Instance.new("TextButton")
	button.Name = "FarmAction"
	button.Size = UDim2.new(1, -8, 0, 42)
	button.BackgroundColor3 = if enabled then Color3.fromRGB(70, 145, 92) else Color3.fromRGB(79, 91, 83)
	button.BorderSizePixel = 0
	button.Text = text
	button.TextTransparency = 1
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Active = enabled
	button.AutoButtonColor = enabled
	button.Parent = actionList

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = button

	local textLabel = Instance.new("TextLabel")
	textLabel.Name = "ActionLabel"
	textLabel.Position = if iconKind ~= nil then UDim2.new(0, 42, 0, 0) else UDim2.new(0, 8, 0, 0)
	textLabel.Size = if iconKind ~= nil then UDim2.new(1, -50, 1, 0) else UDim2.new(1, -16, 1, 0)
	textLabel.BackgroundTransparency = 1
	textLabel.Font = Enum.Font.GothamBold
	textLabel.Text = text
	textLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	textLabel.TextSize = 14
	textLabel.TextWrapped = true
	textLabel.TextXAlignment = if iconKind ~= nil then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	textLabel.Parent = button

	if iconKind ~= nil then
		local icon = IconFactory.Create(button, iconKind, 28, iconColor)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 6, 0.5, 0)
	end

	if enabled and callback ~= nil then
		button.Activated:Connect(callback)
	end

	local layout = actionList:FindFirstChildOfClass("UIListLayout")
	if layout ~= nil then
		actionList.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 8)
	end
end

local function makeSeedPurchaseRow(cropId: string, seedCount: number, coinCost: number, diamondCost: number)
	if actionList == nil then
		return
	end

	local row = Instance.new("Frame")
	row.Name = "SeedPurchaseRow"
	row.Size = UDim2.new(1, -8, 0, 48)
	row.BackgroundColor3 = Color3.fromRGB(239, 230, 199)
	row.BorderSizePixel = 0
	row.Parent = actionList
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = row

	local cropIcon = IconFactory.Create(row, "Crop", 28, cropColors[cropId])
	cropIcon.AnchorPoint = Vector2.new(0, 0.5)
	cropIcon.Position = UDim2.new(0, 5, 0.5, 0)

	local cropLabel = Instance.new("TextLabel")
	cropLabel.Name = "CropName"
	cropLabel.Position = UDim2.new(0, 36, 0, 0)
	cropLabel.Size = UDim2.new(1, -160, 1, 0)
	cropLabel.BackgroundTransparency = 1
	cropLabel.Font = Enum.Font.GothamBold
	cropLabel.Text = string.format("%s  x%d", cropId, seedCount)
	cropLabel.TextColor3 = Color3.fromRGB(63, 76, 57)
	cropLabel.TextSize = 12
	cropLabel.TextTruncate = Enum.TextTruncate.AtEnd
	cropLabel.TextXAlignment = Enum.TextXAlignment.Left
	cropLabel.Parent = row

	local function addPurchaseButton(currency: string, cost: number, iconKind: string, xOffset: number)
		local button = Instance.new("TextButton")
		button.Name = "BuyWith" .. currency
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, xOffset, 0.5, 0)
		button.Size = UDim2.fromOffset(58, 32)
		button.BackgroundColor3 = if currency == "Coins"
			then Color3.fromRGB(87, 155, 79)
			else Color3.fromRGB(67, 117, 181)
		button.BorderSizePixel = 0
		button.Text = ""
		button.Parent = row

		local buttonCorner = Instance.new("UICorner")
		buttonCorner.CornerRadius = UDim.new(0, 9)
		buttonCorner.Parent = button

		local icon = IconFactory.Create(button, iconKind, 20)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 3, 0.5, 0)

		local priceLabel = Instance.new("TextLabel")
		priceLabel.Name = "Price"
		priceLabel.Position = UDim2.new(0, 23, 0, 0)
		priceLabel.Size = UDim2.new(1, -25, 1, 0)
		priceLabel.BackgroundTransparency = 1
		priceLabel.Font = Enum.Font.GothamBold
		priceLabel.Text = Format.Compact(cost)
		priceLabel.TextColor3 = Color3.new(1, 1, 1)
		priceLabel.TextSize = 11
		priceLabel.TextTruncate = Enum.TextTruncate.AtEnd
		priceLabel.Parent = button

		button.Activated:Connect(function()
			remotes.RequestBuySeeds:FireServer(cropId, currency)
		end)
	end

	addPurchaseButton("Diamonds", diamondCost, "Diamond", -4)
	addPurchaseButton("Coins", coinCost, "Coin", -66)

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

local function getPlotKey(slotId: number, plotIndex: number): string
	return string.format("%d:%d", slotId, plotIndex)
end

local function currentPlotData(slotId: number, plotIndex: number): any
	if snapshot == nil then
		return nil
	end
	return snapshot.Plots[getPlotKey(slotId, plotIndex)]
end

local function getCropIds(): { string }
	local cropIds: { string } = {}
	for cropId in pairs(Crops) do
		table.insert(cropIds, cropId)
	end
	table.sort(cropIds)
	return cropIds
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

local function formatRemainingTime(seconds: number): string
	local remaining = math.max(0, math.ceil(seconds))
	local minutes = math.floor(remaining / 60)
	local secondsPart = remaining % 60
	return string.format("%d:%02d", minutes, secondsPart)
end

local function sendPlotAction(stage: string, slotId: number, plotIndex: number)
	if stage == "Empty" then
		remotes.RequestTill:FireServer(slotId, plotIndex)
	elseif stage == "Tilled" or stage == "Planted" then
		remotes.RequestWater:FireServer(slotId, plotIndex)
	elseif stage == "Ready" then
		remotes.RequestHarvest:FireServer(slotId, plotIndex)
	end
	closeMenu()
end

local function renderPlotMenu()
	if panel == nil or titleLabel == nil then
		return
	end
	panel.Visible = true
	activeView = "Plot"
	clearButtons()

	local plotIndex = selectedPlotIndex
	local slotId = selectedPlotSlotId
	if plotIndex == nil or slotId == nil then
		closeMenu()
		return
	end
	titleLabel.Text = string.format("Farm %d  ·  Plot %d", slotId, plotIndex)

	if plotAccessMessage ~= nil then
		makeButton(plotAccessMessage, false, nil)
	else
		local plotData = currentPlotData(slotId, plotIndex)
		local stage = getLocalStage(plotData)
		if stage == "Empty" then
			makeButton("Tap Plot Hoe in Inventory to equip, then activate beside this grass tile", false, nil, "Till")
		elseif stage == "Tilled" then
			local waterUnits = if snapshot ~= nil then snapshot.WaterUnits else 0
			makeButton("Water soil for 5-minute preparation", waterUnits > 0, function()
				sendPlotAction(stage, slotId, plotIndex)
			end, "Water")
			if waterUnits == 0 then
				makeButton("Pump water at a Borewell first", false, nil, "Water")
			end
		elseif stage == "Preparing" then
			local readyAt = if plotData ~= nil then plotData.PreparationReadyAt else nil
			local remaining = if typeof(readyAt) == "number"
				then readyAt - (os.time() + serverTimeOffset)
				else FarmConfig.PlotPreparationTimeSeconds
			makeButton("Soil preparation  -  " .. formatRemainingTime(remaining), false, nil, "Clock")
			makeButton("Planting unlocks when this timer reaches 0:00", false, nil, "Seed")
		elseif stage == "Prepared" then
			makeButton("Choose a crop", false, nil, "Seed")
			local seeds = if snapshot ~= nil then snapshot.Seeds else {}
			local availableSeeds = 0
			for _, cropId in ipairs(getCropIds()) do
				local requiredLevel = Levels.CropUnlocks[cropId]
				local unlocked = typeof(requiredLevel) == "number"
					and snapshot ~= nil
					and snapshot.Level >= requiredLevel
				local count = seeds[cropId] or 0
				if unlocked and count > 0 then
					availableSeeds += 1
					makeButton(cropId, true, function()
						remotes.RequestPlant:FireServer(slotId, plotIndex, cropId)
					end, "Crop", cropColors[cropId])
				end
			end
			if availableSeeds == 0 then
				makeButton("Buy seeds at the Seed Shop", false, nil, "Seed")
			end
		elseif stage == "Planted" then
			makeButton("Water", true, function()
				sendPlotAction(stage, slotId, plotIndex)
			end, "Water")
		elseif stage == "Growing" then
			local cropId = if plotData ~= nil then plotData.CropId else nil
			local cropColor = if typeof(cropId) == "string" then cropColors[cropId] else nil
			makeButton("Growing", false, nil, "Crop", cropColor)
		elseif stage == "Ready" then
			makeButton("Harvest", true, function()
				sendPlotAction(stage, slotId, plotIndex)
			end, "Harvest")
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
	selectedPlotSlotId = nil
	clearButtons()
	titleLabel.Text = "Seed Shop"

	for _, cropId in ipairs(getCropIds()) do
		local cropConfig = Crops[cropId]
		local requiredLevel = Levels.CropUnlocks[cropId]
		local unlocked = snapshot ~= nil
			and typeof(requiredLevel) == "number"
			and snapshot.Level >= requiredLevel
		local seedCount = if snapshot ~= nil then snapshot.Seeds[cropId] or 0 else 0
		if unlocked then
			makeSeedPurchaseRow(cropId, seedCount, cropConfig.SeedCost, cropConfig.DiamondSeedCost)
		end
	end

	makeButton("Close", true, closeMenu)
	updateStatus()
end

local function renderActiveView()
	if activeView == "Plot" then
		renderPlotMenu()
	elseif activeView == "SeedShop" then
		renderSeedShop()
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

local function getGuidedPlot(): (number?, number?, BasePart?, number?, string?)
	if snapshot == nil then
		return nil, nil, nil, nil, nil
	end
	local character = player.Character
	local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
	if root == nil or not root:IsA("BasePart") then
		return nil, nil, nil, nil, nil
	end

	local bestSlotId: number? = nil
	local bestIndex: number? = nil
	local bestPlot: BasePart? = nil
	local bestStage: string? = nil
	local bestPriority = math.huge
	local bestDistance = math.huge
	for _, instance in CollectionService:GetTagged(Tags.FarmPlot) do
		if instance:IsA("BasePart") then
			local slot = getTaggedSlot(instance)
			local slotId = if slot ~= nil then slot:GetAttribute("SlotId") else nil
			local index = instance:GetAttribute("PlotIndex")
			if typeof(slotId) == "number"
				and slotId >= 1
				and slotId == math.floor(slotId)
				and typeof(index) == "number"
				and index >= 1
				and index <= snapshot.PlotsOwned
				and index == math.floor(index)
			then
				local stage = getLocalStage(currentPlotData(slotId, index))
				local priority = if stage == "Tilled" then 1
					elseif stage == "Prepared" then 2
					elseif stage == "Planted" then 3
					elseif stage == "Ready" then 4
					elseif stage == "Empty" then 5
					elseif stage == "Preparing" then 6
					elseif stage == "Growing" then 7
					else math.huge
				if priority < math.huge then
					local distance = (instance.Position - root.Position).Magnitude
					if priority < bestPriority or (priority == bestPriority and distance < bestDistance) then
						bestSlotId = slotId
						bestIndex = index
						bestPlot = instance
						bestStage = stage
						bestPriority = priority
						bestDistance = distance
					end
				end
			end
		end
	end
	local bestDistanceValue: number? = if bestIndex ~= nil then bestDistance else nil
	return bestSlotId, bestIndex, bestPlot, bestDistanceValue, bestStage
end

local function countMadePlots(slotId: number): number
	if snapshot == nil then
		return 0
	end
	local count = 0
	for index = 1, snapshot.PlotsOwned do
		if getLocalStage(currentPlotData(slotId, index)) ~= "Empty" then
			count += 1
		end
	end
	return count
end

local function getBorewellPart(instance: Instance): BasePart?
	if instance:IsA("BasePart") then
		return instance
	elseif instance:IsA("Model") and instance.PrimaryPart ~= nil then
		return instance.PrimaryPart
	end
	return instance:FindFirstChildWhichIsA("BasePart", true)
end

local function getNearestBorewell(root: BasePart): (BasePart?, number?)
	local nearestPart: BasePart? = nil
	local nearestDistance = math.huge
	for _, borewell in CollectionService:GetTagged(Tags.Borewell) do
		local part = getBorewellPart(borewell)
		if part ~= nil then
			local distance = (part.Position - root.Position).Magnitude
			if distance < nearestDistance then
				nearestPart = part
				nearestDistance = distance
			end
		end
	end
	return nearestPart, if nearestPart ~= nil then nearestDistance else nil
end

local function getScreenDirection(target: BasePart): string
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return "nearby"
	end
	local screenPosition = camera:WorldToViewportPoint(target.Position)
	local center = camera.ViewportSize * 0.5
	local horizontalOffset = screenPosition.X - center.X
	local verticalOffset = screenPosition.Y - center.Y
	if screenPosition.Z < 0 then
		horizontalOffset = -horizontalOffset
		verticalOffset = -verticalOffset
	end
	if math.abs(horizontalOffset) < 35 and math.abs(verticalOffset) < 35 then
		return "straight ahead"
	end

	local horizontal = if horizontalOffset < 0 then "left" else "right"
	local vertical = if verticalOffset < 0 then "ahead" else "behind"
	if math.abs(horizontalOffset) > math.abs(verticalOffset) * 1.4 then
		return horizontal
	elseif math.abs(verticalOffset) > math.abs(horizontalOffset) * 1.4 then
		return vertical
	end
	return vertical .. " and to your " .. horizontal
end

local function setGuideAction(
	action: GuideAction,
	label: string,
	enabled: boolean,
	slotId: number?,
	plotIndex: number?
)
	guideAction = action
	guideActionSlotId = slotId
	guideActionPlotIndex = plotIndex
	if plotGuideLabel ~= nil then
		plotGuideLabel.Size = if action == "None" then UDim2.new(1, -20, 1, 0) else UDim2.new(1, -96, 1, 0)
	end
	if plotGuideActionButton == nil then
		return
	end
	plotGuideActionButton.Visible = action ~= "None"
	plotGuideActionButton.Active = enabled
	plotGuideActionButton.AutoButtonColor = enabled
	plotGuideActionButton.BackgroundColor3 = if enabled
		then Color3.fromRGB(77, 142, 87)
		else Color3.fromRGB(91, 101, 90)
	plotGuideActionButton.Text = label
end

local function updatePlotPromptAction(plot: BasePart, stage: string)
	local actionText = if stage == "Empty" then "Till"
		elseif stage == "Tilled" or stage == "Planted" then "Water"
		elseif stage == "Prepared" then "Plant"
		elseif stage == "Ready" then "Harvest"
		else "Check"
	for _, descendant in plot:GetDescendants() do
		if descendant:IsA("ProximityPrompt") and descendant:GetAttribute("FarmPromptType") == "Plot" then
			descendant.ActionText = actionText
		end
	end
end

local function updatePlotGuide()
	if plotGuide == nil or plotGuideLabel == nil then
		return
	end
	local character = player.Character
	local equippedTool = if character ~= nil then character:FindFirstChild(PLOT_HOE_TOOL_NAME) else nil
	local isEquipped = equippedTool ~= nil and equippedTool:IsA("Tool")
	local showingTransientHint = os.clock() < transientGuideExpiresAt and transientGuideText ~= ""
	local showingFeedback = os.clock() < guideFeedbackExpiresAt and guideFeedback ~= ""
	if not isEquipped and not showingTransientHint and not showingFeedback then
		plotGuide.Visible = false
		setGuideAction("None", "", false, nil, nil)
		if plotHighlight ~= nil then
			plotHighlight.Enabled = false
			plotHighlight.Adornee = nil
		end
		if plotTargetMarker ~= nil then
			plotTargetMarker.Enabled = false
			plotTargetMarker.Adornee = nil
		end
		return
	end
	plotGuide.Visible = true
	if not isEquipped and showingTransientHint then
		plotGuideLabel.Text = transientGuideText
		if plotHighlight ~= nil then
			plotHighlight.Adornee = transientGuideTarget
			plotHighlight.Enabled = transientGuideTarget ~= nil
		end
		if plotTargetMarker ~= nil then
			plotTargetMarker.Adornee = transientGuideTarget
			plotTargetMarker.Enabled = transientGuideTarget ~= nil
		end
		if plotTargetMarkerLabel ~= nil then
			plotTargetMarkerLabel.Text = "NEXT STEP"
		end
		setGuideAction("None", "", false, nil, nil)
		return
	end
	if not isEquipped and showingFeedback then
		plotGuideLabel.Text = guideFeedback
		if plotHighlight ~= nil then
			plotHighlight.Enabled = false
			plotHighlight.Adornee = nil
		end
		if plotTargetMarker ~= nil then
			plotTargetMarker.Enabled = false
			plotTargetMarker.Adornee = nil
		end
		setGuideAction("None", "", false, nil, nil)
		return
	end
	if snapshot == nil then
		plotGuideLabel.Text = "Loading your farm..."
		setGuideAction("None", "", false, nil, nil)
		if plotHighlight ~= nil then
			plotHighlight.Enabled = false
			plotHighlight.Adornee = nil
		end
		if plotTargetMarker ~= nil then
			plotTargetMarker.Enabled = false
			plotTargetMarker.Adornee = nil
		end
		return
	end

	local slotId, index, plot, distance, stage = getGuidedPlot()
	if plot ~= nil and stage ~= nil then
		updatePlotPromptAction(plot, stage)
	end
	local markerTarget = plot
	local markerText = if stage == "Empty" then "TILL"
		elseif stage == "Tilled" or stage == "Planted" then "WATER"
		elseif stage == "Prepared" then "PLANT"
		elseif stage == "Ready" then "HARVEST"
		elseif stage == "Preparing" then "PREPARING"
		elseif stage == "Growing" then "GROWING"
		else "PLOT"
	local instruction = "No farm plots are available."
	local action: GuideAction = "None"
	local actionLabel = ""
	local actionEnabled = false
	local actionSlotId: number? = nil
	local actionPlotIndex: number? = nil

	if plot == nil or index == nil or slotId == nil or stage == nil then
		setGuideAction("None", "", false, nil, nil)
	else
		local waterUnits = if snapshot ~= nil then snapshot.WaterUnits else 0
		if (stage == "Tilled" or stage == "Planted") and waterUnits < 1 then
			local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
			local borewellPart: BasePart? = nil
			local borewellDistance: number? = nil
			if root ~= nil and root:IsA("BasePart") then
				borewellPart, borewellDistance = getNearestBorewell(root)
			end
			markerTarget = borewellPart
			markerText = "REFILL"
			instruction = if borewellPart ~= nil
				then string.format(
					"Farm %d · Plot %d needs water. The Borewell is %s.",
					slotId,
					index,
					getScreenDirection(borewellPart)
				)
				else string.format("Farm %d · Plot %d needs water, but no Borewell is available.", slotId, index)
			if borewellPart ~= nil and borewellDistance ~= nil then
				action = "Pump"
				actionLabel = "PUMP"
				actionEnabled = borewellDistance <= FarmConfig.InteractionRange
			end
		elseif distance ~= nil and distance > FarmConfig.InteractionRange then
			instruction = string.format(
				"Move %s toward highlighted Farm %d · Plot %d.",
				getScreenDirection(plot),
				slotId,
				index
			)
			if stage == "Tilled" or stage == "Planted" then
				action = "Water"
				actionLabel = "WATER"
			end
		elseif stage == "Empty" then
			instruction = string.format(
				"Farm %d · Plot %d · Hoe this grass (%d/%d made).",
				slotId,
				index,
				countMadePlots(slotId),
				snapshot.PlotsOwned
			)
		elseif stage == "Tilled" then
			instruction = string.format("Farm %d · Plot %d · Tap WATER to pour (%d left).", slotId, index, waterUnits)
			action = "Water"
			actionLabel = "WATER"
			actionEnabled = true
			actionSlotId = slotId
			actionPlotIndex = index
		elseif stage == "Planted" then
			instruction = string.format("Farm %d · Plot %d · Tap WATER for the crop (%d left).", slotId, index, waterUnits)
			action = "Water"
			actionLabel = "WATER"
			actionEnabled = true
			actionSlotId = slotId
			actionPlotIndex = index
		elseif stage == "Preparing" then
			local plotData = currentPlotData(slotId, index)
			local readyAt = if plotData ~= nil then plotData.PreparationReadyAt else nil
			local remaining = if typeof(readyAt) == "number"
				then readyAt - (os.time() + serverTimeOffset)
				else FarmConfig.PlotPreparationTimeSeconds
			instruction = string.format("Farm %d · Plot %d · Soil ready in %s.", slotId, index, formatRemainingTime(remaining))
		elseif stage == "Prepared" then
			instruction = string.format("Farm %d · Plot %d · Use the prompt to choose a seed.", slotId, index)
		elseif stage == "Ready" then
			instruction = string.format("Farm %d · Plot %d · Crop ready to harvest.", slotId, index)
			action = "Harvest"
			actionLabel = "HARVEST"
			actionEnabled = true
			actionSlotId = slotId
			actionPlotIndex = index
		elseif stage == "Growing" then
			instruction = string.format("Farm %d · Plot %d · Crop is growing; return when ready.", slotId, index)
		end
	end

	if plotHighlight ~= nil then
		plotHighlight.Adornee = markerTarget
		plotHighlight.Enabled = markerTarget ~= nil
	end
	if plotTargetMarker ~= nil then
		plotTargetMarker.Adornee = markerTarget
		plotTargetMarker.Enabled = markerTarget ~= nil
	end
	if plotTargetMarkerLabel ~= nil then
		plotTargetMarkerLabel.Text = markerText
	end
	if showingFeedback then
		plotGuideLabel.Text = guideFeedback
	else
		plotGuideLabel.Text = instruction
	end
	setGuideAction(action, actionLabel, actionEnabled, actionSlotId, actionPlotIndex)
end

local function showGuideHint(text: string, target: BasePart?, duration: number)
	transientGuideText = text
	transientGuideExpiresAt = os.clock() + duration
	transientGuideTarget = target
	updatePlotGuide()
end

local function stopTillingAnimation()
	if tillingConnection ~= nil then
		tillingConnection:Disconnect()
		tillingConnection = nil
	end
end

local function easeProgress(startTime: number, endTime: number, elapsed: number): number
	local progress = math.clamp((elapsed - startTime) / (endTime - startTime), 0, 1)
	return progress * progress * (3 - 2 * progress)
end

local function getTillingOffset(jointName: string, elapsed: number): CFrame
	local windup = easeProgress(0, 0.22, elapsed)
	local strike = easeProgress(0.22, 0.4, elapsed)
	local recovery = easeProgress(0.44, 0.94, elapsed)
	if jointName == "waist" then
		return CFrame.Angles(math.rad(-7 * windup - 8 * strike + 15 * recovery), 0, 0)
	elseif jointName == "neck" then
		return CFrame.Angles(math.rad(-4 * windup - 5 * strike + 9 * recovery), 0, 0)
	elseif jointName == "rightshoulder" then
		return CFrame.Angles(
			math.rad(-20 * windup + 75 * strike - 55 * recovery),
			0,
			math.rad(-8 * windup + 5 * strike + 3 * recovery)
		)
	elseif jointName == "rightelbow" then
		return CFrame.Angles(math.rad(12 * windup + 24 * strike - 36 * recovery), 0, 0)
	elseif jointName == "rightwrist" then
		return CFrame.Angles(math.rad(-8 * windup + 8 * strike), 0, math.rad(5 * windup - 5 * recovery))
	elseif jointName == "leftshoulder" then
		return CFrame.Angles(math.rad(8 * windup + 10 * strike - 18 * recovery), 0, math.rad(-6 * windup + 6 * recovery))
	elseif jointName == "leftelbow" then
		return CFrame.Angles(math.rad(6 * windup + 8 * strike - 14 * recovery), 0, 0)
	end
	return CFrame.new()
end

local function playTillingAnimation()
	stopTillingAnimation()
	local character = player.Character
	local humanoid = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
	if character == nil or humanoid == nil or humanoid.Health <= 0 then
		return
	end

	local joints: { [AnimationJoint]: string } = {}
	for _, descendant in ipairs(character:GetDescendants()) do
		if not descendant:IsA("Motor6D") and not descendant:IsA("AnimationConstraint") then
			continue
		end
		local jointName = string.lower(string.gsub(descendant.Name, " ", ""))
		if jointName == "waist"
			or jointName == "neck"
			or jointName == "rightshoulder"
			or jointName == "leftshoulder"
			or jointName == "rightelbow"
			or jointName == "leftelbow"
			or jointName == "rightwrist"
		then
			joints[descendant] = jointName
		end
	end
	if next(joints) == nil then
		warn("[FarmController] Cannot play tilling animation because no compatible character joints were found")
		return
	end

	local startedAt = os.clock()
	tillingConnection = RunService.PreSimulation:Connect(function()
		if character.Parent == nil or humanoid.Health <= 0 or player.Character ~= character then
			stopTillingAnimation()
			return
		end

		local elapsed = os.clock() - startedAt
		for joint, jointName in pairs(joints) do
			if joint.Parent ~= nil then
				joint.Transform = joint.Transform * getTillingOffset(jointName, elapsed)
			end
		end
		if elapsed >= 0.94 then
			stopTillingAnimation()
		end
	end)
end

local function connectPlotHoe(instance: Instance)
	if not instance:IsA("Tool") or instance.Name ~= PLOT_HOE_TOOL_NAME or connectedTools[instance] then
		return
	end
	connectedTools[instance] = true
	instance.Equipped:Connect(updatePlotGuide)
	instance.Unequipped:Connect(updatePlotGuide)
	instance.Activated:Connect(function()
		local slotId, plotIndex, _, distance, stage = getGuidedPlot()
		if plotIndex == nil or slotId == nil then
			lastMessage = "There are no available farm plots to work on."
			updateStatus()
			updatePlotGuide()
			return
		end
		if distance == nil or distance > FarmConfig.InteractionRange then
			lastMessage = "Move closer to the highlighted farm plot."
			updateStatus()
			return
		end
		if stage == "Empty" then
			playTillingAnimation()
			remotes.RequestTill:FireServer(slotId, plotIndex)
		elseif stage == "Tilled" or stage == "Planted" then
			if snapshot ~= nil and snapshot.WaterUnits < 1 then
				local character = player.Character
				local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
				local borewellPart: BasePart? = nil
				if root ~= nil and root:IsA("BasePart") then
					borewellPart = getNearestBorewell(root)
				end
				local hint = if borewellPart ~= nil
					then "Your water tank is empty. The Borewell is " .. getScreenDirection(borewellPart) .. "."
					else "Your water tank is empty, but no Borewell is available."
				showGuideHint(hint, borewellPart, 5)
			else
				remotes.RequestWater:FireServer(slotId, plotIndex)
				closeMenu()
			end
		elseif stage == "Ready" then
			remotes.RequestHarvest:FireServer(slotId, plotIndex)
			closeMenu()
		elseif stage == "Prepared" then
			selectedPlotIndex = plotIndex
			selectedPlotSlotId = slotId
			plotAccessMessage = nil
			lastMessage = ""
			renderPlotMenu()
		else
			showGuideHint("This plot is still being prepared or grown. Follow its progress above.", nil, 4)
		end
	end)
	if player.Character == instance.Parent then
		updatePlotGuide()
	end
end

local function watchTools(container: Instance)
	for _, child in container:GetChildren() do
		connectPlotHoe(child)
	end
	container.ChildAdded:Connect(connectPlotHoe)
end

local function removeVisual(key: string)
	local visual = visuals[key]
	if visual ~= nil then
		visual.Model:Destroy()
		visuals[key] = nil
	end
end

local function removePlantTimer(key: string)
	local timer = plantTimers[key]
	if timer ~= nil then
		timer.Gui:Destroy()
		plantTimers[key] = nil
	end
end

local function setPlotSurface(plot: BasePart, isGrass: boolean)
	local original = originalPlotSurfaces[plot]
	if original == nil then
		original = {
			Material = plot.Material,
			Color = plot.Color,
		}
		originalPlotSurfaces[plot] = original
	end

	if isGrass then
		plot.Material = Enum.Material.Grass
		plot.Color = Color3.fromRGB(102, 139, 77)
	else
		plot.Material = original.Material
		plot.Color = original.Color
	end
end

local function createPlantTimer(key: string, slotId: number, plotIndex: number, plot: BasePart): PlantTimer
	removePlantTimer(key)

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "LocalCropTimer"
	billboard.Adornee = plot
	billboard.Size = UDim2.fromOffset(154, 38)
	billboard.StudsOffset = Vector3.new(0, plot.Size.Y * 0.5 + 2.4, 0)
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.MaxDistance = 110
	billboard.Parent = plot

	local background = Instance.new("Frame")
	background.Name = "Background"
	background.Size = UDim2.fromScale(1, 1)
	background.BackgroundColor3 = Color3.fromRGB(39, 67, 45)
	background.BackgroundTransparency = 0.08
	background.BorderSizePixel = 0
	background.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = background

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(233, 207, 135)
	stroke.Transparency = 0.15
	stroke.Thickness = 1.5
	stroke.Parent = background

	local clockIcon = IconFactory.Create(background, "Clock", 30)
	clockIcon.AnchorPoint = Vector2.new(0, 0.5)
	clockIcon.Position = UDim2.new(0, 4, 0.5, 0)

	local label = Instance.new("TextLabel")
	label.Name = "TimeRemaining"
	label.Position = UDim2.new(0, 38, 0, 0)
	label.Size = UDim2.new(1, -42, 1, 0)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = ""
	label.TextColor3 = Color3.fromRGB(255, 247, 215)
	label.TextSize = 13
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = background

	local timer: PlantTimer = {
		Gui = billboard,
		Label = label,
		Plot = plot,
		SlotId = slotId,
		PlotIndex = plotIndex,
	}
	plantTimers[key] = timer
	return timer
end

local function updatePlantTimer(timer: PlantTimer, plotData: any)
	local stage = getLocalStage(plotData)
	if stage == "Planted" then
		timer.Label.Text = "WATER TO START"
		timer.Label.TextColor3 = Color3.fromRGB(221, 239, 209)
	elseif stage == "Growing" and typeof(plotData.ReadyAt) == "number" then
		local now = os.time() + serverTimeOffset
		timer.Label.Text = formatRemainingTime(plotData.ReadyAt - now)
		timer.Label.TextColor3 = Color3.fromRGB(255, 247, 215)
	elseif stage == "Ready" then
		timer.Label.Text = "READY!"
		timer.Label.TextColor3 = Color3.fromRGB(255, 226, 131)
	else
		timer.Label.Text = ""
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

local function createVisual(key: string, plot: BasePart, stage: string, cropId: string?)
	removeVisual(key)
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
		visuals[key] = {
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
	visuals[key] = {
		Signature = stage .. ":" .. tostring(cropId),
		Model = model,
	}
end

local function refreshVisuals()
	if snapshot == nil then
		for key in pairs(visuals) do
			removeVisual(key)
		end
		for key in pairs(plantTimers) do
			removePlantTimer(key)
		end
		return
	end

	local activeKeys: { [string]: boolean } = {}
	for _, instance in CollectionService:GetTagged(Tags.FarmPlot) do
		if instance:IsA("BasePart") then
			local slot = getTaggedSlot(instance)
			local slotId = if slot ~= nil then slot:GetAttribute("SlotId") else nil
			local plotIndex = instance:GetAttribute("PlotIndex")
			if typeof(slotId) == "number"
				and slotId >= 1
				and slotId == math.floor(slotId)
				and typeof(plotIndex) == "number"
				and plotIndex >= 1
				and plotIndex <= snapshot.PlotsOwned
				and plotIndex == math.floor(plotIndex)
			then
				local key = getPlotKey(slotId, plotIndex)
				activeKeys[key] = true
				local plotData = currentPlotData(slotId, plotIndex)
				local stage, progress = getLocalStage(plotData)
				setPlotSurface(instance, stage == "Empty")
				if stage == "Planted" or stage == "Growing" or stage == "Ready" then
					local timer = plantTimers[key]
					if timer == nil or timer.Plot ~= instance or timer.Gui.Parent ~= instance then
						timer = createPlantTimer(key, slotId, plotIndex, instance)
					end
					updatePlantTimer(timer, plotData)
				else
					removePlantTimer(key)
				end
				if stage == "Growing" then
					stage = if progress < 0.5 then "Seedling" else "Growing"
				end
				local cropId = if plotData ~= nil then plotData.CropId else nil
				local signature = stage .. ":" .. tostring(cropId)
				local current = visuals[key]
				if stage == "Empty" or stage == "Invalid" then
					removeVisual(key)
				elseif current == nil or current.Signature ~= signature then
					createVisual(key, instance, stage, cropId)
				end
			end
		end
	end

	for key in pairs(visuals) do
		if not activeKeys[key] then
			removeVisual(key)
		end
	end
	for key in pairs(plantTimers) do
		if not activeKeys[key] then
			removePlantTimer(key)
		end
	end
end

local function refreshPlantTimers()
	for key, timer in pairs(plantTimers) do
		local plotData = currentPlotData(timer.SlotId, timer.PlotIndex)
		local stage = getLocalStage(plotData)
		local hasPlant = stage == "Planted" or stage == "Growing" or stage == "Ready"
		if timer.Plot.Parent == nil or not hasPlant then
			removePlantTimer(key)
		else
			updatePlantTimer(timer, plotData)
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
			local slotId = if slot ~= nil then slot:GetAttribute("SlotId") else nil
			selectedPlotSlotId = if typeof(slotId) == "number"
				and slotId >= 1
				and slotId == math.floor(slotId)
				then slotId
				else nil
			if snapshot == nil then
				plotAccessMessage = "Your farm is still loading."
			elseif selectedPlotSlotId == nil then
				plotAccessMessage = "This farm plot is unavailable."
			elseif index > snapshot.PlotsOwned then
				plotAccessMessage = "This plot is locked."
			else
				plotAccessMessage = nil
			end
			lastMessage = ""
			if plotAccessMessage ~= nil or selectedPlotSlotId == nil or snapshot == nil then
				renderPlotMenu()
				return
			end

			local stage = getLocalStage(currentPlotData(selectedPlotSlotId, index))
			local plotPart = if plot ~= nil then getBorewellPart(plot) else nil
			if stage == "Empty" then
				local character = player.Character
				local equippedTool = if character ~= nil then character:FindFirstChild(PLOT_HOE_TOOL_NAME) else nil
				if equippedTool == nil or not equippedTool:IsA("Tool") then
					showGuideHint("Equip the Plot Hoe using its toolbar icon, then till this grass.", plotPart, 5)
				else
					playTillingAnimation()
					remotes.RequestTill:FireServer(selectedPlotSlotId, index)
					closeMenu()
				end
			elseif stage == "Tilled" or stage == "Planted" then
				if snapshot.WaterUnits < 1 then
					local character = player.Character
					local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
					local borewellPart: BasePart? = nil
					if root ~= nil and root:IsA("BasePart") then
						borewellPart = getNearestBorewell(root)
					end
					local hint = if borewellPart ~= nil
						then "Your water tank is empty. The Borewell is " .. getScreenDirection(borewellPart) .. "."
						else "Your water tank is empty, but no Borewell is available."
					showGuideHint(hint, borewellPart, 5)
				else
					remotes.RequestWater:FireServer(selectedPlotSlotId, index)
					closeMenu()
				end
			elseif stage == "Ready" then
				remotes.RequestHarvest:FireServer(selectedPlotSlotId, index)
				closeMenu()
			elseif stage == "Prepared" then
				renderPlotMenu()
			else
				showGuideHint("This plot is still being prepared or grown. Follow its progress above.", plotPart, 4)
			end
		end
	elseif promptType == "SeedShop" then
		lastMessage = ""
		renderSeedShop()
	elseif promptType == "Borewell" then
		lastMessage = ""
		remotes.RequestPump:FireServer()
		closeMenu()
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

local function attachFarmPlot(instance: Instance)
	attachPrompts(instance)
	if instance:IsA("BasePart") then
		setPlotSurface(instance, true)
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

	local guide = Instance.new("Frame")
	guide.Name = "PlotToolGuide"
	guide.AnchorPoint = Vector2.new(0.5, 0)
	guide.Position = UDim2.new(0.5, 0, 0.075, 0)
	guide.Size = UDim2.new(0.9, 0, 0, 46)
	guide.BackgroundColor3 = Color3.fromRGB(38, 76, 57)
	guide.BackgroundTransparency = 0.08
	guide.BorderSizePixel = 0
	guide.Visible = false
	guide.Parent = gui
	plotGuide = guide

	local guideConstraint = Instance.new("UISizeConstraint")
	guideConstraint.MinSize = Vector2.new(250, 46)
	guideConstraint.MaxSize = Vector2.new(420, 46)
	guideConstraint.Parent = guide

	local guideCorner = Instance.new("UICorner")
	guideCorner.CornerRadius = UDim.new(0, 14)
	guideCorner.Parent = guide

	local guideStroke = Instance.new("UIStroke")
	guideStroke.Color = Color3.fromRGB(236, 221, 175)
	guideStroke.Transparency = 0.3
	guideStroke.Thickness = 1.5
	guideStroke.Parent = guide

	local guideLabel = Instance.new("TextLabel")
	guideLabel.Name = "Instruction"
	guideLabel.Position = UDim2.new(0, 10, 0, 0)
	guideLabel.Size = UDim2.new(1, -20, 1, 0)
	guideLabel.BackgroundTransparency = 1
	guideLabel.Font = Enum.Font.GothamBold
	guideLabel.Text = ""
	guideLabel.TextColor3 = Color3.fromRGB(255, 246, 221)
	guideLabel.TextSize = 13
	guideLabel.TextWrapped = true
	guideLabel.Parent = guide
	plotGuideLabel = guideLabel

	local guideActionButton = Instance.new("TextButton")
	guideActionButton.Name = "GuideAction"
	guideActionButton.AnchorPoint = Vector2.new(1, 0.5)
	guideActionButton.Position = UDim2.new(1, -8, 0.5, 0)
	guideActionButton.Size = UDim2.fromOffset(76, 32)
	guideActionButton.BackgroundColor3 = Color3.fromRGB(77, 142, 87)
	guideActionButton.BorderSizePixel = 0
	guideActionButton.Font = Enum.Font.GothamBold
	guideActionButton.Text = ""
	guideActionButton.TextColor3 = Color3.fromRGB(255, 250, 230)
	guideActionButton.TextSize = 12
	guideActionButton.Visible = false
	guideActionButton.Parent = guide
	plotGuideActionButton = guideActionButton
	local guideActionCorner = Instance.new("UICorner")
	guideActionCorner.CornerRadius = UDim.new(0, 10)
	guideActionCorner.Parent = guideActionButton
	guideActionButton.Activated:Connect(function()
		if guideAction == "Water" and guideActionSlotId ~= nil and guideActionPlotIndex ~= nil then
			remotes.RequestWater:FireServer(guideActionSlotId, guideActionPlotIndex)
			closeMenu()
		elseif guideAction == "Harvest" and guideActionSlotId ~= nil and guideActionPlotIndex ~= nil then
			remotes.RequestHarvest:FireServer(guideActionSlotId, guideActionPlotIndex)
			closeMenu()
		elseif guideAction == "Pump" then
			remotes.RequestPump:FireServer()
			closeMenu()
		end
	end)

	local targetMarker = Instance.new("BillboardGui")
	targetMarker.Name = "FarmGuideTargetMarker"
	targetMarker.Size = UDim2.fromOffset(104, 30)
	targetMarker.StudsOffset = Vector3.new(0, 3.2, 0)
	targetMarker.AlwaysOnTop = true
	targetMarker.LightInfluence = 0
	targetMarker.MaxDistance = 120
	targetMarker.Enabled = false
	targetMarker.Parent = Workspace
	plotTargetMarker = targetMarker

	local targetMarkerLabel = Instance.new("TextLabel")
	targetMarkerLabel.Size = UDim2.fromScale(1, 1)
	targetMarkerLabel.BackgroundColor3 = Color3.fromRGB(38, 76, 57)
	targetMarkerLabel.BackgroundTransparency = 0.08
	targetMarkerLabel.BorderSizePixel = 0
	targetMarkerLabel.Font = Enum.Font.GothamBold
	targetMarkerLabel.Text = "NEXT"
	targetMarkerLabel.TextColor3 = Color3.fromRGB(255, 246, 221)
	targetMarkerLabel.TextSize = 12
	targetMarkerLabel.Parent = targetMarker
	plotTargetMarkerLabel = targetMarkerLabel
	local markerCorner = Instance.new("UICorner")
	markerCorner.CornerRadius = UDim.new(0, 8)
	markerCorner.Parent = targetMarkerLabel

	local highlight = Instance.new("Highlight")
	highlight.Name = "NextFarmPlotHighlight"
	highlight.FillColor = Color3.fromRGB(126, 222, 113)
	highlight.OutlineColor = Color3.fromRGB(255, 240, 156)
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Enabled = false
	highlight.Parent = Workspace
	plotHighlight = highlight

	local card = Instance.new("Frame")
	card.Name = "FarmPanel"
	card.AnchorPoint = Vector2.new(1, 0.5)
	card.Position = UDim2.new(0.98, 0, 0.54, 0)
	card.Size = UDim2.new(0.38, 0, 0, 320)
	card.BackgroundColor3 = Color3.fromRGB(38, 76, 57)
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	panel = card

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(270, 280)
	sizeConstraint.MaxSize = Vector2.new(360, 380)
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
	title.Position = UDim2.new(0, 14, 0, 9)
	title.Size = UDim2.new(1, -28, 0, 28)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.Text = "Farm"
	title.TextColor3 = Color3.fromRGB(255, 246, 221)
	title.TextSize = 18
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = card
	titleLabel = title

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -10, 0, 8)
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
	closeButton.Activated:Connect(closeMenu)

	local status = Instance.new("TextLabel")
	status.Name = "Status"
	status.Position = UDim2.new(0, 14, 0, 40)
	status.Size = UDim2.new(1, -28, 0, 24)
	status.BackgroundTransparency = 1
	status.Font = Enum.Font.Gotham
	status.Text = ""
	status.TextColor3 = Color3.fromRGB(242, 223, 175)
	status.TextSize = 12
	status.TextWrapped = true
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.Parent = card
	statusLabel = status

	local list = Instance.new("ScrollingFrame")
	list.Name = "ActionList"
	list.Position = UDim2.new(0, 10, 0, 70)
	list.Size = UDim2.new(1, -20, 1, -80)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 4
	list.CanvasSize = UDim2.new()
	list.Parent = card
	actionList = list

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	layout:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
		list.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 8)
	end)
end

function FarmController.Init()
	createInterface()

	local backpack = player:WaitForChild("Backpack")
	watchTools(backpack)
	if player.Character ~= nil then
		watchTools(player.Character)
	end
	player.CharacterAdded:Connect(function(character)
		watchTools(character)
		task.defer(updatePlotGuide)
	end)

	remotes.FarmSync.OnClientEvent:Connect(function(newSnapshot)
		snapshot = newSnapshot
		serverTimeOffset = if typeof(snapshot.ServerTime) == "number" then snapshot.ServerTime - os.time() else 0
		refreshVisuals()
		renderActiveView()
		updatePlotGuide()
	end)
	remotes.FarmResponse.OnClientEvent:Connect(function(response)
		if typeof(response) == "table" and typeof(response.reason) == "string" then
			lastMessage = response.reason
			if response.action == "Till"
				or response.action == "Water"
				or response.action == "Harvest"
				or response.action == "Pump"
			then
				guideFeedback = response.reason
				guideFeedbackExpiresAt = os.clock() + 2.5
				if response.action == "Pump" and response.ok == false and response.reason == "Move closer to a Borewell." then
					local character = player.Character
					local root = if character ~= nil then character:FindFirstChild("HumanoidRootPart") else nil
					local borewellPart: BasePart? = nil
					if root ~= nil and root:IsA("BasePart") then
						borewellPart = getNearestBorewell(root)
					end
					local hint = if borewellPart ~= nil
						then "Move closer to the Borewell " .. getScreenDirection(borewellPart) .. "."
						else "Move closer to a Borewell."
					showGuideHint(hint, borewellPart, 5)
				end
			end
			updateStatus()
			updatePlotGuide()
		end
	end)

	for _, tag in { Tags.FarmPlot, Tags.Borewell, Tags.SeedShop } do
		for _, instance in CollectionService:GetTagged(tag) do
			if tag == Tags.FarmPlot then
				attachFarmPlot(instance)
			else
				attachPrompts(instance)
			end
		end
		local addedCallback = if tag == Tags.FarmPlot then attachFarmPlot else attachPrompts
		CollectionService:GetInstanceAddedSignal(tag):Connect(addedCallback)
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
	task.spawn(function()
		while screenGui ~= nil and screenGui.Parent ~= nil do
			task.wait(1)
			refreshPlantTimers()
			if activeView == "Plot"
				and selectedPlotIndex ~= nil
				and selectedPlotSlotId ~= nil
				and getLocalStage(currentPlotData(selectedPlotSlotId, selectedPlotIndex)) == "Preparing"
			then
				renderPlotMenu()
			end
			updatePlotGuide()
		end
	end)
end

return FarmController
