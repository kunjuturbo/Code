--!strict
-- The stall in the middle of the map. Walking up to it opens its window, where the animals that aren't in
-- the pen are sold.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Format = require(ReplicatedStorage.MergeGame.Shared.Format)
local HatchShow = require(script.Parent.HatchShow)
local Kit = require(script.Parent.Kit)
local PetView = require(script.Parent.PetView)
local Picture = require(script.Parent.Picture)
local Rewards = require(script.Parent.Rewards)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Spare = require(script.Parent.Spare)
local Window = require(script.Parent.Window)

local CHECK_EVERY = 0.15
local SURE_SECONDS = 3
local SIGN_HEIGHT = 13 -- over the middle of the stall

local SellWindow = {}

local player = Players.LocalPlayer
local remote = ReplicatedStorage.MergeGame.Remotes.Pet
local frame = Screen.gui.Windows.Sell
local cards: { [number]: any } = {}
local isSure = false
local asked = 0 -- so an older question running out doesn't end a newer one

local function priceOf(animal: number): number
	return Config.sellPrice(animal, player:GetAttribute("CashTimes") or 1)
end

local function newCard(animal: number): any
	local info = Config.ANIMALS[animal]
	local color = Config.RARITIES[info.rarity].color
	local card = frame.Card:Clone()
	card.Name = info.name
	card.LayoutOrder = animal -- worst first, those are the ones to sell
	card.AnimalName.Text = info.name
	card.Glow.Sunburst.ImageColor3 = color
	card.UIStroke.Color = color:Lerp(Color3.new(), 0.35)
	local rig = PetView.build(animal, 5)
	Picture.new(rig.model, rig.mesh, card.Picture)
	Rewards.drawButton(card.Sell, "Sell", "Green")
	card.Sell.Activated:Connect(function()
		Sfx.play("Click", 0.5)
		remote:FireServer("Sell", animal)
	end)
	card.Visible = true
	card.Parent = frame.Holder.ScrollingFrame
	return card
end

local function refresh()
	local counts = Spare.counts()
	local total = 0
	for animal, count in counts do
		cards[animal] = cards[animal] or newCard(animal)
		cards[animal].Count.Text = if count > 1 then `x{count}` else ""
		cards[animal].Price.Text = `+${Format.short(priceOf(animal))}`
		total += priceOf(animal) * count
	end
	for animal, card in cards do
		if counts[animal] == nil then
			card:Destroy()
			cards[animal] = nil
		end
	end
	local isEmpty = next(counts) == nil
	frame.Empty.Visible = isEmpty
	frame.All.Visible = not isEmpty
	Rewards.drawButton(frame.All, if isSure then "Sure?" else `Sell All +${Format.short(total)}`, if isSure then "Red" else "Green")
end

local window = Window.new(frame, function()
	isSure = false
	refresh()
end)

frame.All.Activated:Connect(function()
	Sfx.play("Click", 0.5)
	asked += 1
	if isSure then
		isSure = false
		remote:FireServer("SellAll")
	else
		-- It takes everything, so it takes a second press.
		isSure = true
		local id = asked
		task.delay(SURE_SECONDS, function()
			if asked == id then
				isSure = false
				refresh()
			end
		end)
	end
	refresh()
end)

for _, attribute in { "Bag", "Holding", "CashTimes" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if window.isOpen() then
			refresh()
		end
	end)
end

local function addSign(middle: Vector3)
	local spot = Kit.make("Part", { Name = "SellSign", Size = Vector3.one, Transparency = 1, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Position = middle + Vector3.new(0, SIGN_HEIGHT, 0), Parent = workspace })
	local gui = Kit.make("BillboardGui", { Size = UDim2.fromScale(22, 4), LightInfluence = 0, MaxDistance = 260, Parent = spot })
	Kit.words(Kit.CASH, { Size = UDim2.fromScale(1, 1), Text = "Sell Pets", Parent = gui })
end

function SellWindow.start()
	local stall = workspace:WaitForChild("Map"):WaitForChild("SellStall") :: Model
	local middle = stall:GetBoundingBox().Position
	addSign(middle)
	local wasNear = false
	while true do
		local character = player.Character
		local isNear = character ~= nil and Config.isAtStall(character:GetPivot().Position, middle, 0)
		-- Only on the way in, so closing it while standing there keeps it closed.
		if isNear and not wasNear and not HatchShow.isPlaying() then
			window.open()
		elseif not isNear and window.isOpen() then
			window.close()
		end
		wasNear = isNear
		task.wait(CHECK_EVERY)
	end
end

return SellWindow
