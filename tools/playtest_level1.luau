-- Plays Level 1 from the start platform to the finish using real input actions.
-- Run during a playtest, in the CLIENT datamodel (execute_luau, or the client command bar).
-- Returns a log. "FINISHED" means the course can be completed with the current tuning.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local root = character:WaitForChild("HumanoidRootPart")
local context = ReplicatedStorage:WaitForChild("MovementContext")
local level = workspace:WaitForChild("Level1")

local lines, startTime = {}, os.clock()
local function log(text)
	local p, v = root.Position, root.AssemblyLinearVelocity
	table.insert(lines, string.format("%6.2f %-22s pos(%.0f, %.0f, %.0f) speed %.0f", os.clock() - startTime, text, p.X, p.Y, p.Z, v.Magnitude))
end

local function bind(name)
	local binding = Instance.new("InputBinding")
	binding.Type = Enum.InputBindingType.Scriptable
	binding.Parent = context[name]
	return binding
end
local jump, grapple = bind("MomentumJump"), bind("Grapple")

local FORWARD = Vector3.new(0, 0, -1)
local move, aimAt = Vector3.zero, Vector3.new(0, 0, -5000)
RunService:BindToRenderStep("BotCamera", Enum.RenderPriority.Camera.Value - 1, function()
	local camera = workspace.CurrentCamera
	local offset = aimAt - root.Position
	local direction = Vector3.new(offset.X, 0, offset.Z).Unit + Vector3.yAxis * 0.2 -- a nearly level view
	camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, direction.Unit)
end)
RunService:BindToRenderStep("BotMove", Enum.RenderPriority.Character.Value + 1, function()
	player:Move(move, false)
end)

local function mode()
	return character:GetAttribute("MoveMode")
end
local modeChanged = character:GetAttributeChangedSignal("MoveMode"):Connect(function()
	log("-> " .. mode())
end)

local function waitFor(condition, timeout, what)
	local began = os.clock()
	while os.clock() - began < timeout do
		if condition() then
			return
		end
		task.wait()
	end
	error("timed out: " .. what)
end
local function past(z)
	return function()
		return root.Position.Z < -z
	end
end
local function isMode(name)
	return function()
		return mode() == name
	end
end
local function tapJump()
	jump:Fire(true)
	task.wait(0.08)
	jump:Fire(false)
end
local function toward(x, z)
	return (Vector3.new(x, 0, -z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Unit
end
local function walkTo(x, z)
	waitFor(function()
		move = toward(x, z)
		return (root.Position - Vector3.new(x, root.Position.Y, -z)).Magnitude < 1
	end, 6, `walk to {x}, {z}`)
	move = Vector3.zero
	task.wait(0.2)
end
local function swing(name, releaseAfter)
	local anchor = level[name]
	aimAt = anchor.Position
	waitFor(function()
		grapple:Fire(true)
		task.wait(0.1)
		if mode() == "Swing" then
			return true
		end
		grapple:Fire(false)
		task.wait(0.03)
		return false
	end, 2, "attach to " .. name)
	waitFor(function()
		return root.Position.Z < anchor.Position.Z - releaseAfter and root.AssemblyLinearVelocity.Y > 0
	end, 4, "swing past " .. name)
	grapple:Fire(false)
	task.wait(0.05)
	aimAt = Vector3.new(0, 0, -5000)
end
local function rest(name)
	waitFor(isMode("Ground"), 4, "land on " .. name)
	move = Vector3.zero
	task.wait(0.5)
	local want, got = level[name]:GetAttribute("Order"), player:GetAttribute("CheckpointOrder")
	log(`reached {name} ({got})`)
	assert(want == got, `expected checkpoint {want} at {name}, have {got}`)
end

local ok, problem = pcall(function()
	waitFor(isMode("Ground"), 5, "first landing")
	assert(root.Position.Z > -24, "start the playtest fresh: not on the start platform")

	move = FORWARD
	waitFor(past(20), 4, "run-up")
	tapJump()
	swing("Swing1", 20)
	rest("Rest1")

	move = FORWARD
	waitFor(past(126), 4, "run-up")
	tapJump()
	swing("Swing2a", 14)
	swing("Swing2b", 14)
	swing("Swing2c", 14)
	move = toward(0, 345)
	rest("Rest2")

	walkTo(0, 322)
	move = FORWARD
	jump:Fire(true) -- hold to hop and build speed down the runway
	waitFor(past(430), 8, "hop down the runway")
	jump:Fire(false)
	for _, edge in { 460, 509, 558 } do -- then one jump near each edge
		waitFor(function()
			return mode() == "Ground" and root.Position.Z < -(edge - 4)
		end, 3, `reach the edge at {edge}`)
		tapJump()
	end
	rest("Rest3")

	walkTo(4, 610)
	move = FORWARD
	waitFor(past(624), 4, "run-up")
	tapJump()
	waitFor(isMode("WallRun"), 1, "right wall-run")
	waitFor(past(672), 3, "end of right wall")
	tapJump()
	waitFor(function()
		return mode() == "WallRun" and root.Position.X < 0
	end, 2, "left wall-run")
	waitFor(past(728), 3, "end of left wall")
	tapJump()
	rest("Rest4")

	walkTo(4, 768)
	move = FORWARD
	waitFor(past(784), 4, "run-up")
	tapJump()
	waitFor(isMode("WallRun"), 1, "combo wall-run")
	waitFor(past(822), 3, "end of combo wall")
	tapJump()
	swing("ComboSwing1", 14)
	swing("ComboSwing2", 14)
	move = toward(0, 1005)
	rest("Finish")
	assert(player:GetAttribute("Stage") == 2, "finish did not advance the stage")
	log("FINISHED")
end)
if not ok then
	log("FAILED: " .. tostring(problem))
end

modeChanged:Disconnect()
jump:Fire(false)
grapple:Fire(false)
jump:Destroy()
grapple:Destroy()
RunService:UnbindFromRenderStep("BotCamera")
RunService:UnbindFromRenderStep("BotMove")
return table.concat(lines, "\n")
