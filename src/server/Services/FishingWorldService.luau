--!strict

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Tags = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Tags"))

type Ripple = {
	Water: BasePart,
	Part: Part,
	OffsetX: number,
	OffsetZ: number,
	Phase: number,
}

type FishMotion = {
	Model: Model,
	Water: BasePart,
	OriginLocal: Vector3,
	BaseRotation: CFrame,
	BaseForward: Vector3,
	Phase: number,
	RadiusX: number,
	RadiusZ: number,
	SwimSpeed: number,
	JumpPeriod: number,
	JumpOffset: number,
	JumpDuration: number,
	JumpHeight: number,
}

local FishingWorldService = {}
local ripples: { Ripple } = {}
local fishMotions: { FishMotion } = {}
local configuredFish: { [Model]: boolean } = {}
local configuredDocks: { [Instance]: boolean } = {}
local configuredWater: { [BasePart]: boolean } = {}
local WATER_SURFACE_LIFT = 0.12
local fishRandom = Random.new()

local function anchorParts(instance: Instance)
	if instance:IsA("BasePart") then
		instance.Anchored = true
	end
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
		end
	end
end

local function getDockBounds(dock: Instance): (CFrame?, Vector3?)
	if dock:IsA("Model") then
		if dock:GetExtentsSize().Magnitude > 0 then
			return dock:GetBoundingBox()
		end
	elseif dock:IsA("BasePart") then
		return dock.CFrame, dock.Size
	end
	return nil
end

local function getWorldPosition(instance: Instance): Vector3?
	if instance:IsA("BasePart") then
		return instance.Position
	elseif instance:IsA("Model") then
		return instance:GetPivot().Position
	end
	return nil
end

local function findNearestWater(position: Vector3): BasePart?
	local nearest: BasePart? = nil
	local nearestDistance = math.huge
	for _, candidate in CollectionService:GetTagged(Tags.FishingWater) do
		if candidate:IsA("BasePart") then
			local distance = (candidate.Position - position).Magnitude
			if distance < nearestDistance then
				nearest = candidate
				nearestDistance = distance
			end
		end
	end
	return nearest
end

local function configureFish(model: Model, water: BasePart, index: number, total: number)
	if configuredFish[model] then
		return
	end
	configuredFish[model] = true

	local primaryPart = model.PrimaryPart
	if primaryPart == nil then
		local fishMain = model:FindFirstChild("FishMain", true)
		if fishMain ~= nil and fishMain:IsA("BasePart") then
			model.PrimaryPart = fishMain
			primaryPart = fishMain
		end
	end
	if primaryPart == nil then
		warn(string.format("[FishingWorld] Fish model %s has no PrimaryPart or FishMain", model:GetFullName()))
		configuredFish[model] = nil
		return
	end

	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BaseScript") then
			descendant.Enabled = false
		elseif descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
		end
	end

	local angle = (index - 1) / math.max(total, 1) * math.pi * 2
	local originLocal = Vector3.new(
		math.cos(angle) * water.Size.X * 0.28,
		water.Size.Y * 0.5,
		math.sin(angle) * water.Size.Z * 0.25
	)
	local initialPivot = model:GetPivot()
	local baseRotation = initialPivot.Rotation
	local baseForward = baseRotation.LookVector
	local initialPosition = water.CFrame:PointToWorldSpace(originLocal)
	model:PivotTo(CFrame.new(initialPosition) * baseRotation)

	table.insert(fishMotions, {
		Model = model,
		Water = water,
		OriginLocal = originLocal,
		BaseRotation = baseRotation,
		BaseForward = baseForward,
		Phase = fishRandom:NextNumber(0, math.pi * 2),
		RadiusX = fishRandom:NextNumber(water.Size.X * 0.025, water.Size.X * 0.045),
		RadiusZ = fishRandom:NextNumber(water.Size.Z * 0.025, water.Size.Z * 0.045),
		SwimSpeed = fishRandom:NextNumber(0.45, 0.7),
		JumpPeriod = fishRandom:NextNumber(14, 22),
		JumpOffset = fishRandom:NextNumber(0, 22),
		JumpDuration = fishRandom:NextNumber(0.8, 1.05),
		JumpHeight = fishRandom:NextNumber(2.2, 3.1),
	})
