--!strict
-- The only server entry point.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require(ReplicatedStorage.Shared.Config)
local CharacterCollisions = require(ServerScriptService.Services.CharacterCollisions)
local CheckpointService = require(ServerScriptService.Services.CheckpointService)

workspace.Gravity = Config.Gravity

CharacterCollisions.start()
CheckpointService.start()
