-- Builds the greybox for Level 1 into Workspace.Level1.
-- Run at EDIT time (Studio command bar, or execute_luau with datamodel_type "Edit").
-- WARNING: re-running deletes Workspace.Level1 first, including any hand edits.
--
-- The course runs along -Z. `z` is how far along it we are; x is left (-) and right (+).

local Y = 120 -- top surface of the platforms

local old = workspace:FindFirstChild("Level1")
if old then
	old:Destroy()
end

local level = Instance.new("Model")
level.Name = "Level1"
level.ModelStreamingMode = Enum.ModelStreamingMode.Persistent

local COLORS = {
	checkpoint = Color3.fromRGB(245, 205, 48),
	hop = Color3.fromRGB(218, 133, 65),
	wall = Color3.fromRGB(80, 130, 200),
	anchor = Color3.fromRGB(75, 175, 90),
	plain = Color3.fromRGB(163, 162, 165),
	takeOff = Color3.fromRGB(255, 240, 200),
	barrier = Color3.fromRGB(255, 70, 70),
	barrierFrame = Color3.fromRGB(150, 20, 30),
}

local function part(name, color, size, position, parent)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = CFrame.new(position)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent or level
	return p
end

-- A slab whose top surface is at `top`, from z = near to z = near + length.
local function slab(name, color, near, length, width, top)
	return part(name, color, Vector3.new(width, 4, length), Vector3.new(0, top - 2, -(near + length / 2)))
end

local order = 0
local function checkpoint(name, near, length, width, top, stage)
	order += 1
	local p = slab(name, COLORS.checkpoint, near, length, width, top)
	p:SetAttribute("Order", order)
	p:SetAttribute("Stage", stage)
	p:AddTag("Checkpoint")
	return p
end

local function anchor(name, z, x, y)
	local p = part(name, COLORS.anchor, Vector3.new(8, 8, 8), Vector3.new(x, y, -z))
	p:AddTag("Swingable")
	return p
end

-- A wall to run on. `x` is the running face; the wall extends away from the course.
local function wall(name, near, length, x, bottom, height)
	local thickness = 4
	local centreX = x + math.sign(x) * thickness / 2
	return part(name, COLORS.wall, Vector3.new(thickness, height, length), Vector3.new(centreX, bottom + height / 2, -(near + length / 2)))
end

-- Paint on the ground before an edge at z = edge: jump from here.
local function takeOff(name, edge, width)
	local p = part(name, COLORS.takeOff, Vector3.new(width, 0.2, 20), Vector3.new(0, Y, -(edge - 10)))
	p.CanCollide = false
	return p
end

-- A solid pane across the course from x0 to x1. See-through, so you can plan past it; the
-- opaque frame and bars say it is solid.
local BAR = 1.2
local BAR_SPACING = 12
local function barrier(name, z, x0, x1, bottom, top)
	local model = Instance.new("Model")
	model.Name = name
	local width, height = x1 - x0, top - bottom
	local centre = Vector3.new((x0 + x1) / 2, (bottom + top) / 2, -z)
	local pane = part("Pane", COLORS.barrier, Vector3.new(width, height, 2), centre, model)
	pane.Transparency = 0.7
	pane.CastShadow = false
	pane:AddTag("Barrier")

	local function bar(size, offset)
		-- The pane does the colliding, so the bars don't stick out as tiny ledges.
		part("Bar", COLORS.barrierFrame, size, centre + offset, model).CanCollide = false
	end
	for _, side in { -1, 1 } do
		bar(Vector3.new(BAR, height, 2.4), Vector3.new(side * (width - BAR) / 2, 0, 0))
	end
	local rows = math.max(math.round(height / BAR_SPACING), 1)
	for row = 0, rows do
		bar(Vector3.new(width, BAR, 2.4), Vector3.new(0, (row / rows - 0.5) * (height - BAR), 0))
	end
	model.Parent = level
	return model
end

-- Start of stage 1
local start = checkpoint("Start", -12, 40, 40, Y, 1) -- -12..28

-- 1. One swing over a gap
anchor("Swing1", 98, 0, Y + 58)
checkpoint("Rest1", 133, 80, 40, Y, 1) -- 133..213

-- 2. Three swings, weaving left then right around two barriers
anchor("Swing2a", 283, -8, Y + 58)
barrier("Barrier2a", 335, 0, 60, Y - 25, Y + 45)
anchor("Swing2b", 378, 8, Y + 60)
barrier("Barrier2b", 430, -60, 0, Y - 25, Y + 45)
anchor("Swing2c", 473, 0, Y + 60)
checkpoint("Rest2", 510, 90, 48, Y, 1) -- 510..600

-- 3. Hop and strafe around staggered barriers, then clear gaps that need the speed.
-- A running jump covers about 21 studs, so 30 takes a speed of about 40.
slab("HopRunway", COLORS.hop, 600, 540, 70, Y) -- 600..1140
barrier("Barrier3a", 700, -35, 2, Y, Y + 30)
barrier("Barrier3b", 800, -2, 35, Y, Y + 30)
barrier("Barrier3c", 900, -35, 2, Y, Y + 30)
barrier("Barrier3d", 1000, -2, 35, Y, Y + 30)
takeOff("TakeOff1", 1140, 70)
slab("HopPad", COLORS.hop, 1170, 62, 60, Y) -- 1170..1232
takeOff("TakeOff2", 1232, 60)
checkpoint("Rest3", 1262, 108, 48, Y, 1) -- 1262..1370

-- 4. Wall-run right, jump across, wall-run left.
-- Walls start beside the platform, and are short enough (speed 44 x 2.4 s = 105)
-- that a run never expires before the wall does.
wall("WallRight", 1350, 92, 5, Y - 16, 50) -- 1350..1442
wall("WallLeft", 1420, 95, -10, Y - 16, 50) -- 1420..1515
checkpoint("Rest4", 1525, 70, 48, Y, 1) -- 1525..1595

-- 5. No green anchors: swing from a plain roof, around barriers hanging below it
part("Roof", COLORS.plain, Vector3.new(110, 6, 330), Vector3.new(0, Y + 73, -(1620 + 165))) -- 1620..1950
barrier("Barrier5a", 1695, 4, 55, Y - 25, Y + 70)
barrier("Barrier5b", 1870, -55, -4, Y - 25, Y + 70)
checkpoint("Rest5", 1950, 110, 48, Y, 1) -- 1950..2060

-- 6. Everything together: wall-run, jump to the rope, swing round a barrier, up to the finish
wall("ComboWall", 2045, 80, 5, Y - 16, 50) -- 2045..2125
anchor("ComboSwing1", 2180, -10, Y + 60)
barrier("Barrier6", 2230, -8, 60, Y - 25, Y + 50)
anchor("ComboSwing2", 2275, 0, Y + 66)
order = 0 -- a new stage starts counting again
checkpoint("Finish", 2310, 110, 60, Y + 4, 2) -- 2310..2420

level.PrimaryPart = start
level.Parent = workspace

local spawnLocation = workspace:FindFirstChildOfClass("SpawnLocation")
if spawnLocation then
	spawnLocation.CFrame = start.CFrame * CFrame.new(0, start.Size.Y / 2, 0)
	spawnLocation.Transparency = 1
	spawnLocation.CanCollide = false
	for _, child in spawnLocation:GetChildren() do
		if child:IsA("Decal") then
			child.Transparency = 1
		end
	end
end

return `Level1 built: {#level:GetChildren()} pieces`
