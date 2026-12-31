--!strict
-- Drives characters without uploaded animations: arms that lift and carry, and standing the local
-- character somewhere while an egg hatches.

local RunService = game:GetService("RunService")

export type Body = {
	stand: (feet: Vector3, lookAt: Vector3) -> (),
	release: (feet: Vector3, facing: Vector3) -> (),
}

type ArmPose = { angle: number, spread: number, lean: number }
type Joints = { found: { [string]: any }, readAt: number }

local READ_GAP = 1 -- seconds before looking again for joints that weren't there

local Body = {}

local arms: { [Model]: ArmPose } = {}
local jointCache: { [Model]: Joints } = {}

-- R15 joints are AnimationConstraints on current avatars and Motor6Ds on older rigs. A character that is
-- still loading, or changes its look, gets new ones.
local function jointsOf(character: Model): { [string]: any }
	local cached = jointCache[character]
	local now = os.clock()
	if cached then
		local shoulder = cached.found.LeftShoulder
		if (shoulder and shoulder.Parent) or now - cached.readAt < READ_GAP then
			return cached.found
		end
	else
		character.Destroying:Once(function()
			jointCache[character] = nil
			arms[character] = nil
		end)
	end
	local found = {}
	for _, descendant in character:GetDescendants() do
		if descendant:IsA("AnimationConstraint") or descendant:IsA("Motor6D") then
			found[descendant.Name] = descendant
		end
	end
	jointCache[character] = { found = found, readAt = now }
	return found
end

local function set(joints: { [string]: any }, name: string, transform: CFrame)
	local joint = joints[name]
	if joint then
		joint.Transform = transform
	end
end

-- Runs after the Animator each frame, so these win over the walk cycle.
RunService.PreSimulation:Connect(function()
	for character, pose in arms do
		local joints = jointsOf(character)
		set(joints, "LeftShoulder", CFrame.Angles(pose.angle, 0, -pose.spread))
		set(joints, "RightShoulder", CFrame.Angles(pose.angle, 0, pose.spread))
		set(joints, "Waist", CFrame.Angles(-pose.lean, 0, 0))
	end
end)

-- angle: 90 degrees is straight ahead, 180 is overhead. Pass nil to let go.
function Body.setArms(character: Model, pose: ArmPose?)
	arms[character] = pose :: any
end

-- Takes over the local character. Returns nil if there is no living one.
function Body.take(player: Player): Body?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character == nil or humanoid == nil or root == nil or humanoid.Health <= 0 then
		return nil
	end

	local walkSpeed, jumpHeight, jumpPower = humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower
	humanoid.WalkSpeed = 0
	humanoid.JumpHeight = 0
	humanoid.JumpPower = 0
	humanoid.AutoRotate = false
	local target = root.CFrame

	-- From the feet to the middle of a standing body.
	local function height(): number
		return humanoid.HipHeight + root.Size.Y / 2
	end

	-- Hold the character in place against gravity; it stays unanchored so others see it move.
	local holding = RunService.Heartbeat:Connect(function()
		if root.Parent then
			root.CFrame = target
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
		end
	end)

	local body = {}

	function body.stand(feet: Vector3, lookAt: Vector3)
		local position = feet + Vector3.new(0, height(), 0)
		target = CFrame.lookAt(position, Vector3.new(lookAt.X, position.Y, lookAt.Z))
	end

	function body.release(feet: Vector3, facing: Vector3)
		holding:Disconnect()
		Body.setArms(character, nil)
		if root.Parent then
			local position = feet + Vector3.new(0, height() + 0.2, 0)
			root.CFrame = CFrame.lookAt(position, position + facing)
		end
		humanoid.WalkSpeed = walkSpeed
		humanoid.JumpHeight = jumpHeight
		humanoid.JumpPower = jumpPower
		humanoid.AutoRotate = true
	end
	return body
end

return Body
