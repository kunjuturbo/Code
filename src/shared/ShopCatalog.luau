--!strict
-- Everything sold for Robux, and the free rewards that give the same things.
-- assetId is the id of the game pass or product on Roblox. While it is 0 the item is hidden in the
-- real game, and free to try in Studio.

local RunService = game:GetService("RunService")

export type Reward = {
	seconds: number?, -- cash worth this many seconds of what their animals make...
	minimum: number?, -- ...but never less than this
	lucky: number?, -- hatches with extra luck
	boostMinutes: number?, -- of double cash for them alone
}
export type Entry = {
	id: string,
	kind: "Pass" | "Product",
	name: string,
	robux: number,
	assetId: number,
	isLuck: boolean?, -- changes what hatches, see SELLS_LUCK
	serverLuck: number?, -- how many times more luck this tier gives the whole server
	isRandom: boolean?, -- luck, or cash that buys better eggs: not offered where paying for chances isn't allowed
	reward: Reward?,
}

local ShopCatalog = {}

-- Roblox only allows paid luck when its odds are shown before buying, so this switches the luck items
-- and the Odds button of the store on and off together.
ShopCatalog.SELLS_LUCK = true

local PASS, PRODUCT = "Pass", "Product"
ShopCatalog.ENTRIES = {
	{ id = "VIP", kind = PASS, name = "VIP", robux = 199, assetId = 2134977847 },
	{ id = "DoubleCash", kind = PASS, name = "x2 Cash", robux = 149, assetId = 2134890138 },
	{ id = "SuperLuck", kind = PASS, name = "Super Luck", robux = 199, assetId = 2135548495, isRandom = true, isLuck = true },
	{ id = "MegaLuck", kind = PASS, name = "MEGA Luck", robux = 349, assetId = 2135033606, isRandom = true, isLuck = true },
	{ id = "DoubleEggs", kind = PASS, name = "x2 Eggs", robux = 99, assetId = 2135103573 },
	{ id = "AutoMerge", kind = PASS, name = "Auto Merge", robux = 129, assetId = 2135125342 },
	{ id = "MoreRoom", kind = PASS, name = "+5 Animals", robux = 49, assetId = 2135486771 },

	{ id = "StarterPack", kind = PRODUCT, name = "Starter Pack", robux = 19, assetId = 3756025540, isRandom = true, reward = { seconds = 7200, minimum = 25_000, boostMinutes = 60 } },
	{ id = "ServerLuck2", kind = PRODUCT, name = "x2 Server Luck", robux = 15, assetId = 3756030173, isRandom = true, isLuck = true, serverLuck = 2 },
	{ id = "ServerLuck4", kind = PRODUCT, name = "x4 Server Luck", robux = 29, assetId = 3756030180, isRandom = true, isLuck = true, serverLuck = 4 },
	{ id = "ServerLuck8", kind = PRODUCT, name = "x8 Server Luck", robux = 49, assetId = 3756030196, isRandom = true, isLuck = true, serverLuck = 8 },
	{ id = "ServerLuck16", kind = PRODUCT, name = "x16 Server Luck", robux = 79, assetId = 3756030208, isRandom = true, isLuck = true, serverLuck = 16 },
	{ id = "ServerLuck32", kind = PRODUCT, name = "x32 Server Luck", robux = 129, assetId = 3756030219, isRandom = true, isLuck = true, serverLuck = 32 },
	{ id = "ServerCash", kind = PRODUCT, name = "x2 Server Cash", robux = 25, assetId = 3756025550 },
	{ id = "Lucky3", kind = PRODUCT, name = "3 Lucky Hatches", robux = 9, assetId = 3756030227, isRandom = true, isLuck = true, reward = { lucky = 3 } },
	{ id = "Lucky10", kind = PRODUCT, name = "10 Lucky Hatches", robux = 25, assetId = 3756030235, isRandom = true, isLuck = true, reward = { lucky = 10 } },
	{ id = "Lucky35", kind = PRODUCT, name = "35 Lucky Hatches", robux = 59, assetId = 3756030241, isRandom = true, isLuck = true, reward = { lucky = 35 } },
	{ id = "Cash1", kind = PRODUCT, name = "Small Pack", robux = 5, assetId = 3756025209, isRandom = true, reward = { seconds = 2400, minimum = 2_000 } },
	{ id = "Cash2", kind = PRODUCT, name = "Medium Pack", robux = 15, assetId = 3756025554, isRandom = true, reward = { seconds = 7200, minimum = 7_500 } },
	{ id = "Cash3", kind = PRODUCT, name = "Big Pack", robux = 39, assetId = 3756025576, isRandom = true, reward = { seconds = 21_600, minimum = 25_000 } },
	{ id = "Forever1", kind = PRODUCT, name = "Forever Pack", robux = 9, assetId = 3756025581, isRandom = true },
	{ id = "Forever2", kind = PRODUCT, name = "Forever Pack", robux = 19, assetId = 3756025586, isRandom = true },
	{ id = "Forever3", kind = PRODUCT, name = "Forever Pack", robux = 39, assetId = 3756025593, isRandom = true },
} :: { Entry }

