--!strict
-- The server side of the game: pens, eggs, merging, hatching, animals, upgrades, rewards and saving.
-- The server decides everything. Clients only ask to hatch or buy, and draw what they are told.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MergeGame = ReplicatedStorage:WaitForChild("MergeGame")
local Config = require(MergeGame.Shared.Config)
local ShopCatalog = require(MergeGame.Shared.ShopCatalog)
local Admin = require(script.Parent.Admin)
local Analytics = require(script.Parent.Analytics)
local DataService = require(script.Parent.DataService)
local PetTools = require(script.Parent.PetTools)
local Pity = require(script.Parent.Pity)
local Save = require(script.Parent.Save)
local Shop = require(script.Parent.Shop)

type Egg = { part: Part, level: number, isHatching: boolean }
type Hatch = { egg: Egg, animal: number, startedAt: number, isEnding: boolean }
type State = {
	player: Player,
	pen: any,
	cash: number,
	spawnLevel: number,
	plotLevel: number,
	speedLevel: number,
	eggs: { Egg },
	held: Egg?,
	dropped: Egg?, -- put down on purpose, so it isn't grabbed again until they walk away
	noGrabUntil: number,
	pets: { Configuration }, -- in the pen
	bag: { [number]: number }, -- how many of each animal wait outside it
	holding: number?, -- the animal in their hands
	lastPet: number,
	hatch: Hatch?,
	nextSpawn: number,
	combo: number,
	lastMerge: number,
	topLevel: number,
	lastBuy: number,
	rebirths: number,
	times: number, -- how many times more cash every animal makes
	nextAuto: number,
	luckyHatches: number,
	boostEnds: number,
	hasStarter: boolean,
	foreverStep: number,
	dailyCount: number,
	dailyAt: number,
	isTutorialDone: boolean,
	awaySince: number?, -- until their offline cash is worked out; what is saved keeps this time, so leaving early loses nothing
	offlineCash: number, -- waiting for them to press Claim, and saved as if they had
	purchases: { string },
	found: { [number]: boolean }, -- every animal they have ever hatched
	pity: Pity.Streaks,
	doing: string, -- a moment ago, for analytics: once they leave their character is already gone
}

local TICK = 0.1
local COMBO_SECONDS = 5 -- time to fetch the next pair
local STALL_SLACK = 8 -- studs further from the stall that a sale still counts
local SHORTEST_HATCH = 2 -- no client can finish the show faster than this
local LONGEST_HATCH = 45
local BUY_GAP = 0.1
local PET_GAP = 0.1
local AUTOSAVE_SECONDS = 90
local AUTOSAVE_RETRY = 10
local RECEIPT_WAIT = 60 -- how long a receipt waits for its player to finish loading
local HALF_WIDTH, FRONT, BACK = 21, 14, Config.EGG_ROWS * 10 - 4 -- where eggs can be in a pen, in studs
local EGG_GAP = 5.5
local DROP_PAUSE = 0.6 -- no grabbing anything right after a drop
local LET_GO_DISTANCE = Config.TOUCH_DISTANCE + 0.5 -- how far they step off a dropped egg before running into it grabs it
local TUTORIAL_PAUSE = 0.8 -- and a bit longer before the tutorial hands it back
local AUTO_GAP = 1 -- between merges of the Auto Merge pass
local MERGE_AGAIN = 0.12 -- a beat between merges, so chains are heard as a run of pops

local remotes = MergeGame.Remotes
local pens = workspace:WaitForChild("Map"):WaitForChild("Pens")
local stall = (workspace.Map.SellStall :: Model):GetBoundingBox().Position
local rng = Random.new()
local states: { [Player]: State } = {}
local savesLeft = 0 -- of people who left, still on their way

local live = Instance.new("Folder")
live.Name = "Live"
local eggFolder = Instance.new("Folder")
eggFolder.Name = "Eggs"
eggFolder.Parent = live
local petFolder = Instance.new("Folder")
petFolder.Name = "Pets"
petFolder.Parent = live
live.Parent = workspace

-- Pens ----------------------------------------------------------------------------------------

local function setRows(pen: any, rows: number)
	for _, model in pen.Fence:GetChildren() do
		local row = tonumber(string.match(model.Name, "^Row(%d+)$"))
		if row then
			local isShown = row <= rows
			for _, part in model:GetChildren() do
				part.Transparency = if isShown then 0 else 1
				part.CanCollide = isShown
				part.CanQuery = isShown
				part.CastShadow = isShown
			end
		end
	end
	local origin = pen.Origin.CFrame
	local depth = rows * 10
	local eggDepth = Config.EGG_ROWS * 10
	pen.PetFloor.Size = Vector3.new(52, 0.3, depth - eggDepth)
	pen.PetFloor.CFrame = origin * CFrame.new(0, Config.FLOOR_Y - 0.15, (eggDepth + depth) / 2)
	pen.Fence.BackFence:PivotTo(origin * CFrame.new(0, 0, depth))
	pen:SetAttribute("Rows", rows)
end

-- Eggs always stay in the front part.
local function clampToFloor(point: Vector3): Vector3
	return Vector3.new(math.clamp(point.X, -HALF_WIDTH, HALF_WIDTH), 0, math.clamp(point.Z, FRONT, BACK))
end

-- Eggs ----------------------------------------------------------------------------------------

