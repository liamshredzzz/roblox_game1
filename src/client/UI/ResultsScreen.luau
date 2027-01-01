--!strict
-- Shown at the finish line: time, stars and what the run earned. It opens at
-- once and fills in when the server answers.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local FormatTime = require(ReplicatedStorage.Shared.Utilities.FormatTime)
local LevelRegistry = require(ReplicatedStorage.Shared.Levels.LevelRegistry)
local Net = require(ReplicatedStorage.Shared.Net)
local SoundController = require(script.Parent.Parent.Controllers.SoundController)
local Theme = require(ReplicatedStorage.Shared.Config.Theme)
local UI = require(script.Parent.UIComponents)

local POP = TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
local STAR_DELAY = 0.18
local CONFETTI = 36
local CONFETTI_SECONDS = 1.6
local CONFETTI_COLORS = { Theme.UI.yellow, Theme.UI.orange, Theme.UI.lightBlue, Theme.UI.green, Theme.UI.red }

export type Actions = { next: () -> (), retry: () -> (), levels: () -> () }

local ResultsScreen = {}

local overlay: Frame
local confetti: Frame
local title: TextLabel
local stars: UI.Stars
local time: TextLabel
local best: TextLabel
local earned: TextLabel
local breakdown: TextLabel
local nextButton: TextButton
local calm = false -- no confetti
local refused = false
local showing = 0 -- counts openings, so that late star pops can tell they are stale

function ResultsScreen.open(level: LevelRegistry.Level, seconds: number)
	showing += 1
	refused = false
	title.Text = `{level.name:upper()} COMPLETE!`
	time.Text = FormatTime(seconds)
	best.Text = "Checking your time..."
	best.TextColor3 = Theme.UI.muted
	earned.Text = ""
	breakdown.Text = ""
	stars.set(0)
	UI.setText(nextButton, if level.number < #LevelRegistry then "NEXT LEVEL" else "PLAY AGAIN")
	overlay.Visible = true
end

-- Paper falling past the panel, for three stars
local function throwConfetti()
	confetti:ClearAllChildren()
	for index = 1, CONFETTI do
		local piece = Instance.new("Frame")
		piece.AnchorPoint = Vector2.new(0.5, 0.5)
		piece.BackgroundColor3 = CONFETTI_COLORS[index % #CONFETTI_COLORS + 1]
		piece.BorderSizePixel = 0
		piece.Position = UDim2.fromScale(math.random(), -0.05 - math.random() * 0.25)
		piece.Rotation = math.random(0, 360)
		piece.Size = UDim2.fromOffset(math.random(8, 14), math.random(12, 20))
		piece.Parent = confetti
		local fall = TweenInfo.new(CONFETTI_SECONDS * (0.7 + math.random() * 0.6), Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(piece, fall, {
			Position = UDim2.fromScale(piece.Position.X.Scale + math.random() * 0.2 - 0.1, 1.1),
			Rotation = piece.Rotation + math.random(-400, 400),
		}):Play()
	end
	local opening = showing
	task.delay(CONFETTI_SECONDS * 1.4, function()
		if showing == opening then
			confetti:ClearAllChildren()
		end
	end)
end

local function describe(reward: Net.Reward): string
	local lines = { `Finish {reward.finish}` }
	for _, item in
		{
			{ name = "New stars", amount = reward.stars },
			{ name = "Coins", amount = reward.pickups },
			{ name = "Stunts", amount = reward.stunts },
			{ name = "Wheelies", amount = reward.wheelies },
			{ name = "World complete", amount = reward.world },
			{ name = "2x Coins", amount = reward.double },
		}
	do
		if item.amount > 0 then
			table.insert(lines, `{item.name} {item.amount}`)
		end
	end
	return table.concat(lines, "   ")
end

function ResultsScreen.fill(result: Net.RunResult)
	if not overlay.Visible then
		return
	end
	if not result.accepted then
		refused = true
		best.Text = "The server could not check this run, so it did not count."
		return
	end

	time.Text = FormatTime(result.time)
	best.Text = if result.newBest then "NEW BEST TIME!" else `Your best: {FormatTime(result.best)}`
	best.TextColor3 = if result.newBest then Theme.UI.green else Theme.UI.cream
	earned.Text = `+{result.reward.total} coins`
	breakdown.Text = describe(result.reward)

	if result.newBest then
		SoundController.play("record")
	end
	local opening = showing
	for index = 1, result.stars do
		task.delay(STAR_DELAY * index, function()
			if showing ~= opening then
				return
			end
			local label = stars.labels[index]
			label.TextColor3 = Theme.UI.yellow
			local scale = label:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
			scale.Scale = 1.7
			scale.Parent = label
			TweenService:Create(scale, POP, { Scale = 1 }):Play()
			SoundController.play("star", 0.9 + 0.15 * index)
			if index == 3 and not calm then
				throwConfetti()
			end
		end)
	end
end

function ResultsScreen.close()
	showing += 1
	confetti:ClearAllChildren()
	overlay.Visible = false
end

-- Whether the server turned the last run down.
function ResultsScreen.wasRefused(): boolean
	return refused
end

function ResultsScreen.setCalm(on: boolean)
	calm = on
end

function ResultsScreen.isOpen(): boolean
	return overlay.Visible
end

function ResultsScreen.start(parent: Instance, actions: Actions)
	local gui = UI.screen("Results", 6, Enum.ScreenInsets.None, parent)
	overlay = UI.overlay(gui, "Results")
	confetti = Instance.new("Frame")
	confetti.Name = "Confetti"
	confetti.BackgroundTransparency = 1
	confetti.Size = UDim2.fromScale(1, 1)
	confetti.Parent = overlay
	local card = UI.card(overlay, 480, 350)

	local function line(size: number, y: number, color: Color3): TextLabel
		local label = UI.label(card, "", size, UDim2.new(1, -24, 0, size + 6), UDim2.fromOffset(12, y))
		label.TextColor3 = color
		return label
	end
	title = line(25, 14, Theme.UI.cream)
	title.Font = Theme.Font.heavy
	stars = UI.stars(card, 62, UDim2.new(0.5, 0, 0, 50), Vector2.new(0.5, 0))
	time = line(32, 120, Theme.UI.cream)
	best = line(16, 160, Theme.UI.cream)
	earned = line(24, 188, Theme.UI.yellow)
	earned.Font = Theme.Font.heavy
	breakdown = line(14, 220, Theme.UI.cream)
	breakdown.Size = UDim2.new(1, -24, 0, 38) -- a good run fills two lines
	breakdown.TextWrapped = true
	breakdown.TextYAlignment = Enum.TextYAlignment.Top

	nextButton = UI.button(card, "NEXT LEVEL", 23, UDim2.fromOffset(200, 60), Theme.Button.orange)
	nextButton.Position = UDim2.fromOffset(260, 268)
	nextButton.Activated:Connect(function()
		actions.next()
	end)
	for index, option in { { text = "LEVELS", run = actions.levels }, { text = "RETRY", run = actions.retry } } do
		local button = UI.button(card, option.text, 18, UDim2.fromOffset(108, 60), Theme.Button.blue)
		button.Position = UDim2.fromOffset(20 + (index - 1) * 120, 268)
		button.Activated:Connect(function()
			option.run()
		end)
	end
end

return ResultsScreen
