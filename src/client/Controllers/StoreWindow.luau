--!strict
-- Store: what is sold for Robux. The cards are laid out in MainUI and named after the catalog.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Format)
local ShopCatalog = require(ReplicatedStorage.MergeGame.Shared.ShopCatalog)
local ForeverWindow = require(script.Parent.ForeverWindow)
local OddsWindow = require(script.Parent.OddsWindow)
local Prices = require(script.Parent.Prices)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Window = require(script.Parent.Window)

type Card = { entry: ShopCatalog.Entry, frame: any }

local ROWS = { "Passes", "LuckPasses", "LuckyHatches", "Cash" }

local player = Players.LocalPlayer
local remotes = ReplicatedStorage.MergeGame.Remotes
local frame = Screen.gui.Windows.Store
local list = frame.ScrollingFrame
local cards: { Card } = {}
local ON, NEXT, LATER = "#5dff50", "#ffffff", "#9aa6b8" -- tiers of Server Luck

local function isAnyOffered(): boolean
	for _, card in cards do
		if ShopCatalog.isOffered(player, card.entry) then
			return true
		end
	end
	return false
end

local function cashText(entry: ShopCatalog.Entry): string
	return `+${Format.short(ShopCatalog.cashIn(player, entry.reward :: ShopCatalog.Reward))}`
end

-- One card for all of Server Luck: the tier that is on, the one for sale and what comes after.
local function drawServerLuck()
	local card, entry = list.ServerLuck, ShopCatalog.nextServerLuck()
	local now = ShopCatalog.serverLuck()
	card.Visible = ShopCatalog.isOffered(player, entry)
	for _, title in { card.Main.TitleUp, card.Main.TitleDown } do
		title.Text = entry.name
	end
	card.Main.Desc.Text = `x{entry.serverLuck} luck for everyone in this server!`
	card.Main.Buy.Title.Text = Prices.text(entry)
	card.Main.Title.Text = if entry.serverLuck == now then "+15 min" else "15 min"
	local tiers = {}
	for _, tier in ShopCatalog.serverLuckTiers() do
		local color = if tier.serverLuck :: number <= now then ON elseif tier == entry then NEXT else LATER
		table.insert(tiers, `<font color="{color}">x{tier.serverLuck}</font>`)
	end
	card.Main.Tiers.Text = table.concat(tiers, "  ")
end

local function refresh()
	for _, card in cards do
		local entry, main = card.entry, card.frame.Main
		local isOwned = ShopCatalog.has(player, entry.id)
		card.frame.Visible = ShopCatalog.isOffered(player, entry) and not (isOwned and entry.id == "StarterPack")
		main.Buy.Title.Text = if not isOwned then Prices.text(entry) elseif entry.id ~= "AutoMerge" then "Owned" elseif player:GetAttribute("AutoOff") then "Off" else "On"
		if string.match(entry.id, "^Cash%d") then
			main.Amount.Text = cashText(entry)
		elseif entry.id == "StarterPack" then
			main.Items.Cash.Amount.Text = cashText(entry)
		end
	end
	drawServerLuck()
	for _, name in ROWS do
		local row = list[name]
		row.Visible = false
		for _, card in row:GetChildren() do
			row.Visible = row.Visible or (card:IsA("GuiObject") and card.Visible)
		end
	end
	list.Forever.Visible = ShopCatalog.isOffered(player, ShopCatalog.get("Forever1") :: ShopCatalog.Entry)
	frame.Top.Main.Odds.Visible = ShopCatalog.SELLS_LUCK and player:GetAttribute("CanBuyRandom") == true
end

for _, entry in ShopCatalog.ENTRIES do
	local card = list:FindFirstChild(entry.id, true)
	if card then
		table.insert(cards, { entry = entry, frame = card })
		card.Main.Buy.Activated:Connect(function()
			Sfx.play("Click", 0.5)
			if not ShopCatalog.has(player, entry.id) then
				remotes.RequestPurchase:FireServer(entry.id)
			elseif entry.id == "AutoMerge" then
				remotes.ToggleAuto:FireServer()
			end
		end)
	end
end

list.ServerLuck.Main.Buy.Activated:Connect(function()
	Sfx.play("Click", 0.5)
	remotes.RequestPurchase:FireServer(ShopCatalog.nextServerLuck().id)
end)

local window
window = Window.new(frame, function()
	refresh()
	task.spawn(function()
		-- It goes back to the first tier when its time runs out.
		local shown = ShopCatalog.serverLuck()
		while window.isOpen() do
			task.wait(0.25)
			if ShopCatalog.serverLuck() ~= shown then
				shown = ShopCatalog.serverLuck()
				drawServerLuck()
			end
		end
	end)
end)

list.Forever.Main.Buy.Activated:Connect(ForeverWindow.open)
frame.Top.Main.Odds.Activated:Connect(OddsWindow.open)

-- Income changes the cash packs, passes change the buttons.
player.AttributeChanged:Connect(function(attribute)
	if window.isOpen() and (attribute == "Income" or attribute == "AutoOff" or attribute == "CanBuyRandom" or string.match(attribute, "^Has")) then
		refresh()
	end
end)

return { window = window, isAnyOffered = isAnyOffered }
