--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SharedNet = require(Shared:WaitForChild("Net"))
local IconFactory = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("IconFactory"))

local player = Players.LocalPlayer
local stateRemote = SharedNet.GetRemoteEvent("FishingState")
local responseRemote = SharedNet.GetRemoteEvent("FishingResponse")
local collectRemote = SharedNet.GetRemoteEvent("RequestFishingCollect")
local catchRemote = SharedNet.GetRemoteEvent("RequestFishingCatch")

type CountMap = { [string]: number }
type FishingPhase = "Inactive" | "Waiting" | "CatchReady" | "Catching"
type FishingSnapshot = {
	Active: boolean,
	Tub: CountMap,
	TubCount: number,
	TubCapacity: number,
	NextCatchAt: number,
	Phase: FishingPhase,
}

local FishingController = {}
local snapshot: FishingSnapshot? = nil
local statusText = "Sit at the dock to start fishing."
local panel: Frame? = nil
local countLabel: TextLabel? = nil
local statusLabel: TextLabel? = nil
local collectButton: TextButton? = nil
local catchButton: TextButton? = nil
local pending = false
local catchPending = false
local messageVersion = 0
local showNotice = false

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

local function parseSnapshot(value: any): FishingSnapshot?
	if typeof(value) ~= "table" then
		return nil
	end
	local tub = parseCountMap(value.Tub)
	if tub == nil
		or typeof(value.Active) ~= "boolean"
		or not isNonNegativeInteger(value.TubCount)
		or not isNonNegativeInteger(value.TubCapacity)
		or typeof(value.NextCatchAt) ~= "number"
		or value.NextCatchAt < 0
		or value.NextCatchAt ~= value.NextCatchAt
		or value.NextCatchAt == math.huge
		or (value.Phase ~= "Inactive"
			and value.Phase ~= "Waiting"
			and value.Phase ~= "CatchReady"
			and value.Phase ~= "Catching")
	then
		return nil
	end

	return {
		Active = value.Active,
		Tub = tub,
		TubCount = value.TubCount,
		TubCapacity = value.TubCapacity,
		NextCatchAt = value.NextCatchAt,
		Phase = value.Phase,
	}
end

local function render()
	local current = snapshot
	local card = panel
	if card == nil then
		return
	end
	if current == nil then
		card.Visible = showNotice
		if countLabel ~= nil then
			countLabel.Text = "-- / --"
		end
		if statusLabel ~= nil then
			statusLabel.Text = statusText
		end
		if collectButton ~= nil then
			collectButton.Visible = false
			collectButton.Active = false
			collectButton.AutoButtonColor = false
		end
		if catchButton ~= nil then
			catchButton.Visible = false
			catchButton.Active = false
			catchButton.AutoButtonColor = false
		end
		return
	end

	card.Visible = current.Active or current.TubCount > 0 or showNotice
	if countLabel ~= nil then
		countLabel.Text = string.format("%d / %d", current.TubCount, current.TubCapacity)
	end
	if statusLabel ~= nil then
		if current.Active and current.Phase == "CatchReady" then
			statusLabel.Text = if statusText ~= "" then statusText else "Fish ready - catch it!"
		elseif current.Active and current.Phase == "Catching" then
			statusLabel.Text = "Reeling in your catch..."
		elseif statusText ~= "" then
			statusLabel.Text = statusText
		elseif current.Active and current.TubCount >= current.TubCapacity then
			statusLabel.Text = "Tub full - collect fish to continue."
		elseif current.Active and current.NextCatchAt > 0 then
			local seconds = math.max(0, math.ceil(current.NextCatchAt - Workspace:GetServerTimeNow()))
			statusLabel.Text = string.format("Next fish in %ds", seconds)
		elseif current.Active then
			statusLabel.Text = "Your hook is in the pond."
		else
			statusLabel.Text = "Collect your fish from the tub."
		end
	end
	if collectButton ~= nil then
		collectButton.Visible = current.TubCount > 0
		collectButton.Active = not pending and current.TubCount > 0
		collectButton.AutoButtonColor = collectButton.Active
		collectButton.Text = if pending then "COLLECTING..." else "COLLECT"
		collectButton.BackgroundColor3 = if collectButton.Active
			then Color3.fromRGB(86, 155, 86)
			else Color3.fromRGB(114, 126, 100)
	end
	if catchButton ~= nil then
		local catchReady = current.Active and current.Phase == "CatchReady"
		local catching = current.Active and current.Phase == "Catching"
		catchButton.Visible = catchReady or catching
		catchButton.Active = catchReady and not catchPending
		catchButton.AutoButtonColor = catchButton.Active
		catchButton.Text = if catching or catchPending then "CATCHING..." else "CATCH"
		catchButton.BackgroundColor3 = if catchButton.Active
			then Color3.fromRGB(246, 165, 61)
			else Color3.fromRGB(129, 123, 101)
	end
end

