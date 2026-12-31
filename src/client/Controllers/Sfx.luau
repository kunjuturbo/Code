--!strict
-- Plays sounds from the SFX pack by name. Names with several versions pick one at random.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Sfx = {}

local versions: { [string]: { Sound } } = {}
for _, sound in ReplicatedStorage:WaitForChild("MergeGame").Assets.Sounds:GetChildren() do
	if sound:IsA("Sound") then
		versions[sound.Name] = versions[sound.Name] or {}
		table.insert(versions[sound.Name], sound)
	end
end

function Sfx.play(name: string, volume: number?, speed: number?): Sound?
	local options = versions[name]
	if options == nil then
		warn(`Sfx: no sound called {name}`)
		return nil
	end
	local sound = options[math.random(#options)]:Clone()
	sound.Volume = volume or 0.5
	sound.PlaybackSpeed = speed or 1
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound.Parent = SoundService
	sound:Play()
	return sound
end

-- Fades a sound out early, for loops and long risers.
function Sfx.stop(sound: Sound?, fadeSeconds: number)
	if sound == nil or sound.Parent == nil then
		return
	end
	TweenService:Create(sound, TweenInfo.new(fadeSeconds), { Volume = 0 }):Play()
	task.delay(fadeSeconds, sound.Destroy, sound)
end

return Sfx
