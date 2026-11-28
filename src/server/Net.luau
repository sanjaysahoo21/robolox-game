--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SharedNet = require(Shared:WaitForChild("Net"))

type Validator = (player: Player, ...any) -> boolean
type Handler = (player: Player, ...any) -> ()
type Options = {
	RateLimit: number?,
	ValidateArguments: Validator?,
}
type RateBucket = {
	WindowStartedAt: number,
	CallCount: number,
	Warned: boolean,
}

local DEFAULT_RATE_LIMIT = 10
local buckets: { [Player]: RateBucket } = {}

Players.PlayerRemoving:Connect(function(player)
	buckets[player] = nil
end)

local function warnOnce(bucket: RateBucket, remoteName: string, player: Player, message: string)
	if bucket.Warned then
		return
	end

	bucket.Warned = true
	warn(string.format("[Net] %s rejected for %s: %s", remoteName, player.Name, message))
end

local Net = {}

function Net.OnServerEvent(name: string, handler: Handler, options: Options?): RBXScriptConnection
	local rateLimit = if options and options.RateLimit then options.RateLimit else DEFAULT_RATE_LIMIT
	assert(rateLimit > 0 and rateLimit == math.floor(rateLimit), "Remote rate limit must be a positive integer")

	local validator = if options then options.ValidateArguments else nil
	local remote = SharedNet.GetRemoteEvent(name)

	return remote.OnServerEvent:Connect(function(player, ...)
		local now = os.clock()
		local bucket = buckets[player]

		if bucket == nil or now - bucket.WindowStartedAt >= 1 then
			bucket = {
				WindowStartedAt = now,
				CallCount = 0,
				Warned = false,
			}
			buckets[player] = bucket
		end

		if bucket.CallCount >= rateLimit then
			warnOnce(bucket, name, player, "rate limit exceeded")
			return
		end

		bucket.CallCount += 1

		if validator ~= nil then
			local validCall, validArguments = pcall(validator, player, ...)
			if not validCall then
				warnOnce(bucket, name, player, "argument validator failed: " .. tostring(validArguments))
				return
			elseif validArguments ~= true then
				warnOnce(bucket, name, player, "invalid arguments")
				return
			end
		end

		local succeeded, errorMessage = pcall(handler, player, ...)
		if not succeeded then
			warnOnce(bucket, name, player, "handler failed: " .. tostring(errorMessage))
		end
	end)
end

return table.freeze(Net)
