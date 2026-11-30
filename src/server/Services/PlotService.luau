--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FarmConfig = require(Shared:WaitForChild("Config"):WaitForChild("Farm"))
local Tags = require(Shared:WaitForChild("Tags"))
local DataService = require(script.Parent:WaitForChild("DataService"))

type PlotIndex = { [number]: BasePart }

local PlotService = {}
local slots: { Model | Folder } = {}
local plotsBySlot: { [Instance]: PlotIndex } = {}
local assignments: { [Player]: Model | Folder } = {}
local owners: { [Instance]: Player } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}

local function getSlotId(slot: Instance): number?
	local value = slot:GetAttribute("SlotId")
	if typeof(value) == "number" and value >= 1 and value == math.floor(value) then
		return value
	end
	return nil
end

local function findPlot(slot: Instance, plotIndex: number): BasePart?
	for _, plot in CollectionService:GetTagged(Tags.FarmPlot) do
		if plot:IsA("BasePart")
			and plot:IsDescendantOf(slot)
			and plot:GetAttribute("PlotIndex") == plotIndex
		then
			return plot
		end
	end
	return nil
end

local function getSeedShopSpawnCFrame(): CFrame?
	local environment = Workspace:FindFirstChild("KingdomPhase2Environment")
	local approach = environment and environment:FindFirstChild("SeedShopApproach")
	local shop = environment and environment:FindFirstChild("SeedShop")
	if approach == nil or not approach:IsA("BasePart") or shop == nil or not shop:IsA("Model") then
		warn("[PlotService] SeedShopApproach or SeedShop is missing; using the farm plot spawn")
		return nil
	end

	local shopPosition = shop:GetPivot().Position
	local direction = Vector3.new(
		shopPosition.X - approach.Position.X,
		0,
		shopPosition.Z - approach.Position.Z
	)
	if direction.Magnitude < 0.01 then
		warn("[PlotService] SeedShopApproach does not point toward the SeedShop; using the farm plot spawn")
		return nil
	end
	direction = direction.Unit

	local spawnPosition = approach.Position
		- direction * 10
		+ Vector3.new(0, approach.Size.Y * 0.5 + 3, 0)
	local lookAtPosition = Vector3.new(shopPosition.X, spawnPosition.Y, shopPosition.Z)
	return CFrame.lookAt(spawnPosition, lookAtPosition)
end

local function positionCharacter(player: Player, character: Model, slot: Instance, initialSpawn: boolean)
	if initialSpawn then
		local seedShopSpawn = getSeedShopSpawnCFrame()
		if seedShopSpawn ~= nil then
			character:PivotTo(seedShopSpawn)
			return
		end
	end

	local firstPlot = plotsBySlot[slot] and plotsBySlot[slot][1]
	if firstPlot ~= nil then
		character:PivotTo(CFrame.new(firstPlot.Position + Vector3.new(0, 5, 0)))
		return
	end

	if slot:IsA("Model") then
		character:PivotTo(slot:GetPivot() * CFrame.new(0, 5, 0))
	else
		warn(string.format("[PlotService] Slot %s has no plot 1 spawn point for %s", slot:GetFullName(), player.Name))
	end
end

local function release(player: Player)
	local slot = assignments[player]
	if slot ~= nil then
		slot:SetAttribute("OwnerUserId", nil)
		slot:SetAttribute("OwnerName", nil)
		owners[slot] = nil
	end
	assignments[player] = nil
	player:SetAttribute("FarmSlotId", nil)

	local connection = characterConnections[player]
	if connection ~= nil then
		connection:Disconnect()
		characterConnections[player] = nil
	end
end

