--!strict

type ControllerModule = {
	Init: (() -> ())?,
	Start: (() -> ())?,
}

type LoadedController = {
	Name: string,
	Module: ControllerModule,
	InitSucceeded: boolean,
}

local controllersFolder = script.Parent:WaitForChild("Controllers")
local controllerScripts: { ModuleScript } = {}

for _, child in ipairs(controllersFolder:GetChildren()) do
	if child:IsA("ModuleScript") then
		table.insert(controllerScripts, child)
	end
end

table.sort(controllerScripts, function(left, right)
	return left.Name < right.Name
end)

local loadedControllers: { LoadedController } = {}
local loadedNames: { string } = {}

for _, moduleScript in ipairs(controllerScripts) do
	local ok, result = pcall(require, moduleScript)
	if not ok then
		warn(string.format("[ClientBootstrap] Failed to require %s: %s", moduleScript.Name, tostring(result)))
	elseif type(result) ~= "table" then
		warn(string.format("[ClientBootstrap] %s must return a controller table", moduleScript.Name))
	else
		table.insert(loadedControllers, {
			Name = moduleScript.Name,
			Module = result,
			InitSucceeded = false,
		})
		table.insert(loadedNames, moduleScript.Name)
	end
end

print(string.format("[Client] Loaded controllers: %s", if #loadedNames > 0 then table.concat(loadedNames, ", ") else "(none)"))

for _, controller in ipairs(loadedControllers) do
	local init = controller.Module.Init
	if init == nil then
		warn(string.format("[ClientBootstrap] %s has no Init function", controller.Name))
	else
		local ok, message = pcall(init)
		controller.InitSucceeded = ok
		if not ok then
			warn(string.format("[ClientBootstrap] %s.Init failed: %s", controller.Name, tostring(message)))
		end
	end
end

for _, controller in ipairs(loadedControllers) do
	if controller.InitSucceeded and controller.Module.Start ~= nil then
		local ok, message = pcall(controller.Module.Start)
		if not ok then
			warn(string.format("[ClientBootstrap] %s.Start failed: %s", controller.Name, tostring(message)))
		end
	end
end
