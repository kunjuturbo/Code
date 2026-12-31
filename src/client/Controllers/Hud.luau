--!strict
-- Cash, the boost timer, a hint line and the big center text.
-- Sizes are written for a 1080-pixel-tall screen and scaled to fit any device.

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Format = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Format)
local ShopCatalog = require(ReplicatedStorage.MergeGame.Shared.ShopCatalog)
local Fx = require(script.Parent.Fx)
local Kit = require(script.Parent.Kit)
local Motion = require(script.Parent.Motion)
local Screen = require(script.Parent.Screen)
local Window = require(script.Parent.Window)

local WHITE = Color3.new(1, 1, 1)
local DESIGN_HEIGHT = 1080
local MINIMUM_SCALE = 0.42

local player = Players.LocalPlayer
local make = Kit.make

local Hud = {}
Hud.label = Kit.label

local gui = make("ScreenGui", { Name = "MergeHud", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = Screen.gui.DisplayOrder + 2, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = player:WaitForChild("PlayerGui") })
local rootScale = make("UIScale", {})
local root = make("Frame", { Name = "Root", BackgroundTransparency = 1, Parent = gui }, { rootScale })
Hud.root = root
local function rescale()
	local scale = math.max(gui.AbsoluteSize.Y / DESIGN_HEIGHT, MINIMUM_SCALE)
	rootScale.Scale = scale
	root.Size = UDim2.fromScale(1 / scale, 1 / scale)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)
rescale()

-- Black bars while an egg hatches.
local topBar = make("Frame", { Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.new(), BorderSizePixel = 0, Parent = root })
local bottomBar = make("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Color3.new(), BorderSizePixel = 0, Parent = root })
function Hud.letterbox(isShown: boolean)
	local size = UDim2.new(1, 0, 0, if isShown then 96 else 0)
	Fx.tween(topBar, 0.3, { Size = size })
	Fx.tween(bottomBar, 0.3, { Size = size })
end

-- Cash and income ------------------------------------------------------------------------------

local money = Screen.gui:WaitForChild("Money")
local menu = Screen.gui:WaitForChild("Menu")
local petsSide = Screen.gui:WaitForChild("PetsSide")
local boosts = Screen.gui:WaitForChild("Boosts")
local petsHome = petsSide.Position

-- The thumbstick sits where the cash is, so on touch screens the cash goes over the buttons instead.
local TOUCH_MONEY_HEIGHT, TOUCH_MENU_HEIGHT = 0.235, 0.5
-- Tablets have room above the windows, so there the cash stays readable while one is open.
local TABLET_SHAPE = 1.7 -- narrower than this is a tablet
local TABLET_MONEY_HEIGHT, TABLET_MENU_HEIGHT = 0.125, 0.4
local MONEY_HOME, MENU_HOME = money.Position, menu.Position
local moneyHome, menuHome = MONEY_HOME, MENU_HOME
local function isTablet(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch and gui.AbsoluteSize.X < gui.AbsoluteSize.Y * TABLET_SHAPE
end

local function arrange()
	local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	moneyHome = if isTouch then UDim2.fromScale(MONEY_HOME.X.Scale, if isTablet() then TABLET_MONEY_HEIGHT else TOUCH_MONEY_HEIGHT) else MONEY_HOME
	menuHome = if isTouch then UDim2.fromScale(MENU_HOME.X.Scale, if isTablet() then TABLET_MENU_HEIGHT else TOUCH_MENU_HEIGHT) else MENU_HOME
	money.Position = moneyHome
	menu.Position = menuHome
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(arrange)
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(arrange)
arrange()

function Hud.setControls(isShown: boolean)
	if isShown and not menu.Visible then
		Motion.slide(menu, menuHome, UDim2.fromScale(-0.12, 0))
		Motion.slide(money, moneyHome, UDim2.fromScale(-0.25, 0))
		Motion.slide(petsSide, petsHome, UDim2.fromScale(0.2, 0))
	end
	for _, part in { money, menu, petsSide, boosts } do
		part.Visible = isShown
	end
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, isShown)
end

-- The cash number rolls up to its new value.
local shownCash = 0
RunService.PreRender:Connect(function(delta)
	local cash = player:GetAttribute("Cash") or 0
	if shownCash ~= cash then
		shownCash = math.lerp(cash, shownCash, math.exp(-10 * delta))
		if math.abs(cash - shownCash) < math.max(cash * 0.004, 0.6) then
			shownCash = cash
		end
	end
	money.Cash.Text = `${Format.short(math.floor(shownCash))}`
	money.Income.Text = `+${Format.short(player:GetAttribute("Income") or 0)}/s`
end)
-- What is running out, one line each, under the Pets button.
local BOOST_LINE = 0.3
local function addTimer(lines: { string }, name: string, seconds: number)
	local left = math.ceil(seconds)
	if left > 0 then
		local clock = if left >= 3600 then string.format("%d:%02d:%02d", left // 3600, left // 60 % 60, left % 60) else string.format("%d:%02d", left // 60, left % 60)
		table.insert(lines, `{name}: {clock}`)
	end
end
task.spawn(function()
	while true do
		local lines = {}
		addTimer(lines, `x{ShopCatalog.serverLuck()} Server Luck`, ShopCatalog.serverLeft("ServerLuck"))
		addTimer(lines, "x2 Server Cash", ShopCatalog.serverLeft("ServerCash"))
		addTimer(lines, "x2 Cash", ShopCatalog.boostLeft(player))
		local lucky = player:GetAttribute("LuckyHatches") or 0
		if lucky > 0 then
			table.insert(lines, `Lucky Hatches: {lucky}`)
		end
		money.Times.Text = `x{Format.short(player:GetAttribute("CashTimes") or 1)} Cash`
		local rebirths = player:GetAttribute("Rebirths") or 0
		money.Rebirths.Text = if rebirths > 0 then `Rebirth {rebirths}` else ""
		boosts.Lines.Text = table.concat(lines, "\n")
		boosts.Lines.Size = UDim2.fromScale(boosts.Lines.Size.X.Scale, BOOST_LINE * #lines)
		task.wait(0.25)
	end
end)

function Hud.punchCash()
	local scale = Screen.scaleOf(money.Cash)
	scale.Scale = 1.25
	Fx.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Hint line -----------------------------------------------------------------------------------

local YELLOW = Color3.fromRGB(255, 225, 60)
local hint = Kit.title(54, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 104), Size = UDim2.fromOffset(1000, 60), Visible = false, Parent = root })
local hintScale = make("UIScale", { Parent = hint.frame })
local HINT_TOP, TABLET_HINT_TOP = 104, 194 -- on tablets it goes under the cash, which is as high there
local hintText: string? = nil
local isBig = false

local function showHint()
	hint.frame.Visible = hintText ~= nil and not isBig
	hint.frame.Position = UDim2.new(0.5, 0, 0, if isTablet() then TABLET_HINT_TOP else HINT_TOP)
end

function Hud.setHint(text: string?)
	if text and text ~= hintText then
		hint.set(text, YELLOW)
		hintScale.Scale = 0.6
		Fx.tween(hintScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	hintText = text
	showHint()
end

-- "Tap to speed up", in the bottom black bar.
local skip = Kit.title(38, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24), Size = UDim2.fromOffset(700, 44), Visible = false, ZIndex = 47, Parent = root })
skip.set("Tap to speed up!", WHITE)
function Hud.setSkip(isShown: boolean)
	skip.frame.Visible = isShown
