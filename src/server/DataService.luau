--!strict
-- Loads and saves player data. A lock in the saved data makes sure only one server uses it at a
-- time, so leaving and joining quickly can't roll anything back or copy it.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

-- Studio has its own copy, so testing never touches real players.
local STORE_NAME = if RunService:IsStudio() then "MergePlayers_Studio_v1" else "MergePlayers_v1"
local LOCK_SECONDS = 120 -- a server that crashed gives its players up after this long
local BUSY_WAIT = 5
local BUSY_TRIES = 26
local FAILED_TRIES = 4
local LEAVING_TRIES = 4

export type Status = "Loaded" | "Busy" | "Failed" | "Offline"
-- "Lost" means another server has the data now, so nothing here can be saved any more.
export type SaveResult = "Saved" | "Failed" | "Lost"
type Envelope = { data: any?, lock: { job: string, at: number }? }

local DataService = {}

local server = HttpService:GenerateGUID(false)
local store: DataStore? = nil
local isOffline = false -- Studio without API access: nothing loads or saves
local leaving: { [number]: boolean } = {} -- last saves that are still on their way

local function keyOf(userId: number): string
	return `User_{userId}`
end

local function openStore(): DataStore
	if store == nil then
		store = DataStoreService:GetDataStore(STORE_NAME)
	end
	return store :: DataStore
end

local function claim(userId: number): (Status, any)
	local status: Status, data = "Failed", nil
	local isFine, problem = pcall(function()
		openStore():UpdateAsync(keyOf(userId), function(old: Envelope?)
			local envelope: Envelope = old or {}
			local lock = envelope.lock
			if lock and lock.job ~= server and os.time() - lock.at < LOCK_SECONDS then
				status = "Busy"
				return nil
			end
			status, data = "Loaded", envelope.data
			envelope.lock = { job = server, at = os.time() }
			return envelope, { userId }
		end)
	end)
	if not isFine then
		if RunService:IsStudio() then
			isOffline = true
			return "Offline", nil
		end
		warn(`DataService: could not load {userId}: {problem}`)
		return "Failed", nil
	end
	return status, data
end

-- Yields. The data is nil for a new player.
function DataService.load(player: Player): (Status, any)
	while leaving[player.UserId] do
		task.wait(0.1) -- they came straight back, so what they left with has to land first
	end
	local failures = 0
	for _ = 1, BUSY_TRIES do
		if isOffline then
			return "Offline", nil
		end
		local status, data = claim(player.UserId)
		if status == "Loaded" or status == "Offline" then
			return status, data
		end
		if status == "Failed" then
			failures += 1
			if failures >= FAILED_TRIES then
				return "Failed", nil
			end
		end
		task.wait(if status == "Failed" then 2 ^ failures else BUSY_WAIT)
		if player.Parent == nil then
			return "Failed", nil
		end
	end
	return "Busy", nil
end

local function write(userId: number, data: any, isLeaving: boolean): SaveResult
	local result: SaveResult = "Failed"
	local isFine, problem = pcall(function()
		openStore():UpdateAsync(keyOf(userId), function(old: Envelope?)
			local lock = old and old.lock
			if lock == nil or lock.job ~= server then
				result = "Lost"
				return nil
			end
			result = "Saved"
			return { data = data, lock = if isLeaving then nil else { job = server, at = os.time() } }, { userId }
		end)
	end)
	if not isFine then
		warn(`DataService: could not save {userId}: {problem}`)
		return "Failed"
	end
	return result
end

-- Yields. isLeaving also lets other servers have the data, and tries harder, since it is the last chance.
function DataService.save(userId: number, data: any, isLeaving: boolean): SaveResult
	if isOffline then
		return "Saved"
	elseif not isLeaving then
		return write(userId, data, false)
	end
	leaving[userId] = true
	local result: SaveResult = "Failed"
	for try = 1, LEAVING_TRIES do
		result = write(userId, data, true)
		if result ~= "Failed" then
			break
		elseif try < LEAVING_TRIES then
			task.wait(2 ^ try)
		end
	end
	leaving[userId] = nil
	return result
end

-- For someone who left before their data was used.
function DataService.release(userId: number)
	pcall(function()
		openStore():UpdateAsync(keyOf(userId), function(old: Envelope?)
			if old == nil or old.lock == nil or old.lock.job ~= server then
				return nil
			end
			old.lock = nil
			return old, { userId }
		end)
	end)
end

return DataService
