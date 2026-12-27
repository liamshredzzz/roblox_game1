--!strict
-- The shop. The left of the screen shows the player's own bike and rider trying on
-- whatever is picked, live in the showroom, with what it is and the button to buy it
-- or put it on. The right has the tabs and a card for each thing.
--
-- Sizes are in pixels of a design that is scaled to the screen, and the cards fill
-- whatever width there is, so it suits a phone, a tablet, a computer and a TV.

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local GarageScene = require(script.Parent.Parent.Builders.GarageScene)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local Progress = require(ReplicatedStorage.Shared.Rules.Progress)
local Shop = require(ReplicatedStorage.Shared.Rules.Shop)
local ShopArt = require(script.Parent.Parent.Builders.ShopArt)
local ShopConfig = require(ReplicatedStorage.Shared.Config.ShopConfig)
local ShopController = require(script.Parent.Parent.Controllers.ShopController)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

local ROBUX = utf8.char(0xE002) -- Roblox draws this as the Robux sign
local TICK = "✓"

local DESIGN = Vector2.new(980, 600) -- the screen that the sizes below are for
local SMALLEST, LARGEST = 0.72, 1.8
local HEADER = 74
local MARGIN = 14
local LEFT = 0.4 -- of the width
local DETAILS = 204
local TABS = 48
local CARD = Vector2.new(158, 178) -- cards stretch to fill a row, but stay this high
local GAP = 10
local TOP_BAR = 40 -- pixels at the top that Roblox keeps for its own buttons

local SLIDE = TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local QUICK = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local TOAST_SECONDS = 2.8

export type Actions = {
	show: (look: Shop.Look, slot: ShopConfig.Slot?) -> (),
	send: (kind: "wear" | "remove" | "colors" | "skip", value: any) -> (),
	back: () -> (),
}

-- What the button for an entry says and does
type State = { short: string, long: string, status: string, style: UI.ButtonStyle, run: (() -> ())? }
type Card = {
	entry: ShopConfig.Entry,
	button: TextButton,
	pill: Frame,
	price: TextLabel,
	art: Frame,
}

local ShopScreen = {}

local gui: ScreenGui
local actions: Actions
local profile: Net.Profile
local root: Frame
local left: Frame
local right: Frame
local scroller: ScrollingFrame
local coins: TextLabel
local toast: Frame
local toastText: TextLabel
local name: TextLabel
local about: TextLabel
local status: TextLabel
local button: TextButton
local colorButtons: { [string]: TextButton } = {}
local tabButtons: { [string]: TextButton } = {}
local cards: { Card } = {}
local undrawn: { Card } = {}
local tab: ShopConfig.Tab = "BIKES"
local picked: ShopConfig.Entry = ShopConfig.entries[1]
local colors: Net.Colors = { body = 1, trim = 11 } -- being tried on
local scale = 1
local toasts = 0
local act: (() -> ())? = nil

-- STATE

local function levelName(level: number): string
	return `level {level}, {LevelRegistry[level].name}`
end

local function wearing(entry: ShopConfig.Entry): State
	if Shop.isOn(profile, entry) then
		return {
			short = `{TICK} EQUIPPED`,
			long = "UNEQUIP",
			status = `{TICK} Equipped`,
			style = Theme.Button.slate,
			run = function()
				actions.send("remove", entry.id)
			end,
		}
	end
	return {
		short = "OWNED",
		long = "EQUIP",
		status = "Owned",
		style = Theme.Button.green,
		run = function()
			actions.send("wear", entry.id)
		end,
	}
end

