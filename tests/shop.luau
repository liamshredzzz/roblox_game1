-- Buys, wears and rides with everything in the shop, against a stand-in for Roblox's
-- side of it, and tries to get things without paying.
local fake = require("./fakeRoblox")
local harness = require("./harness")
local test = harness.test
local task = require("@lune/task")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local roblox = require("@lune/roblox")

-- IDs to test with. The real ones, or the lack of them, make no difference here.
-- One pass is left without an ID, as all of them are at first.
local real = harness.shared("Config/MonetizationConfig")
local ids = { passes = {}, products = { skipLevel = 900 } }
local number = 100
for key in real.passes do
	number += 1
	ids.passes[key] = if key == "lavaTrail" then 0 else number
	fake.prices[number] = { PriceInRobux = number, IsForSale = true }
end
fake.prices[900] = { PriceInRobux = 15, IsForSale = true }
fake.prices[ids.passes.pixelCrash] = { PriceInRobux = nil, IsForSale = false }
fake.prices[ids.passes.robotSkin] = nil
harness.replace("Config/MonetizationConfig", ids)

local game = harness.game
local services = game:GetService("ServerScriptService"):FindFirstChild("Server"):FindFirstChild("Services")
local client = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"):FindFirstChild("Client")
local workspace = game:GetService("Workspace")
local Market = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local config = harness.shared("Config/ShopConfig")
local rules = harness.shared("Rules/Shop")
local Progress = harness.shared("Rules/Progress")
local BikeConfig = harness.shared("Config/BikeConfig")

print("Shop")

