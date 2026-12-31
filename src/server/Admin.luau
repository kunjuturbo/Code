--!strict
-- Chat commands for the people who make the game, and nobody else: /cash 100b adds cash, /setcash 5m sets it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")
local Players = game:GetService("Players")

local Format = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Format)

local ADMINS = { [557912797] = true } -- user ids
local MOST_CASH = 1e33

type SetCash = (Player, change: (number) -> number) -> ()

local Admin = {}

local function addCommand(name: string, run: (Player, number) -> ())
	local command = Instance.new("TextChatCommand")
	command.Name = `Admin_{name}`
	command.PrimaryAlias = `/{name}`
	command.AutocompleteVisible = false
	command.Triggered:Connect(function(source: TextSource, text: string)
		local player = Players:GetPlayerByUserId(source.UserId)
		local amount = Format.parse(string.match(text, "^%S+%s+(%S+)%s*$") or "")
		if player and ADMINS[player.UserId] and amount and amount <= MOST_CASH then
			run(player, amount)
		end
	end)
	command.Parent = TextChatService
end

function Admin.start(setCash: SetCash)
	addCommand("cash", function(player, amount)
		setCash(player, function(cash)
			return math.min(cash + amount, MOST_CASH)
		end)
	end)
	addCommand("setcash", function(player, amount)
		setCash(player, function()
			return amount
		end)
	end)
end

return Admin
