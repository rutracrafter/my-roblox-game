--!strict
-- Keeps the mouse locked to the centre so the crosshair is always where you aim.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local PlayerInput = require(script.Parent.PlayerInput)

local AimCamera = {}

local START_PITCH = math.rad(10)

local mouseFree = false

function AimCamera.start()
	local player = Players.LocalPlayer
	player.CameraMinZoomDistance = 14
	player.CameraMaxZoomDistance = 22

	PlayerInput.FreeMouse.Pressed:Connect(function()
		mouseFree = not mouseFree
		if mouseFree then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		end
	end)

	-- The default camera script resets MouseBehavior every frame, so set it after.
	RunService:BindToRenderStep("AimCamera", Enum.RenderPriority.Camera.Value + 1, function()
		if not mouseFree and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
			UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		end
	end)
end

-- Points the camera along the course, tilted up a little so the first anchor is in view.
function AimCamera.face(direction: Vector3)
	local camera = workspace.CurrentCamera
	local look = direction + Vector3.yAxis * math.tan(START_PITCH)
	camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, look)
end

-- The ray the player is aiming along.
function AimCamera.getAim(): (Vector3, Vector3)
	local cframe = workspace.CurrentCamera.CFrame
	return cframe.Position, cframe.LookVector
end

return AimCamera
