--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DairyConfig = require(Shared:WaitForChild("Config"):WaitForChild("Dairy"))
local SharedNet = require(Shared:WaitForChild("Net"))
local IconFactory = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("IconFactory"))

local player = Players.LocalPlayer
local DairyController = {}
local responseRemote = SharedNet.GetRemoteEvent("DairyResponse")
local buyCowRemote = SharedNet.GetRemoteEvent("RequestBuyCow")
type AnimationJoint = Motor6D | AnimationConstraint
local activeAnimations: { [Model]: RBXScriptConnection } = {}
local boundPlayers: { [Player]: boolean } = {}
local card: Frame? = nil
local statusLabel: TextLabel? = nil
local shopPanel: Frame? = nil
local shopCountLabel: TextLabel? = nil
local shopStatusLabel: TextLabel? = nil
local coinBuyButton: TextButton? = nil
local diamondBuyButton: TextButton? = nil
local shopOwnedCount = 0
local shopYardCowCount = 0
local shopReady = false
local shopPending = false
local messageVersion = 0

local function stopMilkingAnimation(character: Model)
	local connection = activeAnimations[character]
	if connection ~= nil then
		connection:Disconnect()
		activeAnimations[character] = nil
	end
end

local function normalizeJointName(name: string): string
	return string.lower(string.gsub(name, " ", ""))
end

local function getJointOffset(jointName: string, elapsed: number, duration: number): CFrame
	local leanIn = math.clamp(elapsed / 0.7, 0, 1)
	leanIn = leanIn * leanIn * (3 - 2 * leanIn)
	local leanOut = math.clamp((duration - elapsed) / 0.65, 0, 1)
	leanOut = leanOut * leanOut * (3 - 2 * leanOut)
	local lean = math.min(leanIn, leanOut)
	local pumpProgress = math.clamp((elapsed - 0.7) / math.max(duration - 1.35, 0.1), 0, 1)
	local pump = math.sin(pumpProgress * math.pi * 6)

	if jointName == "waist" then
		return CFrame.Angles(math.rad(-16 * lean), 0, 0)
	elseif jointName == "rightshoulder" then
		return CFrame.Angles(math.rad(50 * lean), 0, math.rad(20 * lean))
	elseif jointName == "leftshoulder" then
		return CFrame.Angles(math.rad(50 * lean), 0, math.rad(-20 * lean))
	elseif jointName == "rightelbow" then
		return CFrame.Angles(math.rad((56 - 8 * pump) * lean), 0, 0)
	elseif jointName == "leftelbow" then
		return CFrame.Angles(math.rad((54 + 8 * pump) * lean), 0, 0)
	elseif jointName == "rightwrist" then
		return CFrame.Angles(math.rad(-12 * pump * lean), 0, math.rad(8 * lean))
	elseif jointName == "leftwrist" then
		return CFrame.Angles(math.rad(12 * pump * lean), 0, math.rad(-8 * lean))
	end
	return CFrame.new()
end

