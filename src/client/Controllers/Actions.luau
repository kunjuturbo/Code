--!strict
-- The HATCH and DROP buttons at the bottom of the screen, with their keys, for the egg in your hands.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local EggView = require(script.Parent.EggView)
local HatchShow = require(script.Parent.HatchShow)
local Motion = require(script.Parent.Motion)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Window = require(script.Parent.Window)

type Action = { button: any, isShown: boolean, keyboard: Enum.KeyCode, gamepad: Enum.KeyCode, run: () -> () }

local REPEAT_GAP = 0.25

local Actions = {}

local remotes = ReplicatedStorage:WaitForChild("MergeGame").Remotes
local held: BasePart? = nil
local lastRun = 0

local function press(action: Action)
	if not action.isShown or os.clock() - lastRun < REPEAT_GAP then
		return
	end
	lastRun = os.clock()
	Sfx.play("Click", 0.5)
	action.run()
end

local function newAction(button: any, keyboard: Enum.KeyCode, gamepad: Enum.KeyCode, run: () -> ()): Action
	local action = { button = button, isShown = false, keyboard = keyboard, gamepad = gamepad, run = run }
	button.Visible = false
	button.Activated:Connect(function()
		press(action)
	end)
	return action
end

local drop = newAction(Screen.gui.Actions.Drop, Enum.KeyCode.Q, Enum.KeyCode.ButtonB, function()
	remotes.Drop:FireServer()
end)
local hatch = newAction(Screen.gui.Actions.Hatch, Enum.KeyCode.E, Enum.KeyCode.ButtonX, function()
	remotes.Hatch:FireServer()
end)
local all = { drop, hatch }

-- Touch screens just tap the button, so there is no key to show.
local function showKeys()
	local preferred = UserInputService.PreferredInput
	for _, action in all do
		local hasKey = preferred ~= Enum.PreferredInput.Touch
		action.button.Key.Visible = hasKey
		action.button.Title.Position = UDim2.fromScale(if hasKey then 0.64 else 0.5, action.button.Title.Position.Y.Scale)
		action.button.Key.Letter.Text = if preferred == Enum.PreferredInput.Gamepad then (string.gsub(action.gamepad.Name, "Button", "")) else action.keyboard.Name
	end
end

local function setShown(action: Action, isShown: boolean)
	if action.isShown == isShown then
		return
	end
	action.isShown = isShown
	action.button.Visible = isShown
	if isShown then
		Motion.appear(action.button)
	end
end

-- The egg the buttons are for, if they are on screen.
function Actions.egg(): BasePart?
	return held
end

function Actions.start()
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(showKeys)
	showKeys()
	UserInputService.InputBegan:Connect(function(input, isHandled)
		if isHandled then
			return
		end
		for _, action in all do
			if input.KeyCode == action.keyboard or input.KeyCode == action.gamepad then
				press(action)
			end
		end
	end)
	RunService.PreRender:Connect(function()
		held = if HatchShow.isPlaying() or Window.isAnyOpen() then nil else EggView.carried()
		setShown(drop, held ~= nil)
		setShown(hatch, held ~= nil)
	end)
end

return Actions
