--!strict

local Inventory = {
	Capacity = {
		Crops = 30,
		Fish = 20,
		Ore = 40,
	},
}

return table.freeze(Inventory)
