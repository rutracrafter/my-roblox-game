--!strict
-- Momentum movement: run, jump, bunny-hop, strafe, swing, wall-run and ledge climb.
--
-- On the ground the Humanoid moves the character and we only set its WalkSpeed.
-- In every other mode the Humanoid is put in the Physics state, which leaves
-- velocity alone, and this module steers it directly.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local AimCamera = require(script.Parent.AimCamera)
local CharacterAnimations = require(script.Parent.CharacterAnimations)
local GrappleTargeting = require(script.Parent.GrappleTargeting)
local PlayerInput = require(script.Parent.PlayerInput)

export type Mode = "Ground" | "Air" | "Swing" | "WallRun" | "Mantle"

type Rope = {
	constraint: RopeConstraint,
	anchor: Attachment,
	targetLength: number,
}

type Body = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	align: AlignOrientation,
	ropeAttachment: Attachment,
	animations: CharacterAnimations.Animations,
	params: RaycastParams,

	mode: Mode,
	modeTime: number, -- seconds in the current mode
	facing: Vector3,
	coyote: number, -- seconds left in which an airborne player may still jump
	jumpBuffer: number,
	groundSpeed: number,
	rope: Rope?,
	grappleBuffer: number,
	grappleCooldown: number,
	wallNormal: Vector3,
	wallDirection: Vector3,
	lastWall: BasePart?, -- the same wall can't be run twice without touching something else
	lastWallNormal: Vector3?,
	wallCooldown: number,
	wallCoyote: number,
	steerLock: number, -- seconds left in which air steering is off
	ledgeY: number,
	ledgeDirection: Vector3,
}

local MovementController = {}

local UP = Vector3.yAxis
local FOOT_RADIUS = 0.8
local GROUND_TOLERANCE = 0.35
local STEP_DOWN = 1 -- stay grounded over drops smaller than this
local CAST_LIFT = 2 -- ground casts start this far up, so they never begin inside a platform
local MIN_GROUND_NORMAL_Y = 0.7
local OVERTURN = 0.6 -- about 37 degrees; pointing further back than this is braking on purpose
local GROUND_TURN_MARGIN = 4 -- studs/s lost to a turn that are forgiven each frame

local body: Body? = nil
local target: GrappleTargeting.Target? = nil

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unitOr(v: Vector3, fallback: Vector3): Vector3
	return if v.Magnitude > 0.01 then v.Unit else fallback
end

local function isJumpHeld(): boolean
	return PlayerInput.Jump:GetState() == true
end

----------------------------------------------------------------------
-- Sensing
----------------------------------------------------------------------

-- Height of the root's centre above the ground when standing.
local function getStandHeight(b: Body): number
	local height = b.humanoid.HipHeight + b.root.Size.Y / 2
	if b.humanoid.RigType == Enum.HumanoidRigType.R6 then
		local leg = b.character:FindFirstChild("Left Leg")
		height += if leg and leg:IsA("BasePart") then leg.Size.Y else 2 -- R6 HipHeight leaves the leg out
	end
	return height
end

-- Returns the ground under the feet, looking `reach` studs below standing height.
local function findGround(b: Body, reach: number): RaycastResult?
	local origin = b.root.Position + UP * CAST_LIFT
	local distance = CAST_LIFT + getStandHeight(b) - FOOT_RADIUS + reach
	local hit = workspace:Spherecast(origin, FOOT_RADIUS, -UP * distance, b.params)
	if hit and hit.Normal.Y >= MIN_GROUND_NORMAL_Y then
		return hit
	end
	return nil
end

local function getFeetY(b: Body): number
	return b.root.Position.Y - getStandHeight(b)
end

