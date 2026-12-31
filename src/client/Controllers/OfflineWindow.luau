--!strict
-- Welcome Back: what the animals made while they were away. Every way of closing it claims the cash.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Format = require(ReplicatedStorage.MergeGame.Shared.Format)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Kit = require(script.Parent.Kit)
local Rewards = require(script.Parent.Rewards)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Window = require(script.Parent.Window)

local COUNT_SECONDS = 1.2

local OfflineWindow = {}

local frame = Screen.gui.Windows.Offline
local cash, seconds = 0, 0

local function draw()
	local isFull = seconds >= Config.OFFLINE_HOURS * 3600
	local time = if isFull then `the full {Config.OFFLINE_HOURS}h` else Rewards.duration(math.max(seconds // 60, 1))
	frame.Desc.Text = `Your pets worked for {time} while you were away and made:`
	-- The number rolls up to what they get.
	task.spawn(function()
		local started = os.clock()
		repeat
			local progress = math.min((os.clock() - started) / COUNT_SECONDS, 1)
			frame.Price.Text = `+${Format.short(math.floor(cash * (1 - (1 - progress) ^ 3)))}`
			task.wait()
		until progress >= 1
	end)
end

local window = Window.new(frame, draw)
local close = window.close
function window.close()
	if window.isOpen() then
		ReplicatedStorage.MergeGame.Remotes.ClaimOffline:FireServer()
		Hud.popup(`+${Format.short(cash)}`, Kit.CASH)
		Hud.punchCash()
		Fx.confetti(50)
		Sfx.play("Kaching", 0.6)
		Sfx.play("SuperChime", 0.5)
	end
	close()
end

Rewards.drawButton(frame.Claim, "Claim", "Green")
frame.Claim.Activated:Connect(function()
	window.close()
end)

function OfflineWindow.show(earned: number, away: number)
	cash, seconds = earned, away
	window.open()
end

return OfflineWindow
