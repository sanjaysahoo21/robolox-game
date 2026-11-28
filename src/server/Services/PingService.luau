--!strict

local Net = require(script.Parent.Parent:WaitForChild("Net"))

local PingService = {}

function PingService.Init()
	Net.OnServerEvent("Ping", function(player: Player)
		print(string.format("[Net] Ping received from %s", player.Name))
	end, {
		ValidateArguments = function(_player: Player, ...: any): boolean
			return select("#", ...) == 0
		end,
	})
end

return PingService