local function showLevel(egg: Egg)
	egg.part:SetAttribute("Level", egg.level)
end

local function placeEgg(state: State, egg: Egg, spot: Vector3)
	local world = state.pen.Origin.CFrame * CFrame.new(spot)
	egg.part.CFrame = world + Vector3.new(0, Config.FLOOR_Y + 2.5, 0)
end

local function newEgg(state: State, level: number, spot: Vector3): Egg
	local part = Instance.new("Part")
	part.Name = "Egg"
	part.Size = Vector3.new(4, 5, 4)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part:SetAttribute("Owner", state.player.UserId)

	local egg: Egg = { part = part, level = level, isHatching = false }
	showLevel(egg)
	placeEgg(state, egg, spot)
	part.Parent = eggFolder
	table.insert(state.eggs, egg)
	return egg
end

local function removeEgg(state: State, egg: Egg)
	local index = table.find(state.eggs, egg)
	if index then
		table.remove(state.eggs, index)
	end
	if state.held == egg then
		state.held = nil
	end
	if state.dropped == egg then
		state.dropped = nil
	end
	egg.part:Destroy()
end

local function localSpot(state: State, egg: Egg): Vector3
	return state.pen.Origin.CFrame:PointToObjectSpace(egg.part.Position)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

-- A random spot with some room around it, if there is one.
local function freeSpot(state: State): Vector3
	local spot = Vector3.zero
	for _ = 1, 16 do
		spot = Vector3.new(rng:NextNumber(-HALF_WIDTH, HALF_WIDTH), 0, rng:NextNumber(FRONT, BACK))
		local isFree = true
		for _, egg in state.eggs do
			if flatDistance(localSpot(state, egg), spot) < EGG_GAP then
				isFree = false
				break
			end
		end
		if isFree then
			break
		end
	end
	return spot
end

local function twinOf(state: State, egg: Egg, skip: Egg?): Egg?
	if egg.level >= Config.MAX_LEVEL then
		return nil
	end
	for _, other in state.eggs do
		if other ~= egg and other ~= skip and other.level == egg.level and not other.isHatching then
			return other
		end
	end
	return nil
end

local function setHeld(state: State, egg: Egg?)
	local before = state.held
	if before and before ~= egg then
		before.part:SetAttribute("Held", nil)
	end
	state.held = egg
	if egg then
		egg.part:SetAttribute("Held", state.player.UserId)
	end
end

local function drop(state: State, spot: Vector3)
	local egg = state.held
	if egg then
		placeEgg(state, egg, clampToFloor(spot))
		setHeld(state, nil)
	end
end

local function merge(state: State, held: Egg, twin: Egg, now: number, isAuto: boolean)
	local position = if isAuto then held.part.Position else twin.part.Position
	local spot = localSpot(state, twin)
	removeEgg(state, twin)
	local steps = math.min(Pity.mergeSteps(state.pity, rng), Config.MAX_LEVEL - held.level)
	held.level += steps
	showLevel(held)
	if not isAuto then
		-- What they made drops where it was made.
		drop(state, spot)
		state.dropped = held
		state.noGrabUntil = now + DROP_PAUSE
	end
	state.combo = if now - state.lastMerge < COMBO_SECONDS then state.combo + 1 else 1
	state.lastMerge = now
	local isBest = held.level > state.topLevel
	state.topLevel = math.max(state.topLevel, held.level)
	state.player:SetAttribute("TopLevel", state.topLevel)
	Analytics.merged(state.player, isAuto)
	Analytics.milestone(state.player, "EggLevels", held.level)
	remotes.Effect:FireAllClients("Merge", state.player, position, held.level, state.combo, isBest, steps, isAuto)
end

-- The Auto Merge pass: matching eggs on the floor merge by themselves.
local function autoMerge(state: State, now: number)
	local player = state.player
	if now < state.nextAuto or state.hatch or not ShopCatalog.has(player, "AutoMerge") or player:GetAttribute("AutoOff") then
		return
	end
	state.nextAuto = now + AUTO_GAP
	for _, egg in state.eggs do
		local twin = if egg == state.held or egg.isHatching then nil else twinOf(state, egg, state.held)
		if twin then
			merge(state, egg, twin, now, true)
			return
		end
	end
end

local function hasRoom(state: State): boolean
	return #state.pets < Config.petRoom(state.plotLevel, ShopCatalog.has(state.player, "MoreRoom"))
end

local function addToBag(state: State, animal: number)
	state.bag[animal] = (state.bag[animal] or 0) + 1
end

local publish: (State) -> ()

-- Where the player is, measured from their gate. Nil when they are not in their pen.
local function spotInPen(state: State): Vector3?
	local character = state.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root == nil then
		return nil
	end
	local at = state.pen.Origin.CFrame:PointToObjectSpace(root.Position)
	local back = state.pen:GetAttribute("Rows") * 10
	return if math.abs(at.X) < 27 and at.Z > -1 and at.Z < back + 1 then at else nil
end

