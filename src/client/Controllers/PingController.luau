--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SharedNet = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net"))

local PingController = {}

function PingController.Init()
	SharedNet.GetRemoteEvent("Ping"):FireServer()
end

return PingController
