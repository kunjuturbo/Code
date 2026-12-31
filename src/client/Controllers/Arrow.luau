--!strict
-- Shows where to go: white chevrons running from the player up to the target, brighter the closer they
-- get, and a few words over it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Kit = require(script.Parent.Kit)

local WHITE = Color3.new(1, 1, 1)
local CHEVRON = "rbxassetid://6798365555" -- "white chevron arrow" by ApertureFacility, from the Creator Store
local WIDTH, LENGTH, SPEED = 3, 2.2, 1.8 -- studs across, studs per chevron, chevrons a second
local START_CLEAR, END_CLEAR = 1.5, 2 -- studs left free at both ends
local START_HEIGHT, END_HEIGHT = 0.3, 2.6 -- over the floor
local SHORTEST = 3
local LABEL_HEIGHT = 9.4
local FLAT = Vector3.new(1, 0, 1)

local Arrow = {}

local function newEnd(): Part
	return Kit.make("Part", { Name = "ArrowEnd", Size = Vector3.one, Transparency = 1, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false }, { Kit.make("Attachment", {}) })
end
local start, finish, label = newEnd(), newEnd(), newEnd()

-- The picture points at the first end, so that is the target.
local beam: Beam = Kit.make("Beam", {
	Attachment0 = finish:FindFirstChildOfClass("Attachment"),
	Attachment1 = start:FindFirstChildOfClass("Attachment"),
	Texture = CHEVRON,
	TextureMode = Enum.TextureMode.Static,
	TextureLength = LENGTH,
	TextureSpeed = -SPEED,
	Width0 = WIDTH,
	Width1 = WIDTH,
	Color = ColorSequence.new(WHITE),
	Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.45, 0.15), NumberSequenceKeypoint.new(1, 1) }),
	LightInfluence = 0,
	LightEmission = 0.4,
	Brightness = 2,
	Parent = finish,
})

local gui = Kit.make("BillboardGui", { Size = UDim2.fromScale(11, 1.9), LightInfluence = 0, Parent = label })
local words = Kit.words(WHITE, { Size = UDim2.fromScale(1, 1), Parent = gui })

function Arrow.show(from: Vector3, to: Vector3, text: string)
	local floor = Vector3.new(0, Config.FLOOR_Y, 0)
	local path = (to - from) * FLAT
	local isLong = path.Magnitude > START_CLEAR + END_CLEAR + SHORTEST
	beam.Enabled = isLong
	if isLong then
		local direction = path.Unit
		local first = from * FLAT + floor + direction * START_CLEAR + Vector3.new(0, START_HEIGHT, 0)
		local last = to * FLAT + floor - direction * END_CLEAR + Vector3.new(0, END_HEIGHT, 0)
		-- The trail runs along the X of its ends, and lies flat when their Y points sideways.
		local along = (last - first).Unit
		local turn = CFrame.fromMatrix(Vector3.zero, along, along:Cross(Vector3.yAxis).Unit)
		start.CFrame = turn + first
		finish.CFrame = turn + last
	end
	words.Text = `▼ {text}`
	label.Position = to * FLAT + floor + Vector3.new(0, LABEL_HEIGHT + math.sin(os.clock() * 5) * 0.35, 0)
	for _, part in { start, finish, label } do
		part.Parent = workspace
	end
end

function Arrow.hide()
	for _, part in { start, finish, label } do
		part.Parent = nil
	end
end

return Arrow