-- Running into any egg picks it up; running into its match merges them.
local function handleTouch(state: State, now: number)
	local character = state.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root == nil or humanoid == nil or humanoid.Health <= 0 then
		drop(state, Vector3.new(0, 0, FRONT + 10))
		return
	end
	if state.hatch or now - state.lastMerge < MERGE_AGAIN then
		return
	end

	local held = state.held
	local at = spotInPen(state)
	if at == nil then
		if held then
			drop(state, state.pen.Origin.CFrame:PointToObjectSpace(root.Position))
		end
		return
	elseif state.holding and hasRoom(state) then
		return -- they are about to place an animal
	end

	-- The closest egg they are touching, matches first.
	local touched: Egg? = nil
	local isMatch, closest = false, Config.TOUCH_DISTANCE
	for _, egg in state.eggs do
		if egg == held or egg.isHatching then
			continue
		end
		local distance = flatDistance(localSpot(state, egg), at)
		local matches = held ~= nil and egg.level == held.level and egg.level < Config.MAX_LEVEL
		if distance < Config.TOUCH_DISTANCE and ((matches and not isMatch) or (matches == isMatch and distance < closest)) then
			touched, isMatch, closest = egg, matches, distance
		end
	end
	if held and touched and isMatch then
		merge(state, held, touched, now, false)
		return
	end

	local dropped = state.dropped
	-- In the tutorial the arrow can point at the egg they stand on, so there waiting is enough.
	local isStuck = not state.isTutorialDone and now > state.noGrabUntil + TUTORIAL_PAUSE
	if dropped and (isStuck or flatDistance(localSpot(state, dropped), at) > LET_GO_DISTANCE) then
		state.dropped = nil
	end
	if touched == nil or touched == state.dropped or now < state.noGrabUntil then
		return
	end
	if state.holding then
		-- The pen is full, so the animal makes way for the egg.
		addToBag(state, state.holding)
		state.holding = nil
		publish(state)
	end
	if held then
		-- With a match somewhere they are on their way to it, so nothing else gets in the way.
		-- Without one, the egg they ran into takes its place.
		if twinOf(state, held) then
			return
		end
		drop(state, localSpot(state, touched))
		state.dropped = held
		state.noGrabUntil = now + DROP_PAUSE
	end
	setHeld(state, touched)
	Analytics.grabbed(state.player)
	remotes.Effect:FireClient(state.player, "Grab")
end

-- Animals -------------------------------------------------------------------------------------

local function incomeOf(pet: Configuration): number
	return Config.ANIMALS[pet:GetAttribute("Animal") :: number].income * (pet:GetAttribute("Times") :: number)
end

-- Rebirths, passes and boosts count for every animal, new and old.
local function updateTimes(state: State)
	local player = state.player
	local times = Config.cashTimes(state.rebirths) * ShopCatalog.cashTimes(player)
	if times == state.times then
		return
	end
	state.times = times
	for _, pet in state.pets do
		pet:SetAttribute("Times", times)
	end
	player:SetAttribute("CashTimes", times)
	state.pen:SetAttribute("OwnerVip", ShopCatalog.has(player, "VIP"))
end

