--!strict
-- Reusable effects: flashes, rings, light rays, speed lines, confetti, debris, bursts and shake.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local CLOVER = "rbxassetid://90973570367827" -- Green Luck in the Icon Pack
local CRACKS = "rbxassetid://104884581541508"
local WHITE = Color3.new(1, 1, 1)

-- Flat layers on the ground around an impact, from the bottom up.
local IMPACT_LAYERS = {
	{ texture = SMOKE, color = Color3.fromRGB(20, 40, 6), transparency = 0.25, studs = 40 },
	{ texture = CRACKS, color = WHITE, transparency = 0, studs = 50 },
	{ texture = CRACKS, color = WHITE, transparency = 0.1, studs = 25 },
}
local IMPACT_SECONDS = 1.7

local SPEED_LINE_COUNT = 34

local Kit = require(script.Parent.Kit)

local Fx = {}
Fx.BASE_FOV = 70

local rng = Random.new()
local baseExposure = Lighting.ExposureCompensation
local shakePower = 0

local overlay = Instance.new("ScreenGui")
overlay.Name = "EggFx"
overlay.IgnoreGuiInset = true
overlay.ResetOnSpawn = false
overlay.DisplayOrder = 5
overlay.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
overlay.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

local folder = Instance.new("Folder")
folder.Name = "EggFxParts"
folder.Parent = workspace
Fx.folder = folder

local function tween(instance: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, direction: Enum.EasingDirection?): Tween
	local info = TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
	local created = TweenService:Create(instance, info, goal)
	created:Play()
	return created
end
Fx.tween = tween

local function gradient(parent: Instance, from: number, to: number, rotation: number)
	local fade = Instance.new("UIGradient")
	fade.Rotation = rotation
	fade.Transparency = NumberSequence.new(from, to)
	fade.Parent = parent
end

-- Full-screen color that fades out.
function Fx.flash(color: Color3, strength: number, seconds: number)
	if GuiService.ReducedMotionEnabled then
		strength *= 0.25
	end
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = 1 - strength
	frame.BorderSizePixel = 0
	frame.ZIndex = 20
	frame.Parent = overlay
	tween(frame, seconds, { BackgroundTransparency = 1 })
	Debris:AddItem(frame, seconds + 0.1)
end

-- Circle outline that grows out from a screen point.
function Fx.ring(position: UDim2, color: Color3, seconds: number, size: number)
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = position
	frame.Size = UDim2.fromOffset(20, 20)
	frame.BackgroundTransparency = 1
	frame.ZIndex = 6
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 7
	stroke.Parent = frame
	frame.Parent = overlay
	tween(frame, seconds, { Size = UDim2.fromOffset(size, size) })
	tween(stroke, seconds, { Transparency = 1, Thickness = 1 })
	Debris:AddItem(frame, seconds + 0.1)
end

