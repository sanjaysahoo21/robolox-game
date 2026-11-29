--!strict

export type FishDefinition = {
	SellPrice: number,
	Weight: number,
	Color: Color3,
}

local Fish = {
	CatchIntervalSeconds = 12,
	CatchMotionSeconds = {
		Pull = 1.05,
		Take = 0.22,
		Place = 0.72,
		Return = 0.75,
	},
	TubCapacity = 5,
	FirstCatchXP = 25,
	Species = {
		Minnow = {
			SellPrice = 4,
			Weight = 55,
			Color = Color3.fromRGB(179, 196, 176),
		},
		Bluegill = {
			SellPrice = 8,
			Weight = 30,
			Color = Color3.fromRGB(76, 151, 190),
		},
		Trout = {
			SellPrice = 16,
			Weight = 12,
			Color = Color3.fromRGB(230, 151, 102),
		},
		GoldenKoi = {
			SellPrice = 35,
			Weight = 3,
			Color = Color3.fromRGB(236, 190, 66),
		},
	} :: { [string]: FishDefinition },
}

return table.freeze(Fish)
