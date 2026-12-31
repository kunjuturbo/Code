--!strict
-- The first minutes: pick, merge, hatch, a Level 5 egg, and the first upgrades. One line of text, an
-- arrow to follow, and a dark screen around the button to press.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Actions = require(script.Parent.Actions)
local Arrow = require(script.Parent.Arrow)
local EggView = require(script.Parent.EggView)
local Fx = require(script.Parent.Fx)
local HatchShow = require(script.Parent.HatchShow)
local Highlight = require(script.Parent.Highlight)
local Hud = require(script.Parent.Hud)
local PetPlacing = require(script.Parent.PetPlacing)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Spare = require(script.Parent.Spare)
local UpgradesWindow = require(script.Parent.UpgradesWindow)
local Window = require(script.Parent.Window)

-- label is written over the spot.
type Goal = { text: string, spot: Vector3?, label: string?, button: GuiObject? }

local GOLD = Color3.fromRGB(255, 205, 40)
local BIG_LEVEL = 5
local UPGRADES = 3
local FLAT = Vector3.new(1, 0, 1)

local Tutorial = {}

local player = Players.LocalPlayer
local counts = { Merge = 0, Hatch = 0, BigHatch = 0, Bought = 0 }

function Tutorial.onMerge()
	counts.Merge += 1
end

function Tutorial.onHatch(level: number)
	counts.Hatch += 1
	if level >= BIG_LEVEL then
		counts.BigHatch += 1
	end
end

function Tutorial.onBought()
	counts.Bought += 1
end

local function levelOf(egg: BasePart): number
	return egg:GetAttribute("Level") or 1
end

local function ownEggs(): { BasePart }
	local eggs = {}
	for _, egg in workspace.Live.Eggs:GetChildren() do
		if egg:GetAttribute("Owner") == player.UserId and not egg:GetAttribute("Hatching") then
			table.insert(eggs, egg)
		end
	end
	return eggs
end

local function closest(eggs: { BasePart }, from: Vector3, isFine: (BasePart) -> boolean): BasePart?
	local best: BasePart? = nil
	local bestDistance = math.huge
	for _, egg in eggs do
		local distance = ((egg.Position - from) * FLAT).Magnitude
		if distance < bestDistance and isFine(egg) then
			best, bestDistance = egg, distance
		end
	end
	return best
end

local function spotOf(egg: BasePart?): Vector3?
	return if egg then egg.Position else nil
end

local function biggest(eggs: { BasePart }): BasePart?
	local best: BasePart? = nil
	for _, egg in eggs do
		if best == nil or levelOf(egg) > levelOf(best) then
			best = egg
		end
	end
	return best
end

-- The next egg to run into: the match of the one they hold, or one that has a match.
local function nextMerge(eggs: { BasePart }, from: Vector3): Vector3?
	local held = EggView.carried()
	if held then
		local twin = closest(eggs, from, function(egg)
			return egg ~= held and levelOf(egg) == levelOf(held)
		end)
		if twin then
			return spotOf(twin)
		end
	end
	local perLevel: { [number]: number } = {}
	for _, egg in eggs do
		if egg ~= held then
			perLevel[levelOf(egg)] = (perLevel[levelOf(egg)] or 0) + 1
		end
	end
	return spotOf(closest(eggs, from, function(egg)
		return egg ~= held and perLevel[levelOf(egg)] >= 2
	end))
end

-- Pick up an egg, then press the button.
local function hatchGoal(egg: BasePart?, least: number): Goal
	local held = Actions.egg()
	if held and levelOf(held) >= least then
		local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		return { text = if isTouch then "Tap Hatch!" else "Press E to hatch!", button = Screen.gui.Actions.Hatch }
	end
	return { text = "Pick an egg to hatch!", spot = spotOf(egg), label = "Pick up" }
end

-- What to do now, or nil when it is all done.
local function nextGoal(from: Vector3): Goal?
	if player:GetAttribute("Holding") and PetPlacing.hasRoom() then
		local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		return { text = if isTouch then "Tap your pen to place it!" else "Click your pen to place it!", spot = PetPlacing.middle(), label = "Place here" }
	end
	if player:GetAttribute("Pets") == 0 and next(Spare.counts()) then
		-- They put their only animal away, and without one there is no cash for the upgrades.
		local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		return { text = if isTouch then "Tap your pet at the bottom!" else "Press 1 to hold your pet!" }
	end
	local eggs = ownEggs()
	local best = biggest(eggs)
	if counts.Merge == 0 then
		if EggView.carried() == nil then
			return { text = "Pick an egg!", spot = nextMerge(eggs, from), label = "Pick up" }
		end
		return { text = "Merge it with the same egg!", spot = nextMerge(eggs, from), label = "Merge here" }
	elseif counts.Hatch == 0 then
		return hatchGoal(EggView.carried() or closest(eggs, from, function()
			return true
		end), 1)
	elseif counts.BigHatch == 0 then
		if best and levelOf(best) >= BIG_LEVEL then
			return hatchGoal(best, BIG_LEVEL)
		end
		return { text = `Merge an egg to Level {BIG_LEVEL}! ({if best then levelOf(best) else 1}/{BIG_LEVEL})`, spot = nextMerge(eggs, from), label = if EggView.carried() then "Merge here" else "Pick up" }
	elseif counts.Bought < UPGRADES then
		if not UpgradesWindow.window.isOpen() then
			return { text = "Open Upgrades!", button = Screen.gui.Menu.Upgrades }
		end
		local button, advice = UpgradesWindow.advise()
		return { text = `{advice or "Your pets are making cash..."} ({counts.Bought}/{UPGRADES})`, button = button }
	elseif UpgradesWindow.window.isOpen() then
		return { text = "Now close it!", button = Screen.gui.Windows.Upgrades.Top.Main.Close }
	end
	return nil
end

local function finish()
	Highlight.set(nil)
	Arrow.hide()
	Hud.setHint(nil)
	ReplicatedStorage.MergeGame.Remotes.TutorialDone:FireServer()
	Hud.shout("Tutorial complete!", GOLD, 3.5, "Enjoy the game!")
	Fx.confetti(70)
	Sfx.play("SuperChime", 0.7)
	Sfx.play("Cheer", 0.5)
end

function Tutorial.start()
	while player:GetAttribute("TutorialDone") == nil do
		player:GetAttributeChangedSignal("TutorialDone"):Wait()
	end
	if player:GetAttribute("TutorialDone") then
		return
	end
	local update
	update = RunService.PreRender:Connect(function()
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root == nil or HatchShow.isPlaying() then
			Highlight.set(nil)
			Arrow.hide()
			Hud.setHint(nil)
			return
		end
		local goal = nextGoal(root.Position)
		if goal == nil then
			update:Disconnect()
			finish()
			return
		end
		Highlight.set(goal.button)
		-- Another window in the way: the words and the arrow wait.
		local isCovered = Window.isAnyOpen() and goal.button == nil and not UpgradesWindow.window.isOpen()
		Hud.setHint(if isCovered then nil else goal.text)
		if goal.spot then
			Arrow.show(root.Position, goal.spot, goal.label or "")
		else
			Arrow.hide()
		end
	end)
end

return Tutorial
