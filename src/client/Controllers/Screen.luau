--!strict
-- MainUI, the screen laid out in StarterGui.

local Players = game:GetService("Players")

local Screen = {}

Screen.gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("MainUI") :: any

function Screen.scaleOf(gui: Instance): UIScale
	return gui:FindFirstChildOfClass("UIScale") :: UIScale
end

return Screen
