--!strict
-- Turns a player's progress into what is saved, and back. Everything read back is checked, so odd data
-- can never break a join.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Pity = require(script.Parent.Pity)

export type Progress = {
	cash: number,
	spawnLevel: number,
	plotLevel: number,
	speedLevel: number,
	topLevel: number,
	rebirths: number,
	found: { [number]: boolean },
	pity: Pity.Streaks,
	animals: { number }, -- in the pen
	bag: { [number]: number }, -- how many of each animal are not in the pen
	eggLevels: { number }, -- on the floor
	luckyHatches: number,
	boostEnds: number,
	hasStarter: boolean,
	foreverStep: number,
	dailyCount: number, -- daily rewards ever taken
	dailyAt: number, -- when the last one was
	isTutorialDone: boolean,
	seenAt: number, -- when they last played, 0 for never
	isAutoOff: boolean, -- they switched Auto Merge off
	purchases: { string }, -- receipts already given out; Roblox can send one twice
}

local VERSION = 1
local MOST_PURCHASES = 60

local Save = {}

local function whole(value: unknown, least: number, most: number): number
	if typeof(value) ~= "number" or value ~= value then
		return least
	end
	return math.clamp(math.floor(value), least, most)
end

local function wholeList(value: unknown, most: number, longest: number): { number }
	local list = {}
	if typeof(value) == "table" then
		for _, item in value :: { unknown } do
			if #list < longest and typeof(item) == "number" and item >= 1 and item <= most and item % 1 == 0 then
				table.insert(list, item)
			end
		end
	end
	return list
end

function Save.encode(progress: Progress): any
	local bag = {}
	for animal, count in progress.bag do
		table.insert(bag, { animal, count })
	end
	local found = {}
	for animal in progress.found do
		table.insert(found, animal)
	end
	local purchases = progress.purchases
	local data = table.clone(progress) :: any
	data.version = VERSION
	data.found = found
	data.bag = bag -- pairs, since saved tables can't have gaps
	data.pity = table.clone(progress.pity)
	data.purchases = table.move(purchases, math.max(#purchases - MOST_PURCHASES + 1, 1), #purchases, 1, {})
	return data
end

-- Nil gives a new player's progress.
function Save.decode(saved: any): Progress
	local data = if typeof(saved) == "table" then saved else {}
	local found = {}
	for _, animal in wholeList(data.found, #Config.ANIMALS, #Config.ANIMALS) do
		found[animal] = true
	end
	local bag = {}
	if typeof(data.bag) == "table" then
		for _, pair in data.bag do
			local animal = if typeof(pair) == "table" then whole(pair[1], 0, #Config.ANIMALS) else 0
			local count = if animal > 0 then whole(pair[2], 0, 1e6) else 0
			if count > 0 then
				bag[animal] = count
			end
		end
	end
	local pity = Pity.new()
	for streak in pity :: any do
		(pity :: any)[streak] = whole(if typeof(data.pity) == "table" then data.pity[streak] else 0, 0, 1000)
	end
	local purchases = {}
	if typeof(data.purchases) == "table" then
		for _, id in data.purchases do
			if typeof(id) == "string" then
				table.insert(purchases, id)
			end
		end
	end
	local rebirths = whole(data.rebirths, 0, Config.MAX_REBIRTHS)
	local spawnLevel = whole(data.spawnLevel, Config.startLevel(rebirths), Config.MAX_SPAWN_LEVEL)
	return {
		cash = if typeof(data.cash) == "number" and data.cash >= 0 and data.cash < math.huge then data.cash else 0,
		spawnLevel = spawnLevel,
		plotLevel = whole(data.plotLevel, 1, Config.MAX_PLOT),
		speedLevel = whole(data.speedLevel, 1, Config.MAX_SPEED),
		topLevel = whole(data.topLevel, spawnLevel, Config.MAX_LEVEL),
		rebirths = rebirths,
		found = found,
		pity = pity,
		animals = wholeList(data.animals, #Config.ANIMALS, Config.PET_ROOM[Config.MAX_PLOT] + Config.MORE_ROOM),
		bag = bag,
		eggLevels = wholeList(data.eggLevels, Config.MAX_LEVEL, Config.MAX_EGGS),
		luckyHatches = whole(data.luckyHatches, 0, 1e6),
		boostEnds = whole(data.boostEnds, 0, 1e12),
		hasStarter = data.hasStarter == true,
		foreverStep = whole(data.foreverStep, 1, 1e9),
		dailyCount = whole(data.dailyCount, 0, 1e9),
		dailyAt = whole(data.dailyAt, 0, 1e12),
		isTutorialDone = data.isTutorialDone == true,
		seenAt = whole(data.seenAt, 0, 1e12),
		isAutoOff = data.isAutoOff == true,
		purchases = purchases,
	}
end

return Save