end

local function setupFishSchool()
	local fishFolder = Workspace:FindFirstChild("Fish Folder")
	if fishFolder == nil then
		return
	end

	local fishModels: { Model } = {}
	for _, child in fishFolder:GetChildren() do
		if child:IsA("Model") and child:FindFirstChild("FishMain", true) ~= nil then
			table.insert(fishModels, child)
		end
	end
	table.sort(fishModels, function(left, right)
		return left.Name < right.Name
	end)

	for index, model in ipairs(fishModels) do
		local water = findNearestWater(model:GetPivot().Position)
		if water == nil then
			warn(string.format("[FishingWorld] No nearby water found for fish %s", model:GetFullName()))
			continue
		end
		configureFish(model, water, index, #fishModels)
	end

	fishFolder.ChildAdded:Connect(function(child)
		if not child:IsA("Model") or child:FindFirstChild("FishMain", true) == nil then
			return
		end
		task.defer(function()
			if child.Parent ~= fishFolder or configuredFish[child] then
				return
			end
			local water = findNearestWater(child:GetPivot().Position)
			if water == nil then
				warn(string.format("[FishingWorld] No nearby water found for fish %s", child:GetFullName()))
				return
			end
			local index = #fishMotions + 1
			configureFish(child, water, index, index)
		end)
	end)
end

local function updateFishMotions(now: number)
	for index = #fishMotions, 1, -1 do
		local motion = fishMotions[index]
		if motion.Model.Parent == nil or motion.Water.Parent == nil then
			configuredFish[motion.Model] = nil
			table.remove(fishMotions, index)
			continue
		end

		local phase = now * motion.SwimSpeed + motion.Phase
		local localX = motion.OriginLocal.X + math.cos(phase) * motion.RadiusX
		local localZ = motion.OriginLocal.Z + math.sin(phase) * motion.RadiusZ
		local localVelocity = Vector3.new(
			-math.sin(phase) * motion.RadiusX * motion.SwimSpeed,
			0,
			math.cos(phase) * motion.RadiusZ * motion.SwimSpeed
		)
		local up = motion.Water.CFrame.UpVector
		local baseForward = motion.BaseForward - up * motion.BaseForward:Dot(up)
		local desiredForward = motion.Water.CFrame:VectorToWorldSpace(localVelocity)
		desiredForward -= up * desiredForward:Dot(up)
		if baseForward.Magnitude < 0.01 or desiredForward.Magnitude < 0.01 then
			continue
		end
		baseForward = baseForward.Unit
		desiredForward = desiredForward.Unit
		local headingAngle = math.atan2(
			baseForward:Cross(desiredForward):Dot(up),
			baseForward:Dot(desiredForward)
		)
		local rotation = CFrame.fromAxisAngle(up, headingAngle) * motion.BaseRotation

		local jumpTime = (now + motion.JumpOffset) % motion.JumpPeriod
		local jumpProgress = if jumpTime < motion.JumpDuration then jumpTime / motion.JumpDuration else nil
		local jumpHeight = if jumpProgress ~= nil
			then math.sin(jumpProgress * math.pi) * motion.JumpHeight
			else 0
		local jumpPitch = if jumpProgress ~= nil
			then math.rad(-14) * math.cos(jumpProgress * math.pi)
			else 0
		local tailWag = math.sin(now * 6 + motion.Phase) * math.rad(5)
		local localPosition = Vector3.new(localX, motion.OriginLocal.Y + jumpHeight, localZ)
		local worldPosition = motion.Water.CFrame:PointToWorldSpace(localPosition)
		motion.Model:PivotTo(CFrame.new(worldPosition) * rotation * CFrame.Angles(jumpPitch, tailWag, 0))
	end
end

type ShorePoint = {
	X: number,
	Z: number,
	GroundY: number?,
	Angle: number,
}

local function getTerrainHeight(x: number, z: number, originY: number, params: RaycastParams): number?
	local result = Workspace:Raycast(
		Vector3.new(x, originY, z),
		Vector3.new(0, -500, 0),
		params
	)
	return if result ~= nil then result.Position.Y else nil
end

local function ensureGroundedPond(water: BasePart)
	local pond: Instance? = water.Parent
	while pond ~= nil and (not pond:IsA("Model") or pond.Name ~= "FishingPond") do
		pond = pond.Parent
	end
	if pond == nil or not pond:IsA("Model") then
		return
	end

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Include
	raycastParams.FilterDescendantsInstances = { Workspace.Terrain }

	local stones: { BasePart } = {}
	for _, child in pond:GetChildren() do
		if child:IsA("BasePart") and child.Name == "ShoreStone" then
			table.insert(stones, child)
		end
	end
	local stoneCount = math.max(36, #stones)
	local radiusX = water.Size.X * 0.5 + 2
	local radiusZ = water.Size.Z * 0.5 + 2
	local originY = water.Position.Y + 150
	local shorePoints: { ShorePoint } = {}
	local groundHeights: { number } = {}

	for index = 1, stoneCount do
		local angle = (index - 1) / stoneCount * math.pi * 2
		local directionX = math.cos(angle)
		local directionZ = math.sin(angle)
		local pointX = water.Position.X + directionX * radiusX
		local pointZ = water.Position.Z + directionZ * radiusZ
		local groundY = getTerrainHeight(pointX, pointZ, originY, raycastParams)

		local extension = 2
		while groundY == nil and extension <= 10 do
			pointX = water.Position.X + directionX * (radiusX + extension)
			pointZ = water.Position.Z + directionZ * (radiusZ + extension)
			groundY = getTerrainHeight(pointX, pointZ, originY, raycastParams)
			extension += 2
		end

		table.insert(shorePoints, {
			X = pointX,
			Z = pointZ,
			GroundY = groundY,
			Angle = angle,
		})
		if groundY ~= nil then
			table.insert(groundHeights, groundY)
		end
	end

	local previousWaterY = water.Position.Y
	if #groundHeights >= math.floor(stoneCount * 0.65) then
		table.sort(groundHeights)
		local middle = math.floor((#groundHeights + 1) * 0.5)
		local groundLevel = groundHeights[middle]
		if #groundHeights % 2 == 0 then
			groundLevel = (groundLevel + groundHeights[middle + 1]) * 0.5
		end
		water.Position = Vector3.new(
			water.Position.X,
			groundLevel + WATER_SURFACE_LIFT - water.Size.Y * 0.5,
			water.Position.Z
		)
	else
		warn(string.format("[FishingWorld] Could not sample enough terrain around %s to level its water", pond:GetFullName()))
	end

	local basin = pond:FindFirstChild("PondBasin")
	if basin ~= nil and basin:IsA("BasePart") then
		basin.Position = water.Position - Vector3.new(0, 3, 0)
		basin.Anchored = true
	end

	local verticalAdjustment = water.Position.Y - previousWaterY
	for _, child in pond:GetChildren() do
		if child:IsA("BasePart") and child.Name == "LilyPad" then
			child.Position += Vector3.new(0, verticalAdjustment, 0)
		end
	end

	local random = Random.new(20261129)
	for index = #stones + 1, stoneCount do
		local stone = Instance.new("Part")
		stone.Name = "ShoreStone"
		stone.Parent = pond
		table.insert(stones, stone)
	end

	for index, shorePoint in ipairs(shorePoints) do
		local stone = stones[index]
		local stoneHeight = random:NextNumber(1.9, 2.6)
		local stoneWidth = random:NextNumber(3.8, 4.7)
		stone.Shape = Enum.PartType.Ball
		stone.Size = Vector3.new(stoneWidth, stoneHeight, stoneWidth)
		stone.Color = if index % 3 == 0
			then Color3.fromRGB(164, 157, 132)
			else Color3.fromRGB(120, 132, 119)
		stone.Material = Enum.Material.Slate
		stone.Anchored = true
		stone.CanCollide = true
		stone.CanTouch = false
		stone.CanQuery = true

		if shorePoint.GroundY == nil then
			stone.Transparency = 1
			stone.CanCollide = false
			warn(string.format("[FishingWorld] No terrain under shore stone %d of %s", index, pond:GetFullName()))
			continue
		end

		stone.Transparency = 0
		stone.CFrame = CFrame.new(
			shorePoint.X,
			shorePoint.GroundY + stoneHeight * 0.5,
			shorePoint.Z
		) * CFrame.Angles(0, shorePoint.Angle, 0)
	end
end

local function makePond(dockCFrame: CFrame, dockSize: Vector3): BasePart
	local existing = Workspace:FindFirstChild("FishingPond")
	if existing ~= nil then
		local water = existing:FindFirstChild("WaterSurface", true)
		if water ~= nil and water:IsA("BasePart") then
			CollectionService:AddTag(water, Tags.FishingWater)
			ensureGroundedPond(water)
			return water
		end
		error("FishingPond exists but has no WaterSurface BasePart")
	end

	local forward = Vector3.new(dockCFrame.LookVector.X, 0, dockCFrame.LookVector.Z)
	if forward.Magnitude < 0.01 then
		forward = Vector3.new(0, 0, -1)
	else
		forward = forward.Unit
	end

	local pondCenter = dockCFrame.Position + forward * 18
	pondCenter = Vector3.new(
		pondCenter.X,
		dockCFrame.Position.Y - dockSize.Y * 0.5 + 1.2,
		pondCenter.Z
	)

	local pond = Instance.new("Model")
	pond.Name = "FishingPond"
	pond:SetAttribute("GeneratedByFishingWorld", true)
	pond.Parent = Workspace

	local basin = Instance.new("Part")
	basin.Name = "PondBasin"
	basin.Shape = Enum.PartType.Ball
	basin.Size = Vector3.new(56, 3, 44)
	basin.Position = pondCenter - Vector3.new(0, 3, 0)
	basin.Color = Color3.fromRGB(89, 105, 93)
	basin.Material = Enum.Material.Slate
	basin.Anchored = true
	basin.CanCollide = true
	basin.CanTouch = false
	basin.CanQuery = true
	basin.Parent = pond

	local water = Instance.new("Part")
	water.Name = "WaterSurface"
	water.Shape = Enum.PartType.Block
	water.Size = Vector3.new(49, 0.8, 37)
	water.Position = pondCenter
	local waterMesh = Instance.new("SpecialMesh")
	waterMesh.Name = "WaterSurfaceMesh"
	waterMesh.MeshType = Enum.MeshType.Sphere
	waterMesh.Scale = Vector3.new(1, 1, 1)
	waterMesh.Parent = water
	water.Color = Color3.fromRGB(22, 106, 143)
	water.Material = Enum.Material.SmoothPlastic
	water.Transparency = 0.02
	water.Reflectance = 0.05
	water.Anchored = true
	water.CanCollide = false
	water.CanTouch = false
	water.CanQuery = false
	water.Parent = pond
	pond.PrimaryPart = water

	local random = Random.new(20261129)
	for index = 1, 18 do
		local angle = (index - 1) / 18 * math.pi * 2
		local rock = Instance.new("Part")
		rock.Name = "ShoreStone"
		rock.Shape = Enum.PartType.Ball
		rock.Size = Vector3.new(
			random:NextNumber(3.2, 5.2),
			random:NextNumber(1.7, 2.7),
			random:NextNumber(3.2, 5.2)
		)
		rock.CFrame = CFrame.new(
			pondCenter.X + math.cos(angle) * 26,
			pondCenter.Y - 0.45,
			pondCenter.Z + math.sin(angle) * 19.5
		) * CFrame.Angles(0, angle, 0)
		rock.Color = if index % 3 == 0
			then Color3.fromRGB(164, 157, 132)
			else Color3.fromRGB(120, 132, 119)
		rock.Material = Enum.Material.Slate
		rock.Anchored = true
		rock.CanCollide = true
		rock.CanTouch = false
		rock.CanQuery = true
		rock.Parent = pond
	end

	for index, offset in {
		Vector3.new(-11, 0, -3),
		Vector3.new(-4, 0, 9),
		Vector3.new(8, 0, 5),
		Vector3.new(12, 0, -6),
	} do
		local pad = Instance.new("Part")
		pad.Name = "LilyPad"
		pad.Shape = Enum.PartType.Cylinder
		pad.Size = Vector3.new(0.14, 1.6, 1.35)
		pad.CFrame = CFrame.new(pondCenter + offset + Vector3.new(0, 0.18, 0))
			* CFrame.Angles(0, math.rad(index * 31), math.rad(90))
		pad.Color = Color3.fromRGB(69, 132, 87)
		pad.Material = Enum.Material.SmoothPlastic
		pad.Anchored = true
		pad.CanCollide = false
		pad.CanTouch = false
		pad.CanQuery = false
		pad.Parent = pond
	end

	ensureGroundedPond(water)
	CollectionService:AddTag(water, Tags.FishingWater)
	return water
end

local function ensureFishingSpot(water: BasePart)
	for _, spot in CollectionService:GetTagged(Tags.FishingSpot) do
		if spot:IsA("BasePart") and (spot.Position - water.Position).Magnitude <= 40 then
			spot.CFrame = water.CFrame * CFrame.new(0, water.Size.Y * 0.5 + 0.05, 0)
			return
		end
	end

	local spot = Instance.new("Part")
	spot.Name = "FishingSpotRuntime"
	spot.Size = Vector3.new(1, 0.1, 1)
	spot.CFrame = water.CFrame * CFrame.new(0, water.Size.Y * 0.5 + 0.05, 0)
	spot.Transparency = 1
	spot.Anchored = true
	spot.CanCollide = false
	spot.CanTouch = false
	spot.CanQuery = false
	spot.Parent = Workspace
	spot:SetAttribute("WaterType", "Lake")
	CollectionService:AddTag(spot, Tags.FishingSpot)
end

local function makePart(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = Enum.Material.WoodPlanks
	part.Anchored = true
	part.CanCollide = true
	part.CanTouch = false
	part.CanQuery = true
	part.Parent = parent
	return part
end

local function createTub(dock: Instance, seat: Seat): Model
	local model = Instance.new("Model")
	model.Name = "FishingTub"

	local tubCFrame = seat.CFrame * CFrame.new(2.25, -0.15, 0)
	local wood = Color3.fromRGB(153, 102, 59)
	local bottom = makePart(model, "TubBottom", Vector3.new(1.7, 0.18, 1.25), tubCFrame, wood)
	model.PrimaryPart = bottom
	makePart(model, "TubFront", Vector3.new(1.7, 0.72, 0.12), tubCFrame * CFrame.new(0, 0.43, -0.57), wood)
	makePart(model, "TubBack", Vector3.new(1.7, 0.72, 0.12), tubCFrame * CFrame.new(0, 0.43, 0.57), wood)
	makePart(model, "TubLeft", Vector3.new(0.12, 0.72, 1.02), tubCFrame * CFrame.new(-0.79, 0.43, 0), wood)
	makePart(model, "TubRight", Vector3.new(0.12, 0.72, 1.02), tubCFrame * CFrame.new(0.79, 0.43, 0), wood)

	model.Parent = dock
	CollectionService:AddTag(model, Tags.FishingTub)
	return model
end

local function setupDock(dock: Instance)
	if configuredDocks[dock] then
		return
	end
	if not dock:IsA("Model") and not dock:IsA("BasePart") then
		warn(string.format("[FishingWorld] %s must be a Model or BasePart", Tags.FishingDock))
		return
	end
	configuredDocks[dock] = true
	anchorParts(dock)

	local dockCFrame, dockSize = getDockBounds(dock)
	if dockCFrame == nil or dockSize == nil then
		warn(string.format("[FishingWorld] Dock %s has no usable bounds", dock:GetFullName()))
		return
	end
	local water = findNearestWater(dockCFrame.Position)
	if water == nil then
		water = makePond(dockCFrame, dockSize)
	end
	ensureFishingSpot(water)
	local facing = if water then water.Position - dockCFrame.Position else dockCFrame.LookVector
	facing = Vector3.new(facing.X, 0, facing.Z)
	if facing.Magnitude < 0.01 then
		facing = Vector3.new(0, 0, -1)
	end
	facing = facing.Unit

	local seat: Seat? = nil
	for _, descendant in dock:GetDescendants() do
		if descendant:IsA("Seat") then
			seat = descendant
			break
		end
	end
	if seat == nil then
		seat = Instance.new("Seat")
		seat.Name = "FishingSeat"
		seat.Size = Vector3.new(2.2, 0.5, 2.2)
		seat.CFrame = CFrame.lookAt(
			Vector3.new(dockCFrame.Position.X, dockCFrame.Position.Y + dockSize.Y * 0.5 + 0.25, dockCFrame.Position.Z),
			Vector3.new(dockCFrame.Position.X, dockCFrame.Position.Y + dockSize.Y * 0.5 + 0.25, dockCFrame.Position.Z) + facing
		)
		seat.Transparency = 1
		seat.Anchored = true
		seat.CanCollide = true
		seat.CanTouch = true
		seat.CanQuery = true
		seat.Parent = dock
	end
	CollectionService:AddTag(seat, Tags.FishingSeat)

	local hasTub = false
	for _, tub in CollectionService:GetTagged(Tags.FishingTub) do
		local tubPosition = getWorldPosition(tub)
		if tubPosition ~= nil and (tubPosition - seat.Position).Magnitude <= 10 then
			hasTub = true
			break
		end
	end
	if not hasTub then
		createTub(dock, seat)
	end
end

local function setupWater(instance: Instance)
	if not instance:IsA("BasePart") or configuredWater[instance] then
		return
	end
	configuredWater[instance] = true
	instance.Anchored = true
	instance.CanCollide = false
	instance.CanTouch = false
	instance.CanQuery = false
	ensureGroundedPond(instance)

	local waterTop = instance.Size.Y * 0.5
	local waterParent = instance.Parent
	for _, candidate in Workspace:GetDescendants() do
		if not candidate:IsA("BasePart")
			or candidate == instance
			or (waterParent ~= nil and candidate:IsDescendantOf(waterParent))
		then
			continue
		end
		local localPosition = instance.CFrame:PointToObjectSpace(candidate.Position)
		local color = candidate.Color
		local isGreen = color.G >= 0.25 and color.G > color.R * 1.15 and color.G > color.B * 1.1
		if isGreen
			and math.abs(localPosition.X) <= instance.Size.X * 0.48
			and math.abs(localPosition.Z) <= instance.Size.Z * 0.48
			and localPosition.Y >= waterTop - 1
			and localPosition.Y <= waterTop + 4
		then
			candidate.Transparency = 1
			candidate.CanCollide = false
			candidate.CanTouch = false
			candidate.CanQuery = false
		end
	end

	local effects = Workspace:FindFirstChild("FishingWaterEffects")
	if effects == nil then
		effects = Instance.new("Folder")
		effects.Name = "FishingWaterEffects"
		effects.Parent = Workspace
	end

	local random = Random.new()
	for index = 1, 4 do
		local ripple = Instance.new("Part")
		ripple.Name = "WaterRipple"
		ripple.Shape = Enum.PartType.Cylinder
		ripple.Size = Vector3.new(0.035, 0.45, 0.45)
		ripple.Material = Enum.Material.Glass
		ripple.Color = Color3.fromRGB(221, 250, 248)
		ripple.Transparency = 0.45
		ripple.Anchored = true
		ripple.CanCollide = false
		ripple.CanTouch = false
		ripple.CanQuery = false
		ripple.Parent = effects
		table.insert(ripples, {
			Water = instance,
			Part = ripple,
			OffsetX = random:NextNumber(-instance.Size.X * 0.28, instance.Size.X * 0.28),
			OffsetZ = random:NextNumber(-instance.Size.Z * 0.28, instance.Size.Z * 0.28),
			Phase = index,
		})
	end
end

local function anchorProp(instance: Instance)
	if not instance:IsA("BasePart") and not instance:IsA("Model") and not instance:IsA("Folder") then
		warn(string.format("[FishingWorld] Tagged prop %s must contain BaseParts", instance:GetFullName()))
		return
	end
	anchorParts(instance)
end

function FishingWorldService.BuildYard(dock: Instance): BasePart?
	if not dock:IsA("Model") and not dock:IsA("BasePart") then
		warn("[FishingWorld] BuildYard requires a dock Model or BasePart")
		return nil
	end
	local dockCFrame, dockSize = getDockBounds(dock)
	if dockCFrame == nil or dockSize == nil then
		warn(string.format("[FishingWorld] Dock %s has no usable bounds", dock:GetFullName()))
		return nil
	end

	local water = findNearestWater(dockCFrame.Position)
	if water == nil then
		water = makePond(dockCFrame, dockSize)
	end
	ensureGroundedPond(water)
	ensureFishingSpot(water)
	setupDock(dock)
	return water
end

function FishingWorldService.Init()
	for _, prop in CollectionService:GetTagged(Tags.FishingProp) do
		anchorProp(prop)
	end
	CollectionService:GetInstanceAddedSignal(Tags.FishingProp):Connect(anchorProp)

	for _, water in CollectionService:GetTagged(Tags.FishingWater) do
		setupWater(water)
	end
	CollectionService:GetInstanceAddedSignal(Tags.FishingWater):Connect(setupWater)

	for _, dock in CollectionService:GetTagged(Tags.FishingDock) do
		setupDock(dock)
	end
	CollectionService:GetInstanceAddedSignal(Tags.FishingDock):Connect(setupDock)
	setupFishSchool()

	local fishMarkets = CollectionService:GetTagged(Tags.FishMarket)
	if #fishMarkets == 0 then
		local counters = CollectionService:GetTagged(Tags.SellCounter)
		if #counters > 0 then
			CollectionService:AddTag(counters[1], Tags.FishMarket)
			warn("[FishingWorld] Using the existing Trading Post counter as the temporary Fish Market")
		else
			warn(string.format("[FishingWorld] No %s tag found", Tags.FishMarket))
		end
	end

	if #CollectionService:GetTagged(Tags.FishingDock) == 0 then
		warn(string.format("[FishingWorld] No %s tag found; fishing seats were not created", Tags.FishingDock))
	end

	local lastFishUpdate = 0
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if now - lastFishUpdate >= 1 / 20 then
			lastFishUpdate = now
			updateFishMotions(now)
		end
		for _, ripple in ipairs(ripples) do
			if ripple.Water.Parent == nil then
				ripple.Part:Destroy()
				continue
			end

			local progress = (now + ripple.Phase * 0.9) % 4 / 4
			local diameter = 0.45 + progress * 2.2
			ripple.Part.Size = Vector3.new(0.035, diameter, diameter)
			ripple.Part.Transparency = 0.45 + progress * 0.5
			local driftX = math.sin(now * 0.3 + ripple.Phase) * 0.25
			local driftZ = math.cos(now * 0.25 + ripple.Phase) * 0.25
			ripple.Part.CFrame = ripple.Water.CFrame
				* CFrame.new(ripple.OffsetX + driftX, ripple.Water.Size.Y * 0.5 + 0.04, ripple.OffsetZ + driftZ)
				* CFrame.Angles(0, 0, math.rad(90))
		end
	end)
end

return FishingWorldService
