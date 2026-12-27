--!strict
-- Input Action System bindings. Movement direction comes from the default player
-- scripts through Humanoid.MoveDirection, so WASD and thumbsticks work already.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerInput = {}

local function newAction(context: InputContext, name: string, keys: { Enum.KeyCode }): InputAction
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, key in keys do
		local binding = Instance.new("InputBinding")
		binding.Name = key.Name
		binding.KeyCode = key
		binding.Parent = action
	end
	action.Parent = context
	return action
end

local context = Instance.new("InputContext")
context.Name = "MovementContext"

PlayerInput.Grapple = newAction(context, "Grapple", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 })
PlayerInput.Jump = newAction(context, "MomentumJump", { Enum.KeyCode.Space, Enum.KeyCode.ButtonA })
PlayerInput.Respawn = newAction(context, "Respawn", { Enum.KeyCode.R, Enum.KeyCode.ButtonY })
PlayerInput.FreeMouse = newAction(context, "FreeMouse", { Enum.KeyCode.M })

function PlayerInput.start()
	context.Parent = ReplicatedStorage
end

return PlayerInput
