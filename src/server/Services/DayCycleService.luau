--!strict

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DayCycle = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("DayCycle"))

local DayCycleService = {}
local running = false

function DayCycleService:GetDayId(timestamp: number?): number
	local now = timestamp or os.time()
	return math.floor(now / DayCycle.DayLengthSeconds)
end

local function updateLighting()
	local cycleSeconds = os.time() % DayCycle.DayLengthSeconds
	local progress = cycleSeconds / DayCycle.DayLengthSeconds
	Lighting.ClockTime = (DayCycle.DawnClockTime + progress * 24) % 24
end

function DayCycleService.Init()
	updateLighting()
end

function DayCycleService.Start()
	if running then
		return
	end
	running = true
	task.spawn(function()
		while running do
			updateLighting()
			task.wait(DayCycle.UpdateIntervalSeconds)
		end
	end)
end

return DayCycleService
