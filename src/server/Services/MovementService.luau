--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Movement = require(Shared:WaitForChild("Config"):WaitForChild("Movement"))
local DataService = require(script.Parent:WaitForChild("DataService"))
local Net = require(script.Parent.Parent:WaitForChild("Net"))

type MovementMode = "Walk" | "Sprint" | "Bicycle"

local BICYCLE_SCALE = 1.6
local MovementService = {}
local modes: { [Player]: MovementMode } = {}
local bicycleModels: { [Player]: Model } = {}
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
	part.Size = size * BICYCLE_SCALE
	part.CFrame = root.CFrame * CFrame.new(localCFrame.Position * BICYCLE_SCALE) * localCFrame.Rotation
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

local function removeBicycle(player: Player)
	local model = bicycleModels[player]
	if model ~= nil then
		model:Destroy()
		bicycleModels[player] = nil
	end
end

local function createBicycle(player: Player): boolean
	removeBicycle(player)

	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or rootPart == nil or not rootPart:IsA("BasePart") then
		return false
	end

	local model = Instance.new("Model")
	model.Name = "Bicycle_" .. tostring(player.UserId)
	model.Parent = Workspace

	local root = Instance.new("Part")
	root.Name = "BikeRoot"
	root.Size = Vector3.new(0.1, 0.1, 0.1)
	root.CFrame = rootPart.CFrame * CFrame.new(0, -2.35, -0.55)
	root.Transparency = 1
	root.Anchored = false
	root.Massless = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Parent = model
	model.PrimaryPart = root

	local frameColor = Color3.fromRGB(57, 117, 86)
	local tireColor = Color3.fromRGB(35, 38, 37)
	local metalColor = Color3.fromRGB(175, 184, 176)
	makeBikePart(model, root, "RearWheel", Vector3.new(0.16, 0.98, 0.98), CFrame.new(0, 0.51, 0.54), tireColor, Enum.PartType.Cylinder)
	makeBikePart(model, root, "FrontWheel", Vector3.new(0.16, 0.98, 0.98), CFrame.new(0, 0.51, -1.43), tireColor, Enum.PartType.Cylinder)
	addBikeBar(model, root, Vector3.new(0, 0.51, 0.54), Vector3.new(0, 1.18, 0.24), 0.1, frameColor)
	addBikeBar(model, root, Vector3.new(0, 1.18, 0.24), Vector3.new(0, 0.72, -0.22), 0.1, frameColor)
	addBikeBar(model, root, Vector3.new(0, 0.72, -0.22), Vector3.new(0, 0.51, 0.54), 0.1, frameColor)
	addBikeBar(model, root, Vector3.new(0, 1.18, 0.24), Vector3.new(0, 1.16, -1.08), 0.1, frameColor)
	addBikeBar(model, root, Vector3.new(0, 1.16, -1.08), Vector3.new(0, 0.51, -1.43), 0.1, frameColor)
	addBikeBar(model, root, Vector3.new(0, 0.72, -0.22), Vector3.new(0, 0.51, -1.43), 0.1, frameColor)
	makeBikePart(model, root, "Seat", Vector3.new(0.48, 0.12, 0.28), CFrame.new(0, 1.28, 0.26), Color3.fromRGB(39, 43, 41))
	makeBikePart(model, root, "Handlebar", Vector3.new(0.72, 0.08, 0.08), CFrame.new(0, 1.23, -1.08), metalColor)
	makeBikePart(model, root, "Pedal", Vector3.new(0.58, 0.08, 0.08), CFrame.new(0, 0.72, -0.22), metalColor)

	local attachment = Instance.new("WeldConstraint")
	attachment.Part0 = root
	attachment.Part1 = rootPart
	attachment.Parent = root
	bicycleModels[player] = model
	return true
end

local function applyMovement(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end

	local mode = modes[player] or "Walk"
	if mode == "Bicycle" then
		humanoid.WalkSpeed = Movement.BicycleSpeed
	elseif mode == "Sprint" then
		humanoid.WalkSpeed = Movement.SprintSpeed
	else
		humanoid.WalkSpeed = Movement.WalkSpeed
	end
	player:SetAttribute("RidingBicycle", mode == "Bicycle")
end

local function setupPlayer(player: Player)
	if modes[player] ~= nil then
		return
	end
	modes[player] = "Walk"
	player:SetAttribute("RidingBicycle", false)
	characterConnections[player] = player.CharacterAdded:Connect(function()
		modes[player] = "Walk"
		removeBicycle(player)
		player:SetAttribute("RidingBicycle", false)
		task.defer(applyMovement, player)
	end)
	if player.Character ~= nil then
		task.defer(applyMovement, player)
	end
end

local function setSprint(player: Player, sprinting: boolean)
	if sprinting then
		if modes[player] ~= "Bicycle" then
			modes[player] = "Sprint"
		end
	elseif modes[player] == "Sprint" then
		modes[player] = "Walk"
	end
	applyMovement(player)
end

local function setBicycle(player: Player, riding: boolean)
	if riding then
		local data = DataService:GetData(player)
		if data == nil or data.Tools.Bicycle < 1 then
			return
		end
		if not createBicycle(player) then
			return
		end
		modes[player] = "Bicycle"
	else
		if modes[player] == "Bicycle" then
			modes[player] = "Walk"
		end
		removeBicycle(player)
	end
	applyMovement(player)
end

function MovementService.Init()
	Players.PlayerAdded:Connect(setupPlayer)
	Players.PlayerRemoving:Connect(function(player)
		removeBicycle(player)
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
