--!strict
-- Tells the server what only this screen knows, for its analytics: windows opened and presses that did nothing.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local remote = ReplicatedStorage:WaitForChild("MergeGame").Remotes.Track

local Track = {}

function Track.window(name: string)
	remote:FireServer("Window", name)
end

function Track.blocked(why: "Not enough cash" | "Pen full" | "Not in pen")
	remote:FireServer("Blocked", why)
end

return Track
