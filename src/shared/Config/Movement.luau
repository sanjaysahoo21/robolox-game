--!strict

local Movement = {
	WalkSpeed = 16,
	SprintSpeed = 24,
	BicycleSpeed = 30,
	BicycleReverseSpeed = 8,
	BicycleAcceleration = 24,
	BicycleBraking = 40,
	BicycleTurnRate = 1.8,
	BicycleStabilityTorque = 50000,
	BicycleTurnResponsiveness = 35,
}

return table.freeze(Movement)