-- Looks for a platform edge just ahead whose top is above the feet but within
-- reach. Returns how far the feet must rise, and the direction of the ledge.
local function findLedge(b: Body, dt: number): (number?, Vector3)
	local velocity = b.root.AssemblyLinearVelocity
	local speed = flat(velocity).Magnitude
	local wish = b.humanoid.MoveDirection
	local direction = if speed > 8 then flat(velocity).Unit else unitOr(wish, b.facing)
	if wish:Dot(direction) < 0.2 and speed < 20 then
		return nil, direction -- not trying to get onto it
	end

	local ahead = direction * (1.6 + speed * dt * 1.5)
	local above = b.root.Position + UP * Config.LedgeReach
	if workspace:Raycast(above, ahead, b.params) then
		return nil, direction -- a wall, not a ledge
	end
	local feetY = getFeetY(b)
	local hit = workspace:Raycast(above + ahead, -UP * (above.Y - feetY), b.params)
	if not hit or hit.Normal.Y < MIN_GROUND_NORMAL_Y then
		return nil, direction
	end
	local rise = hit.Position.Y - feetY
	local risingBy = if velocity.Y > 0 then velocity.Y ^ 2 / (2 * workspace.Gravity) else 0
	if rise < 0.05 or risingBy > rise then
		return nil, direction -- will clear it anyway
	end
	return rise, direction
end

local function isRunnableWall(hit: RaycastResult?): boolean
	return hit ~= nil and math.abs(hit.Normal.Y) < 0.2 and not hit.Instance:HasTag(Config.BarrierTag)
end

-- Looks for a wall to either side of the direction of travel.
local function findWall(b: Body, travel: Vector3): RaycastResult?
	local right = travel:Cross(UP)
	local best: RaycastResult? = nil
	for _, direction in { right, -right, (right + travel).Unit, (travel - right).Unit } do
		local hit = workspace:Raycast(b.root.Position, direction * Config.WallRunReach, b.params)
		if hit and isRunnableWall(hit) and (best == nil or hit.Distance < best.Distance) then
			best = hit
		end
	end
	return best
end

----------------------------------------------------------------------
-- Strafing
----------------------------------------------------------------------

-- The speed-building part of a strafe. Pushes along `direction` only while the
-- velocity in that direction is below `window`. Side-on to your travel that
-- bends your path and lengthens the velocity; straight ahead it does nothing.
-- Turning the camera too fast leaves `direction` pointing a little backwards. That still
-- turns you but doesn't brake, so a clumsy strafe costs nothing.
-- Returns the new velocity and how much of `push` was left over.
local function strafe(velocity: Vector3, direction: Vector3, push: number, window: number): (Vector3, number)
	local along = velocity:Dot(direction)
	if along < 0 and along > -OVERTURN * velocity.Magnitude then
		direction = (direction - velocity * (along / velocity:Dot(velocity))).Unit
		along = 0
	end
	local used = math.clamp(window - along, 0, push)
	return velocity + direction * used, push - used
end

-- Adds `push`, but never past `baseSpeed` or the current speed: beyond that it only turns.
local function steer(velocity: Vector3, push: Vector3, baseSpeed: number): Vector3
	local limit = math.max(velocity.Magnitude, baseSpeed)
	local steered = velocity + push
	return if steered.Magnitude > limit then steered.Unit * limit else steered
end

----------------------------------------------------------------------
-- Mode changes
----------------------------------------------------------------------

local function setMode(b: Body, mode: Mode)
	if mode == "Ground" then
		b.align.Enabled = false
		b.humanoid:ChangeState(Enum.HumanoidStateType.Running)
	elseif b.mode == "Ground" then
		b.align.CFrame = CFrame.lookAlong(Vector3.zero, b.facing)
		b.align.Enabled = true
		b.humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end
	b.mode = mode
	b.modeTime = 0
	b.character:SetAttribute("MoveMode", mode)
	b.animations.play(mode)
end

local function jump(b: Body)
	local velocity = b.root.AssemblyLinearVelocity
	b.jumpBuffer = 0
	b.coyote = 0
	b.root.AssemblyLinearVelocity = Vector3.new(velocity.X, Config.JumpSpeed, velocity.Z)
	setMode(b, "Air")
end

