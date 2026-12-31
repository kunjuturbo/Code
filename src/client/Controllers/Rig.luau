--!strict
-- Animates the animal pack without animation assets. It works out which bones are legs, wings,
-- tail and head from where they sit, then swings them with sine waves.

export type Joint = { bone: Bone, rest: CFrame, phase: number, side: number }

export type Rig = {
	model: Model,
	mesh: MeshPart,
	legs: { Joint },
	wings: { Joint },
	tail: { Joint },
	head: { Joint },
}

local Rig = {}

local function meshOf(model: Instance): MeshPart
	return model:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart
end

function Rig.new(model: Model): Rig
	local mesh = meshOf(model)
	local toMesh = mesh.CFrame:Inverse()
	local rests: { [Bone]: CFrame } = {}
	local low, high = math.huge, -math.huge
	for _, bone in mesh:GetDescendants() do
		if bone:IsA("Bone") then
			local rest = toMesh * bone.WorldCFrame
			rests[bone] = rest
			low = math.min(low, rest.Y)
			high = math.max(high, rest.Y)
		end
	end

	local span = math.max(high - low, 0.01)
	local center = math.max(mesh.Size.X, mesh.Size.Z * 0.4) * 0.04
	local function isCentral(instance: Instance?): boolean
		local rest = rests[instance :: Bone]
		return rest == nil or math.abs(rest.X) < center
	end

	local rig: Rig = { model = model, mesh = mesh, legs = {}, wings = {}, tail = {}, head = {} }
	local backLegZ, frontLegZ = -math.huge, math.huge

	for bone, rest in rests do
		if isCentral(bone) or not isCentral(bone.Parent) then
			continue
		end
		local lowest = rest.Y
		for _, child in bone:GetDescendants() do
			if rests[child :: Bone] then
				lowest = math.min(lowest, rests[child :: Bone].Y)
			end
		end
		local joint: Joint = { bone = bone, rest = rest.Rotation, phase = 0, side = math.sign(rest.X) }
		if lowest <= low + span * 0.2 and rest.Y - lowest > span * 0.12 then
			table.insert(rig.legs, joint)
			backLegZ = math.max(backLegZ, rest.Z)
			frontLegZ = math.min(frontLegZ, rest.Z)
		else
			table.insert(rig.wings, joint)
		end
	end

	-- Diagonal pairs step together: front-left with back-right.
	local middleZ = (backLegZ + frontLegZ) / 2
	for _, leg in rig.legs do
		local isBack = rests[leg.bone].Z >= middleZ
		leg.phase = if (leg.side > 0) == isBack then 0 else math.pi
	end

	local tailStart = if #rig.legs > 0 then backLegZ + 0.02 * mesh.Size.Z else 0
	local headStart = if #rig.legs > 0 then frontLegZ - 0.02 * mesh.Size.Z else -math.huge
	for bone, rest in rests do
		if isCentral(bone) then
			if rest.Z > tailStart then
				table.insert(rig.tail, { bone = bone, rest = rest.Rotation, phase = rest.Z / mesh.Size.Z * 4, side = 1 })
			elseif rest.Z < headStart then
				table.insert(rig.head, { bone = bone, rest = rest.Rotation, phase = 0, side = 1 })
			end
		end
	end
	return rig
end

-- Rotates a bone around the model's axes rather than its own.
local function turn(joint: Joint, x: number, y: number, z: number)
	joint.bone.Transform = joint.rest:Inverse() * CFrame.Angles(x, y, z) * joint.rest
end

-- moving: 0 stands still, 1 walks. Returns how high the body should bob, 0 to 1.
function Rig.pose(rig: Rig, clock: number, moving: number): number
	local stride = clock * 9
	for _, leg in rig.legs do
		turn(leg, math.sin(stride + leg.phase) * 0.55 * moving, 0, 0)
	end
	local flap = math.sin(clock * (4 + 5 * moving))
	for _, wing in rig.wings do
		turn(wing, 0, 0, wing.side * (0.1 + 0.3 * flap))
	end
	for _, link in rig.tail do
		turn(link, 0, math.sin(clock * 3 - link.phase) * 0.16, 0)
	end
	for _, neck in rig.head do
		turn(neck, math.sin(clock * 2) * 0.06, math.sin(clock * 0.9) * 0.08, 0)
	end
	return math.abs(math.sin(stride)) * moving
end

-- Scales so the animal fits a target size. Long animals count length at a discount.
function Rig.fit(model: Model, target: number)
	local size = meshOf(model).Size
	local current = math.max(size.Y, size.X * 0.6, size.Z * 0.6)
	model:ScaleTo(model:GetScale() * target / current)
end

-- Stands the animal on a floor point. Mesh centers vary, so this uses the mesh's own height.
function Rig.place(rig: Rig, floor: CFrame)
	rig.mesh.CFrame = floor * CFrame.new(0, rig.mesh.Size.Y / 2, 0)
end

return Rig
