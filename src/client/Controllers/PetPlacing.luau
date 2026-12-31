--!strict
-- Placing animals by clicking. With one in your hands, a click puts it in your pen where you clicked.
-- With empty hands, a click on one of your animals picks it up. In a full pen they trade places.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("MergeGame").Shared.Config)
local Arrow = require(script.Parent.Arrow)
local HatchShow = require(script.Parent.HatchShow)
local Hud = require(script.Parent.Hud)
local Kit = require(script.Parent.Kit)
local PetView = require(script.Parent.PetView)
local Track = require(script.Parent.Track)
local Window = require(script.Parent.Window)

local AFTER_GRAB = 0.35 -- so the click that ends the hatching show doesn't place it too

local PetPlacing = {}

local player = Players.LocalPlayer
local remote = ReplicatedStorage.MergeGame.Remotes.Pet
local grabbedAt = 0

local hoverPart = Kit.make("Part", { Name = "PetHover", Size = Vector3.one, Transparency = 1, Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false })
local hoverGui = Kit.make("BillboardGui", { Size = UDim2.fromScale(10, 1.5), LightInfluence = 0, Parent = hoverPart })
local hoverWords = Kit.words(Color3.new(1, 1, 1), { Size = UDim2.fromScale(1, 1), Parent = hoverGui })

local function fullText(): string
	local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
	return `Pen full! {if isTouch then "Tap" else "Click"} a pet to swap!`
end

local function pen(): any
	return workspace.Map.Pens:FindFirstChild(player:GetAttribute("Pen") or "")
end

function PetPlacing.hasRoom(): boolean
	return (player:GetAttribute("Pets") or 0) < (player:GetAttribute("PetRoom") or 0)
end

-- The middle of the part of the pen where animals go.
function PetPlacing.middle(): Vector3?
	local own = pen()
	return if own then own.PetFloor.Position else nil
end

local function isInPen(): boolean
	local own, character = pen(), player.Character
	if own == nil or character == nil then
		return false
	end
	local at = own.Origin.CFrame:PointToObjectSpace(character:GetPivot().Position)
	return math.abs(at.X) < 27 and at.Z > -1 and at.Z < own:GetAttribute("Rows") * 10 + 1
end

-- Where a line from the camera meets the floor, measured from the gate. The middle if it misses.
local function floorSpot(ray: Ray): Vector3
	local origin = pen().Origin.CFrame
	local distance = if ray.Direction.Y < -0.01 then (Config.FLOOR_Y - ray.Origin.Y) / ray.Direction.Y else 1e3
	return origin:PointToObjectSpace(if distance < 1e3 then ray.Origin + ray.Direction * distance else PetPlacing.middle() :: Vector3)
end

local function click(ray: Ray)
	if HatchShow.isPlaying() or Window.isAnyOpen() or os.clock() - grabbedAt < AFTER_GRAB then
		return
	end
	local pet = PetView.under(ray)
	local isHolding = player:GetAttribute("Holding") ~= nil
	if not isHolding and pet == nil then
		return
	elseif not isInPen() then
		Hud.popup("Go to your pen!", Kit.RED)
		Track.blocked("Not in pen")
	elseif not isHolding then
		remote:FireServer("PickUp", pet)
	elseif PetPlacing.hasRoom() then
		remote:FireServer("Place", floorSpot(ray))
	elseif pet then
		remote:FireServer("Swap", pet)
	else
		Hud.popup(fullText(), Kit.RED)
		Track.blocked("Pen full")
	end
end

-- What a click on the animal under the mouse would do.
local function updateHover()
	local pet: Instance? = nil
	local isHolding = player:GetAttribute("Holding") ~= nil
	local isMouse = UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
	if isMouse and not HatchShow.isPlaying() and not Window.isAnyOpen() and not (isHolding and PetPlacing.hasRoom()) and isInPen() then
		local at = UserInputService:GetMouseLocation()
		pet = PetView.under(workspace.CurrentCamera:ViewportPointToRay(at.X, at.Y))
	end
	local top = if pet then PetView.topOf(pet) else nil
	hoverPart.Parent = if top then workspace else nil
	if top then
		hoverPart.Position = top + Vector3.new(0, 5, 0)
		hoverWords.Text = if isHolding then "Click to swap" else "Click to pick up"
	end
end

function PetPlacing.start()
	player:GetAttributeChangedSignal("Holding"):Connect(function()
		grabbedAt = os.clock()
		if player:GetAttribute("Holding") and not PetPlacing.hasRoom() then
			Hud.popup(fullText(), Color3.fromRGB(255, 205, 40))
		end
	end)
	UserInputService.InputBegan:Connect(function(input, isHandled)
		if isHandled then
			return
		end
		local camera = workspace.CurrentCamera
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			click(camera:ScreenPointToRay(input.Position.X, input.Position.Y))
		elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
			-- A controller points with the middle of the screen.
			click(camera:ViewportPointToRay(camera.ViewportSize.X / 2, camera.ViewportSize.Y / 2))
		end
	end)
	UserInputService.TouchTapInWorld:Connect(function(position, isHandled)
		if not isHandled then
			-- Unlike a mouse click, a tap is measured from the very top, over Roblox's top bar.
			click(workspace.CurrentCamera:ViewportPointToRay(position.X, position.Y))
		end
	end)
	local isPointing = false
	RunService.PreRender:Connect(function()
		updateHover()
		if not player:GetAttribute("TutorialDone") then
			return -- the tutorial has the arrow
		end
		local character, middle = player.Character, PetPlacing.middle()
		local shouldPoint = player:GetAttribute("Holding") ~= nil and PetPlacing.hasRoom() and character ~= nil and middle ~= nil and not HatchShow.isPlaying()
		if shouldPoint then
			Arrow.show((character :: Model):GetPivot().Position, middle :: Vector3, "Place here")
		elseif isPointing then
			Arrow.hide()
		end
		isPointing = shouldPoint
	end)
end

return PetPlacing
