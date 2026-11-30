--!strict
--[[
Studio-only harness: require and call every *.spec module under ReplicatedStorage.Shared
and ServerScriptService. Nothing in game code should require this at runtime.

	require(game.ReplicatedStorage.Shared.RunAllSpecs)()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local function endsWithSpec(name: string): boolean
	return string.sub(name, -5) == ".spec"
end

local function collectSpecModules(root: Instance): { ModuleScript }
	local modules: { ModuleScript } = {}
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("ModuleScript") and endsWithSpec(descendant.Name) then
			table.insert(modules, descendant)
		end
	end
	table.sort(modules, function(a, b)
		return a:GetFullName() < b:GetFullName()
	end)
	return modules
end

local function runSpec(moduleScript: ModuleScript): (boolean, string?)
	local okRequire, loaded = pcall(require, moduleScript)
	if not okRequire then
		return false, tostring(loaded)
	end
	if type(loaded) ~= "function" then
		return false, "module did not return a function"
	end
	local okRun, err = pcall(loaded)
	if not okRun then
		return false, tostring(err)
	end
	return true, nil
end

return function(): number
	local roots: { Instance } = {}
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	if shared then
		table.insert(roots, shared)
	end
	table.insert(roots, ServerScriptService)

	local specs: { ModuleScript } = {}
	for _, root in roots do
		for _, moduleScript in collectSpecModules(root) do
			table.insert(specs, moduleScript)
		end
	end

	local passed = 0
	local failed = 0
	for _, moduleScript in specs do
		local label = moduleScript:GetFullName()
		local ok, err = runSpec(moduleScript)
		if ok then
			passed += 1
			print(("PASS %s"):format(label))
		else
			failed += 1
			print(("FAIL %s: %s"):format(label, err or "unknown error"))
		end
	end

	print(("%d passed, %d failed"):format(passed, failed))
	return failed
end
