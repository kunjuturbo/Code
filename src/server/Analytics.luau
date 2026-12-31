--!strict
-- What players do, for the Analytics pages of the Creator Hub: funnels, where cash comes from and goes, and
-- the moments in between. Things that happen all the time are added up and sent once a minute, since Roblox
-- drops events past 120 + 20 per player a minute. Roblox ignores all of it in Studio; give workspace a
-- PrintAnalytics attribute to read it in the output instead.

local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local MergeGame = ReplicatedStorage:WaitForChild("MergeGame")

type Sum = { name: string, field: string?, value: number }
type Flow = { flow: Enum.AnalyticsEconomyFlowType, kind: string, sku: string, amount: number }
type Record = {
	reached: { [number]: boolean }, -- steps of the tutorial
	nextStep: number,
	upgrades: number,
	milestones: { [string]: number }, -- the last step sent of each funnel below
	storeSession: string?,
	storeAt: number, -- when they last opened it
	sums: { [string]: Sum },
	flows: { [string]: Flow },
	tracked: number, -- what this client reported since the last flush
}

local FLUSH_SECONDS = 60
local STORE_GAP = 15 -- opening the store again sooner is still the same visit
local MOST_TRACKED = 40 -- reports of one client a minute; the rest are ignored

local ONBOARDING = {
	"Joined", "Picked up an egg", "Merged eggs", "Started a hatch", "Hatched a pet", "Placed a pet",
	"Hatched a Level 5 egg", "Bought an upgrade", "Bought 3 upgrades", "Finished the tutorial",
}
local BIG_EGG, UPGRADES = 5, 3 -- what the tutorial asks for

-- Once in a lifetime each. A step is sent when the number reaches it.
local MILESTONES: { [string]: { word: string, at: { number } } } = {
	Rebirths = { word = "Rebirth", at = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10 } },
	EggLevels = { word = "Level", at = { 5, 10, 15, 20, 30, 40, 50, 60, 80, 100, 122 } },
	Index = { word = "Pets found:", at = { 1, 5, 10, 25, 50, 75, 100, 125, 150, 165 } },
	DailyRewards = { word = "Day", at = { 1, 2, 3, 4, 5, 6, 7 } },
}

-- All that a client may report, and what it is called.
local REPORTS: { [string]: { name: string, values: { [string]: boolean } } } = {
	Window = { name = "Window Opened", values = { Store = true, Upgrades = true, Index = true, Rebirth = true, Daily = true, Forever = true, Odds = true, Sell = true, Pets = true, Offline = true } },
	Blocked = { name = "Blocked", values = { ["Not enough cash"] = true, ["Pen full"] = true, ["Not in pen"] = true } },
}

local FIELDS = { Enum.AnalyticsCustomFieldKeys.CustomField01.Name, Enum.AnalyticsCustomFieldKeys.CustomField02.Name, Enum.AnalyticsCustomFieldKeys.CustomField03.Name }

local Analytics = {}

local records: { [Player]: Record } = {}

-- Never lets a problem with analytics reach the game.
local function send(method: string, player: Player, ...: any)
	if RunService:IsStudio() then
		if workspace:GetAttribute("PrintAnalytics") then
			print("[Analytics]", method, player.Name, ...)
		end
		return
	end
	local isFine, problem = pcall((AnalyticsService :: any)[method], AnalyticsService, player, ...)
	if not isFine then
		warn(`Analytics: {method} failed: {problem}`)
	end
end

local function fieldsOf(values: { string }): { [string]: string }
	local fields = {}
	for index, value in values do
		fields[FIELDS[index]] = value
	end
	return fields
end

-- Steps are sent in order, because a funnel counts everything before the step it gets as done.
local function reach(player: Player, step: number)
	local record = records[player]
	if record == nil then
		return
	end
	record.reached[step] = true
	while record.reached[record.nextStep] do
		send("LogOnboardingFunnelStepEvent", player, record.nextStep, ONBOARDING[record.nextStep])
		record.nextStep += 1
	end
end

local function add(player: Player, name: string, value: number, field: string?)
	local record = records[player]
	if record then
		local key = `{name}|{field or ""}`
		local sum = record.sums[key] or { name = name, field = field, value = 0 }
		sum.value += value
		record.sums[key] = sum
	end
end

local function flush(player: Player)
	local record = records[player]
	if record == nil then
		return
	end
	local balance = player:GetAttribute("Cash") or 0
	for _, flow in record.flows do
		local amount = math.round(flow.amount)
		if amount > 0 then
			send("LogEconomyEvent", player, flow.flow, "Cash", amount, math.round(balance), flow.kind, flow.sku)
		end
	end
	for _, sum in record.sums do
		send("LogCustomEvent", player, sum.name, sum.value, if sum.field then fieldsOf({ sum.field }) else nil)
	end
	record.flows, record.sums, record.tracked = {}, {}, 0
end

