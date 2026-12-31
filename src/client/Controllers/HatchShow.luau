--!strict
-- The big moment. The egg blasts off and flies as high as the luck the server rolled, dies up there,
-- falls all the way back, slams into the pen, cracks open and reveals the animal.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Format = require(ReplicatedStorage.MergeGame.Shared.Format)
local Body = require(script.Parent.Body)
local EggView = require(script.Parent.EggView)
local Fx = require(script.Parent.Fx)
local Hud = require(script.Parent.Hud)
local Kit = require(script.Parent.Kit)
local LuckMeter = require(script.Parent.LuckMeter)
local PetView = require(script.Parent.PetView)
local Rig = require(script.Parent.Rig)
local Sfx = require(script.Parent.Sfx)

local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local GOLD = rgb(255, 205, 40)
local RIBBON = ColorSequence.new({
	ColorSequenceKeypoint.new(0, rgb(90, 235, 255)),
	ColorSequenceKeypoint.new(0.3, rgb(160, 90, 255)),
	ColorSequenceKeypoint.new(0.6, rgb(255, 60, 210)),
	ColorSequenceKeypoint.new(1, rgb(255, 170, 40)),
})
local EGG_HEIGHT = 9
local FAST = 3 -- how much quicker it all goes after a tap
local SKIP_AFTER = 0.5 -- so the press that hatched it doesn't count
local RISER_LENGTH = 3.1
local LOWEST_TOP, HIGHEST_TOP = 90, 900 -- how high the worst and the best luck fly
local UP_VIEW, DOWN_VIEW = 6, -4 -- how far the camera looks under the egg on the way up, and on the way down
local FLOOR_COLORS = { rgb(255, 140, 20), rgb(220, 100, 10), rgb(255, 180, 70), rgb(150, 90, 50) } -- what gets smashed up where it lands
-- The roll: how many animals go past, how many different ones, and how long each stays, first to last.
local ROLL_COUNT, ROLL_KINDS = 28, 12
local ROLL_FAST, ROLL_SLOW = 0.055, 0.6
local LEAST_CHANCE = 1e-12 -- below this an animal can't really be hatched, so its odds are never shown
local LAST_HOLD = 1.2 -- the real one stands there dark before it is revealed, longer for rare ones

-- Shouted as the counter passes them.
local PRAISE = {
	{ luck = 5, text = "NICE LUCK!", color = rgb(130, 255, 110) },
	{ luck = 25, text = "GREAT LUCK!", color = rgb(90, 220, 255) },
	{ luck = 100, text = "HUGE LUCK!", color = rgb(255, 160, 50) },
	{ luck = 1_000, text = "INSANE LUCK!", color = rgb(255, 90, 210) },
	{ luck = 10_000, text = "HEAVENLY LUCK!", color = rgb(255, 230, 110) },
	{ luck = 100_000, text = "GODLY LUCK!", color = rgb(255, 80, 90) },
	{ luck = 1e6, text = "COSMIC LUCK!", color = rgb(150, 120, 255) },
	{ luck = 5e6, text = "UNREAL LUCK!", color = rgb(90, 255, 220) },
	{ luck = 25e6, text = "IMPOSSIBLE LUCK!", color = rgb(255, 120, 230) },
}

local HatchShow = {}

local player = Players.LocalPlayer
local isPlaying = false
local isFast = false

function HatchShow.isPlaying(): boolean
	return isPlaying
end

-- Runs step every frame with progress from 0 to 1.
local function animate(seconds: number, step: (number, number) -> ())
	local elapsed = 0
	while true do
		local delta = RunService.PreRender:Wait()
		elapsed += delta * (if isFast then FAST else 1)
		local progress = math.min(elapsed / seconds, 1)
		step(progress, delta)
		if progress >= 1 then
			return
		end
	end
end

local function heightOf(luck: number): number
	return LOWEST_TOP + (HIGHEST_TOP - LOWEST_TOP) * (1 - math.exp(-math.log10(math.max(luck, 1)) / 3.5))
end

