--!strict
-- Placeholder HUD: crosshair, grapple marker, speed, stage and controls.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MovementController = require(script.Parent.MovementController)

local Hud = {}

local READY = Color3.fromRGB(90, 230, 140)
local EDGE = 40 -- keep the marker this many pixels inside the screen
local IDLE = Color3.fromRGB(255, 255, 255)

local function label(parent: Instance, name: string, position: UDim2, anchor: Vector2, size: number): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.AnchorPoint = anchor
	text.Position = position
	text.AutomaticSize = Enum.AutomaticSize.XY
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.GothamBold
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.6
	text.TextSize = size
	text.Text = ""
	text.Parent = parent
	return text
end

local function dot(parent: Instance, name: string, size: number, filled: boolean): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size, size)
	frame.BackgroundTransparency = if filled then 0 else 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = if filled then 1 else 3
	stroke.Color = if filled then Color3.new(0, 0, 0) else READY
	stroke.Parent = frame
	frame.Parent = parent
	return frame
end

function Hud.start()
	local player = Players.LocalPlayer
	local gui = Instance.new("ScreenGui")
	gui.Name = "Hud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None -- so the crosshair is the true viewport centre

	local crosshair = dot(gui, "Crosshair", 6, true)
	local marker = dot(gui, "GrappleMarker", 26, false)
	local speed = label(gui, "Speed", UDim2.new(0.5, 0, 1, -70), Vector2.new(0.5, 1), 28)
	local stage = label(gui, "Stage", UDim2.new(1, -30, 0, 70), Vector2.new(1, 0), 24)
	local help = label(gui, "Help", UDim2.new(0.5, 0, 1, -30), Vector2.new(0.5, 1), 16)
	help.Text = "Hold click: swing   |   Space: jump, wall-jump (jump as you land to keep speed)   |   R: last checkpoint   |   M: free mouse"
	gui.Parent = player:WaitForChild("PlayerGui")

	local function showStage()
		stage.Text = `Stage {player:GetAttribute("Stage") or 1}`
	end
	player:GetAttributeChangedSignal("Stage"):Connect(showStage)
	showStage()

	RunService.RenderStepped:Connect(function()
		speed.Text = tostring(math.round(MovementController.getSpeed()))
		local target = MovementController.getTarget()
		crosshair.BackgroundColor3 = if target then READY else IDLE
		marker.Visible = false
		if target then
			-- An off-screen target pins the marker to the edge, pointing the way.
			local camera = workspace.CurrentCamera
			local screen = camera:WorldToViewportPoint(target.point)
			local size = camera.ViewportSize
			marker.Visible = screen.Z > 0
			marker.Position = UDim2.fromOffset(
				math.clamp(screen.X, EDGE, math.max(size.X - EDGE, EDGE)),
				math.clamp(screen.Y, EDGE, math.max(size.Y - EDGE, EDGE))
			)
		end
	end)
end

return Hud
