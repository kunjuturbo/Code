--!strict
-- Draws everyone's animals: walking around their pen, or held over the head of whoever is placing one.
-- The server only keeps the list.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Format = require(ReplicatedStorage.MergeGame.Shared.Format)
local Body = require(script.Parent.Body)
local Fx = require(script.Parent.Fx)
local Kit = require(script.Parent.Kit)
local Rig = require(script.Parent.Rig)
local Sfx = require(script.Parent.Sfx)

type Pet = {
	rig: Rig.Rig,
	pen: any,
	home: Vector3, -- where the pen is
	animal: Config.Animal,
	income: number,
	isOwn: boolean,
	position: Vector3, -- inside the pen, measured from its gate
	goal: Vector3,
	facing: number,
	restUntil: number,
	seed: number,
	born: number,
	hasLanded: boolean,
	nextCash: number,
}

local WALK_SPEED = 5
local DROP_SECONDS, DROP_HEIGHT = 0.4, 18
local HALF_WIDTH, BACK_MARGIN = Config.PEN_HALF_WIDTH, Config.PEN_MARGIN
local FRONT = Config.EGG_ROWS * 10 + BACK_MARGIN -- behind the eggs
local HOLD_HEIGHT = 2.7
local HELD_SIZE = 0.6 -- smaller in the hands, so big ones don't block the view
local ARMS_UP = { angle = math.rad(172), spread = 0.12, lean = 0 }
local FAR = 200 -- studs from the camera to the pen, past which other people's animals stand still
local CLICK_SIZE = 0.6 -- how much of an animal's size counts as clicking it

local PetView = {}

local player = Players.LocalPlayer
local pets: { [Instance]: Pet } = {}
local rng = Random.new()

local folder = Instance.new("Folder")
folder.Name = "PetViews"
folder.Parent = workspace

function PetView.sizeOf(animal: number): number
	return 5.5 + animal * 0.045
end

function PetView.build(animal: number, size: number): Rig.Rig
	local model = (ReplicatedStorage.MergeGame.Assets.Animals:WaitForChild(Config.ANIMALS[animal].model) :: Model):Clone()
	Rig.fit(model, size)
	local rig = Rig.new(model)
	rig.mesh.Anchored = true
	rig.mesh.CanCollide = false
	rig.mesh.CanTouch = false
	rig.mesh.CanQuery = false
	return rig
end

local function randomSpot(pen: any): Vector3
	local back = (pen:GetAttribute("Rows") or Config.ROWS[1]) * 10 - BACK_MARGIN
	return Vector3.new(rng:NextNumber(-HALF_WIDTH, HALF_WIDTH), 0, rng:NextNumber(FRONT, back))
end

-- Returns the line with the income.
local function addTag(rig: Rig.Rig, animal: Config.Animal): TextLabel
	local tag = Instance.new("BillboardGui")
	tag.Size = UDim2.fromScale(10, 3.4)
	tag.StudsOffsetWorldSpace = Vector3.new(0, rig.mesh.Size.Y / 2 + 2.2, 0)
	tag.LightInfluence = 0
	tag.MaxDistance = 110
	Kit.words(Config.RARITIES[animal.rarity].color, { Size = UDim2.fromScale(1, 0.5), Text = animal.name, Parent = tag })
	tag.Parent = rig.mesh
	return Kit.words(Kit.CASH, { Position = UDim2.fromScale(0, 0.5), Size = UDim2.fromScale(1, 0.5), Parent = tag })
end

local function add(record: Instance)
	local index = record:GetAttribute("Animal") :: number
	local animal = Config.ANIMALS[index]
	local pen = workspace:WaitForChild("Map"):WaitForChild("Pens"):WaitForChild(record:GetAttribute("Pen") :: string)
	local rig = PetView.build(index, PetView.sizeOf(index))
	local incomeLine = addTag(rig, animal)
	Fx.aura(rig.mesh, Config.RARITIES[animal.rarity].color, animal.rarity)
	local now = os.clock()
	local pet: Pet = {
		rig = rig,
		pen = pen,
		home = pen.Origin.Position,
		animal = animal,
		income = 0,
		isOwn = record:GetAttribute("Owner") == player.UserId,
		position = record:GetAttribute("Spot") or randomSpot(pen),
		goal = randomSpot(pen),
		facing = rng:NextNumber(0, math.pi * 2),
		restUntil = now + 1.2,
		seed = rng:NextNumber(0, 50),
		born = now,
		hasLanded = false,
		nextCash = now + 1 + rng:NextNumber(0, 0.6),
	}
	pets[record] = pet
	-- Rebirths and boosts change what it makes.
	local function showIncome()
		pet.income = animal.income * (record:GetAttribute("Times") :: number)
		incomeLine.Text = `${Format.short(pet.income)}/s`
	end
	record:GetAttributeChangedSignal("Times"):Connect(showIncome)
	showIncome()
	rig.model.Parent = folder
end

local function remove(record: Instance)
	local pet = pets[record]
	if pet then
		pets[record] = nil
		Fx.burst(pet.rig.mesh.Position, Color3.new(1, 1, 1), 14, 24, 2)
		pet.rig.model:Destroy()
	end
end

function PetView.setHidden(isHidden: boolean)
	folder.Parent = if isHidden then nil else workspace
end

