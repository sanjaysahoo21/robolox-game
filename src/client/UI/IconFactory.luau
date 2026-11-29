--!strict

local IconFactory = {}

local function addShape(
	parent: Instance,
	name: string,
	width: number,
	height: number,
	x: number,
	y: number,
	color: Color3,
	radius: number,
	rotation: number?
): Frame
	local shape = Instance.new("Frame")
	shape.Name = name
	shape.AnchorPoint = Vector2.new(0.5, 0.5)
	shape.Position = UDim2.new(0.5, x, 0.5, y)
	shape.Size = UDim2.fromOffset(width, height)
	shape.BackgroundColor3 = color
	shape.BorderSizePixel = 0
	shape.Rotation = rotation or 0
	shape.Parent = parent

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	if radius < 1 then
		corner.CornerRadius = UDim.new(0, radius)
	end
	corner.Parent = shape
	return shape
end

local function addStroke(parent: Instance, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Parent = parent
	return stroke
end

function IconFactory.Create(parent: Instance, kind: string, size: number, accent: Color3?): Frame
	local root = Instance.new("Frame")
	root.Name = "VisualIcon"
	root.Size = UDim2.fromOffset(size, size)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Active = false
	root.Parent = parent

	local backgroundColor = if kind == "Water" then Color3.fromRGB(211, 238, 250)
		elseif kind == "Backpack" then Color3.fromRGB(235, 220, 184)
		elseif kind == "Coin" then Color3.fromRGB(255, 239, 184)
		elseif kind == "Diamond" then Color3.fromRGB(207, 238, 250)
		elseif kind == "Clock" then Color3.fromRGB(220, 239, 206)
		elseif kind == "Fish" then Color3.fromRGB(211, 238, 250)
		elseif kind == "Milk" then Color3.fromRGB(220, 239, 248)
		elseif kind == "Ore" then Color3.fromRGB(222, 226, 230)
		elseif kind == "Material" then Color3.fromRGB(235, 220, 184)
		elseif kind == "Pickaxe" or kind == "Rod" then Color3.fromRGB(229, 233, 213)
		elseif kind == "Bicycle" then Color3.fromRGB(223, 236, 214)
		else Color3.fromRGB(235, 244, 216)
	addShape(root, "IconBackground", size, size, 0, 0, backgroundColor, 1, nil)

	local scale = size / 44
	local function shape(name: string, width: number, height: number, x: number, y: number, color: Color3, radius: number, rotation: number?)
		return addShape(
			root,
			name,
			math.max(2, width * scale),
			math.max(2, height * scale),
			x * scale,
			y * scale,
			color,
			radius * scale,
			rotation
		)
	end

	local leaf = Color3.fromRGB(63, 139, 73)
	local brown = Color3.fromRGB(125, 76, 43)
	local cropColor = accent or Color3.fromRGB(225, 85, 81)

	if kind == "Crop" then
		shape("Stem", 4, 12, 0, -9, leaf, 2, 0)
		shape("LeafLeft", 14, 7, -7, -13, Color3.fromRGB(92, 175, 83), 4, -28)
		shape("LeafRight", 14, 7, 7, -14, Color3.fromRGB(115, 190, 85), 4, 28)
		shape("Produce", 20, 20, 0, 6, cropColor, 10, 0)
		shape("Highlight", 4, 6, -5, 2, Color3.fromRGB(255, 255, 255), 3, -18)
	elseif kind == "Seed" then
		shape("Seed", 18, 12, 0, 2, brown, 6, -32)
		shape("SeedHighlight", 4, 7, -3, 0, Color3.fromRGB(220, 184, 127), 3, -32)
		shape("Sprout", 3, 12, 5, -9, leaf, 2, 24)
		shape("SproutLeaf", 9, 5, 10, -13, Color3.fromRGB(104, 173, 79), 3, -20)
	elseif kind == "Water" then
		shape("DropTip", 13, 13, 0, -7, Color3.fromRGB(56, 155, 218), 2, 45)
		shape("DropBody", 20, 20, 0, 3, Color3.fromRGB(56, 155, 218), 10, 0)
		shape("DropHighlight", 4, 8, -5, 0, Color3.fromRGB(197, 235, 255), 3, -12)
	elseif kind == "Till" then
		shape("Handle", 5, 29, -2, 0, brown, 2, -38)
		shape("Blade", 14, 7, 9, -11, Color3.fromRGB(179, 194, 177), 2, 20)
		shape("Grip", 12, 5, -10, -12, Color3.fromRGB(104, 68, 42), 2, -38)
	elseif kind == "Harvest" or kind == "Market" then
		local handle = shape("BasketHandle", 25, 21, 0, -3, backgroundColor, 9, 0)
		handle.BackgroundTransparency = 1
		addStroke(handle, brown, math.max(1, 2 * scale))
		shape("BasketBody", 29, 17, 0, 9, Color3.fromRGB(198, 129, 59), 4, 0)
		shape("BasketRim", 33, 4, 0, 1, Color3.fromRGB(139, 87, 43), 2, 0)
		shape("BasketWeaveLeft", 3, 10, -7, 9, Color3.fromRGB(230, 177, 95), 1, 0)
		shape("BasketWeaveRight", 3, 10, 7, 9, Color3.fromRGB(230, 177, 95), 1, 0)
		shape("FruitLeft", 9, 9, -8, -5, Color3.fromRGB(220, 80, 77), 5, 0)
		shape("FruitRight", 9, 9, 8, -6, Color3.fromRGB(245, 177, 61), 5, 0)
		shape("FruitLeaf", 7, 3, 8, -12, leaf, 2, -18)
	elseif kind == "Backpack" then
		shape("BackpackBody", 24, 25, 0, 3, Color3.fromRGB(91, 135, 87), 6, 0)
		shape("BackpackStrapLeft", 4, 19, -14, 3, Color3.fromRGB(116, 87, 57), 2, 0)
		shape("BackpackStrapRight", 4, 19, 14, 3, Color3.fromRGB(116, 87, 57), 2, 0)
		shape("BackpackFlap", 20, 9, 0, -7, Color3.fromRGB(126, 164, 99), 4, 0)
		shape("BackpackBuckle", 6, 5, 0, -1, Color3.fromRGB(241, 197, 91), 2, 0)
	elseif kind == "Coin" then
		shape("CoinBack", 18, 18, -6, 3, Color3.fromRGB(220, 157, 48), 9, 0)
		shape("CoinFront", 20, 20, 4, -2, Color3.fromRGB(246, 195, 65), 10, 0)
		local center = shape("CoinCenter", 9, 9, 4, -2, Color3.fromRGB(255, 225, 125), 5, 0)
		addStroke(center, Color3.fromRGB(201, 140, 38), math.max(1, scale))
	elseif kind == "Diamond" then
		shape("Diamond", 19, 19, 0, 1, Color3.fromRGB(83, 190, 225), 3, 45)
		shape("DiamondFacet", 8, 8, -3, -2, Color3.fromRGB(188, 245, 255), 2, 45)
		shape("DiamondGlint", 4, 4, 4, 6, Color3.fromRGB(230, 255, 255), 2, 45)
	elseif kind == "Clock" then
		local clockFace = shape("ClockFace", 22, 22, 0, 0, Color3.fromRGB(248, 249, 225), 11, 0)
		addStroke(clockFace, Color3.fromRGB(72, 112, 67), math.max(1, 2 * scale))
		shape("ClockHandMinute", 3, 8, 0, -4, Color3.fromRGB(72, 112, 67), 2, 0)
		shape("ClockHandHour", 8, 3, 3, 1, Color3.fromRGB(72, 112, 67), 2, -30)
	elseif kind == "Fish" then
		shape("FishBody", 20, 13, -1, 1, Color3.fromRGB(62, 153, 202), 7, 0)
		shape("FishTail", 9, 9, 11, 1, Color3.fromRGB(42, 116, 171), 3, 45)
		shape("FishFin", 9, 5, 0, -7, Color3.fromRGB(114, 196, 226), 3, -12)
		shape("FishEye", 3, 3, -7, -1, Color3.new(1, 1, 1), 2, 0)
	elseif kind == "Cow" then
		local coat = Color3.fromRGB(250, 248, 236)
		local patch = Color3.fromRGB(54, 57, 48)
		shape("CowTail", 3, 11, -15, -1, brown, 2, 25)
		shape("CowBody", 26, 16, -1, 3, coat, 7, 0)
		shape("CowPatchLeft", 8, 8, -8, 1, patch, 4, -15)
		shape("CowPatchRight", 7, 7, 3, 7, patch, 4, 12)
		shape("CowLegLeft", 4, 9, -8, 12, brown, 2, 0)
		shape("CowLegRight", 4, 9, 5, 12, brown, 2, 0)
		shape("CowHead", 13, 14, 12, -5, coat, 6, 0)
		shape("CowEar", 7, 4, 7, -10, patch, 2, -20)
		shape("CowHorn", 4, 6, 9, -13, Color3.fromRGB(225, 214, 184), 2, -12)
		shape("CowMuzzle", 9, 6, 16, 0, Color3.fromRGB(226, 151, 145), 3, 0)
		shape("CowEye", 2, 2, 14, -7, patch, 1, 0)
	elseif kind == "Milk" then
		shape("BottleBody", 18, 22, 0, 6, Color3.fromRGB(249, 250, 241), 5, 0)
		shape("BottleNeck", 10, 8, 0, -9, Color3.fromRGB(249, 250, 241), 3, 0)
		shape("BottleCap", 12, 4, 0, -15, Color3.fromRGB(93, 164, 199), 2, 0)
		shape("MilkFill", 12, 9, 0, 10, Color3.fromRGB(193, 229, 239), 3, 0)
	elseif kind == "Ore" then
		shape("OreRock", 25, 19, 0, 5, Color3.fromRGB(103, 113, 124), 6, 0)
		shape("OreCrystalLeft", 8, 12, -6, -3, Color3.fromRGB(126, 202, 221), 3, 18)
		shape("OreCrystalRight", 8, 11, 5, -4, Color3.fromRGB(170, 223, 230), 3, -20)
		shape("OreGlint", 4, 5, -6, -5, Color3.fromRGB(239, 255, 255), 2, 0)
	elseif kind == "Material" then
		shape("MaterialBundle", 23, 19, 0, 3, Color3.fromRGB(174, 123, 64), 5, 0)
		shape("MaterialBand", 4, 20, 0, 3, Color3.fromRGB(226, 192, 119), 2, 0)
		shape("MaterialTie", 24, 4, 0, -2, Color3.fromRGB(128, 83, 47), 2, 0)
	elseif kind == "Pickaxe" then
		shape("PickaxeHandle", 4, 27, -2, 2, brown, 2, -35)
		shape("PickaxeHead", 21, 6, 2, -8, Color3.fromRGB(139, 158, 169), 3, -20)
		shape("PickaxeTip", 7, 7, 11, -11, Color3.fromRGB(185, 204, 211), 3, 20)
	elseif kind == "Rod" then
		shape("RodHandle", 4, 25, -5, 3, brown, 2, -28)
		shape("RodShaft", 3, 23, 3, -5, Color3.fromRGB(67, 133, 87), 2, 20)
		shape("RodLine", 2, 12, 9, 2, Color3.fromRGB(66, 94, 122), 1, -8)
		shape("RodBobber", 6, 8, 8, 10, Color3.fromRGB(227, 91, 73), 3, 0)
	elseif kind == "Bicycle" then
		local rearWheel = shape("RearWheel", 17, 17, -10, 5, Color3.fromRGB(226, 238, 214), 9, 0)
		addStroke(rearWheel, Color3.fromRGB(53, 78, 70), math.max(1, 2 * scale))
		local frontWheel = shape("FrontWheel", 17, 17, 10, 5, Color3.fromRGB(226, 238, 214), 9, 0)
		addStroke(frontWheel, Color3.fromRGB(53, 78, 70), math.max(1, 2 * scale))
		shape("BicycleFrameBottom", 19, 3, 0, 2, Color3.fromRGB(66, 144, 92), 2, -28)
		shape("BicycleFrameTop", 18, 3, 0, -3, Color3.fromRGB(66, 144, 92), 2, 24)
		shape("BicycleSeatPost", 3, 11, -4, -2, Color3.fromRGB(66, 144, 92), 2, -25)
		shape("BicycleSeat", 9, 3, -8, -8, brown, 2, 0)
		shape("BicycleHandle", 9, 3, 9, -8, brown, 2, -18)
	end

	return root
end

return table.freeze(IconFactory)
