--!strict

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DairyConfig = require(Shared:WaitForChild("Config"):WaitForChild("Dairy"))
local Tags = require(Shared:WaitForChild("Tags"))
local SharedNet = require(Shared:WaitForChild("Net"))

local DataService = require(script.Parent:WaitForChild("DataService"))
local DayCycleService = require(script.Parent:WaitForChild("DayCycleService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local CurrencyService = require(script.Parent:WaitForChild("CurrencyService"))

local DairyService = {}
local responseRemote = SharedNet.GetRemoteEvent("DairyResponse")
local buyCowRemote = SharedNet.GetRemoteEvent("RequestBuyCow")
local COW_COLLISION_GROUP = "DairyCow"
local BOUNDARY_COLLISION_GROUP = "DairyCowBoundary"
local activePlayers: { [Player]: boolean } = {}
local activePurchases: { [Player]: boolean } = {}
local activeCows: { [Model]: boolean } = {}
local connectedCows: { [Model]: boolean } = {}
local cowsById: { [string]: Model } = {}
local purchasedCowsByPlayer: { [Player]: { [number]: Model } } = {}
local cowTemplate: Model? = nil
local purchasedCowFolder: Folder? = nil
local cowShopPart: BasePart? = nil
local warnedMissingCows = false
local registerCow: (Instance) -> ()

local function countActiveYardCows(): number
	local count = 0
	for _, cow in pairs(cowsById) do
		if cow.Parent ~= nil then
			count += 1
		end
	end
	return count
end

local function sendResponse(player: Player, success: boolean, message: string, cowId: string?)
	if player.Parent ~= Players then
		return
	end
	responseRemote:FireClient(player, {
		Success = success,
		Message = message,
		CowId = cowId,
	})
end

local function sendCowShopResponse(
	player: Player,
	action: "ShopOpen" | "BuyCow",
	success: boolean,
	message: string,
	ownedCowCount: number?
)
	if player.Parent ~= Players then
		return
	end
	responseRemote:FireClient(player, {
		Action = action,
		Success = success,
		Message = message,
		OwnedCowCount = ownedCowCount,
		YardCowCount = countActiveYardCows(),
		MaxYardCowCount = DairyConfig.MaxYardCowCount,
	})
end

local function getDairyYard(): Model?
	for _, instance in ipairs(CollectionService:GetTagged(Tags.DairyYard)) do
		if instance:IsA("Model") then
			return instance
		end
	end
	return nil
end

local function getOwnedCowFolder(): Folder?
	if purchasedCowFolder ~= nil and purchasedCowFolder.Parent ~= nil then
		return purchasedCowFolder
	end
	local dairyYard = getDairyYard()
	if dairyYard == nil then
		return nil
	end
	local existing = dairyYard:FindFirstChild("PurchasedCows")
	if existing ~= nil then
		if not existing:IsA("Folder") then
			warn("[Dairy] PurchasedCows must be a Folder")
			return nil
		end
		purchasedCowFolder = existing
	else
		local folder = Instance.new("Folder")
		folder.Name = "PurchasedCows"
		folder.Parent = dairyYard
		purchasedCowFolder = folder
	end
	return purchasedCowFolder
end

local function getCowHome(cow: Model): Vector3
	local home = cow:GetAttribute("DairyHomePosition")
	return if typeof(home) == "Vector3" then home else cow:GetPivot().Position
end

local function isHomeBlockedByYardProps(position: Vector3): boolean
	if math.abs(position.X + 80) < 8 and position.Z >= 203 and position.Z <= 242 then
		return true
	end
	if position.X >= -96 and position.X <= -64 and position.Z >= 237 and position.Z <= 264 then
		return true
	end
	if (position - Vector3.new(-56.5, position.Y, 238)).Magnitude < 12 then
		return true
	end
	if (position - Vector3.new(-104, position.Y, 245)).Magnitude < 10 then
		return true
	end
	if (position - Vector3.new(-73, position.Y, 214)).Magnitude < 8 then
		return true
	end
	return false
end

local function findAvailableCowHome(): Vector3?
	local yard = getDairyYard()
	if yard == nil then
		return nil
	end
	local homeY = 18.015
	for _, existingCow in pairs(cowsById) do
		if existingCow.Parent ~= nil then
			homeY = getCowHome(existingCow).Y
			break
		end
	end

	for x = -133, -61, 12 do
		for z = 211, 271, 12 do
			local position = Vector3.new(x, homeY, z)
			if isHomeBlockedByYardProps(position) then
				continue
			end
			local blocked = false
			for _, existingCow in pairs(cowsById) do
				if existingCow.Parent ~= nil and (getCowHome(existingCow) - position).Magnitude < 12 then
					blocked = true
					break
				end
			end
			if not blocked then
				return position
			end
		end
	end
	return nil
end

local function createCowTemplate(sourceCow: Model)
	if cowTemplate ~= nil then
		return
	end
	local template = sourceCow:Clone()
	if template == nil then
		warn("[Dairy] Could not clone a cow template")
		return
	end
	CollectionService:RemoveTag(template, Tags.DairyCow)
	template.Name = "DairyCowTemplate"
	template:SetAttribute("OwnerUserId", nil)
	local prompt = template:FindFirstChild("DairyMilkingPrompt", true)
	if prompt ~= nil then
		prompt:Destroy()
	end
	template.Parent = ServerStorage
	cowTemplate = template
end

local function spawnOwnedCow(player: Player, cowIndex: number, home: Vector3): Model?
	if countActiveYardCows() >= DairyConfig.MaxYardCowCount then
		return nil
	end
	local template = cowTemplate
	local folder = getOwnedCowFolder()
	if template == nil or folder == nil then
		return nil
	end

	local newCow: Model? = nil
	local succeeded, errorMessage = pcall(function()
		newCow = template:Clone()
		assert(newCow ~= nil, "cow template clone failed")
		CollectionService:RemoveTag(newCow, Tags.DairyCow)
		newCow.Name = string.format("Cow_%d_%d", player.UserId, cowIndex)
		newCow:SetAttribute("CowId", string.format("Owned_%d_%d", player.UserId, cowIndex))
		newCow:SetAttribute("OwnerUserId", player.UserId)
		newCow:SetAttribute("DairyDisplayName", string.format("Your Cow %d", cowIndex))
		newCow:SetAttribute("DairyHomePosition", home)
		newCow:SetAttribute("DairyRoamRadius", DairyConfig.PurchasedCowRoamRadius)
		newCow:SetAttribute("BeingMilked", false)
		local pivot = newCow:GetPivot()
		newCow:PivotTo(CFrame.new(home) * pivot.Rotation)
		newCow.Parent = folder
		CollectionService:AddTag(newCow, Tags.DairyCow)
		registerCow(newCow)
	end)
	if not succeeded then
		if newCow ~= nil then
			newCow:Destroy()
		end
		warn(string.format("[Dairy] Could not spawn purchased cow for %d: %s", player.UserId, tostring(errorMessage)))
		return nil
	end

	local purchasedCows = purchasedCowsByPlayer[player]
	if purchasedCows == nil then
		purchasedCows = {}
		purchasedCowsByPlayer[player] = purchasedCows
	end
	local spawnedCow = newCow
	if spawnedCow == nil then
		return nil
	end
	purchasedCows[cowIndex] = spawnedCow
	return spawnedCow
end

local function removeOwnedCow(player: Player, cowIndex: number)
	local purchasedCows = purchasedCowsByPlayer[player]
	local cow = purchasedCows and purchasedCows[cowIndex]
	if cow == nil then
		return
	end
	local cowId = cow:GetAttribute("CowId")
	if typeof(cowId) == "string" and cowsById[cowId] == cow then
		cowsById[cowId] = nil
	end
	connectedCows[cow] = nil
	activeCows[cow] = nil
	purchasedCows[cowIndex] = nil
	cow:Destroy()
end

local function spawnOwnedCows(player: Player)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	player:SetAttribute("OwnedDairyCows", data.Dairy.OwnedCowCount)
	for cowIndex = 1, data.Dairy.OwnedCowCount do
		local existing = purchasedCowsByPlayer[player] and purchasedCowsByPlayer[player][cowIndex]
		if existing ~= nil and existing.Parent ~= nil then
			continue
		end
		if countActiveYardCows() >= DairyConfig.MaxYardCowCount then
			warn(string.format(
				"[Dairy] Yard capacity reached; cow %d for %d will wait until space opens",
				cowIndex,
				player.UserId
			))
			return
		end
		local home = findAvailableCowHome()
		if home == nil then
			warn(string.format("[Dairy] No yard space to spawn cow %d for %d", cowIndex, player.UserId))
			return
		end
		if spawnOwnedCow(player, cowIndex, home) == nil then
			return
		end
	end
end

local function removeOwnedCows(player: Player)
	local purchasedCows = purchasedCowsByPlayer[player]
	if purchasedCows == nil then
		return
	end
	for cowIndex in pairs(purchasedCows) do
		removeOwnedCow(player, cowIndex)
	end
	purchasedCowsByPlayer[player] = nil
end

local function isNearCow(player: Player, cow: Model): boolean
	return cow.Parent ~= nil and PlotService:IsNear(player, cow, DairyConfig.InteractionRange)
end

local function waitForMilking(player: Player, cow: Model, cowId: string, character: Model, humanoid: Humanoid): boolean
	local endTime = os.clock() + DairyConfig.MilkingDurationSeconds
	while os.clock() < endTime do
		if player.Parent ~= Players
			or player.Character ~= character
			or humanoid.Parent ~= character
			or humanoid.Health <= 0
			or not isNearCow(player, cow)
		then
			return false
		end
		task.wait(0.1)
	end
	return player.Parent == Players
		and player.Character == character
		and humanoid.Parent == character
		and humanoid.Health > 0
		and isNearCow(player, cow)
end

local function ensureCollisionGroup(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

local function assignCowCollisionGroup(cow: Model)
	for _, descendant in ipairs(cow:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = COW_COLLISION_GROUP
		end
	end
end

local function configureCowContainment()
	ensureCollisionGroup(COW_COLLISION_GROUP)
	ensureCollisionGroup(BOUNDARY_COLLISION_GROUP)
	for _, groupInfo in ipairs(PhysicsService:GetRegisteredCollisionGroups()) do
		if groupInfo.name ~= COW_COLLISION_GROUP then
			PhysicsService:CollisionGroupSetCollidable(groupInfo.name, BOUNDARY_COLLISION_GROUP, false)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(COW_COLLISION_GROUP, BOUNDARY_COLLISION_GROUP, true)

	local boundaries: Instance? = nil
	for _, candidate in ipairs(CollectionService:GetTagged(Tags.DairyCowBoundaries)) do
		if candidate:IsA("Folder") then
			boundaries = candidate
			break
		end
	end
	if boundaries == nil then
		warn("[Dairy] DairyCowBoundaries are missing; cows do not have physical containment")
		return
	end
	for _, descendant in ipairs(boundaries:GetDescendants()) do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = true
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.CollisionGroup = BOUNDARY_COLLISION_GROUP
		end
	end
end

local function handleMilking(player: Player, cow: Model, cowId: string)
	local ownerUserId = cow:GetAttribute("OwnerUserId")
	if ownerUserId ~= nil and (typeof(ownerUserId) ~= "number" or ownerUserId ~= player.UserId) then
		sendResponse(player, false, "This cow belongs to another player.", cowId)
		return
	end
	if activePlayers[player] then
		sendResponse(player, false, "Finish your current milking first.", cowId)
		return
	end
	if activeCows[cow] then
		sendResponse(player, false, "This cow is being milked. Please wait.", cowId)
		return
	end
	if player:GetAttribute("RidingBicycle") == true then
		sendResponse(player, false, "Get off your bicycle before milking.", cowId)
		return
	end
	if not isNearCow(player, cow) then
		sendResponse(player, false, "Move closer to the cow.", cowId)
		return
	end

	local data = DataService:GetData(player)
	if data == nil then
		sendResponse(player, false, "Your data is still loading.", cowId)
		return
	end
	local dayId = DayCycleService:GetDayId()
	if data.Dairy.LastMilkedDay[cowId] == dayId then
		sendResponse(player, false, "You have collected from this cow today. Come back next morning.", cowId)
		return
	end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character == nil or humanoid == nil or humanoid.Health <= 0 then
		sendResponse(player, false, "Your character is not ready to milk.", cowId)
		return
	end

	activePlayers[player] = true
	activeCows[cow] = true
	cow:SetAttribute("BeingMilked", true)
	player:SetAttribute("DairyMilkingCowId", cowId)
	local function releaseInteraction()
		activePlayers[player] = nil
		activeCows[cow] = nil
		player:SetAttribute("DairyMilkingCowId", nil)
		if cow.Parent ~= nil then
			cow:SetAttribute("BeingMilked", false)
		end
	end
	local succeeded, completed = pcall(waitForMilking, player, cow, cowId, character, humanoid)
	if not succeeded then
		releaseInteraction()
		warn(string.format("[Dairy] Milking sequence failed for %s: %s", player.Name, tostring(completed)))
		sendResponse(player, false, "Milking was interrupted; the cow is still ready.", cowId)
		return
	end
	if completed ~= true then
		releaseInteraction()
		sendResponse(player, false, "Milking was interrupted; the cow is still ready.", cowId)
		return
	end

	data = DataService:GetData(player)
	if data == nil then
		releaseInteraction()
		sendResponse(player, false, "Your data stopped loading. Try again.", cowId)
		return
	end
	dayId = DayCycleService:GetDayId()
	if data.Dairy.LastMilkedDay[cowId] == dayId then
		releaseInteraction()
		sendResponse(player, false, "You have collected from this cow today. Come back next morning.", cowId)
		return
	end
	if not InventoryService:Add(player, "Materials", DairyConfig.MilkItemId, DairyConfig.MilkPerCow) then
		releaseInteraction()
		sendResponse(player, false, "Milk could not be stored. The cow is still ready.", cowId)
		return
	end

	data.Dairy.LastMilkedDay[cowId] = dayId
	DataService:Save(player)
	releaseInteraction()
	sendResponse(
		player,
		true,
		string.format("Collected %d Milk from %s.", DairyConfig.MilkPerCow, cowId),
		cowId
	)
end

registerCow = function(instance: Instance)
	if not instance:IsA("Model") then
		warn(string.format("[Dairy] Tagged cow %s must be a Model", instance:GetFullName()))
		return
	end
	local cow = instance
	if connectedCows[cow] then
		return
	end
	local cowId = cow:GetAttribute("CowId")
	if typeof(cowId) ~= "string" or #cowId == 0 or #cowId > 64 then
		warn(string.format("[Dairy] Tagged cow %s needs a valid CowId attribute", cow:GetFullName()))
		return
	end
	local existingCow = cowsById[cowId]
	if existingCow ~= nil and existingCow ~= cow and existingCow.Parent ~= nil then
		warn(string.format("[Dairy] Duplicate CowId %q on %s", cowId, cow:GetFullName()))
		return
	end

	local promptPart = cow.PrimaryPart or cow:FindFirstChildWhichIsA("BasePart", true)
	if promptPart == nil then
		warn(string.format("[Dairy] Tagged cow %s has no BasePart", cow:GetFullName()))
		return
	end

	assignCowCollisionGroup(cow)
	cowsById[cowId] = cow
	connectedCows[cow] = true
	local prompt = promptPart:FindFirstChild("DairyMilkingPrompt")
	if prompt == nil then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "DairyMilkingPrompt"
		prompt.Parent = promptPart
	end
	if not prompt:IsA("ProximityPrompt") then
		warn(string.format("[Dairy] Invalid milking prompt on %s", cow:GetFullName()))
		return
	end

	prompt.ActionText = "Milk"
	local displayName = cow:GetAttribute("DairyDisplayName")
	prompt.ObjectText = if typeof(displayName) == "string" then displayName else cowId
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = DairyConfig.InteractionRange
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("DairyPrompt", true)
	prompt.Triggered:Connect(function(player)
		local succeeded, errorMessage = pcall(handleMilking, player, cow, cowId)
		if not succeeded then
			activePlayers[player] = nil
			activeCows[cow] = nil
			player:SetAttribute("DairyMilkingCowId", nil)
			if cow.Parent ~= nil then
				cow:SetAttribute("BeingMilked", false)
			end
			warn(string.format("[Dairy] Interaction failed for %s: %s", player.Name, tostring(errorMessage)))
			sendResponse(player, false, "Milking could not be completed. The cow is still ready.", cowId)
		end
	end)
end

local function registerCowShop(instance: Instance)
	local station: BasePart? = nil
	if instance:IsA("BasePart") then
		station = instance
	elseif instance:IsA("Model") then
		station = instance.PrimaryPart or instance:FindFirstChildWhichIsA("BasePart", true)
	end
	if station == nil then
		warn(string.format("[Dairy] Tagged cow shop %s must contain a BasePart", instance:GetFullName()))
		return
	end
	if cowShopPart == station then
		return
	end
	cowShopPart = station

	local prompt = station:FindFirstChild("DairyCowShopPrompt")
	if prompt == nil then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "DairyCowShopPrompt"
		prompt.Parent = station
	end
	if not prompt:IsA("ProximityPrompt") then
		warn(string.format("[Dairy] Invalid cow shop prompt on %s", station:GetFullName()))
		return
	end
	prompt.ActionText = "Browse Cows"
	prompt.ObjectText = "Dairy Cow Market"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = DairyConfig.InteractionRange
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("DairyPrompt", true)
	prompt.Triggered:Connect(function(player)
		if not PlotService:IsNear(player, station, DairyConfig.InteractionRange) then
			sendCowShopResponse(player, "ShopOpen", false, "Move closer to the cow market.", nil)
			return
		end
		local data = DataService:GetData(player)
		if data == nil then
			sendCowShopResponse(player, "ShopOpen", false, "Your player data is still loading.", nil)
			return
		end
		local ownedCount = data.Dairy.OwnedCowCount
		player:SetAttribute("OwnedDairyCows", ownedCount)
		local message = if countActiveYardCows() >= DairyConfig.MaxYardCowCount
			then "You reached the maximum cow limit for this yard."
			elseif ownedCount >= DairyConfig.MaxPurchasedCowsPerPlayer
			then "You reached the maximum number of cows you can own."
			else "Choose a payment option to add a cow to your yard."
		sendCowShopResponse(player, "ShopOpen", true, message, ownedCount)
	end)
end

local function handleCowPurchase(player: Player, currencyName: unknown)
	if activePurchases[player] then
		return
	end
	activePurchases[player] = true
	local function finish(success: boolean, message: string, ownedCowCount: number?)
		activePurchases[player] = nil
		sendCowShopResponse(player, "BuyCow", success, message, ownedCowCount)
	end

	if currencyName ~= "Coins" and currencyName ~= "Diamonds" then
		warn(string.format("[Dairy] Rejected invalid cow purchase currency from %d", player.UserId))
		finish(false, "Choose Coins or Diamonds to purchase a cow.", nil)
		return
	end
	local shopPart = cowShopPart
	if shopPart == nil or shopPart.Parent == nil or not PlotService:IsNear(player, shopPart, DairyConfig.InteractionRange) then
		finish(false, "Return to the cow market to make a purchase.", nil)
		return
	end
	local data = DataService:GetData(player)
	if data == nil then
		finish(false, "Your player data is still loading.", nil)
		return
	end
	local ownedCount = data.Dairy.OwnedCowCount
	player:SetAttribute("OwnedDairyCows", ownedCount)
	if countActiveYardCows() >= DairyConfig.MaxYardCowCount then
		finish(false, "You reached the maximum cow limit for this yard.", ownedCount)
		return
	end
	if ownedCount >= DairyConfig.MaxPurchasedCowsPerPlayer then
		finish(false, "You reached the maximum number of cows you can own.", ownedCount)
		return
	end

	local home = findAvailableCowHome()
	if home == nil then
		finish(false, "There is no space left in the dairy yard.", ownedCount)
		return
	end
	local cost = if currencyName == "Coins" then DairyConfig.CowCoinCost else DairyConfig.CowDiamondCost
	local currentBalance = if currencyName == "Coins"
		then CurrencyService:GetCoins(player)
		else CurrencyService:GetDiamonds(player)
	if currentBalance == nil then
		finish(false, "Your player data is still loading.", nil)
		return
	elseif currentBalance < cost then
		finish(false, string.format("You need %d %s for this cow.", cost, currencyName), ownedCount)
		return
	end

	local spent = if currencyName == "Coins"
		then CurrencyService:TrySpendCoins(player, cost, "Dairy cow purchase")
		else CurrencyService:TrySpendDiamonds(player, cost, "Dairy cow purchase")
	if not spent then
		finish(false, string.format("Could not spend %s. Please try again.", currencyName), ownedCount)
		return
	end

	local cowIndex = ownedCount + 1
	if spawnOwnedCow(player, cowIndex, home) == nil then
		local refunded = if currencyName == "Coins"
			then CurrencyService:AddCoins(player, cost, "Dairy cow purchase refund")
			else CurrencyService:AddDiamonds(player, cost, "Dairy cow purchase refund")
		if not refunded then
			warn(string.format("[Dairy] Could not refund failed cow purchase for %d", player.UserId))
		end
		local yardFull = countActiveYardCows() >= DairyConfig.MaxYardCowCount
		local message = if not refunded
			then "The cow could not be added. Contact support if your balance changed."
			elseif yardFull
			then "You reached the maximum cow limit for this yard. Your payment was refunded."
			else "The cow could not be added; your payment was refunded."
		finish(false, message, ownedCount)
		return
	end

	data = DataService:GetData(player)
	if data == nil then
		removeOwnedCow(player, cowIndex)
		local refunded = if currencyName == "Coins"
			then CurrencyService:AddCoins(player, cost, "Dairy cow purchase refund")
			else CurrencyService:AddDiamonds(player, cost, "Dairy cow purchase refund")
		if not refunded then
			warn(string.format("[Dairy] Could not refund cow purchase after data unload for %d", player.UserId))
		end
		finish(false, "Your data stopped loading. The purchase was cancelled.", nil)
		return
	end
	data.Dairy.OwnedCowCount = cowIndex
	player:SetAttribute("OwnedDairyCows", cowIndex)
	if not DataService:Save(player) then
		data.Dairy.OwnedCowCount = ownedCount
		player:SetAttribute("OwnedDairyCows", ownedCount)
		removeOwnedCow(player, cowIndex)
		local refunded = if currencyName == "Coins"
			then CurrencyService:AddCoins(player, cost, "Dairy cow purchase refund")
			else CurrencyService:AddDiamonds(player, cost, "Dairy cow purchase refund")
		if not refunded then
			warn(string.format("[Dairy] Could not refund unsaved cow purchase for %d", player.UserId))
		end
		finish(false, if refunded then "The purchase could not be saved; your payment was refunded." else "The purchase could not be saved. Contact support if your balance changed.", ownedCount)
		return
	end
	finish(true, string.format("Cow purchased for %d %s!", cost, currencyName), cowIndex)
end

local function warnIfMissingCows()
	if warnedMissingCows then
		return
	end
	warnedMissingCows = true
	warn(string.format("[Dairy] No world objects tagged %s were found", Tags.DairyCow))
end

function DairyService.Init()
	configureCowContainment()
	local taggedCows = CollectionService:GetTagged(Tags.DairyCow)
	if #taggedCows == 0 then
		warnIfMissingCows()
	else
		for _, cow in taggedCows do
			registerCow(cow)
		end
	end
	if #taggedCows ~= DairyConfig.ExpectedCowCount then
		warn(string.format(
			"[Dairy] Expected %d tagged cows, found %d",
			DairyConfig.ExpectedCowCount,
			#taggedCows
		))
	end
	if #taggedCows > 0 then
		local sourceCow = taggedCows[1]
		if sourceCow:IsA("Model") then
			createCowTemplate(sourceCow)
		end
	end

	for _, shop in ipairs(CollectionService:GetTagged(Tags.DairyCowShop)) do
		registerCowShop(shop)
	end

	CollectionService:GetInstanceAddedSignal(Tags.DairyCow):Connect(registerCow)
	CollectionService:GetInstanceAddedSignal(Tags.DairyCowShop):Connect(registerCowShop)
	DataService.DataLoaded:Connect(spawnOwnedCows)
	buyCowRemote.OnServerEvent:Connect(handleCowPurchase)
	Players.PlayerRemoving:Connect(function(player)
		activePlayers[player] = nil
		activePurchases[player] = nil
		removeOwnedCows(player)
		task.defer(function()
			for _, remainingPlayer in ipairs(Players:GetPlayers()) do
				if remainingPlayer ~= player then
					spawnOwnedCows(remainingPlayer)
				end
			end
		end)
	end)
	for _, player in ipairs(Players:GetPlayers()) do
		task.defer(spawnOwnedCows, player)
	end
end

return DairyService
