-- Builds the greybox for Level 1 into Workspace.Level1.
-- Run at EDIT time (Studio command bar, or execute_luau with datamodel_type "Edit").
-- WARNING: re-running deletes Workspace.Level1 first, including any hand edits.
--
-- The course runs along -Z. `z` is how far along it we are.

local LEVEL_Y = 120 -- top surface of the first platform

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
}

local function part(name, color, size, position)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = CFrame.new(position)
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = level
	return p
end

-- A slab whose top surface is at `top`, from z = near to z = near + length.
local function slab(name, color, near, length, width, top, x)
	return part(name, color, Vector3.new(width, 4, length), Vector3.new(x or 0, top - 2, -(near + length / 2)))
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

local Y = LEVEL_Y

-- Start of stage 1
local start = checkpoint("Start", -12, 36, 28, Y, 1)

-- 1. One swing over a gap
anchor("Swing1", 24 + 32, 0, Y + 48)
checkpoint("Rest1", 24 + 66, 40, 28, Y, 1) -- 90..130

-- 2. Three swings in a row, weaving side to side
anchor("Swing2a", 130 + 32, 0, Y + 48)
anchor("Swing2b", 130 + 92, 14, Y + 50)
anchor("Swing2c", 130 + 152, -8, Y + 52)
checkpoint("Rest2", 308, 52, 32, Y, 1) -- 308..360

-- 3. Bunny-hop: a runway to build speed, then gaps that need it.
-- A walking jump falls short of 25 studs (barring a perfect last-moment one); it takes a speed of about 30.
slab("HopRunway", COLORS.hop, 360, 100, 18, Y) -- 360..460
slab("HopPad1", COLORS.hop, 485, 24, 18, Y) -- 485..509
slab("HopPad2", COLORS.hop, 534, 24, 18, Y) -- 534..558
checkpoint("Rest3", 583, 47, 28, Y, 1) -- 583..630

-- 4. Wall-run right, jump across, wall-run left.
-- Walls start beside the platform so you run onto them, not into their ends, and
-- are short enough (speed 32 x 2.4 s = 77) that a run never expires before the wall does.
wall("WallRight", 612, 70, 6.5, Y - 16, 46) -- 612..682
wall("WallLeft", 664, 74, -9, Y - 16, 46) -- 664..738
checkpoint("Rest4", 748, 40, 44, Y, 1) -- 748..788

-- 5. Everything together: wall-run, jump to the rope, two swings up to the finish
wall("ComboWall", 780, 56, 6.5, Y - 16, 46) -- 780..836
anchor("ComboSwing1", 872, 0, Y + 50)
anchor("ComboSwing2", 932, 0, Y + 56)
order = 0 -- a new stage starts counting again
checkpoint("Finish", 968, 80, 40, Y + 4, 2)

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

return `Level1 built: {#level:GetChildren()} parts`
