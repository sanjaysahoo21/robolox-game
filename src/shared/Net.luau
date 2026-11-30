--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local REMOTES_FOLDER_NAME = "Remotes"
local REMOTE_CLASSES: { [string]: "RemoteEvent" | "RemoteFunction" } = {
	Ping = "RemoteEvent",
	FarmSync = "RemoteEvent",
	FarmResponse = "RemoteEvent",
	RequestFarmSync = "RemoteEvent",
	RequestTill = "RemoteEvent",
	RequestPlant = "RemoteEvent",
	RequestWater = "RemoteEvent",
	RequestHarvest = "RemoteEvent",
	RequestPump = "RemoteEvent",
	RequestBuySeeds = "RemoteEvent",
	InventorySync = "RemoteEvent",
	RequestInventorySync = "RemoteEvent",
	RequestSellAll = "RemoteEvent",
	RequestSellFish = "RemoteEvent",
	RequestSellMilk = "RemoteEvent",
	RequestSell = "RemoteEvent",
	RequestCropCapacityUpgrade = "RemoteEvent",
	TradingPostResponse = "RemoteEvent",
	FishingState = "RemoteEvent",
	FishingResponse = "RemoteEvent",
	RequestFishingCatch = "RemoteEvent",
	RequestFishingCollect = "RemoteEvent",
	DairyResponse = "RemoteEvent",
	RequestBuyCow = "RemoteEvent",
	RequestSprint = "RemoteEvent",
	RequestRideBicycle = "RemoteEvent",
}

local function getRemotesFolder(): Folder
	local folder = ReplicatedStorage:FindFirstChild(REMOTES_FOLDER_NAME)

	if folder == nil then
		if RunService:IsServer() then
			local newFolder = Instance.new("Folder")
			newFolder.Name = REMOTES_FOLDER_NAME
			newFolder.Parent = ReplicatedStorage
			folder = newFolder
		else
			folder = ReplicatedStorage:WaitForChild(REMOTES_FOLDER_NAME)
		end
	end

	assert(folder:IsA("Folder"), "ReplicatedStorage.Remotes must be a Folder")
	return folder
end

local function getRemote(name: string, expectedClass: "RemoteEvent" | "RemoteFunction"): Instance
	assert(REMOTE_CLASSES[name] == expectedClass, string.format("Remote %q is not registered as %s", name, expectedClass))

	local folder = getRemotesFolder()
	local remote = folder:FindFirstChild(name)

	if remote == nil then
		if not RunService:IsServer() then
			remote = folder:WaitForChild(name)
		else
			local newRemote = Instance.new(expectedClass)
			newRemote.Name = name
			newRemote.Parent = folder
			remote = newRemote
		end
	end

	assert(remote.ClassName == expectedClass, string.format("Remote %q must be a %s", name, expectedClass))
	return remote
end

local Net = {}

function Net.GetRemoteEvent(name: string): RemoteEvent
	local remote = getRemote(name, "RemoteEvent")
	assert(remote:IsA("RemoteEvent"), string.format("Remote %q is not a RemoteEvent", name))
	return remote
end

function Net.GetRemoteFunction(name: string): RemoteFunction
	local remote = getRemote(name, "RemoteFunction")
	assert(remote:IsA("RemoteFunction"), string.format("Remote %q is not a RemoteFunction", name))
	return remote
end

return table.freeze(Net)
