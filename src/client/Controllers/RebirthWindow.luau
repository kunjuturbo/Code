--!strict
-- Rebirth: how close the next one is, what it gives, and the button.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Format = require(ReplicatedStorage.MergeGame.Shared.Format)
local ShopCatalog = require(ReplicatedStorage.MergeGame.Shared.ShopCatalog)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Kit = require(script.Parent.Kit)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Track = require(script.Parent.Track)
local Window = require(script.Parent.Window)

local SURE_SECONDS = 3

local player = Players.LocalPlayer
local frame = Screen.gui.Windows.Rebirth
local isSure = false
local asked = 0 -- so an older question running out doesn't end a newer one

local function rebirths(): number
	return player:GetAttribute("Rebirths") or 0
end

local function isReady(): boolean
	local cost = Config.rebirthCost(rebirths())
	return cost ~= nil and (player:GetAttribute("Cash") or 0) >= cost
end

local function refresh()
	local done = rebirths()
	local cost = Config.rebirthCost(done)
	local cash = player:GetAttribute("Cash") or 0
	frame.Top.Main.Count.Text = `{done}/{Config.MAX_REBIRTHS}`

	local share = if cost then math.min(cash / cost, 1) else 1
	Fx.tween(frame.Progress.CanvasGroup.Bar, 0.4, { Size = UDim2.fromScale(share, 1) })
	frame.Progress.Title.Text = if cost then `${Format.short(math.min(cash, cost))}/${Format.short(cost)}` else "You did them all!"

	local after = math.min(done + 1, Config.MAX_REBIRTHS)
	-- With their passes counted, like the number next to their cash.
	frame.Rewards.Cash.Text = `x{Format.short(Config.cashTimes(after) * ShopCatalog.cashTimes(player))} Cash`
	frame.Rewards.Luck.Text = `x{Config.luckTimes(after)} Luck`
	frame.Rewards.Start.Text = `Start Level {Config.startLevel(after)}`

	frame.Rebirth.Title.Text = if cost == nil then "MAX" elseif isSure then "Sure?" else "Rebirth"
	frame.Rebirth.Locked.Visible = cost ~= nil and not isReady()
end

local window = Window.new(frame, function()
	isSure = false
	refresh()
end)

frame.Rebirth.Activated:Connect(function()
	if not isReady() then
		Sfx.play("Click", 0.5)
		if Config.rebirthCost(rebirths()) then
			Hud.popup("Not enough cash!", Kit.RED)
			Track.blocked("Not enough cash")
		end
	elseif isSure then
		isSure = false
		ReplicatedStorage.MergeGame.Remotes.Rebirth:FireServer()
	else
		-- It wipes the run, so it takes a second press.
		Sfx.play("Click", 0.5)
		isSure = true
		asked += 1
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

for _, attribute in { "Cash", "Rebirths", "CashTimes" } do
	player:GetAttributeChangedSignal(attribute):Connect(function()
		if window.isOpen() then
			refresh()
		end
	end)
end

return { window = window, isReady = isReady }