-- One reward of the Forever Pack. A link without a product is free.
export type Link = { product: string?, reward: Reward }
local FOREVER_PRODUCTS = { "Forever1", "Forever2", "Forever3" } -- the last one is every price after that
local FREE_AFTER_PAID = 3
local PAID_HOURS, PAID_MINIMUM, FREE_MINIMUM = { 1, 2, 6 }, 5_000, 50 -- cash an hour, and a minute
local PAID_BOOSTS = { 15, 30, 120 }
local MOST_GROWTH = 100 -- rewards stop getting bigger after this many paid ones

-- One a day. Missing a day costs nothing.
ShopCatalog.DAILY = {
	{ seconds = 600, minimum = 1_000 },
	{ lucky = 3 },
	{ seconds = 1800, minimum = 5_000 },
	{ boostMinutes = 30 },
	{ lucky = 5 },
	{ seconds = 7200, minimum = 25_000 },
	{ lucky = 10 },
} :: { Reward }
ShopCatalog.DAILY_WAIT = 20 * 3600

ShopCatalog.SERVER_SECONDS = 15 * 60
ShopCatalog.SUPER_TIMES, ShopCatalog.MEGA_TIMES = 5, 20
ShopCatalog.LUCKY_TIMES = 5 -- of a Lucky Hatch
local VIP_TIMES, CASH_TIMES = 1.5, 2

function ShopCatalog.get(id: string): Entry?
	for _, entry in ShopCatalog.ENTRIES do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

function ShopCatalog.isOffered(player: Player, entry: Entry): boolean
	if entry.isLuck and not ShopCatalog.SELLS_LUCK then
		return false
	end
	return (entry.assetId ~= 0 or RunService:IsStudio()) and (not entry.isRandom or player:GetAttribute("CanBuyRandom") == true)
end

-- The server sets this once they own it.
function ShopCatalog.has(player: Player, id: string): boolean
	return player:GetAttribute(`Has{id}`) == true
end

-- Seconds left of something the whole server gets.
function ShopCatalog.serverLeft(id: string): number
	return math.max((workspace:GetAttribute(`{id}Ends`) or 0) - workspace:GetServerTimeNow(), 0)
end

-- How many times more luck the whole server has right now.
function ShopCatalog.serverLuck(): number
	return if ShopCatalog.serverLeft("ServerLuck") > 0 then workspace:GetAttribute("ServerLuckTimes") or 1 else 1
end

-- Server Luck, lowest tier first.
function ShopCatalog.serverLuckTiers(): { Entry }
	local tiers = {}
	for _, entry in ShopCatalog.ENTRIES do
		if entry.serverLuck then
			table.insert(tiers, entry)
		end
	end
	return tiers
end

