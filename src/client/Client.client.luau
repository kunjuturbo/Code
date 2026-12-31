--!strict
-- Starts the client: draws eggs and animals, plays what the server reports, shows the first hints.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TextChatService = game:GetService("TextChatService")

local MergeGame = ReplicatedStorage:WaitForChild("MergeGame")
local Controllers = script.Parent:WaitForChild("Controllers")
local Config = require(MergeGame.Shared.Config)
local Format = require(MergeGame.Shared.Format)
local ShopCatalog = require(MergeGame.Shared.ShopCatalog)
local Actions = require(Controllers.Actions)
local Conveyor = require(Controllers.Conveyor)
local EggView = require(Controllers.EggView)
local Fx = require(Controllers.Fx)
local HatchShow = require(Controllers.HatchShow)
local Hud = require(Controllers.Hud)
local Kit = require(Controllers.Kit)
local Menus = require(Controllers.Menus)
local Motion = require(Controllers.Motion)
local OfflineWindow = require(Controllers.OfflineWindow)
local PetPlacing = require(Controllers.PetPlacing)
local PetView = require(Controllers.PetView)
local PetsPanel = require(Controllers.PetsPanel)
local Rewards = require(Controllers.Rewards)
local SellWindow = require(Controllers.SellWindow)
local Sfx = require(Controllers.Sfx)
local Tutorial = require(Controllers.Tutorial)
local Window = require(Controllers.Window)

local GOLD = Color3.fromRGB(255, 205, 40)
local WHITE = Color3.new(1, 1, 1)

local player = Players.LocalPlayer
local remotes = MergeGame.Remotes

-- Name signs over the gates.
local function addSign(pen: any)
	local origin = pen:WaitForChild("Origin")
	local sign = Instance.new("BillboardGui")
	sign.Name = pen.Name
	sign.Size = UDim2.fromScale(22, 6)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 9.5, 0)
	sign.LightInfluence = 0
	sign.ResetOnSpawn = false
	sign.MaxDistance = 260
	sign.Adornee = origin
	local name = Kit.words(WHITE, { Size = UDim2.fromScale(1, 0.6), Parent = sign })
	local income = Kit.words(Kit.CASH, { Position = UDim2.fromScale(0, 0.6), Size = UDim2.fromScale(1, 0.4), Parent = sign })
	local function refresh()
		local owner = pen:GetAttribute("OwnerName")
		name.Text = if owner then `{owner}'s Pen` else ""
		Kit.paint(name, if pen:GetAttribute("OwnerVip") then GOLD else WHITE)
		income.Text = if owner then `${Format.short(pen:GetAttribute("Income") or 0)}/s` else ""
	end
	pen:GetAttributeChangedSignal("OwnerVip"):Connect(refresh)
	pen:GetAttributeChangedSignal("OwnerName"):Connect(refresh)
	pen:GetAttributeChangedSignal("Income"):Connect(refresh)
	refresh()
	sign.Parent = player:WaitForChild("PlayerGui")
	-- Your own sign steps out of the way while you are inside looking past it.
	task.spawn(function()
		while true do
			local offset = workspace.CurrentCamera.CFrame.Position - origin.Position
			sign.Enabled = pen.Name ~= player:GetAttribute("Pen") or offset.Magnitude > 42
			task.wait(0.2)
		end
	end)
end

local function onMerge(who: Player, position: Vector3, level: number, combo: number, isBest: boolean, steps: number, isAuto: boolean)
	if HatchShow.isPlaying() then
		return
	end
	local egg = Config.EGGS[level]
	Fx.burst(position, egg.color, 16, 30, 2.2)
	if who ~= player then
		return
	end
	Tutorial.onMerge()
	if isAuto then
		-- These never stop, so they stay small.
		Fx.worldText(position + Vector3.new(0, 5, 0), `Level {level}`, egg.color, 2)
		Sfx.play("Pop", 0.3)
		return
	end
	Fx.shockwave(position - Vector3.new(0, 2.4, 0), egg.color, 9, 0.4)
	Fx.debris(position, { egg.color, Color3.new(1, 1, 1) }, 7, 32, 1.1, Enum.Material.Plastic)
	Fx.worldText(position + Vector3.new(0, 5, 0), if combo >= 2 then `x{combo}!` else `Level {level}`, egg.color, 2.6)
	Fx.shake(0.25 + math.min(combo, 6) * 0.08)
	Fx.zoomPunch(2 + math.min(combo, 6))
	-- Each pop in a chain is higher than the last.
	local pitch = 0.9 + math.min(combo - 1, 10) * 0.11
	Sfx.play("Pop", 0.8, pitch)
	Sfx.play("Ding", 0.35, pitch)
	if Window.isAnyOpen() then
		return -- big words would cover the menu
	end
	if steps > 1 then
		local isJackpot = steps >= 5
		Hud.shout(`+{steps} LEVELS!`, GOLD, 1.3, if isJackpot then "JACKPOT MERGE!" else "LUCKY MERGE!")
		Fx.flash(GOLD, if isJackpot then 0.9 else 0.4, 0.4)
		Fx.confetti(if isJackpot then 70 else 24)
		Fx.shake(if isJackpot then 1.6 else 0.7)
		Sfx.play("SuperChime", if isJackpot then 0.8 else 0.5)
	elseif isBest and level >= 3 then
		Hud.shout(egg.name, egg.color, 1.2, `NEW! LEVEL {level}`)
		Sfx.play("LevelUp", 0.45)
		Fx.confetti(16)
	end
