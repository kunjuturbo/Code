--!strict
-- Puts the animals that aren't in the pen into Roblox's own backpack, one Tool for each kind. The tools
-- only show what MergeServer says they have; equipping one is a request to hold that animal.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MergeGame = ReplicatedStorage:WaitForChild("MergeGame")
local Config = require(MergeGame.Shared.Config)

type Shelf = { tools: { [number]: Tool }, holding: number? }

local PetTools = {}

local shelves: { [Player]: Shelf } = {}

local function newTool(animal: number): Tool
	local tool = Instance.new("Tool")
	tool.RequiresHandle = false
	tool.CanBeDropped = false
	tool.ManualActivationOnly = true
	tool.ToolTip = Config.RARITIES[Config.ANIMALS[animal].rarity].name
	tool:SetAttribute("Animal", animal)
	return tool
end

-- The animal of the tool in their hands.
function PetTools.equipped(player: Player): number?
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	return if tool then tool:GetAttribute("Animal") :: number? else nil
end

-- Matches the backpack to what they have. bag doesn't count the one they hold. What is equipped only
-- changes along with holding, so a tool they equipped a moment ago isn't taken away; isForced skips that.
function PetTools.sync(player: Player, bag: { [number]: number }, holding: number?, isForced: boolean?)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if backpack == nil or humanoid == nil or humanoid.Health <= 0 then
		return
	end
	local shelf: Shelf = shelves[player] or { tools = {}, holding = nil }
	shelves[player] = shelf

	local counts = table.clone(bag)
	if holding then
		counts[holding] = (counts[holding] or 0) + 1
	end
	for animal, tool in shelf.tools do
		if counts[animal] == nil or tool.Parent == nil then
			tool:Destroy()
			shelf.tools[animal] = nil
		end
	end
	local missing = {}
	for animal in counts do
		if shelf.tools[animal] == nil then
			table.insert(missing, animal)
		end
	end
	table.sort(missing, function(a, b)
		return a > b
	end)
	local mustEquip = isForced or shelf.holding ~= holding or table.find(missing, holding) ~= nil
	for _, animal in missing do
		shelf.tools[animal] = newTool(animal)
	end
	for animal, tool in shelf.tools do
		local name = Config.ANIMALS[animal].name
		tool.Name = if counts[animal] > 1 then `{name} x{counts[animal]}` else name
	end
	-- Best first, since the backpack fills its slots in the order they arrive.
	for _, animal in missing do
		shelf.tools[animal].Parent = backpack
	end

	shelf.holding = holding
	if mustEquip and PetTools.equipped(player) ~= holding then
		if holding then
			humanoid:EquipTool(shelf.tools[holding])
		else
			humanoid:UnequipTools()
		end
	end
end

-- Calls back whenever a tool enters or leaves the hands of this character.
function PetTools.watch(character: Model, onChanged: () -> ())
	local function check(child: Instance)
		if child:IsA("Tool") then
			onChanged()
		end
	end
	character.ChildAdded:Connect(check)
	character.ChildRemoved:Connect(check)
end

function PetTools.forget(player: Player)
	shelves[player] = nil
end

return PetTools