-- Everything the client shows comes from these.
function publish(state: State)
	local player = state.player
	player:SetAttribute("BoostEnds", state.boostEnds)
	player:SetAttribute("LuckyHatches", state.luckyHatches)
	updateTimes(state)
	local income = 0
	for _, pet in state.pets do
		income += incomeOf(pet)
	end
	player:SetAttribute("Cash", state.cash)
	player:SetAttribute("Income", income)
	player:SetAttribute("SpawnLevel", state.spawnLevel)
	player:SetAttribute("PlotLevel", state.plotLevel)
	player:SetAttribute("SpeedLevel", state.speedLevel)
	player:SetAttribute("Pets", #state.pets)
	player:SetAttribute("PetRoom", Config.petRoom(state.plotLevel, ShopCatalog.has(player, "MoreRoom")))
	player:SetAttribute("Holding", state.holding)
	local bag = {}
	for animal, count in state.bag do
		table.insert(bag, `{animal}:{count}`)
	end
	player:SetAttribute("Bag", table.concat(bag, ","))
	PetTools.sync(player, state.bag, state.holding)
	player:SetAttribute("TopLevel", state.topLevel)
	player:SetAttribute("Rebirths", state.rebirths)
	player:SetAttribute("LuckTimes", Config.luckTimes(state.rebirths) * ShopCatalog.luckTimes(player))
	player:SetAttribute("HasStarterPack", state.hasStarter)
	player:SetAttribute("ForeverStep", state.foreverStep)
	player:SetAttribute("DailyCount", state.dailyCount)
	player:SetAttribute("DailyAt", state.dailyAt)
	player:SetAttribute("TutorialDone", state.isTutorialDone)
	state.pen:SetAttribute("Income", income)
end

local function publishFound(state: State): number
	local list = {}
	for index in state.found do
		table.insert(list, index)
	end
	state.player:SetAttribute("Found", table.concat(list, ","))
	return #list
end

-- spot is where it is put down, measured from the gate. Without one it goes anywhere.
local function placePet(state: State, animal: number, spot: Vector3?)
	local pet = Instance.new("Configuration")
	pet.Name = "Pet"
	pet:SetAttribute("Animal", animal)
	pet:SetAttribute("Times", state.times)
	pet:SetAttribute("Owner", state.player.UserId)
	pet:SetAttribute("Pen", state.pen.Name)
	if spot then
		local back = state.pen:GetAttribute("Rows") * 10 - Config.PEN_MARGIN
		pet:SetAttribute("Spot", Vector3.new(math.clamp(spot.X, -Config.PEN_HALF_WIDTH, Config.PEN_HALF_WIDTH), 0, math.clamp(spot.Z, Config.EGG_ROWS * 10 + Config.PEN_MARGIN, back)))
	end
	pet.Parent = petFolder
	table.insert(state.pets, pet)
end

-- Returns whether there was one.
local function takeFromBag(state: State, animal: number): boolean
	local count = state.bag[animal]
	if count == nil then
		return false
	end
	state.bag[animal] = if count > 1 then count - 1 else nil
	return true
end

-- Same, but the one in their hands counts too.
local function takeSpare(state: State, animal: number): boolean
	if takeFromBag(state, animal) then
		return true
	elseif state.holding == animal then
		state.holding = nil
		return true
	end
	return false
end

-- Returns which animal it was, or nil if it isn't in their pen.
local function takeFromPen(state: State, pet: unknown): number?
	local index = table.find(state.pets, pet :: any)
	if index == nil then
		return nil
	end
	local animal = state.pets[index]:GetAttribute("Animal") :: number
	table.remove(state.pets, index):Destroy()
	return animal
end

-- A new animal goes into their hands to be placed, unless the pen is full of better ones.
local function addPet(state: State, animal: number)
	if not state.found[animal] then
		state.found[animal] = true
		local count = publishFound(state)
		Analytics.milestone(state.player, "Index", count)
		remotes.Notice:FireClient(state.player, "New", animal, count)
	end
	local isWanted = hasRoom(state)
	for _, pet in state.pets do
		if (pet:GetAttribute("Animal") :: number) < animal then
			isWanted = true
		end
	end
	if state.holding or not isWanted then
		addToBag(state, animal)
		remotes.Notice:FireClient(state.player, "Bagged", animal)
	else
		state.holding = animal
	end
	publish(state)
end

local function putAway(state: State)
	if state.holding then
		addToBag(state, state.holding)
		state.holding = nil
	end
end

-- Frees their hands of an egg, right where they stand.
local function letGoOfEgg(state: State)
	local egg, spot = state.held, spotInPen(state)
	if egg and spot then
		drop(state, spot)
		state.dropped = egg
		state.noGrabUntil = os.clock() + DROP_PAUSE
	end
end

local function isAtStall(state: State): boolean
	local character = state.player.Character
	return character ~= nil and Config.isAtStall(character:GetPivot().Position, stall, STALL_SLACK)
end

local function isSpot(value: any): boolean
	return typeof(value) == "Vector3" and value == value and value.Magnitude < 1e4
end

-- Fills the pen with the best of everything they have. The ones that already belong there stay put.
local function placeBest(state: State)
	putAway(state)
	local all: { { animal: number, pet: Configuration? } } = {}
	for _, pet in state.pets do
		table.insert(all, { animal = pet:GetAttribute("Animal") :: number, pet = pet })
	end
	for animal, count in state.bag do
		for _ = 1, math.min(count, Config.PET_ROOM[Config.MAX_PLOT] + Config.MORE_ROOM) do
			table.insert(all, { animal = animal, pet = nil })
		end
	end
	table.sort(all, function(a, b)
		if a.animal ~= b.animal then
			return a.animal > b.animal
		end
		return a.pet ~= nil and b.pet == nil
	end)
	local room = Config.petRoom(state.plotLevel, ShopCatalog.has(state.player, "MoreRoom"))
	for index = room + 1, #all do
		if all[index].pet then
			addToBag(state, takeFromPen(state, all[index].pet) :: number)
		end
	end
	for index = 1, math.min(room, #all) do
		if all[index].pet == nil and takeFromBag(state, all[index].animal) then
			placePet(state, all[index].animal)
			Analytics.placed(state.player, "Equip Best")
		end
	end
end

-- Each returns whether something changed.
local PET_ACTIONS: { [string]: (State, unknown) -> boolean } = {
	-- From their hands to where they clicked, measured from the gate.
	Place = function(state, spot)
		local animal = state.holding
		if animal == nil or not isSpot(spot) or spotInPen(state) == nil or not hasRoom(state) then
			return false
		end
		state.holding = nil
		placePet(state, animal, spot :: any)
		Analytics.placed(state.player, "Click")
		return true
	end,
	-- With a full pen, the one in their hands trades places with the one they clicked.
	Swap = function(state, pet)
		local animal = state.holding
		if animal == nil or spotInPen(state) == nil then
			return false
		end
		local other = takeFromPen(state, pet)
		if other == nil then
			return false
		end
		placePet(state, animal)
		Analytics.placed(state.player, "Swap")
		state.holding = other
		return true
	end,
	PickUp = function(state, pet)
		if state.hatch or spotInPen(state) == nil then
			return false
		end
		local animal = takeFromPen(state, pet)
		if animal == nil then
			return false
		end
		letGoOfEgg(state)
		putAway(state)
		state.holding = animal
		return true
	end,
	-- The Pets panel.
	Remove = function(state, pet)
		local animal = takeFromPen(state, pet)
		if animal then
			addToBag(state, animal)
		end
		return animal ~= nil
	end,
	-- The stall in the middle of the map. Animals in the pen are never sold.
	Sell = function(state, animal)
		if typeof(animal) ~= "number" or not isAtStall(state) or not takeSpare(state, animal) then
			return false
		end
		local price = Config.sellPrice(animal, state.times)
		state.cash += price
		Analytics.earned(state.player, Enum.AnalyticsEconomyTransactionType.Shop, "Sold pets", price)
		remotes.Notice:FireClient(state.player, "Sold", animal, price)
		return true
	end,
	SellAll = function(state)
		if not isAtStall(state) then
			return false
		end
		putAway(state)
		local count, total = 0, 0
		for animal, amount in state.bag do
			count += amount
			total += Config.sellPrice(animal, state.times) * amount
		end
		if count == 0 then
			return false
		end
		table.clear(state.bag)
		state.cash += total
		Analytics.earned(state.player, Enum.AnalyticsEconomyTransactionType.Shop, "Sold pets", total)
		remotes.Notice:FireClient(state.player, "SoldAll", count, total)
		return true
	end,
	Best = function(state)
		placeBest(state)
		return true
	end,
}

remotes.Pet.OnServerEvent:Connect(function(player, action: unknown, what: unknown)
	local state = states[player]
	local run = if typeof(action) == "string" then PET_ACTIONS[action] else nil
	if state == nil or run == nil or os.clock() - state.lastPet < PET_GAP then
		return
	end
	state.lastPet = os.clock()
	if run(state, what) then
		publish(state)
	end
end)

-- They equipped or put away a tool of the backpack themselves.
local function followTools(state: State)
	local animal = PetTools.equipped(state.player)
	if animal == state.holding then
		return
	end
	if state.hatch then
		PetTools.sync(state.player, state.bag, state.holding, true)
		return
	end
	if animal == nil then
		putAway(state)
	elseif takeFromBag(state, animal) then
		letGoOfEgg(state)
		putAway(state)
		state.holding = animal
	end
	publish(state)
end

-- Hatching ------------------------------------------------------------------------------------

local function finishHatch(state: State, hatch: Hatch)
	if state.hatch ~= hatch then
		return
	end
	state.hatch = nil
	Analytics.hatched(state.player, hatch.egg.level, Config.RARITIES[Config.ANIMALS[hatch.animal].rarity].name, os.clock() - hatch.startedAt)
	removeEgg(state, hatch.egg)
	addPet(state, hatch.animal)
end

-- Sets the carried egg down just in front of the player.
local function putDown(state: State)
	local egg = state.held
	local character = state.player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if egg == nil or root == nil then
		return
	end
	drop(state, state.pen.Origin.CFrame:PointToObjectSpace(root.Position + root.CFrame.LookVector * 5))
	state.dropped = egg
	state.noGrabUntil = os.clock() + DROP_PAUSE
end

local function startHatch(state: State, egg: Egg)
	if state.hatch or egg.isHatching then
		return
	end
	putAway(state)
	putDown(state)
	local player = state.player
	local times = Config.luckTimes(state.rebirths) * ShopCatalog.luckTimes(player)
	if state.luckyHatches > 0 then
		state.luckyHatches -= 1
	end
	if not state.isTutorialDone then
		state.pity.duds = Config.PITY.duds -- the first hatches are never low
	end
	local luck, win = Pity.rollLuck(state.pity, egg.level, times, rng)
	local hatch: Hatch = { egg = egg, animal = Config.animalFor(luck, rng), startedAt = os.clock(), isEnding = false }
	state.hatch = hatch
	egg.isHatching = true
	egg.part:SetAttribute("Hatching", true)
	Analytics.hatchStarted(player)
	remotes.Effect:FireClient(player, "Hatch", egg.part, egg.level, luck, hatch.animal, win, times)
	publish(state)
	task.delay(LONGEST_HATCH, finishHatch, state, hatch)
end

remotes.HatchDone.OnServerEvent:Connect(function(player)
	local state = states[player]
	local hatch = state and state.hatch
	if hatch == nil or hatch.isEnding then
		return
	end
	hatch.isEnding = true
	local left = SHORTEST_HATCH - (os.clock() - hatch.startedAt)
	if left > 0 then
		task.wait(left)
	end
	finishHatch(state, hatch)
end)

-- Only the egg in their hands.
remotes.Hatch.OnServerEvent:Connect(function(player)
	local state = states[player]
	if state and state.held then
		startHatch(state, state.held)
	end
end)

remotes.Drop.OnServerEvent:Connect(function(player)
	local state = states[player]
	if state then
		putDown(state)
	end
end)

-- Rebirths ------------------------------------------------------------------------------------

-- The first eggs are in a row right in front, so the first pops come within seconds.
local function layFirstEggs(state: State)
	for index = 1, Config.START_EGGS do
		newEgg(state, state.spawnLevel, Vector3.new((index - (Config.START_EGGS + 1) / 2) * 7, 0, 22))
	end
	state.nextSpawn = os.clock() + 3
end

-- Paid with cash. Eggs, cash and the egg upgrades start over; the animals, their pen and the index stay.
remotes.Rebirth.OnServerEvent:Connect(function(player)
	local state = states[player]
	local cost = state and Config.rebirthCost(state.rebirths)
	if state == nil or cost == nil or state.cash < cost or state.hatch then
		return
	end
	for _, egg in table.clone(state.eggs) do
		removeEgg(state, egg)
	end
	state.rebirths += 1
	Analytics.milestone(player, "Rebirths", state.rebirths)
	Analytics.spent(player, "Rebirth", state.cash)
	state.cash = 0
	state.speedLevel = 1
	state.spawnLevel = Config.startLevel(state.rebirths)
	state.topLevel = state.spawnLevel
	state.combo = 0
	layFirstEggs(state)
	publish(state)
	remotes.Effect:FireClient(player, "Rebirth", state.rebirths)
end)

-- Upgrades ------------------------------------------------------------------------------------

remotes.BuyUpgrade.OnServerEvent:Connect(function(player, what: unknown)
	local state = states[player]
	if state == nil or os.clock() - state.lastBuy < BUY_GAP then
		return
	end
	state.lastBuy = os.clock()
	local cost: number? = nil
	if what == "Eggs" then
		cost = Config.spawnCost(state.spawnLevel)
	elseif what == "Plot" then
		cost = Config.plotCost(state.plotLevel)
	elseif what == "Speed" then
		cost = Config.speedCost(state.speedLevel)
	end
	if cost == nil or state.cash < cost then
		return
	end
	state.cash -= cost
	Analytics.spent(player, if what == "Eggs" then "Egg Level" elseif what == "Plot" then "Pen Size" else "Spawn Rate", cost)
	Analytics.upgraded(player)
	if what == "Eggs" then
		state.spawnLevel += 1
		-- Old eggs come up too, so nothing is left without a match.
		for _, egg in state.eggs do
			if egg.level < state.spawnLevel and not egg.isHatching then
				egg.level = state.spawnLevel
				showLevel(egg)
			end
		end
		state.topLevel = math.max(state.topLevel, state.spawnLevel)
	elseif what == "Speed" then
		state.speedLevel += 1
	else
		state.plotLevel += 1
		setRows(state.pen, Config.ROWS[state.plotLevel])
	end
	publish(state)
	remotes.Effect:FireClient(player, "Bought", what)
end)

-- Players -------------------------------------------------------------------------------------

local function freePen(): any
	for index = 1, #pens:GetChildren() do
		local pen = pens:FindFirstChild(`Pen{index}`)
		if pen and pen:GetAttribute("Owner") == nil then
			return pen
		end
	end
	return nil
end

local function onCharacter(player: Player, pen: any, character: Model)
	PetTools.watch(character, function()
		local state = states[player]
		if state and player.Character == character then
			followTools(state)
		end
	end)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root == nil then
		return
	end
	RunService.Heartbeat:Wait() -- the engine puts them on the spawn first
	character:PivotTo(pen.Origin.CFrame * CFrame.new(0, 4, 6) * CFrame.Angles(0, math.pi, 0))
	if states[player] then
		publish(states[player]) -- a new character starts with an empty backpack
	end
end

local function progressOf(state: State): Save.Progress
	local animals, eggLevels, bag = {}, {}, table.clone(state.bag)
	if state.holding then
		bag[state.holding] = (bag[state.holding] or 0) + 1
	end
	for _, pet in state.pets do
		table.insert(animals, pet:GetAttribute("Animal") :: number)
	end
	for _, egg in state.eggs do
		table.insert(eggLevels, egg.level)
	end
	return {
		cash = state.cash + state.offlineCash,
		spawnLevel = state.spawnLevel,
		plotLevel = state.plotLevel,
		speedLevel = state.speedLevel,
		topLevel = state.topLevel,
		rebirths = state.rebirths,
		found = state.found,
		pity = state.pity,
		animals = animals,
		bag = bag,
		eggLevels = eggLevels,
		luckyHatches = state.luckyHatches,
		boostEnds = state.boostEnds,
		hasStarter = state.hasStarter,
		foreverStep = state.foreverStep,
		dailyCount = state.dailyCount,
		dailyAt = state.dailyAt,
		isTutorialDone = state.isTutorialDone,
		seenAt = state.awaySince or os.time(),
		isAutoOff = state.player:GetAttribute("AutoOff") == true,
		purchases = state.purchases,
	}
end

-- Yields. Returns whether it is safely saved.
local function saveNow(state: State): boolean
	local result = DataService.save(state.player.UserId, Save.encode(progressOf(state)), false)
	if result == "Lost" then
		state.player:Kick("Your eggs were opened in another server. Join again!")
	end
	return result == "Saved"
end

-- What the animals made since they last played. Yields until their passes are known, since those count.
local function giveOffline(state: State)
	local player = state.player
	while not player:GetAttribute("PassesChecked") do
		if player.Parent == nil then
			return
		end
		task.wait(0.1)
	end
	local since = state.awaySince
	if states[player] ~= state or since == nil then
		return
	end
	state.awaySince = nil
	local away = math.min(os.time() - since, Config.OFFLINE_HOURS * 3600)
	if since == 0 or away < Config.OFFLINE_LEAST then
		return
	end
	local perSecond = 0
	for _, pet in state.pets do
		perSecond += Config.ANIMALS[pet:GetAttribute("Animal") :: number].income
	end
	local cash = math.floor(perSecond * Config.cashTimes(state.rebirths) * ShopCatalog.passCash(player) * away * Config.OFFLINE_SHARE)
	if cash > 0 then
		state.offlineCash = cash
		remotes.Notice:FireClient(player, "Offline", cash, away)
	end
end

remotes.ClaimOffline.OnServerEvent:Connect(function(player)
	local state = states[player]
	if state and state.offlineCash > 0 then
		state.cash += state.offlineCash
		Analytics.earned(player, Enum.AnalyticsEconomyTransactionType.TimedReward, "Offline", state.offlineCash)
		state.offlineCash = 0
		publish(state)
	end
end)

local function begin(player: Player, pen: any, progress: Save.Progress)
	local state: State = {
		player = player,
		pen = pen,
		cash = progress.cash,
		spawnLevel = progress.spawnLevel,
		plotLevel = progress.plotLevel,
		speedLevel = progress.speedLevel,
		eggs = {},
		held = nil,
		dropped = nil,
		noGrabUntil = 0,
		pets = {},
		bag = progress.bag,
		holding = nil,
		lastPet = 0,
		hatch = nil,
		nextSpawn = os.clock() + 3,
		combo = 0,
		lastMerge = 0,
		topLevel = progress.topLevel,
		lastBuy = 0,
		rebirths = progress.rebirths,
		times = 0,
		nextAuto = 0,
		luckyHatches = progress.luckyHatches,
		boostEnds = progress.boostEnds,
		hasStarter = progress.hasStarter,
		foreverStep = progress.foreverStep,
		dailyCount = progress.dailyCount,
		dailyAt = progress.dailyAt,
		isTutorialDone = progress.isTutorialDone,
		awaySince = progress.seenAt,
		offlineCash = 0,
		purchases = progress.purchases,
		found = progress.found,
		pity = progress.pity,
		doing = "Loading in",
	}
	states[player] = state
	player:SetAttribute("AutoOff", progress.isAutoOff)
	setRows(pen, Config.ROWS[state.plotLevel])
	if #progress.eggLevels > 0 then
		for _, level in progress.eggLevels do
			newEgg(state, math.max(level, state.spawnLevel), freeSpot(state)) -- none are left without a match
		end
	else
		layFirstEggs(state)
	end
	publish(state) -- works out times, which the animals need
	for _, animal in progress.animals do
		placePet(state, animal)
	end
	local found = publishFound(state)
	publish(state)
	Analytics.join(player, not state.isTutorialDone, { Rebirths = state.rebirths, EggLevels = state.topLevel, Index = found, DailyRewards = state.dailyCount })
	task.spawn(giveOffline, state)
end

local function onPlayer(player: Player)
	if player:GetAttribute("Pen") then
		return
	end
	local pen = freePen()
	if pen == nil then
		return -- more players than pens: they can still walk around and watch
	end
	pen:SetAttribute("Owner", player.UserId)
	pen:SetAttribute("OwnerName", player.DisplayName)
	player:SetAttribute("Pen", pen.Name)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, pen, character)
	end)
	if player.Character then
		task.spawn(onCharacter, player, pen, player.Character)
	end

	local status, saved = DataService.load(player)
	if player.Parent == nil then
		if status == "Loaded" then
			DataService.release(player.UserId)
		end
	elseif status == "Loaded" or status == "Offline" then
		begin(player, pen, Save.decode(saved))
	else
		-- Playing on without it would lose everything they had.
		player:Kick("Your eggs are still being saved. Join again in a minute!")
	end