local function selling(entry: ShopConfig.Entry): State
	local key = Shop.sold(entry)
	local price = ShopController.price(key)
	local buying, stage = ShopController.buying()
	local with = if entry.sold then `Comes with {(Shop.find(key) :: ShopConfig.Entry).name}` else ""
	local function closed(short: string, long: string, text: string): State
		return { short = short, long = long, status = text, style = Theme.Button.locked, run = nil }
	end

	if price.state == "unset" then
		return closed("SOON", "COMING SOON", "Not on sale yet")
	elseif buying == key then
		return closed("...", if stage == "paying" then "WAITING..." else "UNLOCKING...", if stage == "paying" then "Finish in the Roblox window" else "Thank you! Roblox is confirming it")
	elseif not profile.checked and key ~= "skipLevel" then
		return closed("...", "CHECKING...", "Checking what you own")
	elseif price.state == "loading" then
		return closed("...", "GETTING PRICE...", with)
	elseif price.state == "closed" then
		return closed("NOT FOR SALE", "NOT FOR SALE", "Roblox says this is not on sale")
	elseif price.state == "failed" then
		return {
			short = "TRY AGAIN",
			long = "TRY AGAIN",
			status = "The price did not load",
			style = Theme.Button.blue,
			run = function()
				ShopController.retryPrice(key)
			end,
		}
	end
	return {
		short = `{ROBUX} {price.robux}`,
		long = `BUY  {ROBUX} {price.robux}`,
		status = with,
		style = Theme.Button.orange,
		run = if buying
			then nil
			else function()
				ShopController.buy(key)
			end,
	}
end

local function skipping(entry: ShopConfig.Entry): State
	local level = Progress.skippable(profile)
	if not level then
		return { short = "ALL OPEN", long = "NOTHING TO SKIP", status = "Every level is open", style = Theme.Button.locked, run = nil }
	elseif profile.skips > 0 then
		return {
			short = `{profile.skips} TO USE`,
			long = "USE SKIP",
			status = `Skips {levelName(level)}`,
			style = Theme.Button.green,
			run = function()
				actions.send("skip", level)
			end,
		}
	end
	local state = selling(entry)
	if state.status == "" then
		state.status = `Skips {levelName(level)}`
	end
	return state
end

local function stateOf(entry: ShopConfig.Entry): State
	if entry.id == "skipLevel" then
		return skipping(entry)
	elseif not Shop.has(profile, entry) then
		return selling(entry)
	elseif entry.slot then
		return wearing(entry)
	end
	local active = entry.id == "doubleCoins"
	return {
		short = if active then `{TICK} ACTIVE` else "OWNED",
		long = if active then "ACTIVE" else "OWNED",
		status = if active then "Working in every run" else "You have everything in this",
		style = Theme.Button.done,
		run = nil,
	}
end

-- SHOWING IT

local function isTab(entry: ShopConfig.Entry): boolean
	return entry.tab == tab
end

local function preview()
	local trying = table.clone(profile)
	if picked.id == "bikeColors" then
		trying.colors = colors
	end
	local shown = picked
	-- Packs show the bike or trail that is in them.
	local inside = if picked.id == "starterPack" then "starterBike" elseif picked.id == "allTrails" then "rainbowTrail" elseif picked.id == "allCosmetics" then "galaxyBike" else nil
	if inside then
		shown = Shop.find(inside) or picked
	end
	local other = if picked.id == "vip" then Shop.bikeOf("vipBike") else nil
	local look = Shop.look(trying, shown, other)
	actions.show(look, shown.slot)
end

local function describe()
	coins.Text = tostring(profile.coins)
	local state = stateOf(picked)
	name.Text = picked.name:upper()
	about.Text = picked.about
	status.Text = state.status
	status.TextColor3 = if state.style == Theme.Button.locked then Theme.UI.muted elseif Shop.has(profile, picked) then Theme.UI.green else Theme.UI.yellow
	UI.setText(button, state.long)
	UI.paint(button, state.style)
	button.Active = state.run ~= nil
	act = state.run

	local mixing = picked.id == "bikeColors"
	for part, chooser in colorButtons do
		chooser.Visible = mixing
		local swatch = ShopConfig.palette[(colors :: any)[part]]
		UI.setText(chooser, `{part:upper()}: {swatch.name:upper()}  ›`)
		UI.paint(chooser, { face = swatch.color, lip = swatch.color:Lerp(Theme.UI.outline, 0.45), text = Theme.UI.white })
	end

	for _, card in cards do
		local own = stateOf(card.entry)
		card.price.Text = own.short
		card.price.TextColor3 = own.style.text
		card.pill.BackgroundColor3 = own.style.face
		UI.edge(card.button).Color = if card.entry == picked then Theme.UI.yellow else Theme.UI.outline
		UI.paint(card.button, if card.entry == picked then Theme.Shop.picked else Theme.Shop.card)
	end
	for other, tabButton in tabButtons do
		UI.paint(tabButton, if other == tab then Theme.Button.orange else Theme.Shop.card)
	end
