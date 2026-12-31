--!strict
-- The Forever Pack: a row of rewards that never ends. Taking one unlocks the next and slides it away, and
-- more are made while they scroll.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopCatalog = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.ShopCatalog)
local Prices = require(script.Parent.Prices)
local Rewards = require(script.Parent.Rewards)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Window = require(script.Parent.Window)

local AT_ONCE = 8 -- cards made at a time

local player = Players.LocalPlayer
local remotes = ReplicatedStorage.MergeGame.Remotes
local frame = Screen.gui.Windows.Forever
local list = frame.ScrollingFrame
local cards: { any } = {}

local function stepNow(): number
	return player:GetAttribute("ForeverStep") or 1
end

local function draw(index: number)
	local card, step = cards[index], stepNow() + index - 1
	local link = ShopCatalog.linkAt(step)
	local entry = if link.product then ShopCatalog.get(link.product) else nil
	Rewards.drawCard(card, if index == 1 then "Next up!" else `#{step}`, link.reward)
	Rewards.drawButton(card.Claim, if entry then Prices.text(entry) else "Free!", if index == 1 then "Green" else "Grey")
end

local function refresh()
	for index in cards do
		draw(index)
	end
end

local function take(index: number)
	Sfx.play("Click", 0.5)
	if index > 1 then
		return
	end
	local link = ShopCatalog.linkAt(stepNow())
	if link.product then
		remotes.RequestPurchase:FireServer(link.product)
	else
		remotes.ClaimForever:FireServer()
	end
end

local function addCards()
	for _ = 1, AT_ONCE do
		local index = #cards + 1
		local card = Rewards.newCard(frame.Card, index, list)
		cards[index] = card
		card.Claim.Activated:Connect(function()
			take(index)
		end)
		draw(index)
	end
end
addCards()

local window = Window.new(frame, function()
	for index = #cards, AT_ONCE + 1, -1 do
		cards[index]:Destroy()
		cards[index] = nil
	end
	refresh()
	list.CanvasPosition = Vector2.zero
end)

list:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
	-- One more screen of cards is always ready to the right.
	if window.isOpen() and list.CanvasPosition.X + list.AbsoluteWindowSize.X * 2 > list.AbsoluteCanvasSize.X then
		addCards()
	end
end)

for _, attribute in { "ForeverStep", "Income" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if window.isOpen() then
			refresh()
		end
	end)
end

return window