end

-- For analytics.
local function whatTheyDo(state: State): string
	if state.hatch then
		return "Hatching"
	elseif state.held then
		return "Carrying an egg"
	elseif state.holding then
		return "Holding a pet"
	elseif isAtStall(state) then
		return "At the stall"
	end
	return if spotInPen(state) then "In the pen" else "Outside the pen"
end

-- Yields until they are saved.
local function onLeave(player: Player)
	local state = states[player]
	if state then
		Analytics.leave(player, state.doing, state.rebirths)
	end
	if state and state.hatch then
		finishHatch(state, state.hatch)
	end
	states[player] = nil
	PetTools.forget(player)
	local pen = pens:FindFirstChild(player:GetAttribute("Pen") or "")
	if pen and pen:GetAttribute("Owner") == player.UserId then
		pen:SetAttribute("Owner", nil)
		pen:SetAttribute("OwnerName", nil)
		pen:SetAttribute("OwnerVip", nil)
		pen:SetAttribute("Income", nil)
		setRows(pen, Config.ROWS[1])
	end
	if state == nil then
		return
	end
	local data = Save.encode(progressOf(state))
	for _, egg in state.eggs do
		egg.part:Destroy()
	end
	for _, pet in state.pets do
		pet:Destroy()
	end
	savesLeft += 1
	DataService.save(player.UserId, data, true)
	savesLeft -= 1