end

local function pick(entry: ShopConfig.Entry)
	picked = entry
	if entry.id == "bikeColors" then
		colors = table.clone(profile.colors)
	end
	preview()
	describe()
	local pop = name:FindFirstChildOfClass("UIScale")
	if pop then
		pop.Scale = 0.9
		TweenService:Create(pop, POP, { Scale = 1 }):Play()
	end
end

-- Puts the cards in rows that fill the panel.
local function arrange()
	local view = (Workspace.CurrentCamera :: Camera).ViewportSize
	scale = math.clamp(math.min(view.X / DESIGN.X, view.Y / DESIGN.Y), SMALLEST, LARGEST);
	(root:FindFirstChildOfClass("UIScale") :: UIScale).Scale = scale
	root.Size = UDim2.fromScale(1 / scale, 1 / scale)
	local width = view.X / scale * (1 - LEFT) - MARGIN * 3
	local columns = math.max(2, (width + GAP) // (CARD.X + GAP))
	for index, card in cards do
		local column, row = (index - 1) % columns, (index - 1) // columns
		card.button.Size = UDim2.new(1 / columns, -GAP, 0, CARD.Y)
		-- Placed by its middle, so that it grows evenly
		card.button.Position = UDim2.new((column + 0.5) / columns, 0, 0, GAP / 2 + CARD.Y / 2 + row * (CARD.Y + GAP))
	end
	local rows = math.ceil(#cards / columns)
	scroller.CanvasSize = UDim2.fromOffset(0, rows * (CARD.Y + GAP) + GAP)
end

local function makeCard(entry: ShopConfig.Entry): Card
	local card = UI.button(scroller, "", 1, UDim2.fromOffset(CARD.X, CARD.Y), Theme.Shop.card)
	card.Name = entry.id
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	local face = UI.face(card)

	local art = UI.panel(face, UDim2.new(1, -16, 0, 94), Theme.UI.white)
	art.Name = "Art"
	art.Position = UDim2.fromOffset(8, 10)
	art.ClipsDescendants = true
	UI.round(art, UDim.new(0, 10))
	local glow = Instance.new("UIGradient")
	glow.Color = ColorSequence.new((Theme.Shop.tabs :: any)[entry.tab], Theme.Shop.artBottom)
	glow.Rotation = 90
	glow.Parent = art

	local title = UI.label(face, entry.name, 15, UDim2.new(1, -12, 0, 32), UDim2.fromOffset(6, 105))
	title.TextWrapped = true
	local pill = UI.panel(face, UDim2.new(1, -28, 0, 26), Theme.UI.orange)
	pill.Name = "Pill"
	pill.Position = UDim2.fromOffset(14, 139)
	UI.round(pill, UDim.new(0.5, 0))
	local price = UI.label(pill, "", 15, UDim2.fromScale(1, 1), UDim2.new())
	price.Font = Theme.Font.button
	UI.outlineText(price, 1.5)

	-- Grows a little under a mouse, or when a gamepad gets to it
	local size = Instance.new("UIScale")
	size.Parent = card
	local function lift(on: boolean)
		TweenService:Create(size, QUICK, { Scale = if on then 1.045 else 1 }):Play()
		card.ZIndex = if on then 3 else 1
	end
	card.MouseEnter:Connect(function()
		lift(true)
	end)
	card.MouseLeave:Connect(function()
		lift(false)
	end)
	card.SelectionGained:Connect(function()
		lift(true)
	end)
	card.SelectionLost:Connect(function()
		lift(false)
	end)
	card.Activated:Connect(function()
		pick(entry)
	end)
	return { entry = entry, button = card, pill = pill, price = price, art = art }
end

-- A gamepad needs something to start from.
local function selectFirst()
	if cards[1] and UserInputService:GetLastInputType() == Enum.UserInputType.Gamepad1 then
		GuiService.SelectedObject = cards[1].button
	end
end

local function openTab(new: ShopConfig.Tab, entry: ShopConfig.Entry?)
	tab = new
	for _, card in cards do
		card.button:Destroy()
	end
	cards, undrawn = {}, {}
	for _, item in ShopConfig.entries do
		if isTab(item) then
			local card = makeCard(item)
			table.insert(cards, card)
			table.insert(undrawn, card)
		end
	end
	arrange()
	scroller.CanvasPosition = Vector2.zero
	scroller.Position = UDim2.fromOffset(MARGIN + 36, TABS + MARGIN + 8)
	TweenService:Create(scroller, SLIDE, { Position = UDim2.fromOffset(MARGIN, TABS + MARGIN + 8) }):Play()
	pick(entry or cards[1].entry)
	selectFirst()
end

local function announce(text: string)
	toasts += 1
	local mine = toasts
	toastText.Text = text
	toast.Visible = true
	toast.Position = UDim2.new(0.5, 0, 0, -70)
	TweenService:Create(toast, POP, { Position = UDim2.new(0.5, 0, 0, 10) }):Play()
	SoundController.play("record")
	task.delay(TOAST_SECONDS, function()
		if toasts == mine then
			toast.Visible = false
		end
	end)
end

-- FOR THE REST OF THE GAME

-- What is new since the last profile, if the shop is open to say so
function ShopScreen.refresh(new: Net.Profile)
	local old = profile
	profile = new
	local level = ShopController.refresh(new)
	if level then
		actions.send("skip", level)
	end
	if not gui.Enabled then
		return
	end
	if old.checked and new.checked then
		for _, pass in new.passes do
			local entry = Shop.find(pass)
			if entry and not table.find(old.passes, pass) then
				announce(`{entry.name} is yours!`)
			end
		end
		if #new.skipped > #old.skipped then
			announce(`Level {new.skipped[#new.skipped] + 1} is open!`)
		end
	end
	preview()
	describe()
end

-- The part of the screen that the bike is shown in
function ShopScreen.area(): GarageScene.Area
	local view = (Workspace.CurrentCamera :: Camera).ViewportSize
	local top = HEADER * scale + TOP_BAR
	local bottom = view.Y - (DETAILS + MARGIN * 2) * scale
	return { x = LEFT / 2 + 0.01, y = (top + bottom) / 2 / view.Y, width = LEFT * 0.92, height = math.max(0.12, (bottom - top) / view.Y) }
end

-- Every frame while the shop is open: one picture at a time, so that it never stops
-- to draw them all.
function ShopScreen.update()
	local card = table.remove(undrawn, 1)
	if card then
		ShopArt.draw(card.art, card.entry)
	end
end

function ShopScreen.isOpen(): boolean
	return gui.Enabled
end

-- Opens at one thing, or where it was left.
function ShopScreen.open(id: string?)
	gui.Enabled = true
	local entry = if id then Shop.find(id) else nil
	openTab(if entry then entry.tab else tab, entry)
	ShopController.fetchPrices()
	describe()
	left.Position = UDim2.new(0, -80, 1, -MARGIN)
	right.Position = UDim2.new(LEFT, 120, 0, HEADER)
	TweenService:Create(left, SLIDE, { Position = UDim2.new(0, MARGIN, 1, -MARGIN) }):Play()
	TweenService:Create(right, SLIDE, { Position = UDim2.new(LEFT, 0, 0, HEADER) }):Play()
end

function ShopScreen.close()
	gui.Enabled = false
	GuiService.SelectedObject = nil
	for _, card in cards do
		card.button:Destroy() -- with the parts in its picture
	end
	cards, undrawn = {}, {}
end

-- To the next or the last tab, for a gamepad's shoulder buttons
function ShopScreen.step(by: number)
	local tabs = ShopConfig.tabs
	local index = table.find(tabs, tab) or 1
	SoundController.play("click")
	openTab(tabs[(index - 1 + by) % #tabs + 1])
end

local function buildHeader()
	-- A chequered flag along the top, fading out to the right
	local flag = Instance.new("Frame")
	flag.Name = "Flag"
	flag.BackgroundColor3 = Theme.UI.navy
	flag.BackgroundTransparency = 0.1
	flag.BorderSizePixel = 0
	flag.ClipsDescendants = true
	flag.Size = UDim2.new(1, 0, 0, 62)
	flag.Parent = root
	for column = 0, 23 do
		for row = 0, 1 do
			if (column + row) % 2 == 0 then
				local square = Instance.new("Frame")
				square.BackgroundColor3 = Theme.UI.cream
				square.BackgroundTransparency = 0.25 + column / 23 * 0.75
				square.BorderSizePixel = 0
				square.Position = UDim2.fromOffset(212 + column * 14, 17 + row * 14)
				square.Size = UDim2.fromOffset(14, 14)
				square.Parent = flag
			end
		end
	end
	local line = Instance.new("Frame")
	line.BackgroundColor3 = Theme.UI.orange
	line.BorderSizePixel = 0
	line.Position = UDim2.fromOffset(0, 58)
	line.Size = UDim2.new(1, 0, 0, 4)
	line.Parent = flag

	local back = UI.button(root, "", 1, UDim2.fromOffset(56, 46), Theme.Button.slate)
	back.Name = "Back"
	back.Position = UDim2.fromOffset(MARGIN, 7)
	UI.triangle(UI.icon(UI.face(back), 26, UDim2.new(0.5, -2, 0.5, 1)), 0.5, 0.5, 1, -90, Theme.UI.cream)
	back.Activated:Connect(function()
		actions.back()
	end)
	local title = UI.label(root, "SHOP", 42, UDim2.fromOffset(130, 46), UDim2.fromOffset(82, 7))
	title.Font = Theme.Font.title
	title.TextColor3 = Theme.UI.yellow
	title.TextXAlignment = Enum.TextXAlignment.Left
	UI.outlineText(title, 3)
	coins = UI.counter(root, true);
	(coins.Parent :: Frame).Position = UDim2.new(1, -MARGIN, 0, 8)
end

local function buildDetails()
	left = UI.panel(root, UDim2.new(LEFT, -MARGIN * 2, 0, DETAILS), Theme.UI.panel)
	left.Name = "Details"
	left.AnchorPoint = Vector2.new(0, 1)
	left.Position = UDim2.new(0, MARGIN, 1, -MARGIN)
	UI.outline(left, Theme.UI.outline)
	local stripe = UI.panel(left, UDim2.new(0, 6, 1, -28), Theme.UI.orange)
	stripe.Position = UDim2.fromOffset(9, 14)

	name = UI.label(left, "", 22, UDim2.new(1, -40, 0, 28), UDim2.fromOffset(26, 10))
	name.Name = "ItemName"
	name.Font = Theme.Font.heavy
	name.TextScaled = true
	name.TextXAlignment = Enum.TextXAlignment.Left
	local largest = Instance.new("UITextSizeConstraint")
	largest.MaxTextSize = 22
	largest.Parent = name
	Instance.new("UIScale").Parent = name
	about = UI.label(left, "", 14, UDim2.new(1, -40, 0, 66), UDim2.fromOffset(26, 40))
	about.TextWrapped = true
	about.TextXAlignment = Enum.TextXAlignment.Left
	about.TextYAlignment = Enum.TextYAlignment.Top
	status = UI.label(left, "", 14, UDim2.new(1, -40, 0, 20), UDim2.fromOffset(26, 110))
	status.Name = "Status"
	status.TextXAlignment = Enum.TextXAlignment.Left

	for index, part in { "body", "trim" } do
		local chooser = UI.button(left, "", 13, UDim2.new(0.5, -23, 0, 36), Theme.Button.blue)
		chooser.Name = part
		chooser.Position = UDim2.new((index - 1) * 0.5, if index == 1 then 26 else 9, 0, 74)
		chooser.Activated:Connect(function()
			local own = colors :: any
			own[part] = own[part] % #ShopConfig.palette + 1
			if Shop.owns(profile, "bikeColors") then
				actions.send("colors", colors)
			end
			preview()
			describe()
		end)
		colorButtons[part] = chooser
	end

	button = UI.button(left, "", 24, UDim2.new(1, -40, 0, 58), Theme.Button.orange)
	button.Name = "Action"
	button.Position = UDim2.fromOffset(26, 134)
	button.Activated:Connect(function()
		local run = act
		if run then
			run()
		end
	end)
end

local function buildCards()
	right = UI.panel(root, UDim2.new(1 - LEFT, -MARGIN, 1, -HEADER - MARGIN), Theme.UI.navy, 0.06)
	right.Name = "Items"
	right.Position = UDim2.new(LEFT, 0, 0, HEADER)
	UI.outline(right, Theme.UI.outline)
	local count = #ShopConfig.tabs
	for index, title in ShopConfig.tabs do
		local tabButton = UI.button(right, title, 15, UDim2.new(1 / count, -(MARGIN * 2 + (count - 1) * 6) / count, 0, TABS), Theme.Shop.card)
		tabButton.Position = UDim2.new((index - 1) / count, MARGIN + (index - 1) * (6 - (MARGIN * 2 + (count - 1) * 6) / count), 0, MARGIN - 2)
		tabButton.Activated:Connect(function()
			openTab(title)
		end)
		tabButtons[title] = tabButton
	end
	scroller = Instance.new("ScrollingFrame")
	scroller.Name = "Cards"
	scroller.BackgroundTransparency = 1
	scroller.BorderSizePixel = 0
	scroller.ScrollBarImageColor3 = Theme.UI.orange
	scroller.ScrollBarThickness = 6
	scroller.ScrollingDirection = Enum.ScrollingDirection.Y
	scroller.Position = UDim2.fromOffset(MARGIN, TABS + MARGIN + 8)
	scroller.Size = UDim2.new(1, -MARGIN - 4, 1, -TABS - MARGIN * 2 - 8)
	scroller.Parent = right
end

function ShopScreen.start(parent: Instance, newProfile: Net.Profile, newActions: Actions)
	profile = newProfile
	actions = newActions
	gui = UI.screen("Shop", 8, Enum.ScreenInsets.CoreUISafeInsets, parent)
	gui.Enabled = false
	root = Instance.new("Frame")
	root.Name = "Root"
	root.BackgroundTransparency = 1
	root.Parent = gui
	Instance.new("UIScale").Parent = root

	buildHeader()
	buildDetails()
	buildCards()

	toast = UI.panel(root, UDim2.fromOffset(420, 52), Theme.Button.green.face)
	toast.Name = "Toast"
	toast.AnchorPoint = Vector2.new(0.5, 0)
	toast.Visible = false
	toast.ZIndex = 10
	UI.outline(toast, Theme.UI.outline)
	toastText = UI.label(toast, "", 21, UDim2.fromScale(1, 1), UDim2.new())
	toastText.Font = Theme.Font.button
	UI.outlineText(toastText, 2)

	arrange();
	(Workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(arrange)
	ShopController.start(function()
		if gui.Enabled then
			describe()
		end
	end)
end

return ShopScreen
