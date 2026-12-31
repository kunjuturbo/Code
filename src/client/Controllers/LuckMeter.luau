--!strict
-- The big luck counter. It climbs with the egg while it ticks higher and higher, leaps at every word of
-- praise, and slams into place when the egg lands.

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Format = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Format)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Kit = require(script.Parent.Kit)
local Sfx = require(script.Parent.Sfx)

local rgb = Color3.fromRGB
local WHITE = rgb(255, 255, 255)

local ROLL_POSITION = UDim2.fromScale(0.5, 0.815)
local LAND_POSITION = UDim2.fromScale(0.5, 0.2)
local TICKS_PER_DOUBLING = 7 -- how often it ticks as luck grows
local TICK_GAP = 0.045
local RAINBOW_LUCK = 100

local COLOR_STEPS: { { luck: number, color: Color3 } } = {
	{ luck = 1, color = WHITE },
	{ luck = 2, color = rgb(130, 255, 110) },
	{ luck = 5, color = rgb(90, 220, 255) },
	{ luck = 10, color = rgb(255, 230, 70) },
	{ luck = 25, color = rgb(255, 150, 40) },
	{ luck = 100, color = rgb(255, 90, 190) },
}

local LuckMeter = {}

local holder = Instance.new("Frame")
holder.Name = "LuckMeter"
holder.AnchorPoint = Vector2.new(0.5, 0.5)
holder.Position = ROLL_POSITION
holder.Size = UDim2.fromOffset(1300, 220)
holder.BackgroundTransparency = 1
holder.Visible = false
holder.ZIndex = 6
local scale = Instance.new("UIScale")
scale.Parent = holder
local row = Kit.make("Frame", { Size = UDim2.new(1, 0, 0, 160), BackgroundTransparency = 1, ZIndex = 6, Parent = holder }, {
	Kit.make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Center, Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder }),
})
Kit.icon("Luck", { LayoutOrder = 1, Size = UDim2.fromOffset(150, 150), ZIndex = 6, Parent = row })
local number = Hud.label({ LayoutOrder = 2, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 160), TextSize = 150, ZIndex = 6, Parent = row })
local caption = Hud.label({ Position = UDim2.fromOffset(0, 146), Size = UDim2.new(1, 0, 0, 60), Text = "LUCK", TextSize = 52, ZIndex = 6, Parent = holder })
holder.Parent = Hud.root

local target, shown = 1, 1
local punch = 0
local lastTick, lastTickAt = 0, 0
local frozen = false
local rng = Random.new()

local function colorFor(luck: number): Color3
	if luck >= RAINBOW_LUCK then
		return Color3.fromHSV(os.clock() * 0.9 % 1, 0.6, 1)
	end
	local previous = COLOR_STEPS[1]
	for index = 2, #COLOR_STEPS do
		local step = COLOR_STEPS[index]
		if luck < step.luck then
			local alpha = math.log(luck / previous.luck) / math.log(step.luck / previous.luck)
			return previous.color:Lerp(step.color, math.clamp(alpha, 0, 1))
		end
		previous = step
	end
	return previous.color
end

-- Where something popping off the counter starts, and where it drifts to.
local function flight(): (UDim2, UDim2)
	local side = if rng:NextNumber() < 0.5 then -1 else 1
	local start = holder.Position + UDim2.fromOffset(side * rng:NextInteger(170, 330), rng:NextInteger(-40, 30))
	return start, start + UDim2.fromOffset(side * rng:NextInteger(60, 170), -rng:NextInteger(120, 230))
end

-- A "+N" that pops off the counter.
local function flingText(text: string, size: number, color: Color3)
	local start, finish = flight()
	local bit = Hud.label({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = start,
		Size = UDim2.fromOffset(320, 90),
		Text = text,
		TextSize = size * 0.5,
		TextColor3 = color,
		Rotation = rng:NextInteger(-18, 18),
		ZIndex = 5,
		Parent = Hud.root,
	})
	Fx.tween(bit, 0.14, { TextSize = size }, Enum.EasingStyle.Back)
	Fx.tween(bit, 0.75, { Position = finish })
	task.delay(0.35, function()
		Fx.tween(bit, 0.4, { TextTransparency = 1 })
		Fx.tween(bit:FindFirstChildOfClass("UIStroke") :: any, 0.4, { Transparency = 1 })
	end)
	Debris:AddItem(bit, 0.8)