local function makeCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function FishingController.Init()
	local playerGui = player:WaitForChild("PlayerGui")
	local existing = playerGui:FindFirstChild("KingdomFishingGui")
	if existing ~= nil then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "KingdomFishingGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 19
	gui.Parent = playerGui

	local card = Instance.new("Frame")
	card.Name = "FishingTubPanel"
	card.AnchorPoint = Vector2.new(0, 1)
	card.Position = UDim2.new(0.02, 0, 0.97, 0)
	card.Size = UDim2.fromOffset(300, 108)
	card.BackgroundColor3 = Color3.fromRGB(36, 74, 83)
	card.BackgroundTransparency = 0.06
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = gui
	panel = card
	makeCorner(card, 16)

	local icon = IconFactory.Create(card, "Fish", 38)
	icon.Position = UDim2.fromOffset(12, 12)

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.fromOffset(58, 8)
	title.Size = UDim2.new(1, -160, 0, 22)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.Text = "FISH TUB"
	title.TextColor3 = Color3.fromRGB(255, 246, 222)
	title.TextSize = 14
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Parent = card

	local count = Instance.new("TextLabel")
	count.Name = "Count"
	count.AnchorPoint = Vector2.new(1, 0)
	count.Position = UDim2.new(1, -104, 0, 8)
	count.Size = UDim2.fromOffset(72, 22)
	count.BackgroundTransparency = 1
	count.Font = Enum.Font.GothamBlack
	count.Text = "0 / 5"
	count.TextColor3 = Color3.fromRGB(255, 222, 138)
	count.TextSize = 14
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.Parent = card
	countLabel = count

	local status = Instance.new("TextLabel")
	status.Name = "Status"
	status.Position = UDim2.fromOffset(58, 34)
	status.Size = UDim2.new(1, -166, 0, 32)
	status.BackgroundTransparency = 1
	status.Font = Enum.Font.Gotham
	status.Text = statusText
	status.TextColor3 = Color3.fromRGB(223, 240, 233)
	status.TextSize = 11
	status.TextWrapped = true
	status.TextXAlignment = Enum.TextXAlignment.Left
	status.Parent = card
	statusLabel = status

	local collect = Instance.new("TextButton")
	collect.Name = "Collect"
	collect.AnchorPoint = Vector2.new(1, 0.5)
	collect.Position = UDim2.new(1, -9, 0.5, 0)
	collect.Size = UDim2.fromOffset(92, 48)
	collect.BackgroundColor3 = Color3.fromRGB(86, 155, 86)
	collect.BorderSizePixel = 0
	collect.Font = Enum.Font.GothamBlack
	collect.Text = "COLLECT"
	collect.TextColor3 = Color3.new(1, 1, 1)
	collect.TextSize = 11
	collect.TextWrapped = true
	collect.Visible = false
	collect.Parent = card
	makeCorner(collect, 12)
	collectButton = collect

	local catch = Instance.new("TextButton")
	catch.Name = "Catch"
	catch.Position = UDim2.fromOffset(58, 70)
	catch.Size = UDim2.fromOffset(92, 28)
	catch.BackgroundColor3 = Color3.fromRGB(246, 165, 61)
	catch.BorderSizePixel = 0
	catch.Font = Enum.Font.GothamBlack
	catch.Text = "CATCH"
	catch.TextColor3 = Color3.fromRGB(47, 42, 34)
	catch.TextSize = 11
	catch.Visible = false
	catch.Parent = card
	makeCorner(catch, 10)
	catchButton = catch

	collect.Activated:Connect(function()
		if pending or snapshot == nil or snapshot.TubCount <= 0 then
			return
		end
		pending = true
		statusText = "Moving fish to your inventory..."
		render()
		collectRemote:FireServer()
	end)

	catch.Activated:Connect(function()
		local current = snapshot
		if catchPending or current == nil or current.Phase ~= "CatchReady" then
			return
		end
		catchPending = true
		statusText = ""
		render()
		catchRemote:FireServer()
	end)

	stateRemote.OnClientEvent:Connect(function(value)
		local parsed = parseSnapshot(value)
		if parsed == nil then
			warn("[FishingController] Ignored invalid fishing state")
			return
		end
		snapshot = parsed
		if parsed.Phase == "CatchReady" or parsed.Phase == "Catching" then
			statusText = ""
		end
		if parsed.Phase ~= "CatchReady" then
			catchPending = false
		end
		if statusText == "Sit at the dock to start fishing." and parsed.Active then
			statusText = ""
		elseif parsed.TubCount == 0 and not parsed.Active then
			statusText = "Sit at the dock to start fishing."
		elseif parsed.TubCount > 0 then
			statusText = ""
		end
		render()
	end)

	responseRemote.OnClientEvent:Connect(function(value)
		if typeof(value) ~= "table" or typeof(value.Success) ~= "boolean" or typeof(value.Message) ~= "string" then
			warn("[FishingController] Ignored invalid fishing response")
			return
		end
		pending = false
		catchPending = false
		messageVersion += 1
		local currentMessageVersion = messageVersion
		statusText = value.Message
		showNotice = true
		render()
		task.delay(3, function()
			if currentMessageVersion == messageVersion then
				showNotice = false
				local current = snapshot
				statusText = if current ~= nil and not current.Active and current.TubCount == 0
					then "Sit at the dock to start fishing."
					else ""
				render()
			end
		end)
	end)

	task.spawn(function()
		while gui.Parent ~= nil do
			render()
			task.wait(1)
		end
	end)
end

return FishingController
