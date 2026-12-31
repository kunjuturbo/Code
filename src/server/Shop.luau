--!strict
-- Handles everything sold for Robux. The client only asks; Roblox's own prompt takes the payment. Only
-- an ownership check gives a pass and only a receipt from Roblox gives a product. MergeServer decides
-- what a product does, and says when it is saved.

local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MergeGame = ReplicatedStorage:WaitForChild("MergeGame")
local ShopCatalog = require(MergeGame.Shared.ShopCatalog)
local Analytics = require(script.Parent.Analytics)

local REQUEST_GAP = 0.5
local JOIN_TRIES, JOIN_GAP = 4, 3
local BOUGHT_TRIES, BOUGHT_GAP = 10, 3 -- Roblox can take a moment to report a pass that was just bought

export type Handlers = {
	canBuy: (Player, ShopCatalog.Entry) -> boolean,
	-- Gives a product once per purchaseId, and returns whether it is safely saved. Yields.
	give: (Player, ShopCatalog.Entry, purchaseId: string) -> boolean,
}

local Shop = {}

local handlers: Handlers
local remotes = MergeGame.Remotes
local lastRequest: { [Player]: number } = {}

local function givePass(player: Player, entry: ShopCatalog.Entry)
	player:SetAttribute(`Has{entry.id}`, true)
	Analytics.bought(player, entry.id)
	remotes.Notice:FireClient(player, "Purchased", entry.name)
end

-- Some countries don't allow paying for chances. Until Roblox answers, treat it as not allowed.
local function checkPolicy(player: Player)
	for try = 1, JOIN_TRIES do
		local isFine, policy = pcall(function()
			return PolicyService:GetPolicyInfoForPlayerAsync(player)
		end)
		if isFine then
			player:SetAttribute("CanBuyRandom", policy.ArePaidRandomItemsRestricted == false)
			return
		end
		task.wait(try * JOIN_GAP)
	end
end

-- Yields. Nil when Roblox didn't answer.
local function ownsPass(player: Player, entry: ShopCatalog.Entry): boolean?
	local isFine, isOwner = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(player.UserId, entry.assetId)
	end)
	return if isFine then isOwner else nil
end

local function onPlayer(player: Player)
	task.spawn(checkPolicy, player)
	local left = 0
	for _, entry in ShopCatalog.ENTRIES do
		if entry.kind == "Pass" and entry.assetId ~= 0 then
			left += 1
			task.spawn(function()
				for _ = 1, JOIN_TRIES do
					local isOwner = ownsPass(player, entry)
					if isOwner then
						player:SetAttribute(`Has{entry.id}`, true)
					end
					if isOwner ~= nil or player.Parent == nil then
						break
					end
					task.wait(JOIN_GAP)
				end
				left -= 1
			end)
		end
	end
	while left > 0 do
		task.wait(0.1)
	end
	player:SetAttribute("PassesChecked", true) -- offline cash waits for this
end

local function onPassPrompted(player: Player, assetId: number, wasBought: boolean)
	if not wasBought then
		return
	end
	for _, entry in ShopCatalog.ENTRIES do
		if entry.kind == "Pass" and entry.assetId == assetId then
			for _ = 1, BOUGHT_TRIES do
				if player.Parent == nil or ShopCatalog.has(player, entry.id) then
					return
				end
				if ownsPass(player, entry) then
					givePass(player, entry)
					return
				end
				task.wait(BOUGHT_GAP)
			end
		end
	end
end

local function onReceipt(receipt: { [string]: any }): Enum.ProductPurchaseDecision
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	for _, entry in ShopCatalog.ENTRIES do
		if player and entry.kind == "Product" and entry.assetId == receipt.ProductId then
			-- Roblox only takes the Robux for good once what they bought is saved.
			return if handlers.give(player, entry, receipt.PurchaseId) then Enum.ProductPurchaseDecision.PurchaseGranted else Enum.ProductPurchaseDecision.NotProcessedYet
		end
	end
	return Enum.ProductPurchaseDecision.NotProcessedYet
end

local function onRequest(player: Player, id: unknown)
	local entry = if typeof(id) == "string" then ShopCatalog.get(id) else nil
	if entry == nil or os.clock() - (lastRequest[player] or 0) < REQUEST_GAP then
		return
	end
	if ShopCatalog.has(player, entry.id) or not ShopCatalog.isOffered(player, entry) or not handlers.canBuy(player, entry) then
		return
	end
	lastRequest[player] = os.clock()
	Analytics.wantsToBuy(player, entry.id)
	if entry.assetId == 0 then
		if RunService:IsStudio() then
			if entry.kind == "Pass" then
				givePass(player, entry)
			else
				handlers.give(player, entry, HttpService:GenerateGUID(false))
			end
		end
	elseif entry.kind == "Pass" then
		MarketplaceService:PromptGamePassPurchase(player, entry.assetId)
	else
		MarketplaceService:PromptProductPurchase(player, entry.assetId)
	end
end

function Shop.start(given: Handlers)
	handlers = given
	MarketplaceService.ProcessReceipt = onReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(onPassPrompted)
	remotes.RequestPurchase.OnServerEvent:Connect(onRequest)
	remotes.ToggleAuto.OnServerEvent:Connect(function(player)
		if ShopCatalog.has(player, "AutoMerge") then
			player:SetAttribute("AutoOff", not player:GetAttribute("AutoOff"))
		end
	end)
	Players.PlayerAdded:Connect(onPlayer)
	Players.PlayerRemoving:Connect(function(player)
		lastRequest[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
end

return Shop
