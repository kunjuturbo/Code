--!strict
-- Opens and closes the windows of MainUI, one at a time. Only their X and their button in the menu close them.

local Fx = require(script.Parent.Fx)
local Motion = require(script.Parent.Motion)
local Screen = require(script.Parent.Screen)
local Sfx = require(script.Parent.Sfx)
local Track = require(script.Parent.Track)

export type Window = {
	isOpen: () -> boolean,
	open: () -> (),
	close: () -> (),
	toggle: () -> (),
}

local Window = {}

local current: Window? = nil
local openedCallbacks: { () -> () } = {}

function Window.isAnyOpen(): boolean
	return current ~= nil
end

function Window.closeAll()
	if current then
		current.close()
	end
end

-- Runs whenever any window opens.
function Window.onOpened(callback: () -> ())
	table.insert(openedCallbacks, callback)
end

-- draw is called every time it opens.
function Window.new(frame: any, draw: () -> ()): Window
	local scale = Screen.scaleOf(frame)
	local token = 0
	local window = {} :: any
	function window.isOpen(): boolean
		return current == window
	end
	function window.close()
		if current ~= window then
			return
		end
		current = nil
		token += 1
		local id = token
		Fx.tween(scale, 0.12, { Scale = 0.85 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.11, function()
			if token == id then
				frame.Visible = false
			end
		end)
	end
	function window.open()
		if current == window then
			return
		end
		Window.closeAll()
		current = window
		for _, callback in openedCallbacks do
			callback()
		end
		token += 1
		draw()
		frame.Visible = true
		scale.Scale = 0.8
		Fx.tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Quint)
		Motion.enter(frame)
		Sfx.play("Click", 0.5)
		Track.window(frame.Name)
	end
	function window.toggle()
		if current == window then
			window.close()
		else
			window.open()
		end
	end
	frame.Top.Main.Close.Activated:Connect(function()
		Sfx.play("Click", 0.5)
		window.close()
	end)
	return window
end

return Window