end

-- Rewards and purchases -----------------------------------------------------------------------

-- sku is where it came from, for analytics.
local function giveReward(state: State, reward: ShopCatalog.Reward, kind: Enum.AnalyticsEconomyTransactionType, sku: string)
	local cash = ShopCatalog.cashIn(state.player, reward)
	state.cash += cash
	Analytics.earned(state.player, kind, sku, cash)
	state.luckyHatches += reward.lucky or 0
	if reward.boostMinutes then
		state.boostEnds = math.floor(math.max(state.boostEnds, workspace:GetServerTimeNow())) + reward.boostMinutes * 60
	end
	publish(state)
	remotes.Notice:FireClient(state.player, "Reward", reward, cash)
end

remotes.ClaimDaily.OnServerEvent:Connect(function(player)
	local state = states[player]
	local now = os.time()
	if state == nil or now < state.dailyAt + ShopCatalog.DAILY_WAIT then
		return
	end
	local reward = ShopCatalog.DAILY[state.dailyCount % #ShopCatalog.DAILY + 1]
	state.dailyCount += 1
	state.dailyAt = now
	Analytics.milestone(player, "DailyRewards", state.dailyCount)
	giveReward(state, reward, Enum.AnalyticsEconomyTransactionType.TimedReward, "Daily Reward")
end)

remotes.ClaimForever.OnServerEvent:Connect(function(player)
	local state = states[player]
	local link = state and ShopCatalog.linkAt(state.foreverStep)
	if state == nil or link == nil or link.product then
		return
	end
	state.foreverStep += 1
	giveReward(state, link.reward, Enum.AnalyticsEconomyTransactionType.TimedReward, "Forever Pack free")
end)

remotes.TutorialDone.OnServerEvent:Connect(function(player)
	local state = states[player]
	if state then
		state.isTutorialDone = true
		Analytics.tutorialDone(player)
		publish(state)
	end
end)

local function giveProduct(state: State, entry: ShopCatalog.Entry)
	local player = state.player
	if entry.id == "ServerCash" or entry.serverLuck then
		local id = if entry.serverLuck then "ServerLuck" else entry.id
		local now, left = workspace:GetServerTimeNow(), ShopCatalog.serverLeft(id)
		if entry.serverLuck and entry.serverLuck > ShopCatalog.serverLuck() then
			-- A higher tier starts its own time.
			workspace:SetAttribute("ServerLuckTimes", entry.serverLuck)
			workspace:SetAttribute("ServerLuckEnds", now + math.max(left, ShopCatalog.SERVER_SECONDS))
		else
			-- Buying the same again adds to the time that is left.
			workspace:SetAttribute(`{id}Ends`, now + left + ShopCatalog.SERVER_SECONDS)
		end
		remotes.Notice:FireAllClients("Server", `{player.DisplayName} started {entry.name}!`)
		return
	end
	if entry.id == "StarterPack" then
		state.hasStarter = true
	end
	if entry.reward then
		giveReward(state, entry.reward, Enum.AnalyticsEconomyTransactionType.IAP, entry.id)
		return
	end
	-- What is left is the Forever Pack.
	local link = ShopCatalog.linkAt(state.foreverStep)
	if link.product == entry.id then
		state.foreverStep += 1
	else
		link = ShopCatalog.linkAt(ShopCatalog.firstStepOf(entry.id))
	end
	giveReward(state, link.reward, Enum.AnalyticsEconomyTransactionType.IAP, entry.id)
end

-- Never offers something they already have or can't take yet.
local function canBuy(player: Player, entry: ShopCatalog.Entry): boolean
	local state = states[player]
	if state == nil then
		return false
	elseif string.match(entry.id, "^Forever") then
		return ShopCatalog.linkAt(state.foreverStep).product == entry.id
	elseif entry.serverLuck then
		return ShopCatalog.nextServerLuck() == entry
	end
	return entry.id ~= "StarterPack" or not state.hasStarter
end

local function onBought(player: Player, entry: ShopCatalog.Entry, purchaseId: string): boolean
	local deadline = os.clock() + RECEIPT_WAIT
	while states[player] == nil and player.Parent and os.clock() < deadline do
		task.wait(0.2)
	end
	local state = states[player]
	if state == nil then
		return false
	end
	if not table.find(state.purchases, purchaseId) then
		table.insert(state.purchases, purchaseId)
		giveProduct(state, entry)
		Analytics.bought(player, entry.id)
	end
	return saveNow(state)
end

Players.PlayerAdded:Connect(onPlayer)
Players.PlayerRemoving:Connect(onLeave)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end

Analytics.start()
Shop.start({ canBuy = canBuy, give = onBought })
Admin.start(function(player: Player, change: (number) -> number)
	local state = states[player]
	if state then
		state.cash = change(state.cash)
		publish(state)
	end
end)

task.spawn(function()
	while true do
		task.wait(AUTOSAVE_SECONDS)
		for _, state in table.clone(states) do
			task.spawn(function()
				if not saveNow(state) then
					task.wait(AUTOSAVE_RETRY)
					if states[state.player] == state then
						saveNow(state)
					end
				end
			end)
		end
	end
end)

game:BindToClose(function()
	for player in table.clone(states) do
		task.spawn(onLeave, player)
	end
	while savesLeft > 0 do
		task.wait()
	end
end)

-- Loop ----------------------------------------------------------------------------------------

local sinceTick, sinceCash = 0, 0
RunService.Heartbeat:Connect(function(delta)
	sinceTick += delta
	sinceCash += delta
	if sinceTick < TICK then
		return
	end
	sinceTick = 0
	local now = os.clock()
	local isPayday = sinceCash >= 1
	for _, state in states do
		handleTouch(state, now)
		autoMerge(state, now)
		if now >= state.nextSpawn then
			state.nextSpawn = now + Config.spawnSeconds(state.speedLevel, ShopCatalog.has(state.player, "DoubleEggs"))
			if #state.eggs < Config.eggRoom(state.speedLevel) then
				newEgg(state, state.spawnLevel, freeSpot(state))
			end
		end
		if isPayday then
			if state.player.Character then
				state.doing = whatTheyDo(state)
			end
			local income = 0
			for _, pet in state.pets do
				income += incomeOf(pet) * sinceCash
			end
			state.cash += income
			Analytics.earned(state.player, Enum.AnalyticsEconomyTransactionType.Gameplay, "Pets", income)
			publish(state)
		end
	end
	if isPayday then
		sinceCash = 0
	end
end)
