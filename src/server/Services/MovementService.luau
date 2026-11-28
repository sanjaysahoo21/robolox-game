--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Movement = require(Shared:WaitForChild("Config"):WaitForChild("Movement"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Net = require(script.Parent.Parent:WaitForChild("Net"))

type MovementMode = "Walk" | "Sprint" | "Bicycle"
type BicycleState = {
	Model: Model,
	Root: BasePart,
	Seat: VehicleSeat,
	Orientation: AlignOrientation,
	Heading: Vector3,
	Speed: number,
}

local MovementService = {}
local modes: { [Player]: MovementMode } = {}
local bicycles: { [Player]: BicycleState } = {}
local characterConnections: { [Player]: RBXScriptConnection } = {}

local function makeBikePart(
	model: Model,
	root: BasePart,
	name: string,
	size: Vector3,
	localCFrame: CFrame,
	color: Color3,
	shape: Enum.PartType?
)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = root.CFrame * localCFrame
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.Shape = shape or Enum.PartType.Block
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Parent = model

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = part
	weld.Parent = root
	return part
end

local function addBikeBar(model: Model, root: BasePart, from: Vector3, to: Vector3, thickness: number, color: Color3)
	local direction = to - from
	makeBikePart(
		model,
		root,
		"Frame",
		Vector3.new(thickness, thickness, direction.Magnitude),
		CFrame.lookAt((from + to) * 0.5, to),
		color
	)
end

local function destroyBicycle(player: Player)
	local bicycle = bicycles[player]
	if bicycle ~= nil then
		bicycles[player] = nil
		bicycle.Model:Destroy()
	end
end

local function applyMovement(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end

	local mode = modes[player] or "Walk"
	if mode == "Sprint" then
		humanoid.WalkSpeed = Movement.SprintSpeed
	else
		humanoid.WalkSpeed = Movement.WalkSpeed
	end
	player:SetAttribute("RidingBicycle", mode == "Bicycle")
end

local function finishBicycle(player: Player, bicycle: BicycleState)
	if bicycles[player] ~= bicycle then
		return
	end

	destroyBicycle(player)
	if modes[player] == "Bicycle" then
		modes[player] = "Walk"
		applyMovement(player)
	end
end

local function createBicycle(player: Player): boolean
	destroyBicycle(player)

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or humanoid.Health <= 0 or rootPart == nil or not rootPart:IsA("BasePart") then
		return false
	end

	local lookVector = rootPart.CFrame.LookVector
	local heading = Vector3.new(lookVector.X, 0, lookVector.Z)
	if heading.Magnitude < 0.001 then
		heading = Vector3.new(0, 0, -1)
	end
	heading = heading.Unit

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { character }
	local rayOrigin = rootPart.Position + heading * 0.55 + Vector3.new(0, 3, 0)
	local ground = Workspace:Raycast(rayOrigin, Vector3.new(0, -12, 0), raycastParams)
	local groundY = if ground ~= nil then ground.Position.Y else rootPart.Position.Y - 2.75
	local rootPosition = Vector3.new(rootPart.Position.X, groundY + 0.05, rootPart.Position.Z) + heading * 0.55
	local rootCFrame = CFrame.lookAt(rootPosition, rootPosition + heading, Vector3.yAxis)

	local model = Instance.new("Model")
	model.Name = "Bicycle_" .. tostring(player.UserId)

	local root = Instance.new("Part")
	root.Name = "BikeRoot"
	root.Size = Vector3.new(0.25, 0.25, 0.25)
	root.CFrame = rootCFrame
	root.Transparency = 1
	root.Anchored = false
	root.Massless = false
	root.RootPriority = 10
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Parent = model
	model.PrimaryPart = root

	local collider = makeBikePart(
		model,
		root,
		"BikeCollider",
		Vector3.new(1.2, 0.2, 4),
		CFrame.new(0, 0.1, -0.85),
		Color3.new(0, 0, 0)
	)
	collider.Transparency = 1
	collider.CanCollide = true
	collider.Massless = false

	local frameColor = Color3.fromRGB(57, 117, 86)
	local tireColor = Color3.fromRGB(35, 38, 37)
	local metalColor = Color3.fromRGB(175, 184, 176)
	makeBikePart(model, root, "RearWheel", Vector3.new(0.25, 2.8, 2.8), CFrame.new(0, 1.4, 0.95), tireColor, Enum.PartType.Cylinder)
	makeBikePart(model, root, "FrontWheel", Vector3.new(0.25, 2.8, 2.8), CFrame.new(0, 1.4, -2.6), tireColor, Enum.PartType.Cylinder)
	addBikeBar(model, root, Vector3.new(0, 1.4, 0.95), Vector3.new(0, 2.6, 0.3), 0.2, frameColor)
	addBikeBar(model, root, Vector3.new(0, 2.6, 0.3), Vector3.new(0, 1.75, -0.25), 0.2, frameColor)
	addBikeBar(model, root, Vector3.new(0, 1.75, -0.25), Vector3.new(0, 1.4, 0.95), 0.2, frameColor)
	addBikeBar(model, root, Vector3.new(0, 2.6, 0.3), Vector3.new(0, 2.7, -1.9), 0.2, frameColor)
	addBikeBar(model, root, Vector3.new(0, 2.7, -1.9), Vector3.new(0, 1.4, -2.6), 0.2, frameColor)
	addBikeBar(model, root, Vector3.new(0, 1.75, -0.25), Vector3.new(0, 1.4, -2.6), 0.2, frameColor)
	makeBikePart(model, root, "Seat", Vector3.new(0.95, 0.2, 0.55), CFrame.new(0, 2.65, 0.3), Color3.fromRGB(39, 43, 41))
	makeBikePart(model, root, "Handlebar", Vector3.new(1.1, 0.14, 0.14), CFrame.new(0, 2.85, -1.9), metalColor)
	makeBikePart(model, root, "Pedal", Vector3.new(0.9, 0.14, 0.14), CFrame.new(0, 1.75, -0.25), metalColor)

	local seat = Instance.new("VehicleSeat")
	seat.Name = "DriverSeat"
	seat.Size = Vector3.new(0.9, 0.35, 0.9)
	seat.CFrame = root.CFrame * CFrame.new(0, 2.52, 0.3)
	seat.Transparency = 1
	seat.Anchored = false
	seat.Massless = true
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.HeadsUpDisplay = false
	seat.Parent = model
	local seatWeld = Instance.new("WeldConstraint")
	seatWeld.Part0 = root
	seatWeld.Part1 = seat
	seatWeld.Parent = root

	local orientationAttachment = Instance.new("Attachment")
	orientationAttachment.Parent = root
	local orientation = Instance.new("AlignOrientation")
	orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
	orientation.Attachment0 = orientationAttachment
	orientation.CFrame = CFrame.lookAt(Vector3.zero, heading, Vector3.yAxis)
	orientation.MaxTorque = Movement.BicycleStabilityTorque
	orientation.Responsiveness = Movement.BicycleTurnResponsiveness
	orientation.Parent = root

	model.Parent = Workspace
	local bicycle: BicycleState = {
		Model = model,
		Root = root,
		Seat = seat,
		Orientation = orientation,
		Heading = heading,
		Speed = 0,
	}
	bicycles[player] = bicycle

	seat:Sit(humanoid)
	if bicycles[player] ~= bicycle or seat.Occupant ~= humanoid then
		destroyBicycle(player)
		warn(string.format("[MovementService] Could not seat %s on their bicycle", player.Name))
		return false
	end

	local canSetNetworkOwner, ownershipReason = root:CanSetNetworkOwnership()
	if canSetNetworkOwner then
		root:SetNetworkOwner(nil)
	else
		warn(string.format("[MovementService] Could not assign bicycle network ownership for %s: %s", player.Name, ownershipReason))
	end
	return true
end

local function setupPlayer(player: Player)
	if modes[player] ~= nil then
		return
	end
	modes[player] = "Walk"
	player:SetAttribute("RidingBicycle", false)
	characterConnections[player] = player.CharacterAdded:Connect(function()
		modes[player] = "Walk"
		destroyBicycle(player)
		player:SetAttribute("RidingBicycle", false)
		task.defer(applyMovement, player)
	end)
	if player.Character ~= nil then
		task.defer(applyMovement, player)
	end
end

local function setSprint(player: Player, sprinting: boolean)
	if modes[player] == "Bicycle" then
		return
	end
	if sprinting then
		modes[player] = "Sprint"
	elseif modes[player] == "Sprint" then
		modes[player] = "Walk"
	end
	applyMovement(player)
end

local function setBicycle(player: Player, riding: boolean)
	if riding then
		if bicycles[player] ~= nil then
			return
		end
		local data = DataService:GetData(player)
		if data == nil or data.Tools.Bicycle < 1 then
			return
		end
		if not createBicycle(player) then
			return
		end
		modes[player] = "Bicycle"
	else
		modes[player] = "Walk"
		destroyBicycle(player)
	end
	applyMovement(player)
end

local function updateBicycle(player: Player, bicycle: BicycleState, deltaTime: number)
	local occupant = bicycle.Seat.Occupant
	if occupant == nil or occupant.Health <= 0 or occupant.Parent ~= player.Character then
		finishBicycle(player, bicycle)
		return
	end

	local throttle = math.clamp(bicycle.Seat.ThrottleFloat, -1, 1)
	local targetSpeed = 0
	if throttle > 0 then
		targetSpeed = Movement.BicycleSpeed
	elseif throttle < 0 then
		targetSpeed = -Movement.BicycleReverseSpeed
	end

	local acceleration = if throttle == 0 then Movement.BicycleBraking else Movement.BicycleAcceleration
	local maximumSpeedChange = acceleration * deltaTime
	bicycle.Speed += math.clamp(targetSpeed - bicycle.Speed, -maximumSpeedChange, maximumSpeedChange)

	local steer = math.clamp(bicycle.Seat.SteerFloat, -1, 1)
	if steer ~= 0 and bicycle.Speed ~= 0 then
		local speedScale = math.clamp(math.abs(bicycle.Speed) / Movement.BicycleSpeed, 0, 1)
		local reverseScale = if bicycle.Speed < 0 then -1 else 1
		local turnAngle = -steer * Movement.BicycleTurnRate * speedScale * reverseScale * deltaTime
		local turnedHeading = CFrame.fromAxisAngle(Vector3.yAxis, turnAngle):VectorToWorldSpace(bicycle.Heading)
		bicycle.Heading = Vector3.new(turnedHeading.X, 0, turnedHeading.Z).Unit
	end

	bicycle.Orientation.CFrame = CFrame.lookAt(Vector3.zero, bicycle.Heading, Vector3.yAxis)
	local currentVelocity = bicycle.Root.AssemblyLinearVelocity
	bicycle.Root.AssemblyLinearVelocity = Vector3.new(
		bicycle.Heading.X * bicycle.Speed,
		currentVelocity.Y,
		bicycle.Heading.Z * bicycle.Speed
	)
end

function MovementService.Init()
	Players.PlayerAdded:Connect(setupPlayer)
	Players.PlayerRemoving:Connect(function(player)
		destroyBicycle(player)
		modes[player] = nil
		local connection = characterConnections[player]
		if connection ~= nil then
			connection:Disconnect()
			characterConnections[player] = nil
		end
	end)
	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end
	RunService.Heartbeat:Connect(function(deltaTime)
		for player, bicycle in pairs(bicycles) do
			updateBicycle(player, bicycle, deltaTime)
		end
	end)

	Net.OnServerEvent("RequestSprint", function(player, sprinting: boolean)
		setSprint(player, sprinting)
	end, {
		ValidateArguments = function(_player, sprinting)
			return typeof(sprinting) == "boolean"
		end,
	})

	Net.OnServerEvent("RequestRideBicycle", function(player, riding: boolean)
		setBicycle(player, riding)
	end, {
		ValidateArguments = function(_player, riding)
			return typeof(riding) == "boolean"
		end,
	})
end

return MovementService