local function addCorner(parent: GuiObject, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function setShopStatus(message: string, success: boolean)
	local label = shopStatusLabel
	if label == nil then
		return
	end
	label.Text = message
	label.TextColor3 = if success then Color3.fromRGB(223, 245, 208) else Color3.fromRGB(255, 213, 176)
end

local function refreshCowShop()
	local countLabel = shopCountLabel
	local coinButton = coinBuyButton
	local diamondButton = diamondBuyButton
	if countLabel == nil or coinButton == nil or diamondButton == nil then
		return
	end

	local ownedAttribute = player:GetAttribute("OwnedDairyCows")
	if typeof(ownedAttribute) == "number" then
		shopOwnedCount = ownedAttribute
	end
	countLabel.Text = string.format(
		"Yard cows: %d/%d  |  Yours: %d",
		shopYardCowCount,
		DairyConfig.MaxYardCowCount,
		shopOwnedCount
	)

	local canPurchase = shopReady
		and not shopPending
		and shopOwnedCount < DairyConfig.MaxPurchasedCowsPerPlayer
		and shopYardCowCount < DairyConfig.MaxYardCowCount
	coinButton.Active = canPurchase
	coinButton.AutoButtonColor = canPurchase
	coinButton.BackgroundColor3 = if canPurchase
		then Color3.fromRGB(234, 178, 78)
		else Color3.fromRGB(133, 129, 99)
	diamondButton.Active = canPurchase
	diamondButton.AutoButtonColor = canPurchase
	diamondButton.BackgroundColor3 = if canPurchase
		then Color3.fromRGB(92, 176, 205)
		else Color3.fromRGB(109, 133, 137)
end

local function setCowShopOpen(isOpen: boolean)
	local panel = shopPanel
	if panel == nil then
		return
	end
	panel.Visible = isOpen
	if isOpen then
		setShopStatus("Choose a payment option.", true)
		refreshCowShop()
	end
end

local function requestCowPurchase(currency: "Coins" | "Diamonds")
	if not shopReady then
		setShopStatus("Your player data is still loading.", false)
		return
	end
	if shopPending then
		return
	end
	if shopYardCowCount >= DairyConfig.MaxYardCowCount then
		setShopStatus("You reached the maximum cow limit for this yard.", false)
		return
	end
	if shopOwnedCount >= DairyConfig.MaxPurchasedCowsPerPlayer then
		setShopStatus("You reached the maximum number of cows you can own.", false)
		return
	end
	shopPending = true
	setShopStatus("Purchasing your cow...", true)
	refreshCowShop()
	buyCowRemote:FireServer(currency)
end

local function startMilkingAnimation(character: Model)
	if activeAnimations[character] ~= nil then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end

	local joints: { [AnimationJoint]: string } = {}
	local hasShoulder = false
	for _, descendant in ipairs(character:GetDescendants()) do
		if not descendant:IsA("Motor6D") and not descendant:IsA("AnimationConstraint") then
			continue
		end
		local jointName = normalizeJointName(descendant.Name)
		if jointName == "waist"
			or jointName == "rightshoulder"
			or jointName == "leftshoulder"
			or jointName == "rightelbow"
			or jointName == "leftelbow"
			or jointName == "rightwrist"
			or jointName == "leftwrist"
		then
			joints[descendant] = jointName
			if jointName == "rightshoulder" or jointName == "leftshoulder" then
				hasShoulder = true
			end
		end
	end
	if not hasShoulder then
		warn(string.format("[DairyController] No compatible shoulder joints found for %s", character.Name))
		return
	end

	local startedAt = os.clock()
	activeAnimations[character] = RunService.PreSimulation:Connect(function()
		if character.Parent == nil or humanoid.Health <= 0 then
			stopMilkingAnimation(character)
			return
		end
		local elapsed = os.clock() - startedAt
		for joint, jointName in pairs(joints) do
			if joint.Parent ~= nil then
				joint.Transform = joint.Transform
					* getJointOffset(jointName, elapsed, DairyConfig.MilkingDurationSeconds)
			end
		end
	end)
end

local function updatePlayerAnimation(targetPlayer: Player)
	local character = targetPlayer.Character
	if character == nil then
		return
	end
	if typeof(targetPlayer:GetAttribute("DairyMilkingCowId")) == "string" then
		startMilkingAnimation(character)
	else
		stopMilkingAnimation(character)
	end
end

local function bindPlayer(targetPlayer: Player)
	if boundPlayers[targetPlayer] then
		return
	end
	boundPlayers[targetPlayer] = true
	targetPlayer:GetAttributeChangedSignal("DairyMilkingCowId"):Connect(function()
		updatePlayerAnimation(targetPlayer)
	end)
	targetPlayer.CharacterAdded:Connect(function(character)
		task.defer(function()
			if targetPlayer:GetAttribute("DairyMilkingCowId") ~= nil then
				startMilkingAnimation(character)
			end
		end)
	end)
	targetPlayer.CharacterRemoving:Connect(stopMilkingAnimation)
	updatePlayerAnimation(targetPlayer)
end

function DairyController.Init()
	local playerGui = player:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("KingdomDairyGui")
	if existing ~= nil then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "KingdomDairyGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = playerGui

	local messageCard = Instance.new("Frame")
	messageCard.Name = "MilkingNotice"
	messageCard.AnchorPoint = Vector2.new(0.5, 1)
	messageCard.Position = UDim2.new(0.5, 0, 0.96, 0)
	messageCard.Size = UDim2.fromOffset(290, 58)
	messageCard.BackgroundColor3 = Color3.fromRGB(54, 77, 58)
	messageCard.BackgroundTransparency = 0.05
	messageCard.BorderSizePixel = 0
	messageCard.Visible = false
	messageCard.Parent = gui
	card = messageCard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = messageCard

	local milkIcon = IconFactory.Create(messageCard, "Milk", 34)
	milkIcon.AnchorPoint = Vector2.new(0, 0.5)
	milkIcon.Position = UDim2.new(0, 10, 0.5, 0)

	local label = Instance.new("TextLabel")
	label.Name = "Message"
	label.Position = UDim2.new(0, 52, 0, 5)
	label.Size = UDim2.new(1, -60, 1, -10)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextColor3 = Color3.fromRGB(245, 245, 236)
	label.TextSize = 13
	label.TextWrapped = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = messageCard
	statusLabel = label

	local purchasePanel = Instance.new("Frame")
	purchasePanel.Name = "CowShopPanel"
	purchasePanel.AnchorPoint = Vector2.new(0.5, 0.5)
	purchasePanel.Position = UDim2.fromScale(0.5, 0.5)
	purchasePanel.Size = UDim2.new(0.9, 0, 0, 238)
	purchasePanel.BackgroundColor3 = Color3.fromRGB(44, 82, 57)
	purchasePanel.BorderSizePixel = 0
	purchasePanel.Visible = false
	purchasePanel.Parent = gui
	shopPanel = purchasePanel
	addCorner(purchasePanel, 22)

	local panelStroke = Instance.new("UIStroke")
	panelStroke.Color = Color3.fromRGB(235, 204, 132)
	panelStroke.Transparency = 0.3
	panelStroke.Thickness = 2
	panelStroke.Parent = purchasePanel

	local panelSize = Instance.new("UISizeConstraint")
	panelSize.MinSize = Vector2.new(280, 220)
	panelSize.MaxSize = Vector2.new(420, 238)
	panelSize.Parent = purchasePanel

	local cowIcon = IconFactory.Create(purchasePanel, "Cow", 42)
	cowIcon.Position = UDim2.fromOffset(16, 9)

	local shopTitle = Instance.new("TextLabel")
	shopTitle.Name = "Title"
	shopTitle.Position = UDim2.new(0, 68, 0, 13)
	shopTitle.Size = UDim2.new(1, -126, 0, 32)
	shopTitle.BackgroundTransparency = 1
	shopTitle.Font = Enum.Font.GothamBlack
	shopTitle.Text = "COW MARKET"
	shopTitle.TextColor3 = Color3.fromRGB(255, 247, 218)
	shopTitle.TextSize = 19
	shopTitle.TextXAlignment = Enum.TextXAlignment.Left
	shopTitle.Parent = purchasePanel

	local closeShop = Instance.new("TextButton")
	closeShop.Name = "Close"
	closeShop.AnchorPoint = Vector2.new(1, 0)
	closeShop.Position = UDim2.new(1, -12, 0, 10)
	closeShop.Size = UDim2.fromOffset(32, 32)
	closeShop.BackgroundColor3 = Color3.fromRGB(94, 113, 72)
	closeShop.BorderSizePixel = 0
	closeShop.Font = Enum.Font.GothamBold
	closeShop.Text = "X"
	closeShop.TextColor3 = Color3.new(1, 1, 1)
	closeShop.TextSize = 17
	closeShop.Parent = purchasePanel
	addCorner(closeShop, 12)

	local countLabel = Instance.new("TextLabel")
	countLabel.Name = "OwnedCount"
	countLabel.Position = UDim2.new(0, 18, 0, 56)
	countLabel.Size = UDim2.new(1, -36, 0, 25)
	countLabel.BackgroundTransparency = 1
	countLabel.Font = Enum.Font.GothamBold
	countLabel.TextColor3 = Color3.fromRGB(255, 247, 218)
	countLabel.TextSize = 15
	countLabel.TextXAlignment = Enum.TextXAlignment.Left
	countLabel.Parent = purchasePanel
	shopCountLabel = countLabel

	local coinButton = Instance.new("TextButton")
	coinButton.Name = "BuyWithCoins"
	coinButton.Position = UDim2.new(0, 18, 0, 88)
	coinButton.Size = UDim2.new(1, -36, 0, 48)
	coinButton.BackgroundColor3 = Color3.fromRGB(234, 178, 78)
	coinButton.BorderSizePixel = 0
	coinButton.Font = Enum.Font.GothamBold
	coinButton.Text = string.format("Buy cow for %d Coins", DairyConfig.CowCoinCost)
	coinButton.TextColor3 = Color3.fromRGB(48, 62, 42)
	coinButton.TextSize = 16
	coinButton.Parent = purchasePanel
	addCorner(coinButton, 14)
	coinBuyButton = coinButton

	local diamondButton = Instance.new("TextButton")
	diamondButton.Name = "BuyWithDiamonds"
	diamondButton.Position = UDim2.new(0, 18, 0, 142)
	diamondButton.Size = UDim2.new(1, -36, 0, 48)
	diamondButton.BackgroundColor3 = Color3.fromRGB(92, 176, 205)
	diamondButton.BorderSizePixel = 0
	diamondButton.Font = Enum.Font.GothamBold
	diamondButton.Text = string.format("Buy cow for %d Diamonds", DairyConfig.CowDiamondCost)
	diamondButton.TextColor3 = Color3.fromRGB(28, 57, 70)
	diamondButton.TextSize = 16
	diamondButton.Parent = purchasePanel
	addCorner(diamondButton, 14)
	diamondBuyButton = diamondButton

	local shopStatus = Instance.new("TextLabel")
	shopStatus.Name = "Status"
	shopStatus.Position = UDim2.new(0, 18, 0, 198)
	shopStatus.Size = UDim2.new(1, -36, 0, 30)
	shopStatus.BackgroundTransparency = 1
	shopStatus.Font = Enum.Font.GothamBold
	shopStatus.TextColor3 = Color3.fromRGB(223, 245, 208)
	shopStatus.TextSize = 12
	shopStatus.TextWrapped = true
	shopStatus.Parent = purchasePanel
	shopStatusLabel = shopStatus

	for _, targetPlayer in ipairs(Players:GetPlayers()) do
		bindPlayer(targetPlayer)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(leavingPlayer)
		local character = leavingPlayer.Character
		if character ~= nil then
			stopMilkingAnimation(character)
		end
		boundPlayers[leavingPlayer] = nil
	end)
	responseRemote.OnClientEvent:Connect(function(value)
		if typeof(value) ~= "table"
			or typeof(value.Success) ~= "boolean"
			or typeof(value.Message) ~= "string"
		then
			warn("[DairyController] Ignored invalid dairy response")
			return
		end
		if value.Action == "ShopOpen" then
			shopPending = false
			shopReady = value.Success and typeof(value.OwnedCowCount) == "number"
			if typeof(value.OwnedCowCount) == "number" then
				shopOwnedCount = value.OwnedCowCount
			end
			if typeof(value.YardCowCount) == "number" then
				shopYardCowCount = value.YardCowCount
			end
			setCowShopOpen(true)
			local canPurchase = value.Success
				and shopYardCowCount < DairyConfig.MaxYardCowCount
				and shopOwnedCount < DairyConfig.MaxPurchasedCowsPerPlayer
			setShopStatus(value.Message, canPurchase)
			refreshCowShop()
			return
		elseif value.Action == "BuyCow" then
			shopPending = false
			shopReady = typeof(value.OwnedCowCount) == "number"
			if typeof(value.OwnedCowCount) == "number" then
				shopOwnedCount = value.OwnedCowCount
			end
			if typeof(value.YardCowCount) == "number" then
				shopYardCowCount = value.YardCowCount
			end
			setShopStatus(value.Message, value.Success)
			refreshCowShop()
			return
		end

		local currentCard = card
		local currentLabel = statusLabel
		if currentCard == nil or currentLabel == nil then return end

		messageVersion += 1
		local version = messageVersion
		currentLabel.Text = value.Message
		currentLabel.TextColor3 = if value.Success
			then Color3.fromRGB(245, 245, 236)
			else Color3.fromRGB(255, 213, 176)
		currentCard.BackgroundColor3 = if value.Success
			then Color3.fromRGB(54, 77, 58)
			else Color3.fromRGB(91, 67, 51)
		currentCard.Visible = true

		task.delay(4, function()
			if messageVersion == version and card == currentCard then
				currentCard.Visible = false
			end
		end)
	end)
	player:GetAttributeChangedSignal("OwnedDairyCows"):Connect(refreshCowShop)
	closeShop.Activated:Connect(function()
		setCowShopOpen(false)
	end)
	coinButton.Activated:Connect(function()
		requestCowPurchase("Coins")
	end)
	diamondButton.Activated:Connect(function()
		requestCowPurchase("Diamonds")
	end)
	refreshCowShop()
end

return DairyController
