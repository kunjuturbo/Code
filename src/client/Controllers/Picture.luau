--!strict
-- A still picture of a 3D model for UI, seen a little from the side.

local Kit = require(script.Parent.Kit)

local FIELD_OF_VIEW = 25

local Picture = {}

function Picture.new(model: Model, mesh: MeshPart, parent: Instance): ViewportFrame
	local view = Kit.make("ViewportFrame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(225, 225, 232), LightColor = Color3.new(1, 1, 1), LightDirection = Vector3.new(0.6, -1, 0.8), ZIndex = 2, Parent = parent })
	mesh.CFrame = CFrame.identity
	model.Parent = view
	local reach = math.max(mesh.Size.Y, mesh.Size.X * 0.75, mesh.Size.Z * 0.65) * 1.2
	local camera = Instance.new("Camera")
	camera.FieldOfView = FIELD_OF_VIEW
	camera.CFrame = CFrame.lookAt(Vector3.new(-0.75, 0.35, -1).Unit * reach / 2 / math.tan(math.rad(FIELD_OF_VIEW / 2)), Vector3.zero)
	camera.Parent = view
	view.CurrentCamera = camera
	return view
end

return Picture