-- Spinning sunburst. Returns a function that fades it away.
local function rays(parent: Instance, position: UDim2, color: Color3, size: UDim2, count: number, zIndex: number): (number) -> ()
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = position
	holder.Size = size
	holder.BackgroundTransparency = 1
	holder.ZIndex = zIndex
	local scale = Instance.new("UIScale")
	scale.Scale = 0.2
	scale.Parent = holder
	for index = 1, count do
		-- A full-width bar whose right half is the visible ray, so it turns about the center.
		local bar = Instance.new("Frame")
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(0.5, 0.5)
		bar.Size = UDim2.fromScale(rng:NextNumber(0.75, 1), rng:NextNumber(0.015, 0.045))
		bar.Rotation = index / count * 360 + rng:NextNumber(-7, 7)
		bar.BackgroundColor3 = color
		bar.BorderSizePixel = 0
		bar.ZIndex = zIndex
		local fade = Instance.new("UIGradient")
		fade.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 1),
			NumberSequenceKeypoint.new(0.505, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		})
		fade.Parent = bar
		bar.Parent = holder
	end
	holder.Parent = parent
	tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
	local spin = RunService.PreRender:Connect(function(delta)
		holder.Rotation += delta * 25
	end)
	local gone = false
	return function(seconds: number)
		if gone then
			return
		end
		gone = true
		tween(scale, seconds, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(seconds, function()
			spin:Disconnect()
			holder:Destroy()
		end)
	end
end

function Fx.screenRays(position: UDim2, color: Color3): (number) -> ()
	return rays(overlay, position, color, UDim2.fromScale(1.1, 1.1), 22, 1)
end

-- Rays that sit behind something in the world.
function Fx.worldRays(part: BasePart, color: Color3, studs: number): (number) -> ()
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromScale(studs, studs)
	billboard.LightInfluence = 0
	billboard.Brightness = 2
	billboard.StudsOffset = Vector3.new(0, 0, -4)
	billboard.Adornee = part
	billboard.Parent = overlay
	local hide = rays(billboard, UDim2.fromScale(0.5, 0.5), color, UDim2.fromScale(1, 1), 18, 1)
	return function(seconds: number)
		hide(seconds)
		Debris:AddItem(billboard, seconds + 0.1)
	end
end

-- White streaks around the edge of the screen while something is moving fast.
local speedHolder = Instance.new("Frame")
speedHolder.Size = UDim2.fromScale(1, 1)
speedHolder.BackgroundTransparency = 1
speedHolder.Visible = false
speedHolder.Parent = overlay
local speedLines: { Frame } = {}
for _ = 1, SPEED_LINE_COUNT do
	local line = Instance.new("Frame")
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.BorderSizePixel = 0
	line.BackgroundColor3 = WHITE
	gradient(line, 1, 0.35, 0)
	line.Parent = speedHolder
	table.insert(speedLines, line)
end

local nextSpeedShuffle = 0
function Fx.speedLines(amount: number)
	speedHolder.Visible = amount > 0.02
	if amount <= 0.02 or os.clock() < nextSpeedShuffle then
		return
	end
	nextSpeedShuffle = os.clock() + 0.05
	local size = overlay.AbsoluteSize
	local reach = size.Magnitude / 2
	for _, line in speedLines do
		local angle = rng:NextNumber(0, math.pi * 2)
		local length = reach * rng:NextNumber(0.25, 0.55) * amount
		local distance = reach - length / 2 + reach * 0.05
		line.Position = UDim2.new(0.5, math.cos(angle) * distance, 0.5, math.sin(angle) * distance)
		line.Size = UDim2.fromOffset(length, rng:NextNumber(2, 9))
		line.Rotation = math.deg(angle)
	end
end

function Fx.confetti(count: number)
	local colors = { Color3.fromRGB(255, 90, 120), Color3.fromRGB(255, 210, 60), Color3.fromRGB(100, 230, 120), Color3.fromRGB(90, 190, 255), WHITE }
	for _ = 1, count do
		local bit = Instance.new("Frame")
		bit.Size = UDim2.fromOffset(rng:NextInteger(7, 14), rng:NextInteger(10, 18))
		bit.BackgroundColor3 = colors[rng:NextInteger(1, #colors)]
		bit.BorderSizePixel = 0
		bit.Rotation = rng:NextInteger(0, 360)
		bit.Position = UDim2.fromScale(rng:NextNumber(0.42, 0.58), rng:NextNumber(0.25, 0.35))
		bit.ZIndex = 8
		bit.Parent = overlay
		local x, y = rng:NextNumber(0.1, 0.9), rng:NextNumber(0.02, 0.4)
		tween(bit, 0.5, { Position = UDim2.fromScale(x, y), Rotation = bit.Rotation + 200 })
		task.delay(0.5, function()
			tween(bit, 1.6, { Position = UDim2.fromScale(x + rng:NextNumber(-0.05, 0.05), y + 0.7), Rotation = bit.Rotation + 400, BackgroundTransparency = 1 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		end)
		Debris:AddItem(bit, 2.2)
	end
end

local function emitterPart(position: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Position = position
	return part
end

-- Sparkle burst.
function Fx.burst(position: Vector3, color: Color3, count: number, speed: number, size: number)
	local part = emitterPart(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SPARK
	emitter.Color = ColorSequence.new(WHITE, color)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Lifetime = NumberRange.new(0.4, 0.9)
	emitter.Speed = NumberRange.new(speed * 0.5, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Drag = 3
	emitter.RotSpeed = NumberRange.new(-200, 200)
	emitter.Size = NumberSequence.new(size, 0)
	emitter.Enabled = false
	emitter.Parent = part
	part.Parent = folder
	emitter:Emit(count)
	Debris:AddItem(part, 1.2)
end

function Fx.dust(position: Vector3, color: Color3, count: number, size: number)
	local part = emitterPart(position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = SMOKE
	emitter.Color = ColorSequence.new(color)
	emitter.Transparency = NumberSequence.new(0.4, 1)
	emitter.Lifetime = NumberRange.new(0.5, 1)
	emitter.Speed = NumberRange.new(10, 26)
	emitter.SpreadAngle = Vector2.new(85, 85)
	emitter.Drag = 4
	emitter.Size = NumberSequence.new(size, size * 2)
	emitter.Enabled = false
	emitter.Parent = part
	part.Parent = folder
	emitter:Emit(count)
	Debris:AddItem(part, 1.2)
end

-- Chunks that fly out and shrink away.
function Fx.debris(position: Vector3, colors: { Color3 }, count: number, power: number, size: number, material: Enum.Material)
	for _ = 1, count do
		local chunk = Instance.new("Part")
		local edge = size * rng:NextNumber(0.4, 1.2)
		chunk.Size = Vector3.new(edge, edge * rng:NextNumber(0.4, 1), edge)
		chunk.Color = colors[rng:NextInteger(1, #colors)]
		chunk.Material = material
		chunk.CanCollide = false
		chunk.CanQuery = false
		chunk.CanTouch = false
		chunk.CastShadow = false
		chunk.CFrame = CFrame.new(position) * CFrame.Angles(rng:NextNumber(0, 6), rng:NextNumber(0, 6), 0)
		local direction = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(0.4, 1.5), rng:NextNumber(-1, 1)).Unit
		chunk.AssemblyLinearVelocity = direction * power * rng:NextNumber(0.5, 1.1)
		chunk.AssemblyAngularVelocity = rng:NextUnitVector() * 14
		chunk.Parent = folder
		task.delay(0.5, tween, chunk, 0.7, { Size = Vector3.one * 0.05 })
		Debris:AddItem(chunk, 1.3)
	end
end

local function groundDecal(texture: string): Decal
	local decal = Instance.new("Decal")
	decal.Texture = texture
	decal.Face = Enum.NormalId.Top
	return decal
end

-- Loaded up front, so the first landing already has its texture.
task.spawn(function()
	ContentProvider:PreloadAsync({ groundDecal(CRACKS) })
end)

-- Something heavy hits the ground: a white pop at the base, cracks racing out over scorched ground
-- and dust rolling out low. Everything stays on the ground.
function Fx.impact(ground: Vector3, scale: number)
	local pop = emitterPart(ground + Vector3.new(0, 1, 0))
	pop.Size = Vector3.new(5, 1, 5) * scale
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = SMOKE
	dust.Color = ColorSequence.new(Color3.fromRGB(236, 246, 214))
	dust.Transparency = NumberSequence.new(0.35, 1)
	dust.Lifetime = NumberRange.new(0.4, 0.8)
	dust.Shape = Enum.ParticleEmitterShape.Cylinder
	dust.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	dust.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	dust.Speed = NumberRange.new(30 * scale, 55 * scale)
	dust.Drag = 5
	dust.Size = NumberSequence.new(2.5 * scale, 5 * scale)
	dust.Enabled = false
	dust.Parent = pop
	local glow = Instance.new("ParticleEmitter")
	glow.Texture = SPARK
	glow.Color = ColorSequence.new(WHITE)
	glow.LightEmission = 1
	glow.LightInfluence = 0
	glow.Lifetime = NumberRange.new(0.16)
	glow.Speed = NumberRange.new(0)
	glow.Size = NumberSequence.new(16 * scale, 0)
	glow.ZOffset = 2
	glow.Enabled = false
	glow.Parent = pop
	pop.Parent = folder
	dust:Emit(22)
	glow:Emit(3)
	Debris:AddItem(pop, 1.2)

	for index, layer in IMPACT_LAYERS do
		local sheet = emitterPart(ground + Vector3.new(0, 0.04 * index, 0))
		sheet.Orientation = Vector3.new(0, rng:NextNumber(0, 360), 0)
		sheet.Size = Vector3.new(8, 0.05, 8) * scale
		local decal = groundDecal(layer.texture)
		decal.Color3 = layer.color
		decal.Transparency = layer.transparency
		decal.ZIndex = index
		decal.Parent = sheet
		sheet.Parent = folder
		tween(sheet, 0.14, { Size = Vector3.new(layer.studs * scale, 0.05, layer.studs * scale) })
		task.delay(IMPACT_SECONDS, tween, decal, 0.7, { Transparency = 1 })
		Debris:AddItem(sheet, IMPACT_SECONDS + 0.8)
	end
end

export type EggTrail = { core: Part, ribbon: Trail, fire: ParticleEmitter, sparks: ParticleEmitter }

-- Light ribbon, sparks and optional fire that follow the egg.
function Fx.eggTrail(): EggTrail
	local core = emitterPart(Vector3.zero)
	core.Name = "EggCore"
	core.Size = Vector3.new(4, 4, 4)
	local left = Instance.new("Attachment")
	left.Position = Vector3.new(-3.6, 0, 0)
	left.Parent = core
	local right = Instance.new("Attachment")
	right.Position = Vector3.new(3.6, 0, 0)
	right.Parent = core

	local ribbon = Instance.new("Trail")
	ribbon.Attachment0 = left
	ribbon.Attachment1 = right
	ribbon.Lifetime = 0.55
	ribbon.LightEmission = 1
	ribbon.LightInfluence = 0
	ribbon.FaceCamera = true
	ribbon.Transparency = NumberSequence.new(0.5, 1)
	ribbon.WidthScale = NumberSequence.new(0.75, 0.3)
	ribbon.Color = ColorSequence.new(WHITE, Color3.fromRGB(90, 230, 255))
	ribbon.Enabled = false
	ribbon.Parent = core

	local fire = Instance.new("ParticleEmitter")
	fire.Texture = FIRE
	fire.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 240, 120)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 120, 20)),
		ColorSequenceKeypoint.new(0.7, Color3.fromRGB(255, 20, 60)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(230, 30, 220)),
	})
	fire.LightEmission = 0.35
	fire.LightInfluence = 0
	fire.Size = NumberSequence.new(7, 2)
	fire.Transparency = NumberSequence.new(0.3, 1)
	fire.Lifetime = NumberRange.new(0.35, 0.7)
	fire.Speed = NumberRange.new(4, 10)
	fire.EmissionDirection = Enum.NormalId.Front -- away from the shell
	fire.SpreadAngle = Vector2.new(25, 25)
	fire.Rotation = NumberRange.new(0, 360)
	fire.Rate = 90
	fire.Enabled = false
	fire.Parent = core

	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = SPARK
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Size = NumberSequence.new(1.6, 0)
	sparks.Lifetime = NumberRange.new(0.4, 0.8)
	sparks.Speed = NumberRange.new(4, 12)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Rate = 40
	sparks.Enabled = false
	sparks.Parent = core

	core.Parent = folder
	return { core = core, ribbon = ribbon, fire = fire, sparks = sparks }
end

function Fx.dim(amount: number, seconds: number)
	tween(Lighting, seconds, { ExposureCompensation = baseExposure - amount })
end

function Fx.shake(power: number)
	if not GuiService.ReducedMotionEnabled then
		shakePower = math.max(shakePower, power)
	end
end

-- Camera offset for this frame. Call once per frame from whoever drives the camera.
function Fx.shakeOffset(delta: number): CFrame
	if shakePower < 0.01 then
		shakePower = 0
		return CFrame.identity
	end
	local power = shakePower
	shakePower *= math.exp(-6 * delta)
	return CFrame.new(rng:NextNumber(-1, 1) * power, rng:NextNumber(-1, 1) * power, 0)
		* CFrame.Angles(0, 0, rng:NextNumber(-1, 1) * power * 0.02)
end

-- While an egg hatches HatchShow owns the camera; the rest of the time shakes are added here.
RunService:BindToRenderStep("CameraShake", Enum.RenderPriority.Camera.Value + 1, function(delta)
	local camera = workspace.CurrentCamera
	if shakePower > 0 and camera.CameraType == Enum.CameraType.Custom then
		camera.CFrame *= Fx.shakeOffset(delta)
	end
end)

-- Quick zoom out and back.
function Fx.zoomPunch(amount: number)
	local camera = workspace.CurrentCamera
	if camera.CameraType ~= Enum.CameraType.Custom or GuiService.ReducedMotionEnabled then
		return
	end
	camera.FieldOfView = Fx.BASE_FOV + amount
	tween(camera, 0.45, { FieldOfView = Fx.BASE_FOV }, Enum.EasingStyle.Back)
end

-- Ring that races out across the ground.
function Fx.shockwave(position: Vector3, color: Color3, radius: number, seconds: number)
	local part = emitterPart(position + Vector3.new(0, 0.12, 0))
	part.Size = Vector3.new(radius * 2, 0.05, radius * 2)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 16
	gui.LightInfluence = 0
	gui.Brightness = 2
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(0.05, 0.05)
	ring.BackgroundTransparency = 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ring
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = 34
	stroke.Parent = ring
	ring.Parent = gui
	gui.Parent = part
	part.Parent = folder
	tween(ring, seconds, { Size = UDim2.fromScale(0.94, 0.94) })
	tween(stroke, seconds, { Thickness = 2, Transparency = 1 })
	Debris:AddItem(part, seconds + 0.1)
end

-- Words that pop up in the world, float and fade.
function Fx.worldText(position: Vector3, text: string, color: Color3, studs: number)
	local part = emitterPart(position)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(studs * 3, studs)
	gui.LightInfluence = 0
	gui.MaxDistance = 170
	local words = Kit.words(color, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.3, 0.3), Text = text })
	local stroke = words:FindFirstChildOfClass("UIStroke") :: any
	words.Parent = gui
	gui.Parent = part
	part.Parent = folder
	tween(words, 0.2, { Size = UDim2.fromScale(1, 1) }, Enum.EasingStyle.Back)
	tween(part, 0.95, { Position = position + Vector3.new(0, 5, 0) })
	task.delay(0.55, function()
		tween(words, 0.4, { TextTransparency = 1 })
		tween(stroke, 0.4, { Transparency = 1 })
	end)
	Debris:AddItem(part, 1)
end

-- Clovers tumbling down the screen.
function Fx.clovers(count: number)
	for _ = 1, count do
		local size = rng:NextInteger(40, 100)
		local clover = Instance.new("ImageLabel")
		clover.AnchorPoint = Vector2.new(0.5, 0.5)
		clover.BackgroundTransparency = 1
		clover.Size = UDim2.fromOffset(size, size)
		clover.Position = UDim2.fromScale(rng:NextNumber(0.03, 0.97), -0.1)
		clover.Rotation = rng:NextInteger(-60, 60)
		clover.Image = CLOVER
		clover.ZIndex = 7
		clover.Parent = overlay
		local pause, fall = rng:NextNumber(0, 1.1), rng:NextNumber(1.6, 2.8)
		task.delay(pause, tween, clover, fall, {
			Position = clover.Position + UDim2.fromScale(rng:NextNumber(-0.08, 0.08), 1.25),
			Rotation = clover.Rotation + rng:NextInteger(-260, 260),
		}, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
		Debris:AddItem(clover, pause + fall)
	end
end

-- Everything at once, for a purchase or a big moment. Power is about 1 (small) to 3 (huge).
function Fx.celebrate(ground: Vector3, color: Color3, power: number)
	Fx.shockwave(ground, color, 9 + 6 * power, 0.55)
	Fx.burst(ground + Vector3.new(0, 4, 0), color, math.floor(24 * power), 34 + 10 * power, 2.6)
	Fx.shake(0.5 * power)
	Fx.zoomPunch(5 * power)
	if power >= 1.5 then
		Fx.confetti(math.floor(16 * power))
		Fx.flash(color, 0.3, 0.4)
	end
end

-- Sparkles that hang around a rare animal. Level is its rarity, 1 to 6.
function Fx.aura(part: BasePart, color: Color3, level: number)
	if level < 3 then
		return
	end
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Aura"
	sparks.Texture = SPARK
	sparks.Color = ColorSequence.new(WHITE, color)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Shape = Enum.ParticleEmitterShape.Box
	sparks.Lifetime = NumberRange.new(0.8, 1.5)
	sparks.Speed = NumberRange.new(1, 4)
	sparks.RotSpeed = NumberRange.new(-90, 90)
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.5 + level * 0.25), NumberSequenceKeypoint.new(1, 0) })
	sparks.Rate = (level - 2) * 5
	sparks.Parent = part
	if level >= 5 then
		local glow = Instance.new("PointLight")
		glow.Color = color
		glow.Range = 16
		glow.Brightness = 1.5
		glow.Parent = part
		local smoke = sparks:Clone()
		smoke.Texture = SMOKE
		smoke.Color = ColorSequence.new(color)
		smoke.LightEmission = 0.6
		smoke.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.7), NumberSequenceKeypoint.new(1, 1) })
		smoke.Size = NumberSequence.new(4, 7)
		smoke.Rate = 5
		smoke.Parent = part
	end
end

return Fx