local function forgetWall(b: Body)
	b.lastWall = nil
	b.lastWallNormal = nil
	b.wallCoyote = 0
	b.steerLock = 0
end

local function land(b: Body, ground: RaycastResult?)
	local horizontal = flat(b.root.AssemblyLinearVelocity)
	forgetWall(b)
	if ground then
		-- The check sees ground a little early; close the gap so the height is always the same.
		b.root.CFrame += UP * (ground.Position.Y - getFeetY(b))
	end

	if isJumpHeld() or b.jumpBuffer > 0 then
		-- Bunny-hop: straight back up with all the speed, plus a little more.
		local speed = horizontal.Magnitude
		if speed > 1 and speed < Config.HopGainCap then
			horizontal = horizontal.Unit * math.min(speed + Config.HopGain, Config.HopGainCap)
		end
		b.root.AssemblyLinearVelocity = horizontal
		jump(b)
		return
	end

	b.root.AssemblyLinearVelocity = horizontal
	b.groundSpeed = math.max(horizontal.Magnitude, Config.WalkSpeed)
	b.humanoid.WalkSpeed = b.groundSpeed
	setMode(b, "Ground")
end

local function catchLedge(b: Body, rise: number, direction: Vector3)
	if rise <= Config.LedgeSnapHeight then
		b.root.CFrame += UP * (rise + 0.05)
		if isJumpHeld() or b.jumpBuffer > 0 then
			land(b) -- hop straight off the edge
		else
			-- Glide on; the normal ground check lands us once we are over the platform.
			b.root.AssemblyLinearVelocity = flat(b.root.AssemblyLinearVelocity)
		end
		return
	end
	b.ledgeY = getFeetY(b) + rise
	b.ledgeDirection = direction
	setMode(b, "Mantle")
end

local function dropRope(b: Body)
	local rope = b.rope
	if rope then
		rope.constraint:Destroy()
		rope.anchor:Destroy()
		b.rope = nil
	end
end

local function startSwing(b: Body, grapple: GrappleTargeting.Target)
	local toAnchor = grapple.point - b.root.Position
	local length = toAnchor.Magnitude
	local inward = toAnchor.Unit

	local anchor = Instance.new("Attachment")
	anchor.Name = "RopeAnchor"
	anchor.Parent = grapple.part
	anchor.WorldPosition = grapple.point

	local constraint = Instance.new("RopeConstraint")
	constraint.Attachment0 = b.ropeAttachment
	constraint.Attachment1 = anchor
	constraint.Length = length
	constraint.Restitution = 0
	constraint.Visible = true
	constraint.Thickness = 0.2
	constraint.Color = BrickColor.new("Institutional white")
	constraint.Parent = b.root

	b.rope = {
		constraint = constraint,
		anchor = anchor,
		targetLength = math.max(
			math.clamp(toAnchor.Y + Config.RopeSag, length * Config.RopeReelMin, length * Config.RopeReelMax),
			Config.RopeMinLength
		),
	}

	local velocity = b.root.AssemblyLinearVelocity
	if b.mode == "Ground" then
		velocity = Vector3.new(velocity.X, math.max(velocity.Y, Config.GroundGrappleLift), velocity.Z)
	end
	-- Speed that would yank against the rope is turned into swing speed instead of lost.
	local outwardSpeed = -velocity:Dot(inward)
	if outwardSpeed > 0 then
		local tangent = velocity + inward * outwardSpeed
		if tangent.Magnitude > 1 then
			velocity = tangent.Unit * velocity.Magnitude
		end
	end
	b.root.AssemblyLinearVelocity = velocity
	forgetWall(b)
	setMode(b, "Swing")
end

local function releaseSwing(b: Body, lift: number)
	dropRope(b)
	b.grappleCooldown = Config.GrappleCooldown
	b.root.AssemblyLinearVelocity += UP * lift
	setMode(b, "Air")
end

----------------------------------------------------------------------
-- Per-mode steps. Each runs once per frame, just before physics.
----------------------------------------------------------------------

