--!strict
-- What things cost. Prices can differ per player, so the real ones come from Roblox.

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShopCatalog = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.ShopCatalog)

local ROBUX = utf8.char(0xE002)

local Prices = {}

local prices: { [string]: number } = {}

local function load(entry: ShopCatalog.Entry)
	local isFine, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(entry.assetId, if entry.kind == "Pass" then Enum.InfoType.GamePass else Enum.InfoType.Product)
	end)
	if isFine and info.PriceInRobux then
		prices[entry.id] = info.PriceInRobux
	end
end
for _, entry in ShopCatalog.ENTRIES do
	if entry.assetId ~= 0 then
		task.spawn(load, entry)
	end
end

function Prices.text(entry: ShopCatalog.Entry): string
	return `{ROBUX}{prices[entry.id] or entry.robux}`
end

return Prices
