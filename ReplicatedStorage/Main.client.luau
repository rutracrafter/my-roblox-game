--!strict
-- The only client entry point. Everything else is a module.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

if not game:IsLoaded() then
	game.Loaded:Wait()
end

local Client = ReplicatedStorage:WaitForChild("Client")

local PlayerInput = require(Client:WaitForChild("PlayerInput"))
local AimCamera = require(Client:WaitForChild("AimCamera"))
local MovementController = require(Client:WaitForChild("MovementController"))
local Hud = require(Client:WaitForChild("Hud"))

PlayerInput.start()
AimCamera.start()
MovementController.start()
Hud.start()
