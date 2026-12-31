--!strict
-- Draws the eggs. The server only keeps an invisible part per egg with its level, and each client
-- puts the model on it, drops it in, wobbles it and carries it over the owner's head.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Body = require(script.Parent.Body)
local Fx = require(script.Parent.Fx)
local Kit = require(script.Parent.Kit)
local Sfx = require(script.Parent.Sfx)

type View = {
	part: BasePart,
	model: Model,
	mesh: MeshPart,
	level: number,
	born: number,
	poppedAt: number,
	seed: number,
	carrier: Model?,
	hasLanded: boolean,
}

local DROP_SECONDS, DROP_HEIGHT = 0.4, 16
local HOLD_HEIGHT = 2.7
local ARMS_UP = { angle = math.rad(172), spread = 0.12, lean = 0 }

local EggView = {}

local player = Players.LocalPlayer
local views: { [BasePart]: View } = {}
local rng = Random.new()

local folder = Instance.new("Folder")
folder.Name = "EggViews"
folder.Parent = workspace

local function heightOf(level: number): number
	return 4.4 + 2.2 * (1 - math.exp(-level / 15)) + level * 0.02 -- every merge is a bit bigger, most of all the early ones
end

-- An egg model that is the given height, not counting ears, wings and rings.
function EggView.build(level: number, height: number): (Model, MeshPart)
	local egg = Config.EGGS[level]
	local model = (ReplicatedStorage.MergeGame.Assets.Eggs:WaitForChild(egg.model) :: Model):Clone()
	local mesh = model:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
	model:ScaleTo(model:GetScale() * height / math.min(mesh.Size.Y, mesh.Size.X * 1.6))
	mesh.Anchored = true
	mesh.CanCollide = false
	mesh.CanTouch = false
	mesh.CanQuery = false
	return model, mesh
end

local function addNumber(mesh: MeshPart, level: number)
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromScale(6, 2.6)
	tag.StudsOffsetWorldSpace = Vector3.new(0, mesh.Size.Y / 2 + 1.7, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 140
	Kit.words(Config.EGGS[level].color, { Size = UDim2.fromScale(1, 1), Text = tostring(level), Parent = tag })
	tag.Parent = mesh
end

local function dress(view: View)
	if view.model then
		view.model:Destroy()
	end
	view.model, view.mesh = EggView.build(view.level, heightOf(view.level))
	addNumber(view.mesh, view.level)
	view.model.Parent = folder
end

local function letGo(view: View)
	if view.carrier then
		Body.setArms(view.carrier, nil)
		view.carrier = nil
	end
end

local function add(part: BasePart)
	if views[part] or not part:IsA("BasePart") then
		return
	end
	local view = { part = part, level = part:GetAttribute("Level"), born = os.clock(), poppedAt = 0, seed = rng:NextNumber(0, 60), hasLanded = false } :: any
	views[part] = view
	dress(view)
	part:GetAttributeChangedSignal("Level"):Connect(function()
		if views[part] == view then
			view.level = part:GetAttribute("Level")
			view.poppedAt = os.clock()
			dress(view)
		end
	end)
end

local function remove(part: Instance)
	local view = views[part :: BasePart]
	if view then
		views[part :: BasePart] = nil
		letGo(view)
		view.model:Destroy()
	end
end

-- Stops drawing an egg here, so the hatching show can.
function EggView.take(part: BasePart)
	remove(part)
end

function EggView.setHidden(isHidden: boolean)
	folder.Parent = if isHidden then nil else workspace
end

-- The egg the local player is carrying, if any.
function EggView.carried(): BasePart?
	for part in views do
		if part:GetAttribute("Held") == player.UserId then
			return part
		end
	end
	return nil
end

local function update(view: View, now: number, carried: number?)
	local part, mesh = view.part, view.mesh
	local half = mesh.Size.Y / 2
	-- A quick squash after a merge, faked with a hop and tilt since meshes can't stretch cheaply.
	local pop = math.clamp(1 - (now - view.poppedAt) / 0.3, 0, 1)
	local holder = part:GetAttribute("Held")
	if holder then
		local owner = Players:GetPlayerByUserId(holder)
		local character = owner and owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if character and root then
			if view.carrier ~= character then
				letGo(view)
				view.carrier = character
				Body.setArms(character, ARMS_UP)
			end
			local sway = CFrame.Angles(0, 0, math.sin(now * 7) * 0.06)
			mesh.CFrame = root.CFrame * CFrame.new(0, HOLD_HEIGHT + half + math.sin(pop * math.pi) * 1.6, 0) * sway * CFrame.Angles(0, pop * math.pi * 2, 0)
			return
		end
	end
	letGo(view)

	local floor = part.CFrame - Vector3.new(0, 2.5, 0)
	local age = (now - view.born) / DROP_SECONDS
	local lift = if age < 1 then DROP_HEIGHT * (1 - age * age) else 0
	if age >= 1 and not view.hasLanded then
		view.hasLanded = true
		Fx.dust(floor.Position + Vector3.new(0, 0.5, 0), Color3.fromRGB(255, 225, 180), 5, 1.6)
		if part:GetAttribute("Owner") == player.UserId then
			Sfx.play("Pop", 0.22, 0.75)
		end
	end
	if age >= 1 and age < 2 then
		lift = math.sin((age - 1) * math.pi) * 0.9 -- one small bounce
	end
	lift += math.sin(pop * math.pi) * 2

	local tilt = 0
	if part:GetAttribute("Hatching") then
		tilt = math.sin(now * 40) * 0.12
	elseif carried == view.level and part:GetAttribute("Owner") == player.UserId then
		-- Matches for the egg in your hands jump up and down.
		lift += math.abs(math.sin(now * 7 + view.seed)) * 1.5
	else
		local beat = (now + view.seed) % 5
		if beat < 0.5 then
			tilt = math.sin(beat * 25) * 0.12 * (1 - beat * 2)
		end
	end
	mesh.CFrame = floor * CFrame.Angles(0, 0, tilt) * CFrame.new(0, half + lift, 0)
end

function EggView.start()
	local eggs = workspace:WaitForChild("Live"):WaitForChild("Eggs")
	eggs.ChildAdded:Connect(add)
	eggs.ChildRemoved:Connect(remove)
	for _, part in eggs:GetChildren() do
		task.spawn(add, part)
	end
	RunService.PreRender:Connect(function()
		if folder.Parent == nil then
			return
		end
		local now = os.clock()
		local held = EggView.carried()
		local carried = held and held:GetAttribute("Level")
		for _, view in views do
			update(view, now, carried)
		end
	end)
end

return EggView
