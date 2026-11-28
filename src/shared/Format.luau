--!strict

local units = {
	{ Scale = 1_000, Suffix = "K" },
	{ Scale = 1_000_000, Suffix = "M" },
	{ Scale = 1_000_000_000, Suffix = "B" },
	{ Scale = 1_000_000_000_000, Suffix = "T" },
}

local function formatWithCommas(value: number): string
	if value ~= value or value == math.huge or value == -math.huge then
		return "--"
	end

	local rounded = math.floor(math.abs(value) + 0.5)
	local result = string.format("%.0f", rounded)

	while true do
		local nextResult, replacements = string.gsub(result, "^(%d+)(%d%d%d)", "%1,%2")
		if replacements == 0 then
			break
		end
		result = nextResult
	end

	if value < 0 then
		return "-" .. result
	end

	return result
end

local function compact(value: number): string
	if value ~= value or value == math.huge or value == -math.huge then
		return "--"
	end

	local absoluteValue = math.abs(value)
	local selectedUnit = nil

	for _, unit in ipairs(units) do
		if absoluteValue >= unit.Scale then
			selectedUnit = unit
		end
	end

	if selectedUnit == nil then
		return formatWithCommas(value)
	end

	local scaledValue = absoluteValue / selectedUnit.Scale
	local roundedValue = math.floor(scaledValue * 10 + 0.5) / 10
	local nextUnitIndex = table.find(units, selectedUnit)
	if roundedValue >= 1_000 and nextUnitIndex ~= nil and nextUnitIndex < #units then
		selectedUnit = units[nextUnitIndex + 1]
		roundedValue = math.floor((absoluteValue / selectedUnit.Scale) * 10 + 0.5) / 10
	end

	local sign = if value < 0 then "-" else ""
	return sign .. string.format("%.1f%s", roundedValue, selectedUnit.Suffix)
end

return table.freeze({
	WithCommas = formatWithCommas,
	Compact = compact,
})