local function stepGround(b: Body, dt: number)
	b.facing = unitOr(flat(b.root.CFrame.LookVector), b.facing)
	if b.jumpBuffer > 0 or isJumpHeld() then
		jump(b)
		return
	end
	if not findGround(b, STEP_DOWN) then
		b.coyote = Config.CoyoteTime
		setMode(b, "Air")
		return
	end
	if b.modeTime > Config.LandingGrace then
		b.groundSpeed -= Config.GroundFriction * dt
	end
	local wish = b.humanoid.MoveDirection
	if wish.Magnitude < 0.1 then
		b.groundSpeed = 0 -- letting go of the stick stops you, so landings are precise
	else
		-- Only speed you already have that way counts, so sharp turns and walls cost you.
		local along = b.root.AssemblyLinearVelocity:Dot(wish.Unit)
		b.groundSpeed = math.min(b.groundSpeed, along + GROUND_TURN_MARGIN)
	end
	b.groundSpeed = math.max(b.groundSpeed, Config.WalkSpeed)
	b.humanoid.WalkSpeed = b.groundSpeed
end

local function tryStartWallRun(b: Body): boolean
	local wish = b.humanoid.MoveDirection
	if b.wallCooldown > 0 or wish.Magnitude < 0.1 then
		return false
	end
	local velocity = b.root.AssemblyLinearVelocity
	local travel = flat(velocity)
	if travel.Magnitude < Config.WallRunMinSpeed then
		return false
	end
	local hit = findWall(b, travel.Unit)
	if not hit then
		return false
	end
	local normal = unitOr(flat(hit.Normal), UP)
	if b.lastWall == hit.Instance and b.lastWallNormal and b.lastWallNormal:Dot(normal) > 0.9 then
		return false
	end
	local along = travel - normal * travel:Dot(normal)
	if along.Magnitude < Config.WallRunMinSpeed or travel:Dot(normal) > 1 or wish:Dot(along.Unit) < 0.2 then
		return false
	end

	b.wallNormal = normal
	b.wallDirection = along.Unit
	b.lastWall = hit.Instance :: BasePart
	b.lastWallNormal = normal
	b.wallCoyote = 0
	local speed = math.max(along.Magnitude, Config.WallRunSpeed)
	b.root.AssemblyLinearVelocity = b.wallDirection * speed + UP * math.clamp(velocity.Y, 0, 14)
	setMode(b, "WallRun")
	return true
end

local function wallJump(b: Body)
	local along = b.wallDirection * b.root.AssemblyLinearVelocity:Dot(b.wallDirection)
	b.jumpBuffer = 0
	b.wallCoyote = 0
	b.wallCooldown = Config.WallRunCooldown
	b.steerLock = Config.WallJumpSteerLock
	b.root.AssemblyLinearVelocity = along + b.wallNormal * Config.WallJumpOut + UP * Config.WallJumpUp
	if b.mode ~= "Air" then
		setMode(b, "Air")
	end
end

local function stepAir(b: Body, dt: number)
	if b.jumpBuffer > 0 and b.coyote > 0 then
		jump(b)
		return
	end
	if b.jumpBuffer > 0 and b.wallCoyote > 0 then
		wallJump(b)
		return
	end

	local velocity = b.root.AssemblyLinearVelocity
	local ground = if velocity.Y <= 1 then findGround(b, GROUND_TOLERANCE + math.max(-velocity.Y, 0) * dt) else nil
	if ground then
		land(b, ground)
		return
	end
	local rise, ledgeDirection = findLedge(b, dt)
	if rise then
		catchLedge(b, rise, ledgeDirection)
		return
	end
	if tryStartWallRun(b) then
		return
	end

	local wish = b.humanoid.MoveDirection
	local steered = flat(velocity)
	if b.steerLock == 0 and wish.Magnitude > 0.05 then
		local direction = wish.Unit
		local push = wish.Magnitude * Config.StrafeAcceleration * dt
		local rest
		steered, rest = strafe(steered, direction, push, Config.StrafeWindow)
		if steered.Magnitude > Config.AirBaseSpeed then
			-- At speed, forward and back steer at full strength; left and right alone much less.
			local look = unitOr(flat(workspace.CurrentCamera.CFrame.LookVector), b.facing)
			local sideShare = Config.SideSteerAcceleration / Config.StrafeAcceleration
			rest *= sideShare + (1 - sideShare) * math.abs(direction:Dot(look))
		end
		steered = steer(steered, direction * rest, Config.AirBaseSpeed)
	end
	b.root.AssemblyLinearVelocity = Vector3.new(steered.X, velocity.Y, steered.Z)
	b.facing = unitOr(steered, b.facing)
	b.align.CFrame = CFrame.lookAlong(Vector3.zero, b.facing)
