--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local SharedNet = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))
local player = Players.LocalPlayer
local sprintRemote = SharedNet.GetRemoteEvent("RequestSprint")

local MovementController = {}
local sprintButton: TextButton? = nil
local sprinting = false
local forwardHeld = false
local shiftHeld = false
local touchSprintHeld = false
local activeTouch: InputObject? = nil

local function findPanel(playerGui: Instance, screenName: string, panelName: string): GuiObject?
	local screen = playerGui:FindFirstChild(screenName)
	local panel = screen and screen:FindFirstChild(panelName)
	return if panel ~= nil and panel:IsA("GuiObject") then panel else nil
end

local function updateSprintButtonVisibility()
	if sprintButton == nil then
		return
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		sprintButton.Visible = false
		return
	end
	local farmPanel = findPanel(playerGui, "KingdomFarmGui", "FarmPanel")
	local inventoryPanel = findPanel(playerGui, "KingdomInventoryGui", "InventoryPanel")
	local menuOpen = (farmPanel ~= nil and farmPanel.Visible)
		or (inventoryPanel ~= nil and inventoryPanel.Visible)
		or player:GetAttribute("RidingBicycle") == true
	sprintButton.Visible = UserInputService.TouchEnabled and not menuOpen
end

local function setSprinting(enabled: boolean)
	if sprinting == enabled then
		return
	end
	sprinting = enabled
	sprintRemote:FireServer(enabled)
	if sprintButton ~= nil then
		sprintButton.BackgroundColor3 = if enabled
			then Color3.fromRGB(183, 91, 70)
			else Color3.fromRGB(65, 106, 79)
	end
end

local function updateSprintInput()
	local keyboardSprint = forwardHeld and shiftHeld and UserInputService:GetFocusedTextBox() == nil
	local ridingBicycle = player:GetAttribute("RidingBicycle") == true
	setSprinting(not ridingBicycle and (keyboardSprint or touchSprintHeld))
end

function MovementController.Init()
	local playerGui = player:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = "KingdomMovementGui"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 25
	gui.Parent = playerGui

	local button = Instance.new("TextButton")
	button.Name = "SprintButton"
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(0.97, 0, 0.78, 0)
	button.Size = UDim2.fromOffset(104, 52)
	button.BackgroundColor3 = Color3.fromRGB(65, 106, 79)
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBold
	button.Text = "Sprint"
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.TextSize = 16
	button.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = button
	sprintButton = button
	updateSprintButtonVisibility()
	player:GetAttributeChangedSignal("RidingBicycle"):Connect(function()
		updateSprintButtonVisibility()
		updateSprintInput()
	end)

	for _, path in {
		{ Screen = "KingdomFarmGui", Panel = "FarmPanel" },
		{ Screen = "KingdomInventoryGui", Panel = "InventoryPanel" },
	} do
		local panel = findPanel(playerGui, path.Screen, path.Panel)
		if panel ~= nil then
			panel:GetPropertyChangedSignal("Visible"):Connect(updateSprintButtonVisibility)
		end
	end

	button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch
			or input.UserInputType == Enum.UserInputType.MouseButton1
		then
			activeTouch = input
			touchSprintHeld = true
			updateSprintInput()
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.W then
			forwardHeld = false
		elseif input.KeyCode == Enum.KeyCode.LeftShift then
			shiftHeld = false
		end
		if activeTouch == input then
			activeTouch = nil
			touchSprintHeld = false
		end
		updateSprintInput()
	end)
	UserInputService.InputBegan:Connect(function(input)
		if UserInputService:GetFocusedTextBox() ~= nil then
			return
		end
		if input.KeyCode == Enum.KeyCode.W then
			forwardHeld = true
		elseif input.KeyCode == Enum.KeyCode.LeftShift then
			shiftHeld = true
		end
		updateSprintInput()
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		activeTouch = nil
		forwardHeld = false
		shiftHeld = false
		touchSprintHeld = false
		setSprinting(false)
	end)

	player.CharacterAdded:Connect(function()
		activeTouch = nil
		forwardHeld = false
		shiftHeld = false
		touchSprintHeld = false
		setSprinting(false)
	end)
end

return MovementController