-- Call once their progress is loaded. Everything they already reached was sent when it happened.
function Analytics.join(player: Player, isNew: boolean, reached: { [string]: number })
	local record: Record = { reached = {}, nextStep = 1, upgrades = 0, milestones = {}, storeSession = nil, storeAt = -math.huge, sums = {}, flows = {}, tracked = 0 }
	for name, milestone in MILESTONES do
		local step = 0
		while milestone.at[step + 1] and (reached[name] or 0) >= milestone.at[step + 1] do
			step += 1
		end
		record.milestones[name] = step
	end
	if not isNew then
		record.nextStep = #ONBOARDING + 1
	end
	records[player] = record
	reach(player, 1)
end

-- doing is what they were in the middle of. The most useful line there is for finding why people quit.
function Analytics.leave(player: Player, doing: string, rebirths: number)
	local record = records[player]
	if record then
		flush(player)
		local stage = ONBOARDING[record.nextStep]
		send("LogCustomEvent", player, "Left", 1, fieldsOf({ doing, if stage then `Before: {stage}` else "Tutorial done", `Rebirths {rebirths}` }))
		records[player] = nil
	end
end

-- The number a milestone counts has gone up to this.
function Analytics.milestone(player: Player, name: string, number: number)
	local record = records[player]
	local milestone = MILESTONES[name]
	if record == nil then
		return
	end
	local step = record.milestones[name]
	while milestone.at[step + 1] and number >= milestone.at[step + 1] do
		step += 1
		send("LogFunnelStepEvent", player, name, tostring(player.UserId), step, `{milestone.word} {milestone.at[step]}`)
	end
	record.milestones[name] = step
end

function Analytics.grabbed(player: Player)
	reach(player, 2)
end

function Analytics.merged(player: Player, isAuto: boolean)
	if not isAuto then
		reach(player, 3)
	end
	add(player, "Merges", 1, if isAuto then "Auto Merge" else "By hand")
end

function Analytics.hatchStarted(player: Player)
	reach(player, 4)
end

function Analytics.hatched(player: Player, level: number, rarity: string, seconds: number)
	if records[player] == nil then
		return -- they quit in the middle of it
	end
	reach(player, 5)
	if level >= BIG_EGG then
		reach(player, 7)
	end
	local from = (level - 1) // 10 * 10 + 1
	send("LogCustomEvent", player, "Hatch Seconds", math.floor(seconds * 10 + 0.5) / 10, fieldsOf({ rarity, `Egg {from}-{from + 9}` }))
end

function Analytics.placed(player: Player, how: string)
	reach(player, 6)
	add(player, "Pets Placed", 1, how)
end

function Analytics.upgraded(player: Player)
	local record = records[player]
	if record then
		record.upgrades += 1
		reach(player, 8)
		if record.upgrades >= UPGRADES then
			reach(player, 9)
		end
	end
end

function Analytics.tutorialDone(player: Player)
	for step = 1, #ONBOARDING do
		reach(player, step)
	end
end

local function flow(player: Player, way: Enum.AnalyticsEconomyFlowType, kind: Enum.AnalyticsEconomyTransactionType, sku: string, amount: number)
	local record = records[player]
	if record and amount > 0 then
		local key = `{way.Name}|{sku}`
		local sum = record.flows[key] or { flow = way, kind = kind.Name, sku = sku, amount = 0 }
		sum.amount += amount
		record.flows[key] = sum
	end
end

function Analytics.earned(player: Player, kind: Enum.AnalyticsEconomyTransactionType, sku: string, amount: number)
	flow(player, Enum.AnalyticsEconomyFlowType.Source, kind, sku, amount)
end

function Analytics.spent(player: Player, sku: string, amount: number)
	flow(player, Enum.AnalyticsEconomyFlowType.Sink, Enum.AnalyticsEconomyTransactionType.Shop, sku, amount)
end

-- From opening the store to having it. Things bought outside the store start at the second step.
local function storeStep(player: Player, step: number, name: string, item: string?)
	local record = records[player]
	if record then
		if step == 1 or record.storeSession == nil then
			record.storeSession = HttpService:GenerateGUID(false)
		end
		send("LogFunnelStepEvent", player, "Store", record.storeSession, step, name, if item then fieldsOf({ item }) else nil)
	end
end

function Analytics.wantsToBuy(player: Player, item: string)
	storeStep(player, 2, "Pressed buy", item)
end

function Analytics.bought(player: Player, item: string)
	storeStep(player, 3, "Bought it", item)
	local record = records[player]
	if record then
		record.storeSession = nil
	end
end

local function onReport(player: Player, kind: unknown, value: unknown)
	local record = records[player]
	local report = if typeof(kind) == "string" then REPORTS[kind] else nil
	if record == nil or report == nil or typeof(value) ~= "string" or not report.values[value] or record.tracked >= MOST_TRACKED then
		return
	end
	record.tracked += 1
	add(player, report.name, 1, value)
	if kind == "Window" and value == "Store" and os.clock() - record.storeAt > STORE_GAP then
		record.storeAt = os.clock()
		storeStep(player, 1, "Opened the store")
	end
end

function Analytics.start()
	MergeGame.Remotes.Track.OnServerEvent:Connect(onReport)
	task.spawn(function()
		while true do
			task.wait(FLUSH_SECONDS)
			for _, player in Players:GetPlayers() do
				flush(player)
			end
		end
	end)
end

return Analytics