local function assign(player: Player)
	if assignments[player] ~= nil or player.Parent ~= Players then
		return
	end
	if not DataService:IsLoaded(player) then
		return
	end

	local available: (Model | Folder)? = nil
	for _, slot in ipairs(slots) do
		if owners[slot] == nil then
			available = slot
			break
		end
	end
	if available == nil then
		warn(string.format("[PlotService] No free %s slot for %s", Tags.FarmPlotSlot, player.Name))
		player:Kick("All farm plots are occupied. Please join another server.")
		return
	end

	local assignedSlot = available
	assignments[player] = assignedSlot
	owners[assignedSlot] = player
	assignedSlot:SetAttribute("OwnerUserId", player.UserId)
	assignedSlot:SetAttribute("OwnerName", player.Name)
	local slotId = getSlotId(assignedSlot)
	if slotId == nil then
		warn(string.format("[PlotService] Assigned slot has invalid %s attribute", Tags.FarmPlotSlot))
		player:Kick("Your farm could not be assigned. Please rejoin.")
		release(player)
		return
	end

	player:SetAttribute("FarmSlotId", slotId)
	local hasPositionedInitialSpawn = false
	local function positionSpawnedCharacter(character: Model)
		local isInitialSpawn = not hasPositionedInitialSpawn
		hasPositionedInitialSpawn = true
		positionCharacter(player, character, assignedSlot, isInitialSpawn)
	end

	characterConnections[player] = player.CharacterAdded:Connect(function(character)
		positionSpawnedCharacter(character)
	end)
	if player.Character ~= nil then
		positionSpawnedCharacter(player.Character)
	end
end

function PlotService.Init()
	for _, slot in CollectionService:GetTagged(Tags.FarmPlotSlot) do
		if slot:IsA("Model") or slot:IsA("Folder") then
			local slotId = getSlotId(slot)
			if slotId == nil then
				warn(string.format("[PlotService] Tagged slot %s is missing a valid SlotId", slot:GetFullName()))
				continue
			end
			local plotIndex: PlotIndex = {}
			for index = 1, FarmConfig.MaxPlotCount do
				local plot = findPlot(slot, index)
				if plot ~= nil then
					plotIndex[index] = plot
				end
			end
			plotsBySlot[slot] = plotIndex
			table.insert(slots, slot)
		end
	end

	table.sort(slots, function(left, right)
		return (getSlotId(left) or math.huge) < (getSlotId(right) or math.huge)
	end)

	if #slots == 0 then
		warn(string.format("[PlotService] No objects tagged %s were found", Tags.FarmPlotSlot))
	end

	DataService.DataLoaded:Connect(assign)
	Players.PlayerRemoving:Connect(release)
end

function PlotService.Start()
	for _, player in ipairs(Players:GetPlayers()) do
		assign(player)
	end
end

function PlotService:GetSlot(player: Player): (Model | Folder)?
	return assignments[player]
end

function PlotService:GetSlotId(player: Player): number?
	local slot = assignments[player]
	return if slot then getSlotId(slot) else nil
end

function PlotService:GetSlotIds(): { number }
	local slotIds: { number } = {}
	for _, slot in ipairs(slots) do
		local slotId = getSlotId(slot)
		if slotId ~= nil then
			table.insert(slotIds, slotId)
		end
	end
	return slotIds
end

function PlotService:GetPlotBySlotId(slotId: number, plotIndex: number): BasePart?
	for _, slot in ipairs(slots) do
		if getSlotId(slot) == slotId then
			return plotsBySlot[slot] and plotsBySlot[slot][plotIndex]
		end
	end
	return nil
end

function PlotService:GetPlot(player: Player, plotIndex: number): BasePart?
	local slot = assignments[player]
	if slot == nil or owners[slot] ~= player then
		return nil
	end
	return plotsBySlot[slot] and plotsBySlot[slot][plotIndex]
end

function PlotService:IsNear(player: Player, target: Instance, maxDistance: number): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return false
	end

	local targetPosition: Vector3
	if target:IsA("BasePart") then
		targetPosition = target.Position
	elseif target:IsA("Model") then
		targetPosition = target:GetPivot().Position
	elseif target:IsA("Folder") then
		local part = target:FindFirstChildWhichIsA("BasePart", true)
		if part == nil then
			return false
		end
		targetPosition = part.Position
	else
		return false
	end

	return (root.Position - targetPosition).Magnitude <= maxDistance
end

return PlotService
