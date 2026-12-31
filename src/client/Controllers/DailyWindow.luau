--!strict
-- Daily Rewards: a week of cards, one to take a day.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopCatalog = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.ShopCatalog)
local Rewards = require(script.Parent.Rewards)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Window = require(script.Parent.Window)

local DAYS = #ShopCatalog.DAILY

local player = Players.LocalPlayer
local frame = Screen.gui.Windows.Daily
local list = frame.ScrollingFrame
local cards: { any } = {}
local isCounting = false

local function count(): number
	return player:GetAttribute("DailyCount") or 0
end

local function secondsLeft(): number
	return math.max((player:GetAttribute("DailyAt") or 0) + ShopCatalog.DAILY_WAIT - workspace:GetServerTimeNow(), 0)
end

local function isReady(): boolean
	return player:GetAttribute("DailyAt") ~= nil and secondsLeft() <= 0
end

-- How many were taken before the week on screen. A finished week stays until the next one opens.
local function weekStart(): number
	return (if isReady() then count() else math.max(count() - 1, 0)) // DAYS * DAYS
end

local function refresh()
	local taken, left = count() - weekStart(), math.ceil(secondsLeft())
	for day, card in cards do
		Rewards.drawCard(card, `Day {day}`, ShopCatalog.DAILY[day])
		if day <= taken then
			Rewards.drawButton(card.Claim, "Claimed", "Grey")
		elseif day > taken + 1 then
			Rewards.drawButton(card.Claim, "Locked", "Red")
		elseif left <= 0 then
			Rewards.drawButton(card.Claim, "Claim", "Green")
		else
			Rewards.drawButton(card.Claim, string.format("%d:%02d:%02d", left // 3600, left // 60 % 60, left % 60), "Red")
		end
	end
end

for day = 1, DAYS do
	local card = Rewards.newCard(frame.Card, day, list)
	cards[day] = card
	card.Claim.Activated:Connect(function()
		Sfx.play("Click", 0.5)
		if isReady() and day == count() - weekStart() + 1 then
			ReplicatedStorage.MergeGame.Remotes.ClaimDaily:FireServer()
		end
	end)
end

local window
window = Window.new(frame, function()
	refresh()
	local today = math.clamp(count() - weekStart() + 1, 1, DAYS)
	task.defer(function()
		list.CanvasPosition = Vector2.new(math.max(today - 2, 0) / DAYS * list.AbsoluteCanvasSize.X, 0)
	end)
	if isCounting then
		return -- closed and opened again within one tick
	end
	isCounting = true
	task.spawn(function()
		while window.isOpen() do
			refresh()
			task.wait(0.5)
		end
		isCounting = false
	end)
end)

return { window = window, isReady = isReady }
