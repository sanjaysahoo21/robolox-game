--!strict

local Types = require(script.Parent.Types)

type PlayerData = Types.PlayerData
type Migration = (PlayerData) -> PlayerData

local migrations: { [number]: Migration } = {
	[2] = function(data: PlayerData): PlayerData
		data.Version = 2
		return data
	end,
}

return table.freeze(migrations)
