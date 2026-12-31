--!strict
-- Points at one button by darkening everything else. A see-through frame sits on the button, and its
-- outline is thick enough to cover the rest of the screen. Clicks still go through.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Kit = require(script.Parent.Kit)
local Screen = require(script.Parent.Screen)

local THICKNESS = 6000 -- far past the edges of any screen
local DARKNESS = 0.5
local MARGIN, PULSE, PULSE_SPEED = 6, 8, 5 -- pixels around the button, and how far it breathes

local Highlight = {}

local target: GuiObject? = nil

local gui = Kit.make("ScreenGui", { Name = "Highlight", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = Screen.gui.DisplayOrder + 1, Enabled = false, Parent = Players.LocalPlayer:WaitForChild("PlayerGui") })
local hole = Kit.make("Frame", { BackgroundTransparency = 1, Parent = gui }, {
	Kit.make("UIStroke", { Color = Color3.new(), Transparency = DARKNESS, Thickness = THICKNESS, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Miter }),
})

RunService.PreRender:Connect(function()
	local button = target
	gui.Enabled = button ~= nil and button.Visible
	if button and gui.Enabled then
		local margin = MARGIN + (math.sin(os.clock() * PULSE_SPEED) + 1) / 2 * PULSE
		local corner = button.AbsolutePosition - gui.AbsolutePosition
		hole.Position = UDim2.fromOffset(corner.X - margin, corner.Y - margin)
		hole.Size = UDim2.fromOffset(button.AbsoluteSize.X + margin * 2, button.AbsoluteSize.Y + margin * 2)
	end
end)

-- Nil turns it off.
function Highlight.set(button: GuiObject?)
	target = button
end

return Highlight
