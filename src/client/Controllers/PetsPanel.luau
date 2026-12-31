--!strict
-- The Pets button on the right and the panel it slides in: the animals that are earning in the pen. It isn't
-- a window, so the game goes on beside it. Everything else they own is in Roblox's backpack.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Format = require(ReplicatedStorage.MergeGame.Shared.Format)
local ShopCatalog = require(ReplicatedStorage.MergeGame.Shared.ShopCatalog)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Kit = require(script.Parent.Kit)
local PetView = require(script.Parent.PetView)
local Picture = require(script.Parent.Picture)
local Rewards = require(script.Parent.Rewards)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Spare = require(script.Parent.Spare)
local Track = require(script.Parent.Track)
local Window = require(script.Parent.Window)

local OPEN_SECONDS, CLOSE_SECONDS = 0.35, 0.18
local HIDDEN = UDim2.fromScale(0.45, 0) -- how far to the right they wait, as a share of the screen
local CHECK_EVERY = 0.2

local PetsPanel = {}

local player = Players.LocalPlayer
local remotes = ReplicatedStorage.MergeGame.Remotes
local side = Screen.gui.PetsSide
local buttonStrip, panelStrip = side.ButtonStrip, side.PanelStrip
local button = buttonStrip.Holder.Pets
local panel = panelStrip.Panel
local main = panel.Main
local buttonHome, panelHome = buttonStrip.Position, panelStrip.Position
local rows: { [Instance]: any } = {} -- by the record of the animal
local isOpen = false
local isDirty = false
local token = 0

local function placed(): { [Instance]: number }
	local animals = {}
	for _, record in workspace.Live.Pets:GetChildren() do
		if record:GetAttribute("Owner") == player.UserId then
			animals[record] = record:GetAttribute("Animal") :: number
		end
	end
	return animals
end

local function room(): (number, number)
	return player:GetAttribute("Pets") or 0, player:GetAttribute("PetRoom") or 0
end

local function newRow(record: Instance, animal: number): any
	local info = Config.ANIMALS[animal]
	local color = Config.RARITIES[info.rarity].color
	local row = main.Row:Clone()
	row.Name = info.name
	row.LayoutOrder = -animal -- best first
	row.AnimalName.Text = info.name
	row.AnimalName.TextColor3 = color
	row.Glow.Sunburst.ImageColor3 = color
	row.UIStroke.Color = color:Lerp(Color3.new(), 0.35)
	local rig = PetView.build(animal, 5)
	Picture.new(rig.model, rig.mesh, row.Picture)
	Rewards.drawButton(row.Unequip, "Unequip", "Red")
	row.Unequip.Activated:Connect(function()
		Sfx.play("Click", 0.5)
		remotes.Pet:FireServer("Remove", record)
	end)
	row.Visible = true
	row.Parent = main.List
	return row
end

-- The button in the header: more places in the pen for cash.
local function drawMore()
	local level = player:GetAttribute("PlotLevel") or 1
	local cost = Config.plotCost(level)
	local more = main.Top.Main.More
	more.Visible = cost ~= nil
	if cost then
		local hasMore = ShopCatalog.has(player, "MoreRoom")
		local extra = Config.petRoom(level + 1, hasMore) - Config.petRoom(level, hasMore)
		local canBuy = (player:GetAttribute("Cash") or 0) >= cost
		Rewards.drawButton(more, `+{extra} Equip [${Format.short(cost)}]`, if canBuy then "Green" else "Grey")
	end
end

local function drawRows()
	local count, most = room()
	local times = player:GetAttribute("CashTimes") or 1
	for _, title in { main.Top.Main.TitleUp, main.Top.Main.TitleDown } do
		title.Text = `{count}/{most} Active`
	end
	local animals = placed()
	for record, animal in animals do
		rows[record] = rows[record] or newRow(record, animal)
		rows[record].Income.Text = `(${Format.short(Config.ANIMALS[animal].income * times)}/s)`
	end
	for record, row in rows do
		if animals[record] == nil then
			row:Destroy()
			rows[record] = nil
		end
	end
	main.Empty.Visible = next(animals) == nil
end

-- One change on the server sets several attributes, so they are drawn together.
local function redraw()
	if isDirty or not isOpen then
		return
	end
	isDirty = true
	task.defer(function()
		isDirty = false
		if isOpen then
			drawRows()
			drawMore()
		end
	end)
end

function PetsPanel.close()
	if not isOpen then
		return
	end
	isOpen = false
	token += 1
	local id = token
	Fx.tween(panelStrip, CLOSE_SECONDS, { Position = panelHome + HIDDEN }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Fx.tween(buttonStrip, OPEN_SECONDS, { Position = buttonHome }, Enum.EasingStyle.Quint)
	Screen.gui.Boosts.Lines.Visible = true
	task.delay(CLOSE_SECONDS, function()
		if token == id then
			panelStrip.Visible = false
		end
	end)
end

function PetsPanel.open()
	if isOpen then
		return
	end
	Window.closeAll()
	Track.window("Pets")
	isOpen = true
	token += 1
	drawRows()
	drawMore()
	panelStrip.Position = panelHome + HIDDEN
	panelStrip.Visible = true
	Fx.tween(panelStrip, OPEN_SECONDS, { Position = panelHome }, Enum.EasingStyle.Quint)
	Fx.tween(buttonStrip, CLOSE_SECONDS, { Position = buttonHome + HIDDEN }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	Screen.gui.Boosts.Lines.Visible = false -- they are under the button, where the panel is now
end

-- Something outside the pen would earn more inside it.
local function isReady(): boolean
	local best = 0
	for animal in Spare.counts() do
		best = math.max(best, animal)
	end
	local count, most = room()
	if best == 0 or count < most then
		return best > 0
	end
	for _, animal in placed() do
		if animal < best then
			return true
		end
	end
	return false
end

function PetsPanel.start()
	Rewards.drawButton(panel.Best, "Equip Best", "Green")
	button.Activated:Connect(function()
		Sfx.play("Click", 0.5)
		PetsPanel.open()
	end)
	panel.Close.Activated:Connect(function()
		Sfx.play("Click", 0.5)
		PetsPanel.close()
	end)
	panel.Best.Activated:Connect(function()
		Sfx.play("Click", 0.5)
		remotes.Pet:FireServer("Best")
	end)
	main.Top.Main.More.Activated:Connect(function()
		local cost = Config.plotCost(player:GetAttribute("PlotLevel") or 1)
		if cost and (player:GetAttribute("Cash") or 0) >= cost then
			remotes.BuyUpgrade:FireServer("Plot")
		elseif cost then
			Sfx.play("Click", 0.5)
			Hud.popup("Not enough cash!", Kit.RED)
			Track.blocked("Not enough cash")
		end
	end)
	Window.onOpened(PetsPanel.close)

	for _, attribute in { "Pets", "PetRoom", "PlotLevel", "CashTimes" } do
		player:GetAttributeChangedSignal(attribute):Connect(redraw)
	end
	local records = workspace:WaitForChild("Live"):WaitForChild("Pets")
	records.ChildAdded:Connect(redraw)
	records.ChildRemoved:Connect(redraw)
	player:GetAttributeChangedSignal("Cash"):Connect(function()
		if isOpen then
			drawMore()
		end
	end)
	while true do
		button.Info.Visible = isReady()
		task.wait(CHECK_EVERY)
	end
end

return PetsPanel
