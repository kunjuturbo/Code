--!strict
-- The real chance of every animal, now and with each thing that adds luck. Roblox asks for this to be
-- shown before any of them is bought.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local ShopCatalog = require(ReplicatedStorage.MergeGame.Shared.ShopCatalog)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Window = require(script.Parent.Window)

type Choice = { name: string, times: () -> number }

local ROWS_PER_FRAME = 15
local DIGITS = 5 -- shown after the zeros of a tiny chance

local player = Players.LocalPlayer
local frame = Screen.gui.Windows.Odds
local rows: { any } = {}
local chosen = 1

local function luckNow(): number
	return player:GetAttribute("LuckTimes") or 1
end

local function withPass(times: number): number
	local owned = ShopCatalog.passLuck(player)
	return luckNow() / owned * math.max(owned, times)
end

local CHOICES: { Choice } = {
	{ name = "Right now", times = luckNow },
	{ name = "With Super Luck", times = function() return withPass(ShopCatalog.SUPER_TIMES) end },
	{ name = "With MEGA Luck", times = function() return withPass(ShopCatalog.MEGA_TIMES) end },
	{ name = "With a Lucky Hatch", times = function() return luckNow() * (if (player:GetAttribute("LuckyHatches") or 0) > 0 then 1 else ShopCatalog.LUCKY_TIMES) end },
}
for _, entry in ShopCatalog.serverLuckTiers() do
	table.insert(CHOICES, { name = `With {entry.name}`, times = function()
		local now = ShopCatalog.serverLuck()
		return luckNow() / now * math.max(now, entry.serverLuck :: number)
	end })
end

local function percentText(chance: number): string
	local percent = chance * 100
	if percent <= 0 then
		return "0%"
	end
	local decimals = math.max(DIGITS - 1 - math.floor(math.log10(percent)), 0)
	return string.format(`%.{decimals}f%%`, percent)
end

local function refresh()
	local level = player:GetAttribute("TopLevel") or 1
	local choice = CHOICES[chosen]
	local times = choice.times()
	frame.Picker.Choice.Text = `{choice.name}: x{math.floor(times * 100 + 0.5) / 100} luck`
	local pity = Config.PITY
	frame.Note.Text = `Chances for a Level {level} Egg, your best one. Higher levels are luckier. After {pity.duds} low hatches in a row the next can't be low. `
		.. `A x{pity.bigTimes} win comes within {pity.big + 1} hatches and a x{pity.jackpotTimes} win within {pity.jackpot + 1}. After {pity.second} without a x{pity.bigTimes} win, each egg rolls twice and keeps the best. `
		.. `Chances are rounded, so they may not add up to exactly 100%.`
	for index, row in rows do
		row.Chance.Text = percentText(Config.chanceOf(index, level, times))
	end
end

local window = Window.new(frame, function()
	refresh()
	task.spawn(function()
		while #rows < #Config.ANIMALS do
			for _ = 1, ROWS_PER_FRAME do
				local index = #rows + 1
				local animal = Config.ANIMALS[index]
				if animal then
					local row = frame.Row:Clone()
					row.LayoutOrder = index
					row.AnimalName.Text = animal.name
					row.AnimalName.TextColor3 = Config.RARITIES[animal.rarity].color
					row.Visible = true
					row.Parent = frame.Holder.ScrollingFrame
					rows[index] = row
				end
			end
			refresh()
			task.wait()
		end
	end)
end)

for name, step in { Back = -1, Forward = 1 } do
	frame.Picker[name].Activated:Connect(function()
		Sfx.play("Click", 0.5)
		chosen = (chosen - 1 + step) % #CHOICES + 1
		refresh()
	end)
end

for _, attribute in { "LuckTimes", "TopLevel" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if window.isOpen() then
			refresh()
		end
	end)
end

return window
