--!strict
-- Decides which checkpoint each player has reached. Clients never report progress.
--
-- Checkpoints are parts tagged "Checkpoint" with attributes:
--   Stage (number): the stage a player is on once they reach it
--   Order (number): position within that stage, starting at 1
--   KillDrop (number, optional): overrides Config.KillDrop for falls after this checkpoint
-- Stage starts and mid-stage rest platforms work the same way; a stage start is
-- simply the first checkpoint carrying a new Stage number.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local CheckpointService = {}

local CHECK_INTERVAL = 0.1
local STAND_HEIGHT = 14 -- the character's centre must be within this height above the pad. Covers a hop, so fast players can't skip one
local SPAWN_HEIGHT = 5

local function getOrder(checkpoint: BasePart): number
	return checkpoint:GetAttribute("Order") :: number? or 0
end

local function getStage(checkpoint: BasePart): number
	return checkpoint:GetAttribute("Stage") :: number? or 1
end

local function isFurther(checkpoint: BasePart, stage: number, order: number): boolean
	local checkpointStage = getStage(checkpoint)
	return checkpointStage > stage or (checkpointStage == stage and getOrder(checkpoint) > order)
end

local function getCheckpoints(): { BasePart }
	local checkpoints = {}
	for _, instance in CollectionService:GetTagged(Config.CheckpointTag) do
		if instance:IsA("BasePart") and instance:IsDescendantOf(workspace) then
			table.insert(checkpoints, instance)
		end
	end
	table.sort(checkpoints, function(a, b)
		return isFurther(b, getStage(a), getOrder(a))
	end)
	return checkpoints
end

local function isStandingOn(position: Vector3, checkpoint: BasePart): boolean
	local offset = checkpoint.CFrame:PointToObjectSpace(position)
	local half = checkpoint.Size / 2
	return math.abs(offset.X) <= half.X
		and math.abs(offset.Z) <= half.Z
		and offset.Y > 0
		and offset.Y <= half.Y + STAND_HEIGHT
end

local function reach(player: Player, checkpoint: BasePart)
	player:SetAttribute("CheckpointOrder", getOrder(checkpoint))
	player:SetAttribute("Stage", getStage(checkpoint))
	local killDrop = checkpoint:GetAttribute("KillDrop") :: number? or Config.KillDrop
	player:SetAttribute("KillY", checkpoint.Position.Y - killDrop)
	player:SetAttribute("RespawnCFrame", checkpoint.CFrame * CFrame.new(0, checkpoint.Size.Y / 2 + SPAWN_HEIGHT, 0))
end

local function onPlayer(player: Player)
	local first = getCheckpoints()[1]
	if first then
		reach(player, first)
	end
	local function onCharacter(character: Model)
		local spawnCFrame = player:GetAttribute("RespawnCFrame")
		if typeof(spawnCFrame) == "CFrame" then
			character:WaitForChild("HumanoidRootPart")
			task.wait() -- let Roblox finish its own spawn placement first
			character:PivotTo(spawnCFrame)
		end
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		onCharacter(player.Character)
	end
end

local function checkPlayers()
	local checkpoints = getCheckpoints()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			continue
		end
		for _, checkpoint in checkpoints do
			local stage = player:GetAttribute("Stage") :: number? or 0
			local order = player:GetAttribute("CheckpointOrder") :: number? or 0
			if isFurther(checkpoint, stage, order) and isStandingOn(root.Position, checkpoint) then
				reach(player, checkpoint)
			end
		end
	end
end

function CheckpointService.start()
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed >= CHECK_INTERVAL then
			elapsed = 0
			checkPlayers()
		end
	end)
end

return CheckpointService