local function update(pet: Pet, now: number, delta: number)
	local moving = 0
	if now >= pet.restUntil then
		local offset = pet.goal - pet.position
		if offset.Magnitude < 0.5 then
			pet.goal = randomSpot(pet.pen)
			pet.restUntil = now + rng:NextNumber(0.6, 3)
		else
			moving = 1
			pet.position += offset.Unit * math.min(WALK_SPEED * delta, offset.Magnitude)
			local wanted = math.atan2(-offset.X, -offset.Z)
			local turn = (wanted - pet.facing + math.pi) % (math.pi * 2) - math.pi
			pet.facing += turn * (1 - math.exp(-6 * delta))
		end
	end
	local age = (now - pet.born) / DROP_SECONDS
	local lift = if age < 1 then DROP_HEIGHT * (1 - age * age) else 0
	local origin = pet.pen.Origin.CFrame
	local bob = Rig.pose(pet.rig, now + pet.seed, moving) * 0.5
	local floor = origin * CFrame.new(pet.position + Vector3.new(0, Config.FLOOR_Y + lift + bob, 0)) * CFrame.Angles(0, pet.facing, 0)
	Rig.place(pet.rig, floor)

	if age >= 1 and not pet.hasLanded then
		pet.hasLanded = true
		Fx.dust(floor.Position, Color3.fromRGB(255, 225, 180), 10, 2.4)
		if pet.isOwn then
			local color = Config.RARITIES[pet.animal.rarity].color
			Fx.shockwave(floor.Position, color, 12, 0.5)
			Fx.worldText(floor.Position + Vector3.new(0, pet.rig.mesh.Size.Y + 4, 0), `+${Format.short(pet.income)}/s`, Kit.CASH, 3.2)
			Sfx.play("Land", 0.5)
			Sfx.play("Kaching", 0.5)
		end
	end
	if pet.isOwn and now >= pet.nextCash then
		pet.nextCash = now + 1
		Fx.worldText(floor.Position + Vector3.new(0, pet.rig.mesh.Size.Y * 0.6, 0), `+${Format.short(pet.income)}`, Kit.CASH, 1.5)
	end
end

-- The local player's animal that a line from the camera goes through.
function PetView.under(ray: Ray): Instance?
	local best: Instance? = nil
	local bestDepth = math.huge
	for record, pet in pets do
		if pet.isOwn then
			local mesh = pet.rig.mesh
			local offset = mesh.Position - ray.Origin
			local depth = offset:Dot(ray.Direction)
			local miss = (offset - ray.Direction * depth).Magnitude
			local size = mesh.Size
			if depth > 0 and depth < bestDepth and miss < math.max(size.X, size.Y, size.Z) * CLICK_SIZE then
				best, bestDepth = record, depth
			end
		end
	end
	return best
end

function PetView.topOf(record: Instance): Vector3?
	local pet = pets[record]
	return if pet then pet.rig.mesh.Position + Vector3.new(0, pet.rig.mesh.Size.Y / 2, 0) else nil
end

-- The animals in people's hands.
local carried: { [Player]: { animal: number, rig: Rig.Rig, character: Model? } } = {}

local function letGo(owner: Player)
	local held = carried[owner]
	if held then
		carried[owner] = nil
		held.rig.model:Destroy()
		if held.character then
			Body.setArms(held.character, nil)
		end
	end
end

local function updateCarried(now: number)
	for _, owner in Players:GetPlayers() do
		local animal = owner:GetAttribute("Holding")
		if carried[owner] and carried[owner].animal ~= animal then
			letGo(owner)
		end
		if animal and carried[owner] == nil then
			local rig = PetView.build(animal, PetView.sizeOf(animal) * HELD_SIZE)
			addTag(rig, Config.ANIMALS[animal]).Text = `${Format.short(Config.ANIMALS[animal].income * (owner:GetAttribute("CashTimes") or 1))}/s`
			Fx.aura(rig.mesh, Config.RARITIES[Config.ANIMALS[animal].rarity].color, Config.ANIMALS[animal].rarity)
			rig.model.Parent = folder
			carried[owner] = { animal = animal, rig = rig, character = nil }
		end
		local held = carried[owner]
		local character = owner.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if held and root then
			if held.character ~= character then
				held.character = character
				Body.setArms(character :: Model, ARMS_UP)
			end
			Rig.pose(held.rig, now, 0)
			Rig.place(held.rig, root.CFrame * CFrame.new(0, HOLD_HEIGHT, 0) * CFrame.Angles(0, 0, math.sin(now * 7) * 0.04))
		end
	end
end

function PetView.start()
	Players.PlayerRemoving:Connect(letGo)
	local records = workspace:WaitForChild("Live"):WaitForChild("Pets")
	records.ChildAdded:Connect(add)
	records.ChildRemoved:Connect(remove)
	for _, record in records:GetChildren() do
		task.spawn(add, record)
	end
	RunService.PreRender:Connect(function(delta)
		if folder.Parent == nil then
			return
		end
		local now = os.clock()
		local eye = workspace.CurrentCamera.CFrame.Position
		for _, pet in pets do
			if pet.isOwn or not pet.hasLanded or (pet.home - eye).Magnitude < FAR then
				update(pet, now, delta)
			end
		end
		updateCarried(now)
	end)
end

return PetView