end

local function stepSwing(b: Body, dt: number, jumpPressed: boolean, grappleReleased: boolean)
	local rope = b.rope
	if not rope or not rope.anchor:IsDescendantOf(workspace) then
		releaseSwing(b, 0)
		return
	end
	local velocity = b.root.AssemblyLinearVelocity
	if jumpPressed then
		b.jumpBuffer = 0
		releaseSwing(b, Config.ReleaseJumpLift)
		return
	end
	if grappleReleased or PlayerInput.Grapple:GetState() ~= true then
		releaseSwing(b, if velocity.Y > 0 then Config.ReleaseLift else 0)
		return
	end

	local constraint = rope.constraint
	if constraint.Length > rope.targetLength then
		constraint.Length = math.max(constraint.Length - Config.RopeReelSpeed * dt, rope.targetLength)
	end

	local toAnchor = rope.anchor.WorldPosition - b.root.Position
	local inward = unitOr(toAnchor, UP)
	local wish = b.humanoid.MoveDirection
	wish -= inward * wish:Dot(inward) -- only the part the rope lets you move in
	velocity += UP * workspace.Gravity * (1 - Config.SwingGravityScale) * dt
	velocity = steer(velocity, wish * Config.SwingAcceleration * dt, Config.SwingPumpSpeed)
	-- Side-on only: against your travel this would be a brake strong enough to stop the swing.
	if
		wish.Magnitude > 0.05
		and velocity.Magnitude > Config.SwingStrafeMinSpeed
		and velocity:Dot(wish.Unit) > -OVERTURN * velocity.Magnitude
	then
		local push = wish.Magnitude * Config.SwingStrafeAcceleration * dt
		velocity = strafe(velocity, wish.Unit, push, Config.SwingStrafeWindow)
	end
	b.root.AssemblyLinearVelocity = velocity

	-- Lean along the rope.
	b.facing = unitOr(flat(velocity), b.facing)
	local up = if inward.Y > 0.2 then inward else UP
	b.align.CFrame = CFrame.lookAlong(Vector3.zero, unitOr(b.facing - up * b.facing:Dot(up), b.facing), up)
end

local function stepWallRun(b: Body, dt: number, jumpPressed: boolean)
	local velocity = b.root.AssemblyLinearVelocity
	if jumpPressed then
		wallJump(b)
		return
	end
	local ground = if velocity.Y <= 1 then findGround(b, GROUND_TOLERANCE) else nil
	if ground then
		land(b, ground)
		return
	end

	local hit = workspace:Raycast(b.root.Position, -b.wallNormal * (Config.WallRunReach + 1), b.params)
	local speed = velocity:Dot(b.wallDirection)
	local wantsOff = b.humanoid.MoveDirection:Dot(b.wallDirection) < 0.1
	if b.modeTime > Config.WallRunDuration or not isRunnableWall(hit) or speed < Config.WallRunMinSpeed or wantsOff then
		b.wallCooldown = Config.WallRunCooldown
		b.wallCoyote = Config.WallCoyoteTime
		setMode(b, "Air")
		return
	end

	-- Cancel most of gravity, and press gently into the wall.
	local lift = workspace.Gravity * (1 - Config.WallRunGravityScale) * dt
	b.root.AssemblyLinearVelocity = b.wallDirection * speed
		- b.wallNormal * Config.WallRunStickSpeed
		+ UP * (velocity.Y + lift)
	b.facing = b.wallDirection
	b.align.CFrame = CFrame.lookAlong(Vector3.zero, b.facing, (UP + b.wallNormal * 0.3).Unit)
