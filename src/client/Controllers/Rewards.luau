--!strict
-- How rewards look: their words, their picture, and the cards of the Daily and Forever windows.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Format = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Format)
local ShopCatalog = require(ReplicatedStorage.MergeGame.Shared.ShopCatalog)

export type Look = "Green" | "Grey" | "Red"

local CASH_ICON = "rbxassetid://133251769670987"
local LUCKY_ICON = "rbxassetid://125842536874165"
local BOOST_ICON = "rbxassetid://92454569204730"
local LINE_HEIGHT = 0.13

local LOOKS = {
	Green = { base = "0e8800", edge = "084600", ink = "052700", top = "d4ff00", bottom = "57ff4e", inTop = "91ff00", inBottom = "1dda00" },
	Grey = { base = "4a5a6b", edge = "1e242b", ink = "252c35", top = "ffffff", bottom = "89a5c6", inTop = "b4c6da", inBottom = "7890ac" },
	Red = { base = "9c0505", edge = "5f0a0a", ink = "410101", top = "ff7d7d", bottom = "ff1e1e", inTop = "ff1e1e", inBottom = "cc0a0a" },
}

local Rewards = {}

local player = Players.LocalPlayer

-- 40 min, 3h or 3h 15m.
function Rewards.duration(minutes: number): string
	if minutes < 60 then
		return `{minutes} min`
	end
	return if minutes % 60 == 0 then `{minutes // 60}h` else `{minutes // 60}h {minutes % 60}m`
end

-- cash is what it came to, once it has been given.
function Rewards.lines(reward: ShopCatalog.Reward, cash: number?): { string }
	local lines = {}
	if reward.seconds then
		table.insert(lines, `+${Format.short(cash or ShopCatalog.cashIn(player, reward))}`)
	end
	if reward.lucky then
		table.insert(lines, `+{reward.lucky} Lucky Hatches`)
	end
	if reward.boostMinutes then
		table.insert(lines, `x2 Cash for {Rewards.duration(reward.boostMinutes)}`)
	end
	return lines
end

function Rewards.newCard(template: any, order: number, parent: Instance): any
	local card = template:Clone()
	card.LayoutOrder = order
	card.Visible = true
	card.Parent = parent
	return card
end

function Rewards.drawCard(card: any, title: string, reward: ShopCatalog.Reward)
	local lines = Rewards.lines(reward)
	card.Title.Text = title
	-- Spaces that don't break, or a long line wraps into the picture.
	card.Amount.Text = (string.gsub(table.concat(lines, "\n"), " ", utf8.char(0xA0)))
	card.Amount.Size = UDim2.fromScale(card.Amount.Size.X.Scale, LINE_HEIGHT * #lines)
	card.Icon.Image = if reward.seconds then CASH_ICON elseif reward.lucky then LUCKY_ICON else BOOST_ICON
end

function Rewards.drawButton(button: any, text: string, look: Look)
	local colors = LOOKS[look]
	button.BackgroundColor3 = Color3.fromHex(colors.base)
	button.UIStroke.Color = Color3.fromHex(colors.edge)
	button.Color.UIGradient.Color = ColorSequence.new(Color3.fromHex(colors.top), Color3.fromHex(colors.bottom))
	button.Color.Layout.UIGradient.Color = ColorSequence.new(Color3.fromHex(colors.inTop), Color3.fromHex(colors.inBottom))
	button.Title.Text = text
	button.Title.UIStroke.Color = Color3.fromHex(colors.ink)
end

return Rewards
