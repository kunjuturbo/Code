--!strict
-- Small helpers for the UI that scripts build themselves: big words, counters, name tags. The rest of the
-- screen is laid out in StarterGui.MainUI, and this copies its words: the same font, white fading into the
-- color, and an outline in a dark shade of it.

local WHITE = Color3.new(1, 1, 1)
local INK = Color3.new()
local OUTLINE = 0.1 -- of the height of the letters

local Kit = {}

Kit.FONT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy)
Kit.RED = Color3.fromRGB(255, 45, 45)
Kit.CASH = Color3.fromRGB(110, 240, 70) -- painted like the cash counter
local CASH_FADE = ColorSequence.new(Color3.fromHex("e5ff00"), Color3.fromHex("0be100"))
local CASH_EDGE = Color3.fromHex("044706")

local ICONS = {
	Luck = "rbxassetid://90973570367827", -- "Green Luck" in the Icon Pack
}

function Kit.make(class: string, properties: { [string]: any }, children: { Instance }?): any
	local instance = Instance.new(class) :: any
	for key, value in properties do
		if key ~= "Parent" then
			instance[key] = value
		end
	end
	for _, child in children or {} do
		child.Parent = instance
	end
	instance.Parent = properties.Parent
	return instance
end
local make = Kit.make

function Kit.label(properties: { [string]: any }): TextLabel
	local defaults: { [string]: any } = {
		BackgroundTransparency = 1,
		FontFace = Kit.FONT,
		TextColor3 = WHITE,
		TextSize = 40,
		Text = "", -- otherwise new labels flash the word "Label"
	}
	for key, value in properties do
		defaults[key] = value
	end
	return make("TextLabel", defaults, {
		make("UIStroke", { Color = INK, Thickness = OUTLINE, StrokeSizingMode = Enum.StrokeSizingMode.ScaledSize, LineJoinMode = Enum.LineJoinMode.Bevel }),
	})
end

local function edgeOf(color: Color3): Color3
	if color == Kit.CASH then
		return CASH_EDGE
	end
	local hue, saturation = color:ToHSV()
	return Color3.fromHSV(hue, saturation, 0.22 * math.min(saturation * 2, 1))
end

function Kit.paint(label: TextLabel, color: Color3)
	local fade = label:FindFirstChildOfClass("UIGradient") or make("UIGradient", { Rotation = 90, Parent = label })
	fade.Color = if color == Kit.CASH then CASH_FADE else ColorSequence.new(WHITE, color)
	label.TextColor3 = WHITE
	local stroke = label:FindFirstChildOfClass("UIStroke") :: UIStroke
	stroke.Color = edgeOf(color)
end

-- Words that fill their box, for signs and tags in the world.
function Kit.words(color: Color3, properties: { [string]: any }): TextLabel
	local label = Kit.label(properties)
	label.TextScaled = true
	Kit.paint(label, color)
	return label
end

export type Title = { frame: Frame, set: (text: string, color: Color3) -> () }

-- One line with the pack's drop edge under it. It shrinks to fit but never grows past the given size.
function Kit.title(size: number, properties: { [string]: any }): Title
	local frame = make("Frame", { BackgroundTransparency = 1 })
	for key, value in properties do
		if key ~= "Parent" then
			frame[key] = value
		end
	end
	local function line(y: number, zIndex: number): TextLabel
		local label = Kit.label({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, y), Size = UDim2.fromScale(1, 1), TextScaled = true, ZIndex = zIndex, Parent = frame })
		make("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 8, Parent = label })
		return label
	end
	local under, over = line(size * 0.06, 1), line(0, 2)
	frame.Parent = properties.Parent
	return {
		frame = frame,
		set = function(text, color)
			over.Text = text
			under.Text = text
			Kit.paint(over, color)
			local edge = edgeOf(color)
			under.TextColor3 = edge;
			(under:FindFirstChildOfClass("UIStroke") :: UIStroke).Color = edge
		end,
	}
end

function Kit.icon(name: string, properties: { [string]: any }): GuiObject
	local holder = make("Frame", { BackgroundTransparency = 1 })
	for key, value in properties do
		if key ~= "Parent" then
			(holder :: any)[key] = value
		end
	end
	make("ImageLabel", { Name = "Image", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = ICONS[name], ScaleType = Enum.ScaleType.Fit, Parent = holder })
	holder.Parent = properties.Parent
	return holder
end

return Kit
