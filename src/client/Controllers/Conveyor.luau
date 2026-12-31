--!strict
-- The fast belt that runs past every pen's gate. Invisible floor pieces carry the local player along,
-- and arrows slide around the loop at the same speed.

local RunService = game:GetService("RunService")

local SPEED = 45 -- studs per second
local BENDS = 24 -- floor pieces in each round end
local ARROW_GAP = 10
local ARROW_COLOR = Color3.fromRGB(255, 176, 40)
local ARROW_LIFT = 0.03

local Conveyor = {}

local function decorPart(name: string, size: Vector3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Size = size
	part.TopSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function Conveyor.start()
	local model = workspace:WaitForChild("Map"):WaitForChild("Conveyor")
	local half = model:GetAttribute("HalfLength") :: number
	local radius = model:GetAttribute("Radius") :: number
	local width = model:GetAttribute("Width") :: number
	local top = model:GetAttribute("Top") :: number
	local bend = math.pi * radius
	local length = half * 4 + bend * 2

	-- The middle of the belt that far around the loop, facing the way it moves.
	local function along(distance: number): CFrame
		distance %= length
		if distance < half * 2 then
			return CFrame.new(-half + distance, top, radius) * CFrame.Angles(0, -math.pi / 2, 0)
		end
		distance -= half * 2
		if distance < bend then
			local angle = distance / radius
			return CFrame.new(half, top, 0) * CFrame.Angles(0, angle, 0) * CFrame.new(0, 0, radius) * CFrame.Angles(0, -math.pi / 2, 0)
		end
		distance -= bend
		if distance < half * 2 then
			return CFrame.new(half - distance, top, -radius) * CFrame.Angles(0, math.pi / 2, 0)
		end
		local angle = (distance - half * 2) / radius
		return CFrame.new(-half, top, 0) * CFrame.Angles(0, math.pi + angle, 0) * CFrame.new(0, 0, radius) * CFrame.Angles(0, -math.pi / 2, 0)
	end

	local folder = Instance.new("Folder")
	folder.Name = "Conveyor"

	local function addFloor(middle: number, size: number)
		local place = along(middle)
		local floor = decorPart("Floor", Vector3.new(width, 0.4, size), folder)
		floor.CFrame = place * CFrame.new(0, -0.2, 0)
		floor.Transparency = 1
		floor.CanCollide = true
		floor.AssemblyLinearVelocity = place.LookVector * SPEED
	end
	addFloor(half, half * 2)
	addFloor(half * 3 + bend, half * 2)
	local piece = bend / BENDS
	for index = 1, BENDS do
		addFloor(half * 2 + (index - 0.5) * piece, piece * (radius + width / 2) / radius)
		addFloor(half * 4 + bend + (index - 0.5) * piece, piece * (radius + width / 2) / radius)
	end

	local count = math.floor(length / ARROW_GAP)
	local parts: { BasePart } = {}
	for _ = 1, count * 2 do
		local bar = decorPart("Arrow", Vector3.new(0.9, 0.1, 3.6), folder)
		bar.Color = ARROW_COLOR
		bar.Material = Enum.Material.SmoothPlastic
		table.insert(parts, bar)
	end
	folder.Parent = workspace

	local places = table.create(#parts)
	RunService.PreRender:Connect(function()
		local moved = workspace:GetServerTimeNow() * SPEED % length
		for index = 1, count do
			local place = along(moved + (index - 1) * length / count)
			places[index * 2 - 1] = place * CFrame.new(-1.15, ARROW_LIFT, 0) * CFrame.Angles(0, math.rad(-45), 0)
			places[index * 2] = place * CFrame.new(1.15, ARROW_LIFT + 0.01, 0) * CFrame.Angles(0, math.rad(45), 0)
		end
		workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return Conveyor
