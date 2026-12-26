-- Stands in for the parts of Roblox that Lune does not have: events, players,
-- input and the frame loop. Property and enum names are still checked by Lune
-- against Roblox's own list, so a misspelt one fails here.
local roblox = require("@lune/roblox")
local task = require("@lune/task")
local harness = require("./harness")

local fake = { frames = {}, held = {}, touches = {} }

local function newSignal()
	local signal = { handlers = {} }
	function signal:Connect(handler)
		table.insert(self.handlers, handler)
		return { Disconnect = function() end }
	end
	-- One listener that waits does not hold up the others.
	function signal:Fire(...)
		local values = table.pack(...)
		for _, handler in self.handlers do
			local problem = nil
			task.spawn(function()
				local ok, message = pcall(handler, table.unpack(values, 1, values.n))
				if not ok then
					problem = message
				end
			end)
			if problem then
				error(problem, 0)
			end
		end
	end
	return signal
end

local signals = {}
local function signalOf(instance, name)
	local key = instance
	for other in signals do
		if other == instance then
			key = other
		end
	end
	signals[key] = signals[key] or {}
	signals[key][name] = signals[key][name] or newSignal()
	return signals[key][name]
end
fake.signalOf = signalOf

for class, names in {
	UserInputService = { "InputBegan", "InputChanged", "InputEnded", "WindowFocusReleased" },
	GuiService = { "MenuOpened" },
	MarketplaceService = { "PromptGamePassPurchaseFinished", "PromptProductPurchaseFinished" },
	Players = { "PlayerAdded", "PlayerRemoving" },
	RemoteEvent = { "OnServerEvent", "OnClientEvent" },
	GuiObject = { "InputBegan", "MouseEnter", "MouseLeave", "SelectionGained", "SelectionLost" },
	GuiButton = { "Activated", "MouseButton1Down", "MouseButton1Up" },
} do
	for _, name in names do
		roblox.implementProperty(class, name, function(instance)
			return signalOf(instance, name)
		end)
	end
end

local function method(class, name, run)
	roblox.implementMethod(class, name, run)
end

local game = harness.game
local camera = roblox.Instance.new("Camera")
camera.Parent = game:GetService("Workspace")
local player = roblox.Instance.new("Player")
player.DisplayName = "Tester"
player.Parent = game:GetService("Players")
local playerGui = roblox.Instance.new("PlayerGui")
playerGui.Parent = player
fake.playerGui = playerGui