-- The one after what the server has now. The last one can be bought again for more time.
function ShopCatalog.nextServerLuck(): Entry
	local tiers = ShopCatalog.serverLuckTiers()
	for _, entry in tiers do
		if entry.serverLuck :: number > ShopCatalog.serverLuck() then
			return entry
		end
	end
	return tiers[#tiers]
end

-- Seconds left of their own double cash.
function ShopCatalog.boostLeft(player: Player): number
	return math.max((player:GetAttribute("BoostEnds") or 0) - workspace:GetServerTimeNow(), 0)
end

-- How many times more cash their passes make them earn.
function ShopCatalog.passCash(player: Player): number
	return (if ShopCatalog.has(player, "VIP") then VIP_TIMES else 1) * (if ShopCatalog.has(player, "DoubleCash") then CASH_TIMES else 1)
end

-- The same with everything that runs out.
function ShopCatalog.cashTimes(player: Player): number
	return ShopCatalog.passCash(player)
		* (if ShopCatalog.boostLeft(player) > 0 then CASH_TIMES else 1)
		* (if ShopCatalog.serverLeft("ServerCash") > 0 then CASH_TIMES else 1)
end

-- The better luck pass counts, not both.
function ShopCatalog.passLuck(player: Player): number
	return if ShopCatalog.has(player, "MegaLuck") then ShopCatalog.MEGA_TIMES elseif ShopCatalog.has(player, "SuperLuck") then ShopCatalog.SUPER_TIMES else 1
end

-- How many times more luck the next hatch has from everything here.
function ShopCatalog.luckTimes(player: Player): number
	return ShopCatalog.passLuck(player)
		* (if (player:GetAttribute("LuckyHatches") or 0) > 0 then ShopCatalog.LUCKY_TIMES else 1)
		* ShopCatalog.serverLuck()
end

-- What a reward's cash comes to right now. The screens show it and the server gives it.
function ShopCatalog.cashIn(player: Player, reward: Reward): number
	return math.floor(math.max((reward.seconds or 0) * (player:GetAttribute("Income") or 0), reward.minimum or 0))
end

-- The Forever Pack makes itself up as it goes: a paid reward, some free ones, then the next paid one, always a
-- bit bigger. A step is the same for everyone, so the card shows exactly what it gives before it is bought.
function ShopCatalog.linkAt(step: number): Link
	if step <= 1 then
		return { reward = { seconds = 600, minimum = 500 } }
	end
	local group = (step - 2) // (FREE_AFTER_PAID + 1) + 1
	local place = (step - 2) % (FREE_AFTER_PAID + 1)
	local size = math.min(group, MOST_GROWTH)
	local rng = Random.new(group)
	if place == 0 then
		local hours = PAID_HOURS[group] or PAID_HOURS[#PAID_HOURS] + (size - #PAID_HOURS) * 2 + rng:NextInteger(0, 1)
		local reward: Reward = { seconds = hours * 3600, minimum = hours * PAID_MINIMUM }
		if PAID_BOOSTS[group] or group % 2 == 1 or not ShopCatalog.SELLS_LUCK then
			reward.boostMinutes = PAID_BOOSTS[group] or math.min(120 + size * 5, 240)
		else
			reward.lucky = 5 + size
		end
		return { product = FOREVER_PRODUCTS[math.min(group, #FOREVER_PRODUCTS)], reward = reward }
	end

	-- One of each kind, in a new order every time.
	local kinds = { "Cash", "Boost", if ShopCatalog.SELLS_LUCK then "Lucky" else "Cash" }
	rng:Shuffle(kinds)
	local kind = kinds[place]
	if kind == "Cash" then
		local minutes = 10 * (1 + size + rng:NextInteger(0, 2))
		return { reward = { seconds = minutes * 60, minimum = minutes * FREE_MINIMUM } }
	elseif kind == "Boost" then
		return { reward = { boostMinutes = math.min(5 * (1 + size + rng:NextInteger(0, 1)), 60) } }
	end
	return { reward = { lucky = math.min(1 + size // 2 + rng:NextInteger(0, 1), 15) } }
end

-- For a purchase that comes in when they are somewhere else in the pack.
function ShopCatalog.firstStepOf(product: string): number
	return 2 + ((table.find(FOREVER_PRODUCTS, product) or 1) - 1) * (FREE_AFTER_PAID + 1)
end

return ShopCatalog
