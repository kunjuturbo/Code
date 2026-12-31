--!strict
-- The animals that aren't in the pen: the backpack, and the one in their hands.

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local Spare = {}

-- How many of each animal there are.
function Spare.counts(): { [number]: number }
	local counts = {}
	for animal, count in string.gmatch(player:GetAttribute("Bag") or "", "(%d+):(%d+)") do
		counts[tonumber(animal) :: number] = tonumber(count) :: number
	end
	local holding = player:GetAttribute("Holding")
	if holding then
		counts[holding] = (counts[holding] or 0) + 1
	end
	return counts
end

return Spare
