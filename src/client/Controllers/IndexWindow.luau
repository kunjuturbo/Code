--!strict
-- Every animal in the game with the real chance of hatching it from the best egg they have made, the most
-- common first.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Format = require(ReplicatedStorage.MergeGame.Shared.Format)
local PetView = require(script.Parent.PetView)
local Picture = require(script.Parent.Picture)
local Screen = require(script.Parent.Screen)
local Window = require(script.Parent.Window)

type Card = { frame: any, picture: ViewportFrame }

local WHITE = Color3.new(1, 1, 1)
local CARDS_PER_FRAME = 4

local player = Players.LocalPlayer
local frame = Screen.gui.Windows.Index
local cards: { Card } = {}

local function newCard(index: number): Card
	local animal = Config.ANIMALS[index]
	local color = Config.RARITIES[animal.rarity].color
	local card = frame.Card:Clone()
	card.Name = animal.name
	card.Glow.Sunburst.ImageColor3 = color
	card.Glow.Sunburst.ImageTransparency = 0.5
	card.UIStroke.Color = color:Lerp(Color3.new(), 0.35)
	card.Visible = true
	local rig = PetView.build(index, 5)
	local picture = Picture.new(rig.model, rig.mesh, card.Picture)
	card.Parent = frame.Holder.ScrollingFrame
	return { frame = card, picture = picture }
end

local function foundSet(): ({ [string]: boolean }, number)
	local set, count = {}, 0
	for id in string.gmatch(player:GetAttribute("Found") or "", "%d+") do
		set[id] = true
		count += 1
	end
	return set, count
end

local function refresh()
	local found, count = foundSet()
	local level = player:GetAttribute("TopLevel") or 1
	local times = player:GetAttribute("LuckTimes") or 1
	local order = {}
	frame.Top.Main.Count.Text = `{count}/{#Config.ANIMALS}`
	for index, card in cards do
		local isFound = found[tostring(index)] == true
		card.picture.ImageColor3 = if isFound then WHITE else Color3.new()
		card.frame.AnimalName.Text = if isFound then Config.ANIMALS[index].name else "???"
		local odds = 1 / Config.chanceOf(index, level, times)
		card.frame.Chance.Text = `1 in {if odds < 1000 then Format.odds(if odds < 10 then math.floor(odds * 10 + 0.5) / 10 else odds) else Format.short(odds)}`
		order[index] = { index = index, odds = odds }
	end
	table.sort(order, function(a, b)
		if a.odds == b.odds then
			return a.index < b.index
		end
		return a.odds < b.odds
	end)
	for place, entry in order do
		cards[entry.index].frame.LayoutOrder = place
	end
end

local window = Window.new(frame, function()
	refresh()
	-- The pictures are made the first time it opens, a few per frame.
	task.spawn(function()
		while #cards < #Config.ANIMALS do
			for _ = 1, CARDS_PER_FRAME do
				if #cards < #Config.ANIMALS then
					table.insert(cards, newCard(#cards + 1))
				end
			end
			refresh()
			task.wait()
		end
	end)
end)

for _, attribute in { "Found", "TopLevel", "LuckTimes" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if window.isOpen() then
			refresh()
		end
	end)
end

return window
