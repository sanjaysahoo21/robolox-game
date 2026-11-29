--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FishConfig = require(Shared:WaitForChild("Config"):WaitForChild("Fish"))
local Tags = require(Shared:WaitForChild("Tags"))
local SharedNet = require(Shared:WaitForChild("Net"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local InventoryService = require(script.Parent:WaitForChild("InventoryService"))
local LevelService = require(script.Parent:WaitForChild("LevelService"))
local PlotService = require(script.Parent:WaitForChild("PlotService"))
local Net = require(script.Parent.Parent:WaitForChild("Net"))

type FishCounts = { [string]: number }
type FishingStation = {
	Seat: Seat,
	Tub: Instance,
	Water: BasePart,
}
type FishingPhase = "Waiting" | "CatchReady" | "Catching"
type FishingPose = "Pull" | "Take" | "Place" | "Rest"
type FishingSession = {
	Station: FishingStation,
	Humanoid: Humanoid,
	Character: Model,
	Rod: Model,
	Bobber: Model,
	LoopRunning: boolean,
	NextCatchAt: number,
	Phase: FishingPhase,
	PendingFishId: string?,
	VisualFish: Model?,
	BobberRestPivot: CFrame,
	ArmBases: { [Motor6D]: CFrame },
	ArmTweens: { Tween },
}

local FishingService = {}
local stateRemote = SharedNet.GetRemoteEvent("FishingState")
local responseRemote = SharedNet.GetRemoteEvent("FishingResponse")
local activeSessions: { [Player]: FishingSession } = {}
local occupants: { [Seat]: Player } = {}
local connectedSeats: { [Seat]: boolean } = {}
local connectedTubs: { [Instance]: boolean } = {}
local random = Random.new()
local catchFishTemplateWarningLogged = false
local CATCH_FISH_SCALE = 0.35

local function countFish(counts: FishCounts): number
	local total = 0
	for _, amount in pairs(counts) do
		if typeof(amount) == "number" and amount > 0 then
			total += math.floor(amount)
		end
	end
	return total
end

local function sendResponse(player: Player, success: boolean, message: string)
	responseRemote:FireClient(player, {
		Success = success,
		Message = message,
	})
end

local function sendState(player: Player)
	local data = DataService:GetData(player)
	local tub = if data ~= nil then table.clone(data.Fishing.Tub) else {}
	local session = activeSessions[player]
	stateRemote:FireClient(player, {
		Active = session ~= nil,
		Tub = tub,
		TubCount = countFish(tub),
		TubCapacity = FishConfig.TubCapacity,
		NextCatchAt = if session ~= nil then session.NextCatchAt else 0,
		Phase = if session ~= nil then session.Phase else "Inactive",
	})
end

local function findNearestWaterSpot(position: Vector3): BasePart?
	local nearest: BasePart? = nil
	local nearestDistance = math.huge
	for _, candidate in CollectionService:GetTagged(Tags.FishingSpot) do
		if candidate:IsA("BasePart") then
			local waterType = candidate:GetAttribute("WaterType")
			if waterType == nil then
				candidate:SetAttribute("WaterType", "Lake")
				waterType = "Lake"
			end
			if waterType ~= "Lake" then
				continue
			end

			local distance = (candidate.Position - position).Magnitude
			if distance < nearestDistance then
				nearest = candidate
				nearestDistance = distance
			end
		end
	end
	if nearest ~= nil and nearestDistance <= 40 then
		return nearest
	end
	return nil
end

local function findNearestTub(position: Vector3): Instance?
	local nearest: Instance? = nil
	local nearestDistance = math.huge
	for _, candidate in CollectionService:GetTagged(Tags.FishingTub) do
		local candidatePosition: Vector3? = nil
		if candidate:IsA("BasePart") then
			candidatePosition = candidate.Position
		elseif candidate:IsA("Model") then
			candidatePosition = candidate:GetPivot().Position
		end
		if candidatePosition ~= nil then
			local distance = (candidatePosition - position).Magnitude
			if distance < nearestDistance then
				nearest = candidate
				nearestDistance = distance
			end
		end
	end
	if nearest ~= nil and nearestDistance <= 20 then
		return nearest
	end
	return nil
end

local function getTubPart(tub: Instance): BasePart?
	if tub:IsA("BasePart") then
		return tub
	elseif tub:IsA("Model") then
		if tub.PrimaryPart ~= nil then
			return tub.PrimaryPart
		end
		return tub:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function updateTubDisplay(tub: Instance, counts: FishCounts, secondsUntilCatch: number?)
	local part = getTubPart(tub)
	if part == nil then
		warn(string.format("[Fishing] Tagged tub %s has no BasePart", tub:GetFullName()))
		return
	end

	local billboard = part:FindFirstChild("FishingTubDisplay")
	if billboard == nil then
		billboard = Instance.new("BillboardGui")
		billboard.Name = "FishingTubDisplay"
		billboard.Size = UDim2.fromOffset(176, 52)
		billboard.StudsOffset = Vector3.new(0, 1.7, 0)
		billboard.AlwaysOnTop = true
		billboard.Parent = part

		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundColor3 = Color3.fromRGB(42, 75, 58)
		label.BackgroundTransparency = 0.1
		label.BorderSizePixel = 0
		label.Font = Enum.Font.GothamBold
		label.TextColor3 = Color3.fromRGB(255, 246, 222)
		label.TextSize = 14
		label.TextWrapped = true
		label.Parent = billboard

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = label
	end

	local label = billboard:FindFirstChild("Label")
	if label ~= nil and label:IsA("TextLabel") then
		local total = countFish(counts)
		if total >= FishConfig.TubCapacity then
			label.Text = string.format("FISH TUB FULL  %d / %d", total, FishConfig.TubCapacity)
		elseif secondsUntilCatch ~= nil then
			label.Text = string.format("FISH TUB  %d / %d\nNext fish in %ds", total, FishConfig.TubCapacity, secondsUntilCatch)
		else
			label.Text = string.format("FISH TUB  %d / %d", total, FishConfig.TubCapacity)
		end
	end

	local prompt = part:FindFirstChild("FishingTubPrompt")
	if prompt ~= nil and prompt:IsA("ProximityPrompt") then
		local total = countFish(counts)
		prompt.ActionText = "Collect"
		prompt.ObjectText = "Fish Tub"
		prompt.Enabled = total > 0
	end
end

local function getFishTemplate(): Model?
	local fishFolder = Workspace:FindFirstChild("Fish Folder")
	local template = fishFolder and fishFolder:FindFirstChild("Fish")
	return if template ~= nil and template:IsA("Model") then template else nil
end

local function createFallbackFishVisual(fishId: string, name: string): Model?
	local definition = FishConfig.Species[fishId]
	if definition == nil then
		warn(string.format("[Fishing] Unknown fish species %q", fishId))
		return nil
	end

	local fish = Instance.new("Model")
	fish.Name = name

	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(0.58, 0.2, 0.3)
	body.Color = definition.Color
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.CanTouch = false
	body.CanQuery = false
	body.Parent = fish
	fish.PrimaryPart = body

	local tail = Instance.new("WedgePart")
	tail.Name = "Tail"
	tail.Size = Vector3.new(0.2, 0.18, 0.22)
	tail.Color = definition.Color
	tail.Material = Enum.Material.SmoothPlastic
	tail.Anchored = true
	tail.CanCollide = false
	tail.CanTouch = false
	tail.CanQuery = false
	tail.Parent = fish
	tail.CFrame = body.CFrame * CFrame.new(0.3, 0, 0)
	return fish
end

local function createFishVisual(fishId: string, name: string): Model?
	local definition = FishConfig.Species[fishId]
	if definition == nil then
		warn(string.format("[Fishing] Unknown fish species %q", fishId))
		return nil
	end

	local template = getFishTemplate()
	if template == nil then
		if not catchFishTemplateWarningLogged then
			warn("[Fishing] Workspace.Fish Folder.Fish is missing; using the fallback catch fish")
			catchFishTemplateWarningLogged = true
		end
		return createFallbackFishVisual(fishId, name)
	end

	local clone = template:Clone()
	if clone == nil or not clone:IsA("Model") then
		if clone ~= nil then
			clone:Destroy()
		end
		warn("[Fishing] Fish template clone was unavailable or was not a Model")
		return nil
	end
	local fish = clone
	fish.Name = name
	fish:ScaleTo(CATCH_FISH_SCALE)
	for _, descendant in fish:GetDescendants() do
		if descendant:IsA("BaseScript") then
			descendant.Enabled = false
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			if descendant.Name == "Body" then
				descendant.Color = definition.Color
			end
		end
	end
	return fish
end

local function getTubFishPivot(part: BasePart, index: number): CFrame
	local column = (index - 1) % 3
	local row = math.floor((index - 1) / 3)
	return part.CFrame
		* CFrame.new(-0.45 + column * 0.45, part.Size.Y * 0.5 + 0.24, -0.22 + row * 0.42)
		* CFrame.Angles(0, math.rad((index % 2) * 90), 0)
end

local function drawFishInTub(tub: Instance, counts: FishCounts)
	local existing = tub:FindFirstChild("CaughtFishVisuals")
	if existing ~= nil then
		existing:Destroy()
	end

	local base = getTubPart(tub)
	if base == nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "CaughtFishVisuals"
	folder.Parent = tub

	local fishIds: { string } = {}
	for fishId, amount in pairs(counts) do
		if FishConfig.Species[fishId] == nil or typeof(amount) ~= "number" or amount <= 0 then
			continue
		end
		for _ = 1, math.min(math.floor(amount), FishConfig.TubCapacity - #fishIds) do
			table.insert(fishIds, fishId)
		end
		if #fishIds >= FishConfig.TubCapacity then
			break
		end
	end
	table.sort(fishIds)

	for index, fishId in ipairs(fishIds) do
		local fish = createFishVisual(fishId, string.format("CaughtFish_%d", index))
		if fish ~= nil then
			fish.Parent = folder
			fish:PivotTo(getTubFishPivot(base, index))
		end
	end
end

local function refreshTub(tub: Instance, player: Player, secondsUntilCatch: number?)
	local data = DataService:GetData(player)
	if data == nil then
		return
	end
	updateTubDisplay(tub, data.Fishing.Tub, secondsUntilCatch)
	drawFishInTub(tub, data.Fishing.Tub)
end

local function createRod(character: Model): (Model?, Attachment?)
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if hand == nil or not hand:IsA("BasePart") then
		warn(string.format("[Fishing] No right hand found for %s", character.Name))
		return nil, nil
	end

	local rod = Instance.new("Model")
	rod.Name = "FishingRodVisual"

	local shaft = Instance.new("Part")
	shaft.Name = "RodShaft"
	shaft.Shape = Enum.PartType.Cylinder
	shaft.Size = Vector3.new(3.6, 0.1, 0.1)
	local rodDirection = (hand.CFrame.LookVector * 0.86 + Vector3.new(0, 0.5, 0)).Unit
	local rodCenter = hand.Position + hand.CFrame.LookVector * 0.9 + Vector3.new(0, 0.1, 0)
	shaft.CFrame = CFrame.lookAt(rodCenter, rodCenter + rodDirection) * CFrame.Angles(0, math.rad(90), 0)
	shaft.Color = Color3.fromRGB(67, 133, 87)
	shaft.Material = Enum.Material.SmoothPlastic
	shaft.Anchored = false
	shaft.Massless = true
	shaft.CanCollide = false
	shaft.CanTouch = false
	shaft.CanQuery = false
	shaft.Parent = rod

	local handle = Instance.new("Part")
	handle.Name = "RodHandle"
	handle.Shape = Enum.PartType.Cylinder
	handle.Size = Vector3.new(0.7, 0.16, 0.16)
	handle.CFrame = shaft.CFrame * CFrame.new(-1.35, 0, 0)
	handle.Color = Color3.fromRGB(125, 76, 43)
	handle.Material = Enum.Material.Wood
	handle.Anchored = false
	handle.Massless = true
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Parent = rod

	for _, part in { shaft, handle } do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = part
		weld.Parent = part
	end

	local tip = Instance.new("Attachment")
	tip.Name = "RodTip"
	tip.Position = Vector3.new(1.8, 0, 0)
	tip.Parent = shaft
	rod.Parent = character
	return rod, tip
end

local function createBobber(spot: BasePart, rodTip: Attachment): Model
	local bobber = Instance.new("Model")
	bobber.Name = "ActiveFishingHook"

	local float = Instance.new("Part")
	float.Name = "Float"
	float.Shape = Enum.PartType.Ball
	float.Size = Vector3.new(0.65, 0.65, 0.65)
	float.Position = spot.Position + Vector3.new(0, spot.Size.Y * 0.5 + 0.38, 0)
	float.Color = Color3.fromRGB(231, 82, 67)
	float.Material = Enum.Material.SmoothPlastic
	float.Anchored = true
	float.CanCollide = false
	float.CanTouch = false
	float.CanQuery = false
	float.Parent = bobber
	bobber.PrimaryPart = float

	local stem = Instance.new("Part")
	stem.Name = "Stem"
	stem.Shape = Enum.PartType.Cylinder
	stem.Size = Vector3.new(0.45, 0.08, 0.08)
	stem.CFrame = float.CFrame * CFrame.new(0, 0.45, 0) * CFrame.Angles(0, 0, math.rad(90))
	stem.Color = Color3.fromRGB(247, 235, 208)
	stem.Material = Enum.Material.SmoothPlastic
	stem.Anchored = true
	stem.CanCollide = false
	stem.CanTouch = false
	stem.CanQuery = false
	stem.Parent = bobber

	local hook = Instance.new("Part")
	hook.Name = "Hook"
	hook.Shape = Enum.PartType.Cylinder
	hook.Size = Vector3.new(0.4, 0.07, 0.07)
	hook.CFrame = float.CFrame * CFrame.new(0, -0.48, 0) * CFrame.Angles(0, 0, math.rad(90))
	hook.Color = Color3.fromRGB(55, 59, 61)
	hook.Material = Enum.Material.Metal
	hook.Anchored = true
	hook.CanCollide = false
	hook.CanTouch = false
	hook.CanQuery = false
	hook.Parent = bobber

	local bobberAttachment = Instance.new("Attachment")
	bobberAttachment.Name = "LineAttachment"
	bobberAttachment.Parent = float

	local beam = Instance.new("Beam")
	beam.Name = "FishingLine"
	beam.Attachment0 = rodTip
	beam.Attachment1 = bobberAttachment
	beam.FaceCamera = true
	beam.Width0 = 0.025
	beam.Width1 = 0.02
	beam.Color = ColorSequence.new(Color3.fromRGB(54, 72, 81))
	beam.Parent = rodTip.Parent

	bobber.Parent = Workspace
	return bobber
end

local function isSessionSeated(player: Player, session: FishingSession): boolean
	return activeSessions[player] == session
		and session.Station.Seat.Occupant == session.Humanoid
		and session.Humanoid.Parent == session.Character
		and session.Humanoid.Health > 0
end

local function rollFish(): string
	local totalWeight = 0
	for _, definition in pairs(FishConfig.Species) do
		totalWeight += definition.Weight
	end
	local roll = random:NextNumber(0, totalWeight)
	for fishId, definition in pairs(FishConfig.Species) do
		roll -= definition.Weight
		if roll <= 0 then
			return fishId
		end
	end
	return "Minnow"
end

local function prepareFishingAnimation(session: FishingSession): boolean
	if next(session.ArmBases) ~= nil then
		return true
	end

	local foundRightShoulder = false
	for _, descendant in session.Character:GetDescendants() do
		if not descendant:IsA("Motor6D") then
			continue
		end
		local jointName = string.lower(string.gsub(descendant.Name, " ", ""))
		if jointName == "waist"
			or jointName == "rightshoulder"
			or jointName == "leftshoulder"
			or jointName == "rightelbow"
			or jointName == "leftelbow"
			or jointName == "rightwrist"
			or jointName == "leftwrist"
		then
			session.ArmBases[descendant] = descendant.C0
			foundRightShoulder = foundRightShoulder or jointName == "rightshoulder"
		end
	end

	if not foundRightShoulder then
		warn(string.format("[Fishing] No right shoulder joint found for %s", session.Character.Name))
	end
	return foundRightShoulder
end

local function fishingPoseOffset(joint: Motor6D, pose: FishingPose): CFrame
	local jointName = string.lower(string.gsub(joint.Name, " ", ""))
	if pose == "Pull" then
		if jointName == "waist" then
			return CFrame.Angles(math.rad(10), 0, 0)
		elseif jointName == "rightshoulder" then
			return CFrame.Angles(math.rad(-46), 0, math.rad(-28))
		elseif jointName == "leftshoulder" then
			return CFrame.Angles(math.rad(-32), 0, math.rad(20))
		elseif jointName == "rightelbow" then
			return CFrame.Angles(math.rad(-68), 0, 0)
		elseif jointName == "leftelbow" then
			return CFrame.Angles(math.rad(-54), 0, 0)
		elseif jointName == "rightwrist" then
			return CFrame.Angles(math.rad(-8), 0, math.rad(-12))
		elseif jointName == "leftwrist" then
			return CFrame.Angles(math.rad(8), 0, math.rad(12))
		end
	elseif pose == "Take" then
		if jointName == "waist" then
			return CFrame.Angles(math.rad(3), 0, 0)
		elseif jointName == "rightshoulder" then
			return CFrame.Angles(math.rad(-30), 0, math.rad(-18))
		elseif jointName == "leftshoulder" then
			return CFrame.Angles(math.rad(-38), 0, math.rad(26))
		elseif jointName == "rightelbow" then
			return CFrame.Angles(math.rad(-52), 0, 0)
		elseif jointName == "leftelbow" then
			return CFrame.Angles(math.rad(-68), 0, 0)
		elseif jointName == "rightwrist" then
			return CFrame.Angles(math.rad(8), 0, math.rad(-8))
		elseif jointName == "leftwrist" then
			return CFrame.Angles(math.rad(-10), 0, math.rad(14))
		end
	elseif pose == "Place" then
		if jointName == "waist" then
			return CFrame.Angles(math.rad(-12), 0, 0)
		elseif jointName == "rightshoulder" then
			return CFrame.Angles(math.rad(-20), 0, math.rad(-8))
		elseif jointName == "leftshoulder" then
			return CFrame.Angles(math.rad(-40), 0, math.rad(38))
		elseif jointName == "rightelbow" then
			return CFrame.Angles(math.rad(-40), 0, 0)
		elseif jointName == "leftelbow" then
			return CFrame.Angles(math.rad(-48), 0, 0)
		elseif jointName == "rightwrist" then
			return CFrame.Angles(math.rad(2), 0, math.rad(-4))
		elseif jointName == "leftwrist" then
			return CFrame.Angles(math.rad(14), 0, math.rad(22))
		end
	end
	return CFrame.new()
end

local function startFishingMotion(session: FishingSession, pose: FishingPose, duration: number)
	for _, tween in session.ArmTweens do
		tween:Cancel()
	end
	table.clear(session.ArmTweens)

	for joint, restC0 in pairs(session.ArmBases) do
		if joint.Parent == nil then
			continue
		end
		local targetC0 = restC0
		if pose ~= "Rest" then
			targetC0 = restC0 * fishingPoseOffset(joint, pose)
		end
		local tween = TweenService:Create(
			joint,
			TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
			{ C0 = targetC0 }
		)
		table.insert(session.ArmTweens, tween)
		tween:Play()
	end
end

local function resetFishingMotion(session: FishingSession)
	for _, tween in session.ArmTweens do
		tween:Cancel()
	end
	table.clear(session.ArmTweens)
	for joint, restC0 in pairs(session.ArmBases) do
		if joint.Parent ~= nil then
			joint.C0 = restC0
		end
	end
	table.clear(session.ArmBases)
end

local function tweenModelPivot(model: Model, goal: CFrame, duration: number, onChanged: (() -> ())?): boolean
	if model.Parent == nil then
		return false
	end

	local driver = Instance.new("CFrameValue")
	driver.Value = model:GetPivot()
	local connection = driver:GetPropertyChangedSignal("Value"):Connect(function()
		if model.Parent ~= nil then
			model:PivotTo(driver.Value)
		end
		if onChanged ~= nil then
			onChanged()
		end
	end)
	local tween = TweenService:Create(
		driver,
		TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut),
		{ Value = goal }
	)
	tween:Play()
	tween.Completed:Wait()
	connection:Disconnect()
	driver:Destroy()

	if model.Parent == nil then
		return false
	end
	model:PivotTo(goal)
	if onChanged ~= nil then
		onChanged()
	end
	return true
end

local function destroyVisualFish(session: FishingSession)
	local fish = session.VisualFish
	session.VisualFish = nil
	if fish ~= nil and fish.Parent ~= nil then
		fish:Destroy()
	end
end

local function runCatchSequence(player: Player, session: FishingSession, fishId: string): boolean
	if not prepareFishingAnimation(session) then
		return false
	end

	local rightHand = session.Character:FindFirstChild("RightHand") or session.Character:FindFirstChild("Right Arm")
	if rightHand == nil or not rightHand:IsA("BasePart") then
		warn(string.format("[Fishing] No right hand found for %s", player.Name))
		return false
	end
	local leftHand = session.Character:FindFirstChild("LeftHand") or session.Character:FindFirstChild("Left Arm")
	if leftHand == nil or not leftHand:IsA("BasePart") then
		leftHand = rightHand
	end

	local fish = createFishVisual(fishId, string.format("ReelingFish_%d", player.UserId))
	if fish == nil then
		return false
	end
	fish.Parent = Workspace
	session.VisualFish = fish

	local function followHook()
		if fish.Parent == nil or session.Bobber.Parent == nil then
			return
		end
		local hook = session.Bobber:FindFirstChild("Hook")
		if hook ~= nil and hook:IsA("BasePart") then
			fish:PivotTo(hook.CFrame * CFrame.new(0, -0.5, 0) * CFrame.Angles(0, 0, math.rad(90)))
		end
	end

	followHook()
	local motion = FishConfig.CatchMotionSeconds
	local handPosition = rightHand.Position + rightHand.CFrame.LookVector * 0.25 + Vector3.new(0, -0.45, 0)
	local handPivot = CFrame.new(handPosition) * session.BobberRestPivot.Rotation
	startFishingMotion(session, "Pull", motion.Pull)
	if not tweenModelPivot(session.Bobber, handPivot, motion.Pull, followHook) or not isSessionSeated(player, session) then
		destroyVisualFish(session)
		return false
	end

	local handFishPosition = leftHand.Position + leftHand.CFrame.LookVector * 0.2 + Vector3.new(0, -0.3, 0)
	local fishInHand = CFrame.new(handFishPosition) * CFrame.Angles(0, math.rad(90), 0)
	startFishingMotion(session, "Take", motion.Take)
	if not tweenModelPivot(fish, fishInHand, motion.Take) or not isSessionSeated(player, session) then
		destroyVisualFish(session)
		return false
	end

	local tubPart = getTubPart(session.Station.Tub)
	if tubPart == nil then
		warn(string.format("[Fishing] Tub %s lost its BasePart during a catch", session.Station.Tub:GetFullName()))
		destroyVisualFish(session)
		return false
	end

	local data = DataService:GetData(player)
	local fishIndex = if data ~= nil then countFish(data.Fishing.Tub) + 1 else 1
	local fishInTub = getTubFishPivot(tubPart, fishIndex)
	startFishingMotion(session, "Place", motion.Place)
	if not tweenModelPivot(fish, fishInTub, motion.Place) or not isSessionSeated(player, session) then
		destroyVisualFish(session)
		return false
	end

	startFishingMotion(session, "Rest", motion.Return)
	local returned = tweenModelPivot(session.Bobber, session.BobberRestPivot, motion.Return)
	if not returned or not isSessionSeated(player, session) then
		destroyVisualFish(session)
		return false
	end

	destroyVisualFish(session)
	resetFishingMotion(session)
	return true
end

local function stopSession(player: Player)
	local session = activeSessions[player]
	if session == nil then
		return
	end
	activeSessions[player] = nil
	session.PendingFishId = nil
	session.Phase = "Waiting"
	destroyVisualFish(session)
	resetFishingMotion(session)
	session.Rod:Destroy()
	session.Bobber:Destroy()
	player:SetAttribute("FishingActive", false)

	local data = DataService:GetData(player)
	if data ~= nil then
		updateTubDisplay(session.Station.Tub, data.Fishing.Tub, nil)
		drawFishInTub(session.Station.Tub, data.Fishing.Tub)
	end
	sendState(player)
end

local function startCatchLoop(player: Player, session: FishingSession)
	if session.LoopRunning then
		return
	end
	session.LoopRunning = true

	task.spawn(function()
		while isSessionSeated(player, session) do
			local data = DataService:GetData(player)
			if data == nil then
				break
			end

			if countFish(data.Fishing.Tub) >= FishConfig.TubCapacity then
				session.NextCatchAt = 0
				session.Phase = "Waiting"
				session.PendingFishId = nil
				sendState(player)
				updateTubDisplay(session.Station.Tub, data.Fishing.Tub, nil)
				task.wait(1)
				continue
			end

			session.Phase = "Waiting"
			session.NextCatchAt = Workspace:GetServerTimeNow() + FishConfig.CatchIntervalSeconds
			sendState(player)
			while isSessionSeated(player, session) do
				local remaining = math.ceil(session.NextCatchAt - Workspace:GetServerTimeNow())
				updateTubDisplay(session.Station.Tub, data.Fishing.Tub, math.max(0, remaining))
				if remaining <= 0 then
					break
				end
				task.wait(1)
			end
			if not isSessionSeated(player, session) then
				break
			end

			data = DataService:GetData(player)
			if data == nil then
				break
			end
			if countFish(data.Fishing.Tub) >= FishConfig.TubCapacity then
				continue
			end

			session.PendingFishId = rollFish()
			session.Phase = "Waiting"
			session.NextCatchAt = 0
			updateTubDisplay(session.Station.Tub, data.Fishing.Tub, nil)
			session.Phase = "CatchReady"
			sendState(player)

			while isSessionSeated(player, session) and session.Phase == "CatchReady" do
				task.wait(0.1)
			end
			if not isSessionSeated(player, session) then
				break
			end

			local fishId = session.PendingFishId
			if session.Phase ~= "Catching" or fishId == nil then
				continue
			end
			if not runCatchSequence(player, session, fishId) then
				if not isSessionSeated(player, session) then
					break
				end
				destroyVisualFish(session)
				resetFishingMotion(session)
				session.Phase = "Waiting"
				session.PendingFishId = nil
				sendState(player)
				sendResponse(player, false, "The fish slipped off. Wait for the next catch.")
				continue
			end
			if not isSessionSeated(player, session) then
				break
			end

			data = DataService:GetData(player)
			if data == nil then
				break
			end
			if countFish(data.Fishing.Tub) >= FishConfig.TubCapacity then
				session.Phase = "Waiting"
				session.PendingFishId = nil
				sendState(player)
				continue
			end

			local isFirstCatch = data.Fishing.Collection[fishId] ~= true
			local firstCatchRewardGranted = not isFirstCatch
			if isFirstCatch then
				firstCatchRewardGranted = LevelService:AddXP(player, FishConfig.FirstCatchXP, "First fish species discovered")
				if not firstCatchRewardGranted then
					warn(string.format("[Fishing] Failed to award first-catch XP to %s", player.Name))
				end
			end

			data.Fishing.Tub[fishId] = (data.Fishing.Tub[fishId] or 0) + 1
			if firstCatchRewardGranted then
				data.Fishing.Collection[fishId] = true
			end
			data.Stats.FishCaught += 1
			session.PendingFishId = nil
			session.Phase = "Waiting"
			if isFirstCatch and firstCatchRewardGranted then
				InventoryService:SyncPlayer(player)
			end
			refreshTub(session.Station.Tub, player, nil)
			sendState(player)
			local message = if isFirstCatch and firstCatchRewardGranted
				then string.format("You caught a %s! First discovery: +%d XP.", fishId, FishConfig.FirstCatchXP)
				elseif isFirstCatch
				then string.format("You caught a %s! The discovery reward failed; catch it again to retry.", fishId)
				else string.format("You caught a %s! It's in the tub.", fishId)
			sendResponse(player, true, message)
		end
		session.LoopRunning = false
	end)
end

local function requestFishingCatch(player: Player)
	local session = activeSessions[player]
	if session == nil then
		sendResponse(player, false, "Sit at the dock to fish.")
		return
	end
	if not isSessionSeated(player, session) then
		stopSession(player)
		sendResponse(player, false, "Sit at the dock to fish.")
		return
	end
	if session.Phase ~= "CatchReady" or session.PendingFishId == nil then
		sendResponse(player, false, "Wait for the fishing timer to finish.")
		return
	end

	local data = DataService:GetData(player)
	if data == nil then
		sendResponse(player, false, "Your data is still loading.")
		return
	end
	if countFish(data.Fishing.Tub) >= FishConfig.TubCapacity then
		session.PendingFishId = nil
		session.Phase = "Waiting"
		sendState(player)
		sendResponse(player, false, "Your fish tub is full. Collect fish before continuing.")
		return
	end

	session.Phase = "Catching"
	sendState(player)
end

local function startSession(player: Player, seat: Seat)
	if activeSessions[player] ~= nil then
		return
	end

	local humanoid = seat.Occupant
	local character = player.Character
	local data = DataService:GetData(player)
	if humanoid == nil or character == nil or humanoid.Parent ~= character then
		return
	end
	if data == nil then
		humanoid.Sit = false
		sendResponse(player, false, "Your inventory is still loading. Try the seat again in a moment.")
		return
	end
	if player:GetAttribute("RidingBicycle") == true then
		humanoid.Sit = false
		sendResponse(player, false, "Get off your bicycle before fishing.")
		return
	end
	if data.Tools.Rod < 1 then
		humanoid.Sit = false
		sendResponse(player, false, "You need a fishing rod to fish here.")
		return
	end

	local spot = findNearestWaterSpot(seat.Position)
	local tub = findNearestTub(seat.Position)
	if spot == nil or tub == nil then
		humanoid.Sit = false
		warn(string.format("[Fishing] Seat %s needs a nearby %s and %s", seat:GetFullName(), Tags.FishingSpot, Tags.FishingTub))
		sendResponse(player, false, "This fishing spot is still being set up.")
		return
	end

	local rod, rodTip = createRod(character)
	if rod == nil or rodTip == nil then
		humanoid.Sit = false
		sendResponse(player, false, "Your fishing rod could not be equipped.")
		return
	end
	local bobber = createBobber(spot, rodTip)
	local bobberRestPivot = bobber:GetPivot()
	local session: FishingSession = {
		Station = {
			Seat = seat,
			Tub = tub,
			Water = spot,
		},
		Humanoid = humanoid,
		Character = character,
		Rod = rod,
		Bobber = bobber,
		LoopRunning = false,
		NextCatchAt = 0,
		Phase = "Waiting",
		PendingFishId = nil,
		VisualFish = nil,
		BobberRestPivot = bobberRestPivot,
		ArmBases = {},
		ArmTweens = {},
	}
	activeSessions[player] = session
	player:SetAttribute("FishingActive", true)
	refreshTub(tub, player, nil)
	sendState(player)
	sendResponse(player, true, "Fishing started. Your hook is in the pond.")

	task.spawn(function()
		while isSessionSeated(player, session) do
			if session.Phase == "Waiting" then
				local offset = math.sin(os.clock() * 2.2) * 0.08
				bobber:PivotTo(session.BobberRestPivot + Vector3.new(0, offset, 0))
			end
			task.wait(0.12)
		end
	end)
	startCatchLoop(player, session)
end

local function getPlayerFromOccupant(seat: Seat): Player?
	local humanoid = seat.Occupant
	local character = humanoid and humanoid.Parent
	if character == nil or not character:IsA("Model") then
		return nil
	end
	return Players:GetPlayerFromCharacter(character)
end

local function updateSeatPrompt(seat: Seat)
	local prompt = seat:FindFirstChild("FishingSeatPrompt")
	if prompt ~= nil and prompt:IsA("ProximityPrompt") then
		prompt.Enabled = seat.Occupant == nil
	end
end

local function attachSeat(instance: Instance)
	if not instance:IsA("Seat") or connectedSeats[instance] then
		return
	end
	connectedSeats[instance] = true
	instance.Anchored = true
	instance.CanCollide = true
	instance.CanTouch = true

	local prompt = instance:FindFirstChild("FishingSeatPrompt")
	if prompt == nil then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "FishingSeatPrompt"
		prompt.Parent = instance
	end
	if prompt:IsA("ProximityPrompt") then
		prompt.ActionText = "Sit to Fish"
		prompt.ObjectText = "Fishing Dock"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("FishingPrompt", true)
		prompt.Triggered:Connect(function(player)
			if instance.Occupant ~= nil then
				sendResponse(player, false, "Someone is using this fishing seat.")
				return
			end
			if not PlotService:IsNear(player, instance, 10) then
				return
			end
			local character = player.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			if humanoid == nil or humanoid.Health <= 0 then
				return
			end
			if player:GetAttribute("RidingBicycle") == true then
				sendResponse(player, false, "Get off your bicycle before fishing.")
				return
			end
			instance:Sit(humanoid)
		end)
	end

	instance:GetPropertyChangedSignal("Occupant"):Connect(function()
		local previous = occupants[instance]
		local current = getPlayerFromOccupant(instance)
		if previous ~= current and previous ~= nil then
			stopSession(previous)
		end
		occupants[instance] = current
		updateSeatPrompt(instance)
		if current ~= nil and previous ~= current then
			startSession(current, instance)
		end
	end)
	updateSeatPrompt(instance)
end

local function updateTubForPlayer(tub: Instance, player: Player)
	local data = DataService:GetData(player)
	if data ~= nil then
		updateTubDisplay(tub, data.Fishing.Tub, nil)
		drawFishInTub(tub, data.Fishing.Tub)
	end
end

local function isNearTub(player: Player): boolean
	for _, tub in CollectionService:GetTagged(Tags.FishingTub) do
		if PlotService:IsNear(player, tub, 9) then
			return true
		end
	end
	return false
end

local function collectFish(player: Player)
	if player:GetAttribute("RidingBicycle") == true then
		sendResponse(player, false, "Get off your bicycle before collecting fish.")
		return
	end
	if not isNearTub(player) then
		sendResponse(player, false, "Move closer to the fish tub.")
		return
	end

	local data = DataService:GetData(player)
	if data == nil then
		sendResponse(player, false, "Your data is still loading.")
		return
	end
	local amount = countFish(data.Fishing.Tub)
	if amount == 0 then
		sendResponse(player, false, "The tub is empty.")
		return
	end
	if not InventoryService:AddMany(player, "Fish", data.Fishing.Tub) then
		sendResponse(player, false, "Your fish bag is full. Sell or store fish first.")
		return
	end

	table.clear(data.Fishing.Tub)
	DataService:Save(player)
	for _, tub in CollectionService:GetTagged(Tags.FishingTub) do
		if PlotService:IsNear(player, tub, 12) then
			updateTubForPlayer(tub, player)
		end
	end
	sendState(player)
	sendResponse(player, true, string.format("Collected %d fish into your inventory.", amount))
end

local function attachTub(instance: Instance)
	if connectedTubs[instance] then
		return
	end
	connectedTubs[instance] = true
	local part = getTubPart(instance)
	if part == nil then
		warn(string.format("[Fishing] Tagged tub %s has no BasePart", instance:GetFullName()))
		return
	end
	part.Anchored = true
	local prompt = part:FindFirstChild("FishingTubPrompt")
	if prompt == nil then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = "FishingTubPrompt"
		prompt.Parent = part
	end
	if prompt:IsA("ProximityPrompt") then
		prompt.ActionText = "Collect Fish"
		prompt.ObjectText = "Fish Tub"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 9
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("FishingTubPrompt", true)
		prompt.Triggered:Connect(collectFish)
	end
	updateTubDisplay(instance, {}, nil)
end

function FishingService.Init()
	for _, seat in CollectionService:GetTagged(Tags.FishingSeat) do
		attachSeat(seat)
	end
	CollectionService:GetInstanceAddedSignal(Tags.FishingSeat):Connect(attachSeat)

	for _, tub in CollectionService:GetTagged(Tags.FishingTub) do
		attachTub(tub)
	end
	CollectionService:GetInstanceAddedSignal(Tags.FishingTub):Connect(attachTub)

	DataService.DataLoaded:Connect(function(player)
		sendState(player)
	end)
	DataService.DataReset:Connect(function(player)
		stopSession(player)
		sendState(player)
	end)

	Players.PlayerRemoving:Connect(function(player)
		stopSession(player)
		activeSessions[player] = nil
	end)

	Net.OnServerEvent("RequestFishingCollect", collectFish, {
		RateLimit = 3,
		ValidateArguments = function(_player, ...)
			return select("#", ...) == 0
		end,
	})
	Net.OnServerEvent("RequestFishingCatch", requestFishingCatch, {
		RateLimit = 2,
		ValidateArguments = function(_player, ...)
			return select("#", ...) == 0
		end,
	})
end

return FishingService