end

local function flingClover(size: number)
	local start, finish = flight()
	local clover = Kit.icon("Luck", { AnchorPoint = Vector2.new(0.5, 0.5), Position = start, Size = UDim2.fromOffset(size * 0.5, size * 0.5), Rotation = rng:NextInteger(-30, 30), ZIndex = 5, Parent = Hud.root })
	Fx.tween(clover, 0.14, { Size = UDim2.fromOffset(size * 1.15, size * 1.15) }, Enum.EasingStyle.Back)
	Fx.tween(clover, 0.75, { Position = finish })
	task.delay(0.35, Fx.tween, clover:FindFirstChild("Image") :: any, 0.4, { ImageTransparency = 1 })
	Debris:AddItem(clover, 0.8)
end

local function tick()
	local now = os.clock()
	local step = math.floor(math.log(math.max(shown, 1), 2) * TICKS_PER_DOUBLING)
	if step <= lastTick or now - lastTickAt < TICK_GAP then
		return
	end
	lastTick = step
	lastTickAt = now
	punch = math.min(punch + 0.09, 0.35)
	Sfx.play("Tick", 1.6, 0.8 + step * 0.028)
	if step % 3 == 0 then
		flingClover(54)
	end
end

RunService.PreRender:Connect(function(delta)
	if not holder.Visible then
		return
	end
	shown = target * (shown / target) ^ math.exp(-(if frozen then 18 else 13) * delta)
	if math.abs(shown / target - 1) < 0.002 then
		shown = target
	end
	tick()
	punch *= math.exp(-9 * delta)

	-- Bigger luck, bigger number, more shaking.
	local growth = math.clamp(math.log(math.max(shown, 1), 10) / 2.7, 0, 1)
	scale.Scale = 0.72 + growth * 0.4 + punch
	holder.Rotation = if frozen then 0 else math.sin(os.clock() * 34) * (0.4 + growth * 2)
	number.Text = `{Format.luck(shown)}x`
	local color = colorFor(shown)
	number.TextColor3 = color
	caption.TextColor3 = color:Lerp(WHITE, 0.4)
end)

function LuckMeter.show()
	target, shown = 1, 1
	punch, lastTick = 0, 0
	frozen = false
	holder.Position = ROLL_POSITION
	holder.Visible = true
	scale.Scale = 0
end

-- Smooth climb. Never goes down.
function LuckMeter.set(luck: number)
	target = math.max(target, luck)
end

-- The leap when a word of praise comes up.
function LuckMeter.jump(luck: number, color: Color3, isBig: boolean)
	local gained = luck - shown
	target = luck
	punch = if isBig then 0.9 else 0.55
	flingText(`+{Format.luck(gained)}`, if isBig then 110 else 84, color)
	for _ = 1, if isBig then 7 else 4 do
		flingClover(rng:NextInteger(50, 90))
	end
	Fx.ring(ROLL_POSITION, color, 0.45, 620)
	Sfx.play("Kaching", 1.3, 1 + math.log(luck, 10) * 0.12)
end

-- Final value slams in above the egg.
function LuckMeter.land(luck: number, color: Color3)
	target, shown = luck, luck
	frozen = true
	punch = 1.1
	holder.Position = LAND_POSITION
	Fx.ring(LAND_POSITION, color, 0.5, 900)
	for _ = 1, 8 do
		flingClover(rng:NextInteger(50, 100))
	end
	Sfx.play("SuperSlam", 0.6)
	Sfx.play("Reward", 0.6)
end

function LuckMeter.hide()
	holder.Visible = false
end

return LuckMeter