-- Faint wind lines hanging in the air. The egg racing past them is what shows how fast it goes.
local function newStreaks(floor: CFrame, top: number): Folder
	local folder = Instance.new("Folder")
	folder.Name = "Streaks"
	for index = 1, math.floor(20 + top / 9) do
		local line = Instance.new("Part")
		line.Anchored = true
		line.CanCollide = false
		line.CanQuery = false
		line.CanTouch = false
		line.CastShadow = false
		line.Material = Enum.Material.SmoothPlastic
		line.Color = WHITE
		line.Transparency = 0.6 + math.random() * 0.25
		line.Size = Vector3.new(0.14, 5 + math.random() * 9, 0.14)
		local side = if index % 2 == 0 then 1 else -1
		line.CFrame = floor * CFrame.new(side * (9 + math.random() * 26), 25 + math.random() * top, -4 + math.random() * 34)
		line.Parent = folder
	end
	folder.Parent = Fx.folder
	return folder
end

local function blackout(rig: Rig.Rig)
	local highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.new()
	highlight.FillTransparency = 0
	highlight.OutlineColor = rgb(200, 200, 210)
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = rig.model
end

type Crack = { part: Part, offset: CFrame, showAt: number }

-- Glowing zigzags on the camera side of the shell. Each piece switches on at its own time, 0 to 1.
local function newCracks(mesh: MeshPart, extras: { Instance }): { Crack }
	local cracks: { Crack } = {}
	local tall = EGG_HEIGHT / 2
	local wide = math.clamp(math.min(mesh.Size.X, mesh.Size.Z) / 2, tall * 0.7, tall * 1.05)
	local function onShell(around: number, up: number): Vector3
		return Vector3.new(wide * math.cos(up) * math.sin(around), tall * math.sin(up), -wide * math.cos(up) * math.cos(around)) * 1.05
	end
	for _, start in { { -0.5, 0.75, 0.05 }, { 0.45, 0.55, 0.3 }, { -0.1, 0.1, 0.5 }, { 0.75, 0, 0.65 }, { -0.8, 0.05, 0.75 } } do
		local around, up, showAt = start[1], start[2], start[3]
		local from = onShell(around, up)
		for step = 1, 5 do
			around += (if step % 2 == 0 then -0.2 else 0.24) + math.random(-5, 5) / 100
			up -= 0.17
			local to = onShell(around, up)
			local thickness = 0.42 - step * 0.05
			local part = Instance.new("Part")
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Material = Enum.Material.Neon
			part.Color = rgb(255, 252, 225)
			part.Size = Vector3.new(thickness, thickness, (to - from).Magnitude + thickness)
			part.Transparency = 1
			part.Parent = Fx.folder
			table.insert(extras, part)
			table.insert(cracks, { part = part, offset = CFrame.lookAt((from + to) / 2, to), showAt = showAt + step * 0.03 })
			from = to
		end
	end
	return cracks
end

-- 2.3, 1,250 or 4.5M.
local function oddsText(odds: number): string
	return `1 in {if odds >= 1e6 then Format.short(odds) else Format.odds(if odds < 10 then math.floor(odds * 10 + 0.5) / 10 else math.floor(odds + 0.5))}`
end