end

local function stepMantle(b: Body)
	if getFeetY(b) >= b.ledgeY + 0.1 then
		b.root.AssemblyLinearVelocity = b.ledgeDirection * Config.WalkSpeed
		setMode(b, "Air") -- lands on the next frame
		return
	end
	if b.modeTime > Config.MantleMaxTime then
		setMode(b, "Air")
		return
	end
	b.root.AssemblyLinearVelocity = UP * Config.MantleSpeed + b.ledgeDirection * 2
	b.facing = b.ledgeDirection
	b.align.CFrame = CFrame.lookAlong(Vector3.zero, b.facing)
end

----------------------------------------------------------------------
-- Frame loop
----------------------------------------------------------------------

-- Set by input events and cleared every step, so a tap shorter than a frame still counts.
local pending = { jump = false, grapple = false, grappleRelease = false }

local function step(dt: number)
	local jumpPressed, grapplePressed, grappleReleased = pending.jump, pending.grapple, pending.grappleRelease
	pending.jump, pending.grapple, pending.grappleRelease = false, false, false
	local grappleHeld = PlayerInput.Grapple:GetState() == true

	local b = body
	if not b or b.humanoid.Health <= 0 or b.root.Anchored then
		if b then
			dropRope(b)
		end
		target = nil
		return
	end

	b.modeTime += dt
	b.coyote = math.max(b.coyote - dt, 0)
	b.grappleCooldown = math.max(b.grappleCooldown - dt, 0)
	b.wallCooldown = math.max(b.wallCooldown - dt, 0)
	b.wallCoyote = math.max(b.wallCoyote - dt, 0)
	b.steerLock = math.max(b.steerLock - dt, 0)
	b.jumpBuffer = if jumpPressed then Config.JumpBuffer else math.max(b.jumpBuffer - dt, 0)

	local origin, look = AimCamera.getAim()
	-- While swinging this is the next place to attach, so the player can plan the release.
	local current = if b.rope then b.rope.anchor.Parent else nil
	target = GrappleTargeting.find(b.root, origin, look, b.params, current)

	b.grappleBuffer = if grapplePressed then Config.GrappleBuffer else math.max(b.grappleBuffer - dt, 0)
	if b.mode ~= "Swing" and grappleHeld and b.grappleBuffer > 0 and target and b.grappleCooldown == 0 then
		b.grappleBuffer = 0
		startSwing(b, target)
		target = nil
	end

	if b.mode == "Ground" then
		stepGround(b, dt)
	elseif b.mode == "Air" then
		stepAir(b, dt)
	elseif b.mode == "Swing" then
		stepSwing(b, dt, jumpPressed, grappleReleased)
	elseif b.mode == "WallRun" then
		stepWallRun(b, dt, jumpPressed)
	else
		stepMantle(b)
	end

	local velocity = b.root.AssemblyLinearVelocity
	if velocity.Magnitude > Config.MaxSpeed then
		b.root.AssemblyLinearVelocity = velocity.Unit * Config.MaxSpeed
	end
end

----------------------------------------------------------------------
-- Character setup
----------------------------------------------------------------------

local function makeSlippery(part: Instance)
	if part:IsA("BasePart") then
		-- No friction or bounce, so brushing against things doesn't eat momentum.
		part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 100)
	end
end

