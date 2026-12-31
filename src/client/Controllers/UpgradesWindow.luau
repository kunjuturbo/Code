--!strict
-- Upgrades: one row each, with what the next level gives and its price.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Format = require(ReplicatedStorage.MergeGame.Shared.Format)
local ShopCatalog = require(ReplicatedStorage.MergeGame.Shared.ShopCatalog)
local Hud = require(script.Parent.Hud)
local Kit = require(script.Parent.Kit)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Track = require(script.Parent.Track)
local Window = require(script.Parent.Window)

type Kind = {
	what: string, -- what the server and the row are called
	attribute: string,
	last: number,
	cost: (number) -> number?,
	about: string, -- what it does, in front of what the level gives
	value: (number) -> string,
	advice: string, -- the tutorial says this
}

local player = Players.LocalPlayer

local KINDS: { Kind } = {
	{
		what = "Eggs", attribute = "SpawnLevel", last = Config.MAX_SPAWN_LEVEL, cost = Config.spawnCost,
		about = "New eggs are Level", value = tostring :: any,
		advice = "Buy Egg Level for better eggs!",
	},
	{
		what = "Speed", attribute = "SpeedLevel", last = Config.MAX_SPEED, cost = Config.speedCost,
		about = "New egg every", advice = "Buy Spawn Rate for faster eggs!",
		value = function(level)
			return string.format("%.2fs", Config.spawnSeconds(level, ShopCatalog.has(player, "DoubleEggs")))
		end,
	},
	{
		what = "Plot", attribute = "PlotLevel", last = Config.MAX_PLOT, cost = Config.plotCost,
		about = "Pets in your pen", advice = "Buy Pen Size to fit more pets!",
		value = function(level)
			return `{Config.petRoom(level, ShopCatalog.has(player, "MoreRoom"))}`
		end,
	},
}

local frame = Screen.gui.Windows.Upgrades

local function levelOf(kind: Kind): number
	return player:GetAttribute(kind.attribute) or 1
end

local function canBuy(kind: Kind): boolean
	local cost = kind.cost(levelOf(kind))
	return cost ~= nil and (player:GetAttribute("Cash") or 0) >= cost
end

local function refresh()
	for _, kind in KINDS do
		local row = frame.Rows[kind.what]
		local level = levelOf(kind)
		local cost = kind.cost(level)
		row.Level.Text = `{level}/{kind.last}`
		row.Price.Text = if cost then `${Format.short(cost)}` else "MAX"
		row.Next.Text = `{kind.about} {if cost then `{kind.value(level)} > ` else ""}{kind.value(if cost then level + 1 else level)}`
		row.Plus.Locked.Visible = not canBuy(kind)
	end
end

local window = Window.new(frame, refresh)

for _, kind in KINDS do
	frame.Rows[kind.what].Plus.Activated:Connect(function()
		if canBuy(kind) then
			ReplicatedStorage.MergeGame.Remotes.BuyUpgrade:FireServer(kind.what)
		else
			Sfx.play("Click", 0.5)
			if kind.cost(levelOf(kind)) then
				Hud.popup("Not enough cash!", Kit.RED)
				Track.blocked("Not enough cash")
			end
		end
	end)
end

for _, attribute in { "Cash", "SpawnLevel", "SpeedLevel", "PlotLevel" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if window.isOpen() then
			refresh()
		end
	end)
end

-- The button of the upgrade they have least of and can pay for, and why to buy it.
local function advise(): (GuiObject?, string?)
	local best: Kind? = nil
	for _, kind in KINDS do
		if canBuy(kind) and (best == nil or levelOf(kind) < levelOf(best)) then
			best = kind
		end
	end
	if best then
		return frame.Rows[best.what].Plus, best.advice
	end
	return nil, nil
end

return {
	window = window,
	advise = advise,
	isReady = function(): boolean
		for _, kind in KINDS do
			if canBuy(kind) then
				return true
			end
		end
		return false
	end,
}
