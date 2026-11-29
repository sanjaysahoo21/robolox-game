--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

type FishingPose = "Idle" | "Pull" | "Take" | "Place" | "Rest"
type AnimationJoint = Motor6D | AnimationConstraint
type AnimationState = {
	Connection: RBXScriptConnection?,
	Pose: FishingPose,
	PoseStartedAt: number,
	PoseDuration: number,
	IdleStartedAt: number,
	LastOffsets: { [AnimationJoint]: CFrame },
	FromOffsets: { [AnimationJoint]: CFrame },
}

local FishingAnimationController = {}
local activeAnimations: { [Model]: AnimationState } = {}
local boundPlayers: { [Player]: boolean } = {}

local function normalizeJointName(name: string): string
	return string.lower(string.gsub(name, " ", ""))
end

local function easeInOut(progress: number): number
	local clamped = math.clamp(progress, 0, 1)
	return clamped * clamped * (3 - 2 * clamped)
end

local function parseFishingPose(value: any): FishingPose
	if value == "Pull" then
		return "Pull"
	elseif value == "Take" then
		return "Take"
	elseif value == "Place" then
		return "Place"
	elseif value == "Rest" then
		return "Rest"
	end
	return "Idle"
end

local function getPoseTarget(jointName: string, pose: FishingPose, idleElapsed: number): CFrame
	if pose == "Idle" then
		local breathing = math.sin(idleElapsed * 1.6)
		local sway = math.sin(idleElapsed * 0.72)
		if jointName == "waist" then
			return CFrame.Angles(math.rad(3.5 * breathing), 0, math.rad(1.3 * sway))
		elseif jointName == "neck" then
			return CFrame.Angles(math.rad(-2 * breathing), math.rad(4.5 * sway), 0)
		elseif jointName == "rightshoulder" then
			return CFrame.Angles(math.rad(2.5 * breathing), 0, math.rad(-2.8 * sway))
		elseif jointName == "leftshoulder" then
			return CFrame.Angles(math.rad(2.2 * breathing), 0, math.rad(2.8 * sway))
		elseif jointName == "rightelbow" then
			return CFrame.Angles(math.rad(-2.3 * breathing), 0, 0)
		elseif jointName == "leftelbow" then
			return CFrame.Angles(math.rad(-2.3 * breathing), 0, 0)
		elseif jointName == "rightwrist" or jointName == "leftwrist" then
			return CFrame.Angles(0, 0, math.rad(1.2 * sway))
		end
		return CFrame.new()
	elseif pose == "Pull" then
		if jointName == "waist" then
			return CFrame.Angles(math.rad(10), 0, 0)
		elseif jointName == "neck" then
			return CFrame.Angles(math.rad(-5), 0, 0)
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
		elseif jointName == "neck" then
			return CFrame.Angles(math.rad(-4), 0, 0)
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
		elseif jointName == "neck" then
			return CFrame.Angles(math.rad(-8), 0, 0)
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

local function stopAnimation(character: Model)
	local state = activeAnimations[character]
	if state ~= nil then
		if state.Connection ~= nil then
			state.Connection:Disconnect()
		end
		activeAnimations[character] = nil
	end
end

local function startAnimation(targetPlayer: Player, character: Model)
	if activeAnimations[character] ~= nil then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return
	end

	local joints: { [AnimationJoint]: string } = {}
	for _, descendant in ipairs(character:GetDescendants()) do
		if not descendant:IsA("Motor6D") and not descendant:IsA("AnimationConstraint") then
			continue
		end
		local jointName = normalizeJointName(descendant.Name)
		if jointName == "waist"
			or jointName == "neck"
			or jointName == "rightshoulder"
			or jointName == "leftshoulder"
			or jointName == "rightelbow"
			or jointName == "leftelbow"
			or jointName == "rightwrist"
			or jointName == "leftwrist"
		then
			joints[descendant] = jointName
		end
	end

	local state: AnimationState = {
		Connection = nil,
		Pose = "Idle",
		PoseStartedAt = os.clock(),
		PoseDuration = 0,
		IdleStartedAt = os.clock(),
		LastOffsets = {},
		FromOffsets = {},
	}
	for joint in pairs(joints) do
		state.LastOffsets[joint] = CFrame.new()
		state.FromOffsets[joint] = CFrame.new()
	end
	activeAnimations[character] = state

	state.Connection = RunService.PreSimulation:Connect(function()
		if character.Parent == nil or humanoid.Health <= 0 or targetPlayer:GetAttribute("FishingActive") ~= true then
			stopAnimation(character)
			return
		end

		local now = os.clock()
		local pose = parseFishingPose(targetPlayer:GetAttribute("FishingAnimationPose"))
		if pose ~= state.Pose then
			state.Pose = pose
			state.PoseStartedAt = now
			local durationValue = targetPlayer:GetAttribute("FishingAnimationDuration")
			state.PoseDuration = if typeof(durationValue) == "number" and durationValue > 0
				then durationValue
				else 0
			table.clear(state.FromOffsets)
			for joint in pairs(joints) do
				state.FromOffsets[joint] = state.LastOffsets[joint] or CFrame.new()
			end
		end

		local progress = if state.PoseDuration > 0
			then easeInOut((now - state.PoseStartedAt) / state.PoseDuration)
			else 1
		local idleElapsed = now - state.IdleStartedAt
		for joint, jointName in pairs(joints) do
			if joint.Parent == nil then
				continue
			end
			local targetOffset = getPoseTarget(jointName, state.Pose, idleElapsed)
			local fromOffset = state.FromOffsets[joint] or CFrame.new()
			local offset = fromOffset:Lerp(targetOffset, progress)
			state.LastOffsets[joint] = offset
			joint.Transform = joint.Transform * offset
		end
	end)
end

local function updatePlayerAnimation(targetPlayer: Player)
	local character = targetPlayer.Character
	if character == nil then
		return
	end
	if targetPlayer:GetAttribute("FishingActive") == true then
		startAnimation(targetPlayer, character)
	else
		stopAnimation(character)
	end
end

local function bindPlayer(targetPlayer: Player)
	if boundPlayers[targetPlayer] then
		return
	end
	boundPlayers[targetPlayer] = true
	targetPlayer:GetAttributeChangedSignal("FishingActive"):Connect(function()
		updatePlayerAnimation(targetPlayer)
	end)
	targetPlayer.CharacterAdded:Connect(function(character)
		task.defer(function()
			if targetPlayer:GetAttribute("FishingActive") == true then
				startAnimation(targetPlayer, character)
			end
		end)
	end)
	targetPlayer.CharacterRemoving:Connect(stopAnimation)
	updatePlayerAnimation(targetPlayer)
end

function FishingAnimationController.Init()
	for _, targetPlayer in ipairs(Players:GetPlayers()) do
		bindPlayer(targetPlayer)
	end
	Players.PlayerAdded:Connect(bindPlayer)
	Players.PlayerRemoving:Connect(function(leavingPlayer)
		local character = leavingPlayer.Character
		if character ~= nil then
			stopAnimation(character)
		end
		boundPlayers[leavingPlayer] = nil
	end)
end

return FishingAnimationController
