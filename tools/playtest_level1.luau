-- Plays Level 1 from start to finish through the real input actions, and reports what happened.
-- Run on the CLIENT during a playtest (execute_luau with datamodel_type "Client").
-- Steers like a player: turns the camera and holds keys relative to it.
-- The last line must be FINISHED.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local root = character:WaitForChild("HumanoidRootPart")
local context = ReplicatedStorage:WaitForChild("MovementContext")
local level = workspace:WaitForChild("Level1")
task.wait(1.5)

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

-- `heading` is the x, z the camera faces; `forward` whether W is held.
local heading, forward = Vector2.new(0, 1e5), false
local function look()
	local offset = Vector3.new(heading.X, 0, -heading.Y) - root.Position
	return Vector3.new(offset.X, 0, offset.Z).Unit
end
RunService:BindToRenderStep("BotCamera", Enum.RenderPriority.Camera.Value - 1, function()
	local camera = workspace.CurrentCamera
	camera.CFrame = CFrame.lookAlong(camera.CFrame.Position, (look() + Vector3.yAxis * 0.2).Unit)
end)
RunService:BindToRenderStep("BotMove", Enum.RenderPriority.Character.Value + 1, function()
	player:Move(if forward then look() else Vector3.zero, false)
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
		return -root.Position.Z > z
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
local function face(x, z)
	heading, forward = Vector2.new(x, z), true
end
local function walkTo(x, z)
	face(x, z)
	waitFor(function()
		return (root.Position - Vector3.new(x, root.Position.Y, -z)).Magnitude < 1.5
	end, 8, `walk to {x}, {z}`)
	forward = false
	heading = Vector2.new(0, 1e5)
	task.wait(0.2)
end
-- Aims at x, z and holds grapple until it attaches, then steers for exitX, exitZ and lets
-- go on the way up, `releaseAfter` studs beyond the anchor point.
local function swing(name, x, z, releaseAfter, exitX, exitZ)
	face(x, z)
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
	local anchor = root:FindFirstChildOfClass("RopeConstraint").Attachment1
	log(`{name}: rope to {anchor.Parent.Name}`)
	local anchorZ = -anchor.WorldPosition.Z
	face(exitX, exitZ)
	waitFor(function()
		return -root.Position.Z > anchorZ + releaseAfter and root.AssemblyLinearVelocity.Y > 0
	end, 4, "swing past " .. name)
	grapple:Fire(false)
	task.wait(0.05)
end
local function rest(name)
	waitFor(isMode("Ground"), 4, "land on " .. name)
	forward = false
	task.wait(0.5)
	local want, got = level[name]:GetAttribute("Order"), player:GetAttribute("CheckpointOrder")
	log(`reached {name} ({got})`)
	assert(want == got, `expected checkpoint {want} at {name}, have {got}`)
end

local ok, problem = pcall(function()
	waitFor(isMode("Ground"), 5, "first landing")
	assert(root.Position.Z > -28, "start the playtest fresh: not on the start platform")

	-- 1. One swing
	face(0, 1e5)
	waitFor(past(24), 4, "run-up")
	tapJump()
	swing("Swing1", 0, 98, 25, 0, 200)
	rest("Rest1")

	-- 2. Three swings round two barriers
	walkTo(0, 180)
	face(0, 1e5)
	waitFor(past(209), 4, "run-up")
	tapJump()
	swing("Swing2a", -8, 283, 20, -14, 335)
	swing("Swing2b", 8, 378, 20, 16, 430)
	swing("Swing2c", 0, 473, 20, 0, 560)
	rest("Rest2")

	-- 3. Hop and strafe round four barriers, then two gaps
	walkTo(8, 560)
	jump:Fire(true)
	for index, side in { 1, -1, 1, -1 } do
		face(side * 11, 603 + index * 100)
		waitFor(past(600 + index * 100), 6, `pass barrier {index}`)
	end
	face(0, 1400)
	waitFor(past(1050), 3, "end of runway")
	jump:Fire(false)
	for _, edge in { 1140, 1232 } do
		waitFor(function()
			return mode() == "Ground" and -root.Position.Z > edge - 8
		end, 4, `reach the edge at {edge}`)
		tapJump()
	end
	rest("Rest3")

	-- 4. Two walls
	walkTo(3, 1335)
	face(3, 1e5)
	waitFor(past(1362), 4, "run-up")
	tapJump()
	waitFor(isMode("WallRun"), 1, "right wall-run")
	waitFor(past(1430), 3, "end of right wall")
	tapJump()
	waitFor(function()
		return mode() == "WallRun" and root.Position.X < 0
	end, 2, "left wall-run")
	waitFor(past(1505), 3, "end of left wall")
	tapJump()
	rest("Rest4")

	-- 5. Swinging from a plain roof
	walkTo(0, 1560)
	face(0, 1e5)
	waitFor(past(1591), 4, "run-up")
	tapJump()
	swing("Roof 1", -12, 1720, 20, -16, 1770)
	swing("Roof 2", 12, 1840, 20, 14, 1900)
	swing("Roof 3", 5, 2020, 20, 0, 2020)
	rest("Rest5")

	-- 6. Wall-run, then two swings round a barrier
	walkTo(3, 2025)
	face(3, 1e5)
	waitFor(past(2056), 4, "run-up")
	tapJump()
	waitFor(isMode("WallRun"), 1, "combo wall-run")
	waitFor(past(2112), 3, "end of combo wall")
	tapJump()
	swing("ComboSwing1", -10, 2180, 20, -22, 2230)
	swing("ComboSwing2", 0, 2275, 20, 0, 2370)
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
