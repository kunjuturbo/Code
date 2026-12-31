--!strict
-- How MainUI moves. Everything eases in and settles, nothing bounces. It finds the parts by name, so
-- anything added to the screen joins in by itself:
-- buttons grow under the mouse and sink when pressed, an "Icon" or "Picture" leans out when its card is
-- hovered, a "Sunburst" turns slowly, and an "Info" badge breathes.

local RunService = game:GetService("RunService")

local Fx = require(script.Parent.Fx)
local Screen = require(script.Parent.Screen)

local HOVER, HOVER_SECONDS = 1.07, 0.18
local PRESS, PRESS_SECONDS = 0.94, 0.07
local ICON_HOVER, ICON_LEAN, ICON_SECONDS = 1.14, 9, 0.25
local ENTER_FROM, ENTER_SECONDS, ENTER_GAP, ENTER_MOST = 0.45, 0.4, 0.035, 14
local SPIN = 14 -- degrees a second
local BREATH, BREATH_SPEED = 0.08, 4
local SPINNING = { "Store", "Daily", "Forever" } -- the Index has too many to turn

local EASE = Enum.EasingStyle.Quint

local Motion = {}

local suns: { [Instance]: { GuiObject } } = {}
local badges: { UIScale } = {}

local function scaleIn(gui: Instance): UIScale
	local scale = gui:FindFirstChildOfClass("UIScale")
	if scale == nil then
		scale = Instance.new("UIScale");
		(scale :: UIScale).Parent = gui
	end
	return scale :: UIScale
end

local function bindButton(button: TextButton)
	local scale = scaleIn(button)
	local isOver = false
	local function settle(seconds: number)
		Fx.tween(scale, seconds, { Scale = if isOver then HOVER else 1 }, EASE)
	end
	button.MouseEnter:Connect(function()
		isOver = true
		settle(HOVER_SECONDS)
	end)
	button.MouseLeave:Connect(function()
		isOver = false
		settle(HOVER_SECONDS)
	end)
	button.MouseButton1Down:Connect(function()
		Fx.tween(scale, PRESS_SECONDS, { Scale = PRESS })
	end)
	button.MouseButton1Up:Connect(function()
		settle(HOVER_SECONDS)
	end)
end

local function bindIcon(icon: GuiObject)
	local card = icon.Parent
	if card and card.Name == "Main" then
		card = card.Parent
	end
	if card == nil or not card:IsA("GuiObject") or card.Name == "Locked" then
		return
	end
	local scale = scaleIn(icon)
	local function lean(size: number, angle: number)
		Fx.tween(scale, ICON_SECONDS, { Scale = size }, EASE)
		Fx.tween(icon, ICON_SECONDS, { Rotation = angle }, EASE)
	end
	card.MouseEnter:Connect(function()
		lean(ICON_HOVER, if icon:IsA("ImageLabel") then -ICON_LEAN else 0)
	end)
	card.MouseLeave:Connect(function()
		lean(1, 0)
	end)
end

local function bind(part: Instance)
	if part:IsA("TextButton") then
		bindButton(part)
	elseif not part:IsA("GuiObject") then
		return
	elseif part.Name == "Icon" or part.Name == "Picture" then
		bindIcon(part)
	elseif part.Name == "Info" and part:IsA("Frame") then
		table.insert(badges, scaleIn(part))
	elseif part.Name == "Sunburst" then
		for _, name in SPINNING do
			local window = Screen.gui.Windows[name]
			if part:IsDescendantOf(window) then
				suns[window] = suns[window] or {}
				table.insert(suns[window], part)
			end
		end
	end
end

-- A window's icons arrive one after another.
function Motion.enter(window: GuiObject)
	local order = 0
	for _, icon in window:GetDescendants() do
		if icon.Name == "Icon" and icon:IsA("ImageLabel") and order < ENTER_MOST and (icon.Parent :: any).Visible then
			local scale = scaleIn(icon)
			scale.Scale = ENTER_FROM
			task.delay(order * ENTER_GAP, Fx.tween, scale, ENTER_SECONDS, { Scale = 1 }, EASE)
			order += 1
		end
	end
end

-- Something that was hidden comes in.
function Motion.appear(gui: GuiObject)
	local scale = scaleIn(gui)
	scale.Scale = 0.8
	Fx.tween(scale, 0.25, { Scale = 1 }, EASE)
end

-- Glides back to where it belongs from an offset, as a share of the screen.
function Motion.slide(gui: GuiObject, home: UDim2, offset: UDim2)
	gui.Position = home + offset
	Fx.tween(gui, 0.5, { Position = home }, EASE)
end

function Motion.start()
	for _, part in Screen.gui:GetDescendants() do
		bind(part)
	end
	Screen.gui.DescendantAdded:Connect(bind)
	RunService.PreRender:Connect(function()
		local now = os.clock()
		for window: any, list in suns do
			if window.Visible then
				for _, sun in list do
					sun.Rotation = now * SPIN % 360
				end
			end
		end
		local breath = 1 + (math.sin(now * BREATH_SPEED) + 1) / 2 * BREATH
		for _, scale in badges do
			scale.Scale = breath
		end
	end)
end

return Motion
