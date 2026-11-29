--!strict

local expectedCowCount = 3
local maxYardCowCount = 20

local Dairy = {
	ExpectedCowCount = expectedCowCount,
	InteractionRange = 10,
	MilkItemId = "Milk",
	MilkPerCow = 1,
	MilkingDurationSeconds = 4,
	CowCoinCost = 300,
	CowDiamondCost = 5,
	MaxPurchasedCowsPerPlayer = maxYardCowCount - expectedCowCount,
	MaxYardCowCount = maxYardCowCount,
	PurchasedCowRoamRadius = 3,
}

return table.freeze(Dairy)
