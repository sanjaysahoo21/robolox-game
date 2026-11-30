--!strict

local Types = require(script.Parent.Types)

type PlayerData = Types.PlayerData
type Migration = (PlayerData) -> PlayerData

local migrations: { [number]: Migration } = {
	[2] = function(data: PlayerData): PlayerData
		data.Version = 2
		return data
	end,
	[3] = function(data: PlayerData): PlayerData
		data.Farm.CropCapacityUpgradeLevel = if typeof(data.Farm.CropCapacityUpgradeLevel) == "number"
			then data.Farm.CropCapacityUpgradeLevel
			else 0
		data.Version = 3
		return data
	end,
	[4] = function(data: PlayerData): PlayerData
		if typeof(data.Fishing.Tub) ~= "table" then
			data.Fishing.Tub = {}
		end
		data.Version = 4
		return data
	end,
	[5] = function(data: PlayerData): PlayerData
		if typeof(data.Dairy) ~= "table" then
			data.Dairy = {
				LastMilkedDay = {},
				OwnedCowCount = 0,
			}
		elseif typeof(data.Dairy.LastMilkedDay) ~= "table" then
			data.Dairy.LastMilkedDay = {}
		end
		data.Version = 5
		return data
	end,
	[6] = function(data: PlayerData): PlayerData
		if typeof(data.Dairy) ~= "table" then
			data.Dairy = {
				LastMilkedDay = {},
				OwnedCowCount = 0,
			}
		else
			if typeof(data.Dairy.LastMilkedDay) ~= "table" then
				data.Dairy.LastMilkedDay = {}
			end
			if typeof(data.Dairy.OwnedCowCount) ~= "number"
				or data.Dairy.OwnedCowCount ~= math.floor(data.Dairy.OwnedCowCount)
				or data.Dairy.OwnedCowCount < 0
			then
				data.Dairy.OwnedCowCount = 0
			end
		end
		data.Version = 6
		return data
	end,
	[7] = function(data: PlayerData): PlayerData
		local tools = data.Tools
		data.Tools = {
			Pickaxe = tools.Pickaxe,
			Rod = tools.Rod,
			Bicycle = tools.Bicycle,
		}
		data.Version = 7
		return data
	end,
}

return table.freeze(migrations)