game:GetService("Players").LocalPlayer = player
game:GetService("Workspace").CurrentCamera = camera
camera.ViewportSize = roblox.Vector2.new(1180, 820)
local userInput = game:GetService("UserInputService")
userInput.TouchEnabled = true
fake.camera = camera
method("DataModel", "IsLoaded", function()
	return true
end)
method("Instance", "WaitForChild", function(self, name)
	return self:FindFirstChild(name) or error(`{self.Name} has no {name}`)
end)
method("Instance", "GetPropertyChangedSignal", function(self, name)
	return signalOf(self, name)
end)
method("StarterGui", "SetCoreGuiEnabled", function() end)
method("UserInputService", "GetFocusedTextBox", function()
	return nil
end)
method("UserInputService", "IsKeyDown", function(_, key)
	return fake.held[key.Name] == true
end)
method("UserInputService", "IsGamepadButtonDown", function()
	return false
end)
method("RunService", "BindToRenderStep", function(_, _, _, run)
	table.insert(fake.frames, run)
end)
method("Workspace", "BulkMoveTo", function(_, parts, cframes)
	assert(#parts == #cframes, "parts and positions do not match")
	for index, part in parts do
		part.CFrame = cframes[index]
	end
end)
-- Roblox's side of the shop. `owned` holds the pass IDs that the player has, and
-- `prices` what each ID costs; an ID that is not there makes the request fail.
fake.owned, fake.trials, fake.prices, fake.prompts = {}, {}, {}, {}
fake.shopProblem = false
method("MarketplaceService", "GetPassOwnershipAsync", function(_, _, id)
	assert(type(id) == "number" and id > 0, "asked about a pass with no ID")
	if fake.shopProblem then
		error("Roblox is having a bad day")
	end
	return { Owned = fake.owned[id] == true, Active = fake.owned[id] == true or fake.trials[id] == true }
end)
method("MarketplaceService", "GetProductInfoAsync", function(_, id)
	return fake.prices[id] or error("no such product")
end)
for _, name in { "PromptGamePassPurchase", "PromptProductPurchase" } do
	method("MarketplaceService", name, function(_, who, id)
		assert(who == fake.player)
		table.insert(fake.prompts, id)
	end)
end
roblox.implementProperty("MarketplaceService", "ProcessReceipt", function()
	return fake.receive
end, function(_, run)
	fake.receive = run
end)
roblox.implementProperty("TextChatService", "OnIncomingMessage", function()
	return fake.chat
end, function(_, run)
	fake.chat = run
end)
method("Players", "GetPlayerByUserId", function(_, id)
	return if id == player.UserId then player else nil
end)
method("UserInputService", "GetLastInputType", function()
	return fake.lastInput or roblox.Enum.UserInputType.Touch
end)
-- Messages arrive at once, as copies, the way Roblox passes tables.
local function copy(value)
	if type(value) ~= "table" then
		return value
	end
	local result = {}
	for key, item in value do
		result[key] = copy(item)
	end
	return result
end
method("RemoteEvent", "FireServer", function(self, kind, value)
	signalOf(self, "OnServerEvent"):Fire(player, kind, copy(value))
end)
method("RemoteEvent", "FireClient", function(self, _, value)
	signalOf(self, "OnClientEvent"):Fire(copy(value))
end)
-- A DataStore that behaves like Roblox's: values are stored as copies, and a
-- change that returns nil writes nothing.
fake.saves = {}
fake.saveProblem = false
local dataStore = {}
function dataStore:UpdateAsync(key, change)
	if fake.saveProblem then
		error("Roblox is having a bad day")
	end
	local value = change(copy(fake.saves[key]))
	if value ~= nil then
		fake.saves[key] = copy(value)
	end
	return value
end
fake.dataStore = dataStore
method("DataStoreService", "GetDataStore", function()
	return dataStore
end)
method("RunService", "IsStudio", function()
	return false
end)
player.UserId = 42
local ids = 0
method("HttpService", "GenerateGUID", function()
	ids += 1
	return `visit-{ids}`
end)
method("Players", "GetPlayers", function()
	return { player }
end)
method("DataModel", "BindToClose", function(_, run)
	fake.shutDown = run
end)
fake.player = player

fake.played = {}
method("Sound", "Play", function(self)
	fake.played[self.Name] = (fake.played[self.Name] or 0) + 1
	self.Playing = true
end)
method("Sound", "Stop", function(self)
	self.Playing = false
end)
method("ParticleEmitter", "Emit", function() end)
method("ParticleEmitter", "Clear", function() end)
-- Tweens finish at once.
method("TweenService", "Create", function(_, instance, _, goal)
	local finished = newSignal()
	finished.Once = finished.Connect
	return {
		Completed = finished,
		Play = function()
			for name, value in goal do
				instance[name] = value
			end
			finished:Fire(roblox.Enum.PlaybackState.Completed)
		end,
	}
end)

local function generator(seed)
	local state = seed
	local random = {}
	function random:NextNumber(low, high)
		state = (state * 1103515245 + 12345) % 2147483648
		return (low or 0) + ((high or 1) - (low or 0)) * state / 2147483648
	end
	function random:NextInteger(low, high)
		return math.min(high, math.floor(self:NextNumber(low, high + 1)))
	end
	return random
end

-- Time passes only when a frame is played.
local clock = 0

harness.globals = {
	os = { clock = function() return clock end, time = function() return math.floor(clock) end },
	Random = { new = generator },
	TweenInfo = { new = function() return {} end },
	task = task,
}

function fake.frame(dt)
	clock += dt
	for _, run in fake.frames do
		run(dt)
	end
end

return fake
