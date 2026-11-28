--!strict

type ServiceModule = {
	Init: (() -> ())?,
	Start: (() -> ())?,
}

type LoadedService = {
	Name: string,
	Module: ServiceModule,
	InitSucceeded: boolean,
}

local servicesFolder = script.Parent:WaitForChild("Services")
local serviceScripts: { ModuleScript } = {}

for _, child in ipairs(servicesFolder:GetChildren()) do
	if child:IsA("ModuleScript") then
		table.insert(serviceScripts, child)
	end
end

table.sort(serviceScripts, function(left, right)
	return left.Name < right.Name
end)

local loadedServices: { LoadedService } = {}
local loadedNames: { string } = {}

for _, moduleScript in ipairs(serviceScripts) do
	local ok, result = pcall(require, moduleScript)
	if not ok then
		warn(string.format("[ServerBootstrap] Failed to require %s: %s", moduleScript.Name, tostring(result)))
	elseif type(result) ~= "table" then
		warn(string.format("[ServerBootstrap] %s must return a service table", moduleScript.Name))
	else
		table.insert(loadedServices, {
			Name = moduleScript.Name,
			Module = result,
			InitSucceeded = false,
		})
		table.insert(loadedNames, moduleScript.Name)
	end
end

print(string.format("[Server] Loaded services: %s", if #loadedNames > 0 then table.concat(loadedNames, ", ") else "(none)"))

for _, service in ipairs(loadedServices) do
	local init = service.Module.Init
	if init == nil then
		warn(string.format("[ServerBootstrap] %s has no Init function", service.Name))
	else
		local ok, message = pcall(init)
		service.InitSucceeded = ok
		if not ok then
			warn(string.format("[ServerBootstrap] %s.Init failed: %s", service.Name, tostring(message)))
		end
	end
end

for _, service in ipairs(loadedServices) do
	if service.InitSucceeded and service.Module.Start ~= nil then
		local ok, message = pcall(service.Module.Start)
		if not ok then
			warn(string.format("[ServerBootstrap] %s.Start failed: %s", service.Name, tostring(message)))
		end
	end
end