local function onCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local rootAttachment = root:WaitForChild("RootAttachment") :: Attachment

	for _, state in {
		Enum.HumanoidStateType.Jumping, -- we do our own jump
		Enum.HumanoidStateType.Climbing,
		Enum.HumanoidStateType.FallingDown,
		Enum.HumanoidStateType.Ragdoll,
	} do
		humanoid:SetStateEnabled(state, false)
	end
	humanoid.CameraOffset = Vector3.new(0, 2.5, 0) -- keeps the character out of the crosshair

	for _, part in character:GetDescendants() do
		makeSlippery(part)
	end
	character.DescendantAdded:Connect(makeSlippery)

	local align = Instance.new("AlignOrientation")
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = rootAttachment
	align.MaxTorque = math.huge
	align.Responsiveness = 35
	align.Enabled = false
	align.Parent = root

	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	params.CollisionGroup = Config.CharacterCollisionGroup -- ignore other players

	local animations = CharacterAnimations.load(character, humanoid)
	if Players.LocalPlayer.Character ~= character then
		return -- replaced while we were waiting for it to load
	end

	local new: Body = {
		character = character,
		humanoid = humanoid,
		root = root,
		align = align,
		ropeAttachment = rootAttachment,
		animations = animations,
		params = params,
		mode = "Ground",
		modeTime = 0,
		facing = unitOr(flat(root.CFrame.LookVector), -Vector3.zAxis),
		coyote = 0,
		jumpBuffer = 0,
		groundSpeed = Config.WalkSpeed,
		rope = nil,
		grappleBuffer = 0,
		grappleCooldown = 0,
		wallNormal = Vector3.xAxis,
		wallDirection = -Vector3.zAxis,
		lastWall = nil,
		lastWallNormal = nil,
		wallCooldown = 0,
		wallCoyote = 0,
		steerLock = 0,
		ledgeY = 0,
		ledgeDirection = -Vector3.zAxis,
	}
	body = new
	setMode(new, "Air")
	AimCamera.face(new.facing)
end

-- Puts the character back at its last checkpoint without a death.
function MovementController.respawn()
	local b = body
	local spawnCFrame = Players.LocalPlayer:GetAttribute("RespawnCFrame")
	if not b or b.humanoid.Health <= 0 or typeof(spawnCFrame) ~= "CFrame" then
		return
	end
	dropRope(b)
	b.root.AssemblyLinearVelocity = Vector3.zero
	b.root.AssemblyAngularVelocity = Vector3.zero
	b.character:PivotTo(spawnCFrame)
	b.facing = unitOr(flat(spawnCFrame.LookVector), b.facing)
	forgetWall(b)
	b.jumpBuffer = 0
	b.grappleBuffer = 0
	b.coyote = 0
	setMode(b, "Air")
	AimCamera.face(b.facing)
end

function MovementController.getTarget(): GrappleTargeting.Target?
	return target
end

function MovementController.getMode(): Mode?
	return if body then body.mode else nil
end

function MovementController.getSpeed(): number
	return if body then flat(body.root.AssemblyLinearVelocity).Magnitude else 0
end

function MovementController.getRoot(): BasePart?
	return if body then body.root else nil
end

function MovementController.start()
	local player = Players.LocalPlayer
	player.CharacterAdded:Connect(onCharacter)
	player.CharacterRemoving:Connect(function()
		if body then
			dropRope(body)
			body = nil
		end
	end)
	if player.Character then
		onCharacter(player.Character)
	end

	PlayerInput.Jump.Pressed:Connect(function()
		pending.jump = true
	end)
	PlayerInput.Grapple.Pressed:Connect(function()
		pending.grapple = true
	end)
	PlayerInput.Grapple.Released:Connect(function()
		pending.grappleRelease = true
	end)
	PlayerInput.Respawn.Pressed:Connect(MovementController.respawn)

	RunService.PreSimulation:Connect(function(dt)
		step(dt)
		-- Falling off the course returns you to the last checkpoint.
		local b = body
		local killY = player:GetAttribute("KillY")
		if b and typeof(killY) == "number" and b.root.Position.Y < killY then
			MovementController.respawn()
		end
	end)
end

return MovementController