test("everything has an entry, an ID to fill in and a line in the setup list", function()
	local listed = {}
	for _, item in serde.decode("json", fs.readFile("scripts/shop_items.json")) do
		listed[item.key] = item
		assert((if item.kind == "pass" then real.passes else real.products)[item.key], `{item.key} has nowhere for its ID`)
		assert(rules.find(item.key), `{item.key} is not in the shop`)
		assert(#item.name <= 50 and #item.description <= 1000 and item.price >= 1)
	end
	for _, entry in config.entries do
		assert(listed[rules.sold(entry)], `{entry.id} is not in the setup list`)
		assert(#entry.about <= 130, `{entry.id} has too much to say`)
	end
	for _, keys in { real.passes, real.products } do
		for key, id in keys do
			assert(listed[key] and id % 1 == 0 and id >= 0, `{key} is wrong`)
		end
	end
	assert(#config.entries == 28)
end)

test("there is something to see for everything that can be worn", function()
	local builders = client:FindFirstChild("Builders")
	local trails, crashes = harness.require(builders.TrailEffect), harness.require(builders.CrashEffect)
	local skins = harness.shared("Config/SkinConfig")
	for _, entry in config.entries do
		local fine = entry.slot ~= "bike" or rules.bikeOf(entry.id) ~= nil
		fine = fine and (entry.slot ~= "trail" or trails.exists(entry.id))
		fine = fine and (entry.slot ~= "crash" or crashes.exists(entry.id))
		fine = fine and (entry.slot ~= "skin" or skins[entry.id] ~= nil)
		assert(fine, `{entry.id} looks like nothing`)
	end
end)

test("a bike is only looks: none has anything that could change the ride", function()
	local allowed = { id = true, name = true, paint = true, price = true, world = true, level = true, shop = true }
	for _, bike in BikeConfig do
		for key in bike do
			assert(allowed[key], `{bike.name} has {key}`)
		end
	end
end)

harness.run(game:GetService("ServerScriptService"):FindFirstChild("Server"))
harness.run(client)
local ProfileService = harness.require(services.ProfileService)
local controllers = client:FindFirstChild("Controllers")
local session = harness.require(controllers.SessionController)
local ride = harness.require(controllers.RideController).ride
local remote = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes"):FindFirstChild("Shop")
local shop = fake.playerGui:FindFirstChild("Shop")
local menu = fake.playerGui:FindFirstChild("MainMenu")
local hud = fake.playerGui:FindFirstChild("HUD")
local paused = fake.playerGui:FindFirstChild("PauseScreen"):FindFirstChild("Pause")

local function frames(count)
	for _ = 1, count do
		fake.frame(1 / 60)
	end
end

local function wait(seconds)
	task.wait(seconds or 0.05)
	fake.frame(1) -- lets the server take more messages
end

local function mine()
	return ProfileService.get(fake.player)
end

local function tap(gui, name)
	for _, item in gui:GetDescendants() do
		if item:IsA("TextButton") then
			local face = item:FindFirstChild("Face")
			if item.Name == name or face and face.Label.Text == name then
				fake.signalOf(item, "Activated"):Fire()
				return
			end
		end
	end
	error(`No button {name}`)
end

local function shows(gui, text)
	for _, item in gui:GetDescendants() do
		if item:IsA("TextLabel") and item.Text:find(text, 1, true) then
			return true
		end
	end
	return false
end

local function action()
	return shop:FindFirstChild("Action", true).Face.Label.Text
end

-- Opens an entry's tab and picks it.
local function choose(id)
	tap(shop, rules.find(id).tab)
	tap(shop, id)
end

local function finishPrompt(id, bought)
	task.spawn(function()
		fake.signalOf(Market, "PromptGamePassPurchaseFinished"):Fire(fake.player, id, bought)
	end)
	wait(0.1)
end

local function buy(key)
	choose(key)
	tap(shop, "Action")
	local id = ids.passes[key]
	assert(fake.prompts[#fake.prompts] == id, `did not ask to buy {key}`)
	fake.owned[id] = true
	finishPrompt(id, true)
end

test("opens from the main menu, and every tab and card draws", function()
	wait()
	tap(menu, "SHOP")
	assert(shop.Enabled and not menu.Enabled and workspace.World:FindFirstChild("Garage"), "did not open")
	local seen = 0
	for _, tab in config.tabs do
		tap(shop, tab)
		frames(12)
		for _, card in shop:FindFirstChild("Cards", true):GetChildren() do
			if card:IsA("TextButton") then
				seen += 1
				assert(#card.Face.Art:GetChildren() > 2, `{card.Name} has no picture`)
				tap(shop, card.Name)
				frames(3)
				assert(shows(shop, rules.find(card.Name).name:upper()), `{card.Name} was not picked`)
			end
		end
	end
	assert(seen == #config.entries, `only {seen} cards`)
end)

test("prices come from Roblox, and nothing without a price can be bought", function()
	wait(0.2)
	choose("goldenBike")
	assert(action():find(tostring(ids.passes.goldenBike), 1, true), action())
	choose("lavaTrail")
	assert(action() == "COMING SOON")
	tap(shop, "Action")
	choose("pixelCrash")
	assert(action() == "NOT FOR SALE", action())
	tap(shop, "Action")
	assert(#fake.prompts == 0, "asked to buy something that is not on sale")
	choose("robotSkin")
	assert(action() == "TRY AGAIN", action())
	fake.prices[ids.passes.robotSkin] = { PriceInRobux = 99, IsForSale = true }
	tap(shop, "Action")
	wait()
	assert(action():find("99", 1, true), action())
end)

test("closing Roblox's window buys nothing", function()
	choose("neonBike")
	tap(shop, "Action")
	assert(action() == "WAITING..." and #fake.prompts == 1)
	tap(shop, "Action")
	assert(#fake.prompts == 1, "asked twice")
	finishPrompt(ids.passes.neonBike, false)
	assert(action():find("BUY", 1, true) and #mine().passes == 0, "something was given")
end)

test("a faked purchase gives nothing", function()
	finishPrompt(ids.passes.neonBike, true) -- as a cheat would, without paying
	wait(1.2)
	assert(#mine().passes == 0, "believed the device")
end)

test("a bought bike can be put on and taken off", function()
	buy("goldenBike")
	assert(rules.owns(mine(), "goldenBike") and action() == "EQUIP", action())
	assert(shows(shop, "Golden Bike is yours!"), "no announcement")
	tap(shop, "Action")
	assert(Progress.riding(mine()).id == "golden" and action() == "UNEQUIP" and shows(shop, "EQUIPPED"))
	tap(shop, "Action")
	assert(Progress.riding(mine()).id == "rookie" and action() == "EQUIP")
	tap(shop, "Action")
end)

test("a slow answer from Roblox is waited for", function()
	choose("ninjaSkin")
	tap(shop, "Action")
	finishPrompt(ids.passes.ninjaSkin, true)
	assert(action() == "UNLOCKING...", action())
	fake.owned[ids.passes.ninjaSkin] = true
	wait(1.2)
	assert(rules.owns(mine(), "ninjaSkin") and action() == "EQUIP", action())
	tap(shop, "Action")
end)

test("a free trial of the Starter Pack gives no coins, and buying it does, once", function()
	local id, before = ids.passes.starterPack, mine().coins
	fake.trials[id] = true
	finishPrompt(id, true)
	assert(rules.owns(mine(), "starterBike") and mine().coins == before, "coins for a trial")
	fake.owned[id] = true
	finishPrompt(id, true)
	finishPrompt(id, true)
	assert(mine().coins == before + 500, `{mine().coins - before} coins`)
	assert(rules.owns(mine(), "fireTrail"))
	choose("starterPack")
	assert(action() == "OWNED")
end)

test("bundles give what they say, and are not sold to someone who has it all", function()
	buy("allTrails")
	for _, trail in { "fireTrail", "lightningTrail", "rainbowTrail", "lavaTrail", "galaxyTrail" } do
		choose(trail)
		assert(action() == "EQUIP", `{trail}: {action()}`)
	end
	tap(shop, "Action")
	assert(mine().worn.trail == "galaxyTrail")
	choose("allCosmetics")
	assert(action():find("BUY", 1, true), action())
	local who = table.clone(mine())
	who.passes = { "allCosmetics" }
	for _, entry in config.entries do
		local apart = entry.sold ~= nil or entry.id == "vip" or entry.id == "doubleCoins" or entry.id == "starterPack" or entry.id == "skipLevel"
		assert(rules.has(who, entry) ~= apart, `{entry.id} is wrong`)
	end
end)

test("custom colors can be mixed, and only once bought", function()
	choose("bikeColors")
	tap(shop, "body")
	assert(mine().colors.body == 1, "changed colors without owning them")
	buy("bikeColors")
	tap(shop, "Action")
	tap(shop, "body")
	tap(shop, "trim")
	local own = mine().colors
	assert(own.body == 2 and own.trim == 12, `{own.body} {own.trim}`)
	assert(rules.look(mine()).paint.body == config.palette[2].color, "not painted")
end)

test("nothing can be put on by asking the server directly", function()
	local before = serde.encode("json", { mine().worn, mine().colors, mine().skipped, mine().bike })
	for _, value in { "ghostBike", "astronautSkin", "vip", "nothing", 5, 0 / 0, {}, { id = "vip" }, true } do
		remote:FireServer("wear", value)
		wait(0)
	end
	for _, value in { {}, "red", { body = 1 }, { body = 0, trim = 1 }, { body = 1.5, trim = 1 }, { body = 0 / 0, trim = 1 }, { body = "1", trim = 1 } } do
		remote:FireServer("colors", value)
		wait(0)
	end
	for _, value in { 1, 2, 50, 0 / 0, "1" } do
		remote:FireServer("skip", value)
		wait(0)
	end
	remote:FireServer("passes", { "vip" })
	remote:FireServer(nil)
	assert(serde.encode("json", { mine().worn, mine().colors, mine().skipped, mine().bike }) == before, "something changed")
end)

test("a flood of messages is ignored", function()
	wait(0)
	local answers = 0
	local event = remote.Parent:FindFirstChild("Profile")
	event.OnClientEvent:Connect(function()
		answers += 1
	end)
	for _ = 1, 200 do
		remote:FireServer("remove", "vip")
	end
	assert(answers <= 18, `answered {answers} times`)
	wait()
end)

print("Skipping a level")

local function receipt(id, product)
	return { PlayerId = fake.player.UserId, ProductId = product or 900, PurchaseId = id, CurrencySpent = 15 }
end
local Decision = roblox.Enum.ProductPurchaseDecision

test("buying a skip opens the next level, without stars or coins", function()
	assert(Progress.skippable(mine()) == 1)
	local coins = mine().coins
	choose("skipLevel")
	assert(shows(shop, "Skips level 1"))
	tap(shop, "Action")
	assert(fake.prompts[#fake.prompts] == 900)
	fake.signalOf(Market, "PromptProductPurchaseFinished"):Fire(42, 900, true)
	assert(mine().skips == 0 and #mine().skipped == 0, "given before it was paid for")
	assert(fake.receive(receipt("a")) == Decision.PurchaseGranted)
	assert(Progress.isOpen(mine(), 2) and mine().skips == 0, "not used")
	assert(mine().levels[1].best == 0 and mine().levels[1].stars == 0 and mine().coins == coins)
	assert(shows(shop, "Level 2 is open!"))
end)

test("the same receipt never counts twice", function()
	assert(fake.receive(receipt("a")) == Decision.PurchaseGranted)
	assert(mine().skips == 0 and #mine().skipped == 1, "given twice")
end)

test("a purchase is not finished until it is saved", function()
	-- Tries again after 1, 2 and 4 seconds, so make those pass quickly.
	local SaveStore = harness.require(services.SaveStore)
	local usual = SaveStore.wait
	SaveStore.wait = function() end
	fake.saveProblem = true
	assert(fake.receive(receipt("b")) == Decision.NotProcessedYet, "said it was done")
	fake.saveProblem = false
	SaveStore.wait = usual
	assert(fake.receive(receipt("b")) == Decision.PurchaseGranted)
	assert(mine().skips == 1, `{mine().skips} skips`)
	choose("skipLevel")
	assert(action() == "USE SKIP")
	tap(shop, "Action")
	assert(mine().skips == 0 and Progress.isOpen(mine(), 3))
end)

test("unknown products and players who have left are not marked as done", function()
	assert(fake.receive(receipt("c", 12345)) == Decision.NotProcessedYet)
	local gone = receipt("d")
	gone.PlayerId = 7
	assert(fake.receive(gone) == Decision.NotProcessedYet)
end)

print("Riding")

test("VIP brings its bike, a tag over the rider and one in the chat", function()
	local message = { TextSource = { UserId = 42 }, PrefixText = "Tester:" }
	assert(fake.chat(message) == nil, "a tag for nobody")
	buy("vip")
	tap(shop, "Action")
	assert(fake.player:GetAttribute("VIP") == true and fake.chat(message).PrefixText:find("[VIP]", 1, true))
	choose("vipBike")
	tap(shop, "Action")
	assert(Progress.riding(mine()).id == "royalFlame")
	assert(workspace.World:FindFirstChild("NameTag"), "no tag")
end)

test("the shop opens in a ride, and the ride waits", function()
	buy("fireworksCrash")
	tap(shop, "Action")
	buy("stuntMoves")
	tap(shop, "Action")
	tap(shop, "Back")
	assert(menu.Enabled and not shop.Enabled and not workspace.World:FindFirstChild("Garage"), "left something behind")
	tap(menu, "PLAY")
	tap(fake.playerGui.Levels.Worlds, "World1")
	tap(fake.playerGui.Levels.Levels, "Level3")
	fake.held.W = true
	frames(120)
	fake.held.W = nil
	local time = ride.time
	assert(time > 0)
	tap(hud, "Shop")
	assert(shop.Enabled and ride.paused and not hud.Enabled and not paused.Visible, "not paused")
	frames(60)
	fake.signalOf(game:GetService("UserInputService"), "InputBegan"):Fire({ KeyCode = harness.Enum.KeyCode.R })
	assert(shop.Enabled and ride.paused and ride.time == time, "the ride went on")
	tap(shop, "Back")
	assert(not shop.Enabled and ride.paused and paused.Visible, "not back to the pause panel")
	tap(paused, "RESUME")
	assert(hud.Enabled and not ride.paused)
end)

test("a ride with everything on draws its effects, crashes, and leaves nothing behind", function()
	local world = workspace.World
	local function showing(name)
		for _, piece in world:FindFirstChild(name):GetChildren() do
			if piece.Transparency < 1 then
				return true
			end
		end
		return false
	end
	fake.held.W, fake.held.A = true, true -- certain to crash
	local before = #workspace:GetDescendants()
	local trail, burst = false, false
	for _ = 1, 60 * 12 do
		frames(1)
		trail = trail or showing("Trail")
		burst = burst or showing("CrashEffect")
	end
	fake.held.W, fake.held.A = nil, nil
	assert(trail, "no trail")
	assert(burst, "no crash effect")
	frames(150)
	assert(not showing("CrashEffect"), "the crash is still going")
	tap(hud, "Pause")
	tap(paused, "START AGAIN")
	assert(not showing("Trail"), "the trail of the last try is still there")
	task.wait(1)
	assert(#workspace:GetDescendants() <= before + 6, "left parts behind")
end)

test("a gamepad can get around", function()
	local Enum = roblox.Enum
	fake.lastInput = Enum.UserInputType.Gamepad1
	tap(hud, "Pause")
	tap(paused, "RESUME")
	tap(hud, "Shop")
	local gui = game:GetService("GuiService")
	assert(gui.SelectedObject ~= nil, "nothing is selected")
	local function press(key)
		fake.signalOf(game:GetService("UserInputService"), "InputBegan"):Fire({ KeyCode = harness.Enum.KeyCode[key] })
	end
	for _ = 1, #config.tabs do
		press("ButtonR1")
	end
	press("ButtonL1")
	press("ButtonB")
	assert(not shop.Enabled, "did not close")
	assert(paused.Visible, "not back to the pause panel")
	assert(gui.SelectedObject == nil, "something out of sight is selected")
	fake.lastInput = nil
	tap(paused, "RESUME")
end)

test("the cards fit on phones, tablets, computers and TVs", function()
	local camera = fake.camera
	local usual = camera.ViewportSize
	tap(hud, "Shop")
	tap(shop, "PASSES")
	for _, view in { { 568, 320 }, { 812, 375 }, { 1024, 768 }, { 1366, 1024 }, { 1920, 1080 }, { 3840, 2160 } } do
		camera.ViewportSize = roblox.Vector2.new(view[1], view[2])
		fake.signalOf(camera, "ViewportSize"):Fire()
		local scale = shop.Root.UIScale.Scale
		local lowest, columns = 0, 0
		local cards = shop:FindFirstChild("Cards", true)
		for _, card in cards:GetChildren() do
			lowest = math.max(lowest, card.Position.Y.Offset + card.Size.Y.Offset / 2)
			columns = math.max(columns, math.round(1 / card.Size.X.Scale))
		end
		local width = (view[1] / scale * 0.6 - 42) / columns
		assert(width > 120 and width < 330, `cards are {width} wide at {view[1]}`)
		assert(cards.CanvasSize.Y.Offset >= lowest, "cannot scroll to the last card")
		assert(shop:FindFirstChild("Action", true).Size.Y.Offset * scale >= 40, "the button is too small for a thumb")
		frames(2)
	end
	camera.ViewportSize = usual
	fake.signalOf(camera, "ViewportSize"):Fire()
	tap(shop, "Back")
end)

test("no bike and skin together have too many parts", function()
	local builder = harness.require(client.Builders.BikeBuilder)
	for _, bike in BikeConfig do
		for _, entry in config.entries do
			if entry.slot == "skin" then
				local made = builder.build(workspace, bike.paint, entry.id)
				local count = #made.model:GetChildren()
				made.model:Destroy()
				assert(count <= 490, `{bike.name} with {entry.name} has {count}`)
			end
		end
	end
end)

print("Leaving and coming back")

test("what is owned and worn is there on the next visit", function()
	local before = mine()
	local worn = serde.encode("json", before.worn)
	fake.signalOf(Players, "PlayerRemoving"):Fire(fake.player)
	local _, stored = next(fake.saves)
	assert(stored.passes == nil and stored.receipts[2] == "b", "saved the wrong things")
	fake.shopProblem = true -- Roblox does not answer at first
	task.spawn(function()
		fake.signalOf(Players, "PlayerAdded"):Fire(fake.player)
	end)
	wait(0.1)
	assert(rules.look(mine()).bike == "rookie", "believed the save about a pass")
	fake.shopProblem = false
	wait(2.5)
	local after = mine()
	assert(after ~= before and serde.encode("json", after.worn) == worn, "not worn any more")
	assert(Progress.riding(after).id == "royalFlame" and rules.look(after).tag)
	assert(after.coins == before.coins, "the Starter Pack paid out again")
	assert(#after.skipped == 2 and #after.receipts == 2)
	assert(fake.receive(receipt("a")) == Decision.PurchaseGranted and after.skips == 0, "an old receipt counted again")
end)

test("a pass that was refunded is taken off again", function()
	fake.owned[ids.passes.vip] = nil
	fake.signalOf(Players, "PlayerRemoving"):Fire(fake.player)
	task.spawn(function()
		fake.signalOf(Players, "PlayerAdded"):Fire(fake.player)
	end)
	wait(0.1)
	assert(Progress.riding(mine()).id == "rookie" and fake.player:GetAttribute("VIP") == false)
end)

test("a purchase waits while the save cannot be read", function()
	fake.signalOf(Players, "PlayerRemoving"):Fire(fake.player)
	local SaveStore = harness.require(services.SaveStore)
	SaveStore.wait = function() end
	fake.saveProblem = true
	task.spawn(function()
		fake.signalOf(Players, "PlayerAdded"):Fire(fake.player)
	end)
	wait(0.1)
	assert(mine().saving == false)
	assert(fake.receive(receipt("e")) == Decision.NotProcessedYet and mine().skips == 0, "took money for something that will be lost")
	fake.saveProblem = false
end)

harness.finish()