-- What rolls past, ending on the real one. Only its own rarity, so nobody sees an Epic and gets a Common.
local function rollList(animal: number): { number }
	local choices: { number } = {}
	for other, info in Config.ANIMALS do
		if info.rarity == Config.ANIMALS[animal].rarity and other ~= animal then
			table.insert(choices, other)
		end
	end
	local kinds: { number } = {}
	for index = 1, math.min(ROLL_KINDS, #choices) do
		kinds[index] = table.remove(choices, math.random(#choices)) :: number
	end
	local list = {}
	local previous = 0
	for index = 1, ROLL_COUNT - 1 do
		local choice = previous
		while choice == previous do
			choice = kinds[math.random(#kinds)]
		end
		list[index] = choice
		previous = choice
	end
	list[ROLL_COUNT] = animal
	return list
end

local function run(part: BasePart, level: number, rolled: number, animal: number, win: number, luckTimes: number, body: Body.Body?, extras: { Instance })
	local pen = (workspace :: any).Map.Pens[player:GetAttribute("Pen")]
	local egg = Config.EGGS[level]
	local info = Config.ANIMALS[animal]
	local rarity = Config.RARITIES[info.rarity]
	local floor = CFrame.new(part.Position.X, Config.FLOOR_Y, part.Position.Z) * pen.Origin.CFrame.Rotation
	local luck = Config.shownLuck(rolled, luckTimes)
	local isQuick = luck < 5

	EggView.take(part)
	EggView.setHidden(true)
	PetView.setHidden(true)
	Hud.setControls(false)
	Hud.setHint(nil)
	Hud.hideBig()
	Hud.letterbox(true)

	local model, mesh = EggView.build(level, EGG_HEIGHT)
	model.Parent = Fx.folder
	table.insert(extras, model)
	local half = mesh.Size.Y / 2
	if body then
		body.stand((floor * CFrame.new(8, 0, 5)).Position, (floor * CFrame.new(8, 0, -30)).Position)
	end

	-- Roblox only finishes loading a mesh once it is drawn, so tiny copies hide inside the egg.
	local rolls = rollList(animal)
	local isLoaded: { [number]: boolean } = {}
	local stowaways: { Rig.Rig } = {}
	for _, index in rolls do
		if isLoaded[index] then
			continue
		end
		isLoaded[index] = true
		local rig = PetView.build(index, 1)
		rig.model.Parent = Fx.folder
		table.insert(extras, rig.model)
		table.insert(stowaways, rig)
	end

	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	local view = camera.CFrame
	local function look(position: Vector3, target: Vector3, fov: number, speed: number, delta: number)
		local blend = 1 - math.exp(-speed * delta)
		view = view:Lerp(CFrame.lookAt((floor * CFrame.new(position)).Position, (floor * CFrame.new(target)).Position), blend)
		camera.CFrame = view * Fx.shakeOffset(delta)
		camera.FieldOfView += (fov - camera.FieldOfView) * blend
	end

	local top = heightOf(luck)
	local trail = Fx.eggTrail()
	table.insert(extras, trail.core)
	trail.sparks.Color = ColorSequence.new(WHITE, egg.color)
	trail.ribbon.Color = RIBBON
	trail.ribbon.Lifetime = 0.8
	trail.fire.LockedToPart = true -- or it would be left far behind
	trail.fire.Speed = NumberRange.new(26, 46)
	trail.fire.SpreadAngle = Vector2.new(10, 10)
	trail.fire.Lifetime = NumberRange.new(0.35, 0.6)
	trail.fire.Size = NumberSequence.new(10, 2)
	trail.fire.LightEmission = 0.7
	trail.core.Size = Vector3.new(5, 5, 6)
	trail.ribbon.LightEmission = 0.2
	trail.ribbon.Transparency = NumberSequence.new(0.1, 1)
	local lift, spin = 0, 0
	local flameTurn = -90 -- flames come out underneath on the way up, and on top on the way down
	local function placeEgg(buzz: number)
		mesh.CFrame = floor * CFrame.new(0, half + lift, 0) * CFrame.Angles(0, spin, buzz)
		trail.core.CFrame = mesh.CFrame * CFrame.Angles(math.rad(flameTurn), 0, 0)
		for _, rig in stowaways do
			rig.mesh.CFrame = mesh.CFrame
		end
	end

	-- Ready: it shakes harder and harder on the spot.
	Sfx.play("Rise", 0.45, 1.6)
	animate(0.55, function(progress, delta)
		placeEgg(math.sin(os.clock() * 60) * 0.13 * progress)
		Fx.shake(progress * 0.3)
		look(Vector3.new(-3, 5, -27), Vector3.new(0, 6, 0), 60 - progress * 8, 9, delta)
	end)

	-- Liftoff. The faster luck climbs, the faster it flies, until it dies without warning.
	Fx.shockwave(floor.Position, WHITE, 22, 0.5)
	Fx.dust(floor.Position + Vector3.new(0, 1, 0), rgb(255, 236, 210), 34, 5)
	Fx.debris(floor.Position + Vector3.new(0, 1, 0), FLOOR_COLORS, 10, 36, 1.3, Enum.Material.Plastic)
	Fx.flash(WHITE, 0.35, 0.25)
	Fx.shake(1.4)
	Sfx.play("SuperWhoosh", 0.7)
	Sfx.play("Boom", 0.35, 1.3)
	LuckMeter.show()
	trail.sparks.Enabled = true
	trail.ribbon.Enabled = true
	trail.fire.Enabled = true
	-- One throw. The camera stays level with the egg all the way, so nothing swings around: it slows down by
	-- itself, hangs for a moment, and drops faster and faster until it hits the ground.
	local function follow(below: number, back: number, fov: number, delta: number)
		-- below is how far under the egg the camera looks, which puts the egg higher or lower on screen.
		local height = lift + EGG_HEIGHT * 0.55 - below
		view = CFrame.lookAt((floor * CFrame.new(-3, height, -back)).Position, (floor * CFrame.new(0, height, 0)).Position)
		camera.CFrame = view * Fx.shakeOffset(delta)
		camera.FieldOfView += (fov - camera.FieldOfView) * (1 - math.exp(-8 * delta))
	end
	local function smooth(value: number): number
		local at = math.clamp(value, 0, 1)
		return at * at * (3 - 2 * at)
	end
	local streaks = newStreaks(floor, top)
	table.insert(extras, streaks)
	local seconds = math.clamp(1.9 + math.log10(luck) * 1.05, 2.2, 8.5)
	local riser = Sfx.play("SuperRiser", 0.4, RISER_LENGTH / seconds)
	local nextPraise = 1
	animate(seconds, function(progress, delta)
		local speed = 1 - progress
		lift = top * (1 - speed ^ 2)
		local shown = luck ^ (1 - speed ^ 1.6)
		LuckMeter.set(shown)
		spin += delta * (1 + speed * 7)
		placeEgg(math.sin(os.clock() * 45) * 0.06 * speed)
		trail.fire.Rate = 130 * math.max(speed - 0.12, 0)
		local praise = PRAISE[nextPraise]
		if praise and shown >= praise.luck then
			nextPraise += 1
			Hud.shout(praise.text, praise.color, 1)
			LuckMeter.jump(shown, praise.color, nextPraise > 3)
			Fx.flash(praise.color, 0.35, 0.45)
			Fx.clovers(8)
			Fx.shake(0.5 + nextPraise * 0.2)
			Fx.shockwave(mesh.Position, praise.color, 26, 0.5)
		end
		Fx.shake(speed * 0.14)
		Fx.speedLines(speed * 0.9)
		follow(smooth(progress / 0.3) * UP_VIEW * (1 - smooth((progress - 0.75) / 0.25)), 27 + smooth(progress / 0.3) * 5, 60 + speed * 14, delta)
	end)
	Sfx.stop(riser, 0.35)

	-- Way more luck than this egg usually gets. 1 is a big win, 2 is the jackpot.
	if win > 0 then
		Hud.shout(if win == 2 then "JACKPOT!!!" else "BIG WIN!", GOLD, 1.4)
		Fx.flash(GOLD, if win == 2 then 1 else 0.5, 0.5)
		Fx.confetti(if win == 2 then 90 else 35)
		Sfx.play("SuperChime", if win == 2 then 0.9 else 0.6)
	end

	-- The fall. Fire builds up around it as it gets faster.
	flameTurn = 90
	local fallSeconds = math.clamp(seconds * 0.6, 1.7, 4.2)
	local falling: Sound? = nil
	animate(fallSeconds, function(progress, delta)
		lift = top * (1 - progress ^ 2)
		spin += delta * (1 + progress * 4)
		placeEgg(math.sin(os.clock() * 50) * 0.08 * progress)
		if falling == nil and progress > 0.2 then
			falling = Sfx.play("Fall", 0.5, math.clamp(1.6 / fallSeconds, 0.6, 1.5))
		end
		trail.fire.Rate = 330 * math.max(progress - 0.2, 0)
		Fx.speedLines(math.max(progress - 0.1, 0) * 1.1)
		Fx.shake(progress ^ 2 * 0.45)
		follow(smooth(progress / 0.45) * DOWN_VIEW, 32 - progress * 5, 60 + progress * 18, delta)
	end)
	streaks:Destroy()
	Hud.hideBig()
	lift, spin = 0, 0
	placeEgg(0)
	Sfx.stop(falling, 0.03)
	Fx.speedLines(0)
	trail.fire.Enabled = false
	trail.ribbon.Enabled = false
	trail.sparks.Enabled = false
	for _, rig in stowaways do
		rig.model:Destroy()
	end
	table.clear(stowaways)

	-- Slam. The higher it fell from, the harder it hits.
	local power = math.clamp(0.9 + math.log10(luck) * 0.4, 1, 3)
	LuckMeter.land(luck, egg.color)
	Fx.impact(floor.Position, 0.6 + power * 0.25)
	Fx.shockwave(floor.Position, WHITE, 20 + power * 10, 0.55)
	Fx.debris(floor.Position + Vector3.new(0, 1, 0), FLOOR_COLORS, math.floor(12 * power), 38 + 12 * power, 2, Enum.Material.Plastic)
	Fx.burst(floor.Position + Vector3.new(0, 5, 0), egg.color, math.floor(20 * power), 46, 3)
	Fx.flash(WHITE, 0.8, 0.25)
	Fx.shake(1.8 * power)
	Sfx.play("Boom", 0.4 + power * 0.13)
	Sfx.play("Slam", 0.7)
	Sfx.play("Land", 0.6)
	local feet = floor * CFrame.new(8, 0, 5)
	local lookAt = (floor * CFrame.new(8, 0, -30)).Position
	animate(0.45, function(progress, delta)
		lift = math.abs(math.sin(progress * math.pi)) * 3.2 * (1 - progress * 0.4)
		placeEgg(math.sin(progress * math.pi * 3) * 0.16)
		if body then -- the ground jumps, and so do you
			body.stand((feet * CFrame.new(0, math.sin(progress * math.pi) * 1.6 * power, 0)).Position, lookAt)
		end
		look(Vector3.new(-2, 8, -28), Vector3.new(0, 6, 0), 62, 9, delta)
	end)
	lift = 0
	if body then
		body.stand(feet.Position, lookAt)
	end

	-- Crack: light breaks out of the shell a piece at a time.
	local cracks = newCracks(mesh, extras)
	local snaps = if isQuick then 2 else 5
	local nextSnap = 1
	local hideRays = Fx.worldRays(mesh, egg.color:Lerp(rgb(255, 226, 120), 0.5), 28, 4)
	local tension = Sfx.play("SuperRiser", 0.3, if isQuick then 3 else 1.9)
	animate(if isQuick then 0.8 else 1.6, function(progress, delta)
		local wobble = math.sin(os.clock() * 38) * (0.02 + progress * 0.13)
		mesh.CFrame = floor * CFrame.Angles(0, 0, wobble) * CFrame.new(0, half, 0)
		local center = floor * CFrame.Angles(0, 0, wobble) * CFrame.new(0, EGG_HEIGHT / 2, 0)
		for _, crack in cracks do
			crack.part.CFrame = center * crack.offset
			crack.part.Transparency = if progress >= crack.showAt then 0 else 1
		end
		if nextSnap <= snaps and progress >= nextSnap / (snaps + 1) then
			Sfx.play("Crack", 1.2, 0.85 + nextSnap * 0.09)
			Fx.burst(mesh.Position + floor:VectorToWorldSpace(Vector3.new(0, 0, -4)), rgb(255, 245, 190), 10 + nextSnap * 3, 26, 1.8)
			Fx.shake(0.4 + nextSnap * 0.14)
			nextSnap += 1
		end
		look(Vector3.new(-2, 8, -26 + progress * 5), Vector3.new(0, 6, 0), 60 - progress * 13, 8, delta)
	end)
	Sfx.stop(tension, 0.05)
	hideRays(0.12)
	for _, crack in cracks do
		crack.part:Destroy()
	end
	model:Destroy()
	LuckMeter.hide()
	Fx.flash(WHITE, 1, 0.35)
	Fx.ring(UDim2.fromScale(0.5, 0.55), egg.color, 0.6, 1300)
	Fx.debris(floor.Position + Vector3.new(0, 5, 0), { egg.color, egg.color:Lerp(Color3.new(), 0.4), WHITE }, 28, 55, 2.4, Enum.Material.Plastic)
	Fx.shake(1.8)
	Sfx.play("Pop", 0.8)
	Sfx.play("BoostPunch", 0.6)

	-- The roll: dark shapes race past, slower and slower, until the real one stops there.
	Fx.dim(1.7, 0.25)
	local rigs: { [number]: Rig.Rig } = {}
	for _, choice in rolls do
		if rigs[choice] == nil then
			local built = PetView.build(choice, 7 + Config.ANIMALS[choice].rarity * 0.7)
			blackout(built)
			rigs[choice] = built
			table.insert(extras, built.model)
		end
	end
	local function oddsOf(choice: number): number
		return 1 / math.max(Config.chanceOf(choice, level, luckTimes), 1e-60)
	end
	-- The rarest one they could get in this rarity.
	local mostOdds = 0
	for other, entry in Config.ANIMALS do
		local chance = Config.chanceOf(other, level, luckTimes)
		if entry.rarity == info.rarity and chance > LEAST_CHANCE then
			mostOdds = math.max(mostOdds, 1 / chance)
		end
	end
	local rig: Rig.Rig? = nil
	local stand = floor * CFrame.Angles(0, math.rad(-24), 0)
	for index = 1, ROLL_COUNT - 1 do
		local choice = rolls[index]
		if rig then
			rig.model.Parent = nil
		end
		local shown = rigs[choice]
		rig = shown
		local slow = (index / ROLL_COUNT) ^ 4 -- 0 at full speed, 1 almost stopped
		Rig.place(shown, stand)
		shown.model.Parent = Fx.folder
		Hud.big(string.upper(rarity.name), rarity.color, `Up to {oddsText(mostOdds)}!`)
		Sfx.play("Tick", 0.6 + slow * 0.5, 0.85 + index / ROLL_COUNT * 0.7)
		if slow > 0.3 then
			Fx.shake(slow * 0.5)
			Fx.ring(UDim2.fromScale(0.5, 0.6), rarity.color, 0.35, 700)
		end
		animate(ROLL_FAST + ROLL_SLOW * slow, function(progress, delta)
			Rig.pose(shown, os.clock(), 0)
			-- Each one lands with a little hop.
			Rig.place(shown, stand * CFrame.new(0, math.max(1 - progress * 2.5, 0) * (0.5 + slow), 0))
			look(Vector3.new(-2, 8, -26 + slow * 4), Vector3.new(0, 5, 0), 56 - slow * 6, 6, delta)
		end)
	end

	-- The real one: just the shape and its odds counting up.
	local odds = oddsOf(animal)
	local hold = LAST_HOLD + math.min(math.log10(odds) * 0.15, 1.3)
	if rig then
		rig.model.Parent = nil
	end
	local real = rigs[animal]
	rig = real
	Rig.place(real, stand)
	real.model.Parent = Fx.folder
	Sfx.play("Slam", 0.6)
	Fx.shake(1.2)
	Fx.shockwave(floor.Position, WHITE, 16, 0.4)
	local buildUp = Sfx.play("SuperRiser", 0.4, RISER_LENGTH / hold)
	local lastText = ""
	animate(hold, function(progress, delta)
		local text = oddsText(odds ^ math.min(progress * 1.2, 1))
		if text ~= lastText then
			lastText = text
			Hud.big(text, WHITE:Lerp(GOLD, progress), string.upper(rarity.name), rarity.color)
		end
		Rig.pose(real, os.clock(), 0)
		Rig.place(real, stand * CFrame.new(math.sin(os.clock() * 55) * 0.16 * progress, 0, 0))
		Fx.shake(progress * 0.4)
		look(Vector3.new(-2, 7, -22 + progress * 4), Vector3.new(0, 5, 0), 50 - progress * 8, 7, delta)
	end)
	Sfx.stop(buildUp, 0.04)

	-- Reveal.
	local final = rig :: Rig.Rig
	local highlight = final.model:FindFirstChildOfClass("Highlight")
	if highlight then
		highlight:Destroy()
	end
	Fx.dim(0, 0.12)
	Fx.flash(rarity.color:Lerp(WHITE, 0.5), 1, 0.45)
	Fx.ring(UDim2.fromScale(0.5, 0.6), rarity.color, 0.6, 1200)
	Fx.burst(floor.Position + Vector3.new(0, 5, 0), rarity.color, 26 + info.rarity * 14, 46, 2.8)
	Fx.shockwave(floor.Position, rarity.color, 16 + info.rarity * 3, 0.7)
	Fx.aura(final.mesh, rarity.color, info.rarity)
	Fx.shake(0.7 + info.rarity * 0.25)
	Hud.big(info.name, rarity.color, `+${Format.short(info.income * (player:GetAttribute("CashTimes") or 1))}/s`, Kit.CASH, true)
	Sfx.play(`RevealChime{math.min(info.rarity, 5)}`, 0.7)
	local fadeRays: ((number) -> ())? = nil
	if info.rarity >= 3 then
		local size = final.mesh.Size
		fadeRays = Fx.worldRays(final.mesh, rarity.color, 60, math.max(size.X, size.Y, size.Z) / 2 + 2)
		Fx.confetti(14 * info.rarity)
	end
	if info.rarity >= 4 then
		Sfx.play("Cheer", 0.5)
	end
	animate(if isQuick then 1.1 else 1.5 + info.rarity * 0.15, function(progress, delta)
		Rig.pose(final, os.clock(), 0.15)
		local hop = math.abs(math.sin(progress * math.pi * 2)) * (1 - progress) * 2.5
		Rig.place(final, stand * CFrame.new(0, hop, 0))
		look(Vector3.new(-4, 7, -22), Vector3.new(0, 5, 0), 54, 5, delta)
	end)
	if fadeRays then
		fadeRays(0.2)
	end
end

-- Yields until the show is over.
function HatchShow.play(part: BasePart, level: number, luck: number, animal: number, win: number, luckTimes: number)
	if isPlaying then
		return
	end
	isPlaying = true
	isFast = false
	local spot = part.Position
	local started = os.clock()
	Hud.setSkip(true)
	local pressed = UserInputService.InputBegan:Connect(function(input)
		local isPress = input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.E or input.KeyCode == Enum.KeyCode.ButtonX or input.KeyCode == Enum.KeyCode.ButtonA
		if isPress and os.clock() - started > SKIP_AFTER then
			isFast = true
			Hud.setSkip(false)
		end
	end)
	local body = Body.take(player)
	local extras: { Instance } = {}
	local isFine, problem = pcall(run, part, level, luck, animal, win, luckTimes, body, extras)
	if not isFine then
		warn(`HatchShow: {problem}`)
	end

	pressed:Disconnect()
	Hud.setSkip(false)
	for _, extra in extras do
		extra:Destroy()
	end
	Fx.speedLines(0)
	Fx.dim(0, 0.2)
	LuckMeter.hide()
	Hud.hideBig()
	Hud.letterbox(false)
	Hud.setControls(true)
	EggView.setHidden(false)
	PetView.setHidden(false)
	local pen = (workspace :: any).Map.Pens:FindFirstChild(player:GetAttribute("Pen"))
	local into = if pen then -pen.Origin.CFrame.LookVector else Vector3.zAxis
	if body then
		body.release(Vector3.new(spot.X, Config.FLOOR_Y, spot.Z), into)
	end
	local camera = workspace.CurrentCamera
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = Fx.BASE_FOV
	isPlaying = false
end

return HatchShow
