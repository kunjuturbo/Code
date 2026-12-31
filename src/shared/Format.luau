--!strict
-- Number formatting for signs and UI.

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc", "Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd" }

local Format = {}

local TINY = 1e-9 -- so 1.15 isn't cut to 1.14

-- 1234567 -> 1.23M. Cuts instead of rounding up, so $49,960 never reads as $50K next to a $50K price.
function Format.short(value: number): string
	if value < 1000 then
		local rounded = if value >= 100 then math.floor(value) else math.floor(value * 10 + 0.5) / 10
		return if rounded % 1 == 0 then string.format("%d", rounded) else string.format("%.1f", rounded)
	end
	local index = math.clamp(math.floor(math.log10(value) / 3) + 1, 1, #SUFFIXES)
	local scaled = value / 1000 ^ (index - 1)
	local decimals = if scaled >= 100 then 0 elseif scaled >= 10 then 1 else 2
	local step = 10 ^ decimals
	local text = string.format(`%.{decimals}f`, math.floor(scaled * step * (1 + TINY)) / step)
	if decimals > 0 then
		text = (string.gsub(text, "%.?0+$", ""))
	end
	return text .. SUFFIXES[index]
end

-- 100b -> 100000000000. Nil when it isn't a number.
function Format.parse(text: string): number?
	local digits, suffix = string.match(text, "^%$?([%d%.]+)(%a*)$")
	local value = tonumber(digits)
	if value == nil then
		return nil
	end
	for index, name in SUFFIXES do
		if string.lower(name) == string.lower(suffix) then
			return value * 1000 ^ (index - 1)
		end
	end
	return nil
end

-- 1234567 -> 1,234,567
function Format.commas(value: number): string
	local text = string.format("%d", math.floor(value))
	local replaced = 1
	while replaced > 0 do
		text, replaced = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	end
	return text
end

function Format.odds(value: number): string
	return if value < 10 and value % 1 ~= 0 then string.format("%.1f", value) else Format.commas(value)
end

-- Luck keeps decimals while small, so it is always visibly moving.
function Format.luck(value: number): string
	if value < 10 then
		return string.format("%.2f", value)
	elseif value < 100 then
		return string.format("%.1f", value)
	end
	return if value >= 1e7 then Format.short(value) else Format.commas(value)
end

return Format