end

remotes.Effect.OnClientEvent:Connect(function(kind: string, ...)
	if kind == "Merge" then
		onMerge(...)
	elseif kind == "Grab" then
		Sfx.play("Pop", 0.35, 0.7)
	elseif kind == "Hatch" then
		Window.closeAll()
		HatchShow.play(...)
		Tutorial.onHatch(select(2, ...))
		remotes.HatchDone:FireServer()
	elseif kind == "Rebirth" then
		Window.closeAll()
		local count = ...
		Hud.shout("REBIRTH!", Color3.fromRGB(95, 205, 255), 2.2, `x{Format.short(Config.cashTimes(count) * ShopCatalog.cashTimes(player))} Cash  x{Config.luckTimes(count)} Luck`)
		Fx.flash(Color3.fromRGB(150, 220, 255), 1, 0.8)
		Fx.confetti(60)
		Fx.shake(1.6)
		Sfx.play("SuperSlam", 0.6)
		Sfx.play("SuperChime", 0.7)
		Sfx.play("Cheer", 0.5)
	elseif kind == "Bought" then
		Tutorial.onBought()
		Sfx.play("Purchase", 0.5)
		Sfx.play("LevelUp", 0.4)
		Hud.punchCash()
		local character = player.Character
		if character then
			Fx.celebrate(character:GetPivot().Position - Vector3.new(0, 2.8, 0), Kit.CASH, 1.5)
		end
	end
end)

remotes.Notice.OnClientEvent:Connect(function(kind: string, what: any, amount: number)
	if kind == "Sold" then
		Hud.popup(`Sold {Config.ANIMALS[what].name} +${Format.short(amount)}`, Kit.CASH)
		Hud.punchCash()
		Sfx.play("Kaching", 0.5)
	elseif kind == "SoldAll" then
		Hud.popup(`Sold {what} {if what == 1 then "pet" else "pets"} +${Format.short(amount)}`, Kit.CASH)
		Hud.punchCash()
		Sfx.play("Purchase", 0.6)
	elseif kind == "Offline" then
		task.wait(1) -- the screen has only just come up
		OfflineWindow.show(what, amount)
	elseif kind == "Bagged" then
		Hud.popup(`{Config.ANIMALS[what].name} went to your backpack!`, Color3.new(1, 1, 1))
	elseif kind == "New" then
		local info = Config.ANIMALS[what]
		Hud.popup(`New animal! {amount}/{#Config.ANIMALS}`, Config.RARITIES[info.rarity].color)
		Sfx.play("SuperChime", 0.5)
	elseif kind == "Server" then
		Hud.popup(what, GOLD)
		Sfx.play("SuperChime", 0.6)
	elseif kind == "Reward" then
		Hud.popup(table.concat(Rewards.lines(what, amount), "   "), GOLD)
		Hud.punchCash()
		Fx.confetti(40)
		Sfx.play("Purchase", 0.6)
		Sfx.play("SuperChime", 0.5)
	elseif kind == "Purchased" then
		Hud.popup(`{what} unlocked! Thank you!`, GOLD)
		Fx.confetti(60)
		Sfx.play("Purchase", 0.6)
		Sfx.play("Cheer", 0.5)
	end
end)

-- The VIP tag in chat.
TextChatService.OnIncomingMessage = function(message: TextChatMessage)
	local source = message.TextSource
	local sender = source and Players:GetPlayerByUserId(source.UserId)
	if sender == nil or not ShopCatalog.has(sender, "VIP") then
		return nil
	end
	local look = Instance.new("TextChatMessageProperties")
	look.PrefixText = `<font color="#ffcd28">[VIP]</font> {message.PrefixText}`
	return look
end

Motion.start()
EggView.start()
Actions.start()
PetView.start()
PetPlacing.start()
task.spawn(Conveyor.start)
task.spawn(Menus.start)
task.spawn(PetsPanel.start)
task.spawn(SellWindow.start)
task.spawn(Tutorial.start)
-- Pens can still be on their way when this runs.
local pens = workspace:WaitForChild("Map"):WaitForChild("Pens")
pens.ChildAdded:Connect(addSign)
for _, pen in pens:GetChildren() do
	task.spawn(addSign, pen)
end
local music = MergeGame.Assets.Sounds:FindFirstChild("Music")
if music then
	local playing = music:Clone()
	playing.Looped = true
	playing.Parent = SoundService
	playing:Play()
end
ContentProvider:PreloadAsync({ MergeGame.Assets.Eggs, MergeGame.Assets.Animals })
