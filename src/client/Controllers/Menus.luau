--!strict
-- The Store, Upgrades, Index, Rebirth and Daily buttons, the switch of Auto Merge, and the + next to the cash. A button shows a "!"
-- when there is something to do behind it.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopCatalog = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.ShopCatalog)
local DailyWindow = require(script.Parent.DailyWindow)
local Hud = require(script.Parent.Hud)
local IndexWindow = require(script.Parent.IndexWindow)
local RebirthWindow = require(script.Parent.RebirthWindow)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local StoreWindow = require(script.Parent.StoreWindow)
local UpgradesWindow = require(script.Parent.UpgradesWindow)

local CHECK_EVERY = 0.2
local ON, OFF = Color3.fromRGB(93, 255, 80), Color3.fromRGB(255, 95, 95)

local player = Players.LocalPlayer

local Menus = {}

-- Without the Store the others move up, so the grid never has a hole.
local function newGrid(menu: any): () -> ()
	local buttons = { menu.Store, menu.Upgrades, menu.Index, menu.Rebirth, menu.Daily, menu.Auto }
	local spots = {}
	for index, button in buttons do
		spots[index] = button.Position
	end
	return function()
		local spot = 0
		for _, button in buttons do
			if button.Visible then
				spot += 1
				button.Position = spots[spot]
			end
		end
	end
end

-- Only for owners of the pass.
local function drawAuto(button: any)
	local isOn = not player:GetAttribute("AutoOff")
	for _, title in { button.TitleUp, button.TitleDown } do
		title.Text = if isOn then "Auto: On" else "Auto: Off"
	end
	button.TitleUp.TextColor3 = if isOn then ON else OFF
end

function Menus.start()
	local menu = Screen.gui.Menu
	menu.Auto.Activated:Connect(function()
		Sfx.play("Click", 0.5)
		ReplicatedStorage.MergeGame.Remotes.ToggleAuto:FireServer()
	end)
	player:GetAttributeChangedSignal("AutoOff"):Connect(function()
		drawAuto(menu.Auto)
		if menu.Auto.Visible then
			local isOn = not player:GetAttribute("AutoOff")
			Hud.popup(`Auto Merge {if isOn then "ON" else "OFF"}`, if isOn then ON else OFF)
		end
	end)
	drawAuto(menu.Auto)
	menu.Daily.Activated:Connect(DailyWindow.window.toggle)
	menu.Store.Activated:Connect(StoreWindow.window.toggle)
	Screen.gui.Money.Plus.Activated:Connect(StoreWindow.window.toggle)
	menu.Upgrades.Activated:Connect(UpgradesWindow.window.toggle)
	menu.Index.Activated:Connect(IndexWindow.toggle)
	menu.Rebirth.Activated:Connect(RebirthWindow.window.toggle)

	local checks = { [menu.Upgrades] = UpgradesWindow.isReady, [menu.Rebirth] = RebirthWindow.isReady, [menu.Daily] = DailyWindow.isReady }
	local arrange = newGrid(menu)
	while true do
		local isStoreOpen = StoreWindow.isAnyOffered()
		if menu.Store.Visible ~= isStoreOpen then
			menu.Store.Visible = isStoreOpen
			arrange()
		end
		Screen.gui.Money.Plus.Visible = isStoreOpen
		local hasAuto = ShopCatalog.has(player, "AutoMerge")
		if menu.Auto.Visible ~= hasAuto then
			menu.Auto.Visible = hasAuto
			arrange()
		end
		for button: any, isReady in checks do
			button.Info.Visible = isReady()
		end
		task.wait(CHECK_EVERY)
	end
end

return Menus
