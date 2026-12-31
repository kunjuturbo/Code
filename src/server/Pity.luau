--!strict
-- Keeps bad luck from going on for too long. It only ever helps them.
-- Luck is sold for Robux, so the odds window has to tell players about everything in here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)

-- How many in a row they have gone without each thing.
export type Streaks = { duds: number, big: number, jackpot: number, merges: number }

local BIG_TIMES, JACKPOT_TIMES = Config.PITY.bigTimes, Config.PITY.jackpotTimes
local MOST_DUDS, MOST_BIG, MOST_JACKPOT = Config.PITY.duds, Config.PITY.big, Config.PITY.jackpot
local SECOND_ROLL_AFTER = Config.PITY.second
local TRIES = 3000

-- Chance that a merge goes up more than one level, and how many.
local JACKPOT_MERGE = { chance = 1 / 80, steps = 5 }
local LUCKY_MERGE = { chance = 1 / 14, steps = 2 }
local MOST_MERGES = 25

local Pity = {}

function Pity.new(): Streaks
	return { duds = 0, big = 0, jackpot = 0, merges = 0 }
end

-- The luck, and 1 for a big win or 2 for a jackpot.
function Pity.rollLuck(streaks: Streaks, level: number, times: number, rng: Random): (number, number)
	local usual = Config.bandOf(level) * times
	local least = 0
	if streaks.jackpot >= MOST_JACKPOT then
		least = usual * JACKPOT_TIMES
	elseif streaks.big >= MOST_BIG then
		least = usual * BIG_TIMES
	elseif streaks.duds >= MOST_DUDS then
		least = usual
	end
	least = math.min(least, Config.MOST_LUCK)

	local luck = Config.rollLuck(level, times, rng)
	if streaks.big >= SECOND_ROLL_AFTER then
		luck = math.max(luck, Config.rollLuck(level, times, rng))
	end
	for _ = 1, TRIES do
		if luck >= least then
			break
		end
		luck = Config.rollLuck(level, times, rng)
	end
	luck = math.max(luck, least)

	local win = if luck >= math.min(usual * JACKPOT_TIMES, Config.MOST_LUCK) then 2 elseif luck >= usual * BIG_TIMES then 1 else 0
	streaks.duds = if luck < usual then streaks.duds + 1 else 0
	streaks.big = if win >= 1 then 0 else streaks.big + 1
	streaks.jackpot = if win == 2 then 0 else streaks.jackpot + 1
	return luck, win
end

-- How many levels a merge goes up.
function Pity.mergeSteps(streaks: Streaks, rng: Random): number
	local roll = rng:NextNumber()
	local steps = 1
	if roll < JACKPOT_MERGE.chance then
		steps = JACKPOT_MERGE.steps
	elseif roll < JACKPOT_MERGE.chance + LUCKY_MERGE.chance or streaks.merges >= MOST_MERGES then
		steps = LUCKY_MERGE.steps
	end
	streaks.merges = if steps > 1 then 0 else streaks.merges + 1
	return steps
end

return Pity
