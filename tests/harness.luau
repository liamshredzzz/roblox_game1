-- Loads the built place file and runs its ModuleScripts outside Roblox, using
-- Lune. Testing the built file means the Rojo setup is tested too.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local harness = {}

harness.game = roblox.deserializePlace(fs.readFile("build/game.rbxl"))

local cache = {}
-- Extra globals for client code; see smoke.luau
harness.globals = { task = require("@lune/task") }

function harness.require(module)
	local path = module:GetFullName()
	if cache[path] == nil then
		cache[path] = { value = harness.run(module) }
	end
	return cache[path].value
end

-- Lune makes a new object each time an enum is asked for, which then cannot be found
-- in a table. In Roblox it is always the same one.
local function kept(make)
	return setmetatable({}, {
		__index = function(self, name)
			local value = make(name)
			rawset(self, name, value)
			return value
		end,
	})
end
harness.Enum = kept(function(group)
	return kept(function(name)
		return roblox.Enum[group][name]
	end)
end)

-- Puts something else in the place of a module. Must come before anything uses it.
function harness.replace(path, value)
	local module = harness.game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
	for _, name in path:split("/") do
		module = module:FindFirstChild(name) or error(`No module {path}`)
	end
	cache[module:GetFullName()] = { value = value }
end

function harness.run(module)
	local environment = {
		script = module,
		game = harness.game,
		require = harness.require,
		Instance = roblox.Instance,
		Enum = harness.Enum,
	}
	for _, name in { "Vector2", "Vector3", "CFrame", "Color3", "UDim", "UDim2", "BrickColor", "NumberRange", "NumberSequence", "NumberSequenceKeypoint", "ColorSequence", "ColorSequenceKeypoint", "Rect", "Font" } do
		environment[name] = roblox[name]
	end
	for name, value in harness.globals do
		environment[name] = value
	end
	local chunk = luau.load(module.Source, {
		debugName = module:GetFullName(),
		environment = environment,
		codegenEnabled = true,
	})
	return chunk()
end

function harness.shared(path)
	local module = harness.game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
	for _, name in path:split("/") do
		module = module:FindFirstChild(name) or error(`No module {path}`)
	end
	return harness.require(module)
end

local passed, failed = 0, 0
function harness.test(name, run)
	local ok, problem = pcall(run)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}\n        {problem}`)
	end
end

function harness.finish()
	print(`{passed} passed, {failed} failed`)
	require("@lune/process").exit(if failed > 0 then 1 else 0)
end

return harness