end

-- Big center text -----------------------------------------------------------------------------

local BIG_HEIGHT = 0.25
local bigScale = make("UIScale", {})
local big = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.25), Size = UDim2.fromOffset(1500, 230), BackgroundTransparency = 1, Visible = false, ZIndex = 45, Parent = root }, { bigScale })
local bigTop = Kit.title(110, { Size = UDim2.new(1, 0, 0, 120), Parent = big })
local bigSub = Kit.title(64, { Position = UDim2.fromOffset(0, 124), Size = UDim2.new(1, 0, 0, 72), Parent = big })
local bigToken = 0

function Hud.big(top: string, topColor: Color3, sub: string?, subColor: Color3?, isPunchy: boolean?)
	bigToken += 1
	isBig = true
	showHint()
	big.Visible = true
	big.Position = UDim2.fromScale(0.5, BIG_HEIGHT)
	big.Rotation = 0
	bigTop.set(top, topColor)
	bigSub.set(sub or "", subColor or WHITE)
	if isPunchy then
		bigScale.Scale = 1.5
		Fx.tween(bigScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
	end
end

function Hud.hideBig()
	bigToken += 1
	isBig = false
	big.Visible = false
	showHint()
end

-- Pops in, tilts and leaves on its own.
function Hud.shout(text: string, color: Color3, seconds: number, sub: string?, height: number?)
	Hud.big(text, color, sub, nil, true)
	big.Position = UDim2.fromScale(0.5, height or BIG_HEIGHT)
	big.Rotation = 6
	Fx.tween(big, 0.25, { Rotation = 0 }, Enum.EasingStyle.Back)
	local token = bigToken
	task.delay(seconds, function()
		if bigToken == token then
			Hud.hideBig()
		end
	end)
end

-- Small words that float up in the middle, or above the window that is open.
function Hud.popup(text: string, color: Color3)
	local from, to = 0.4, 0.3
	if Window.isAnyOpen() then
		from, to = 0.07, 0.045
	end
	local popup = Kit.title(52, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, from), Size = UDim2.fromOffset(1100, 58), ZIndex = 46, Parent = root })
	popup.set(text, color)
	local scale = make("UIScale", { Scale = 0.6, Parent = popup.frame })
	Fx.tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	Fx.tween(popup.frame, 1.5, { Position = UDim2.fromScale(0.5, to) })
	task.delay(1.1, function()
		for _, part: any in popup.frame:GetDescendants() do
			if part:IsA("TextLabel") then
				Fx.tween(part, 0.4, { TextTransparency = 1 })
			elseif part:IsA("UIStroke") then
				Fx.tween(part, 0.4, { Transparency = 1 })
			end
		end
	end)
	Debris:AddItem(popup.frame, 1.6)
end

return Hud
