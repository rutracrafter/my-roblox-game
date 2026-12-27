--!strict
-- Picks the point the rope would attach to. Any solid surface above you works if you
-- aim at it. Green anchors (tagged Swingable) also get generous aim assist, and
-- barriers are only used when there is nothing else.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

export type Target = { part: BasePart, point: Vector3 }

local GrappleTargeting = {}

local ASSIST = math.rad(Config.GrappleAssistAngle)
local ANCHOR_PRIORITY = math.rad(Config.GrappleAnchorPriority)
local SURFACE_MIN_RISE = math.sin(math.rad(Config.GrappleSurfaceMinRise))
local SURFACE_STEP = 5 -- degrees between search rays

-- Angle between the aim and a point, counting up/down error for less than
-- left/right error so players can swing without craning the camera upwards.
local function aimError(look: Vector3, toPoint: Vector3): number
	local direction = toPoint.Unit
	local pitch = math.asin(math.clamp(direction.Y, -1, 1)) - math.asin(math.clamp(look.Y, -1, 1))
	local flatLook = Vector3.new(look.X, 0, look.Z)
	local flatDirection = Vector3.new(direction.X, 0, direction.Z)
	local yaw = if flatLook.Magnitude > 0.01 and flatDirection.Magnitude > 0.01 then flatLook:Angle(flatDirection) else 0
	-- Left/right error matters less the more steeply the point is above you.
	yaw *= flatDirection.Magnitude
	return Vector2.new(yaw, pitch / Config.GrappleVerticalAssist).Magnitude
end

-- How far off the crosshair (weighted radians) a point is, or nil if the rope can't reach it.
local function rate(
	part: BasePart,
	point: Vector3,
	root: BasePart,
	origin: Vector3,
	look: Vector3,
	params: RaycastParams
): number?
	local toPoint = point - root.Position
	local distance = toPoint.Magnitude
	if distance > Config.GrappleRange or distance < Config.GrappleMinRange then
		return nil
	end
	if toPoint.Y < Config.GrappleMinHeight then
		return nil
	end
	local angle = aimError(look, point - origin)
	if angle > ASSIST then
		return nil
	end
	-- Cast slightly past the point so the target itself is what we hit.
	local hit = workspace:Raycast(root.Position, toPoint * 1.02, params)
	if hit and hit.Instance ~= part then
		return nil
	end
	return angle
end

-- The first solid thing along `look`, if the rope could hang from it. Starts level with the
-- character, so nothing between the camera and the character gets in the way.
local function findSurface(
	root: BasePart,
	origin: Vector3,
	look: Vector3,
	params: RaycastParams,
	ignore: Instance?,
	minRise: number
): Target?
	local start = origin + look * math.max((root.Position - origin):Dot(look), 0)
	local hit = workspace:Raycast(start, look * Config.GrappleRange, params)
	-- A plain surface already in use stays available, so you can move along a roof.
	if not hit or (hit.Instance == ignore and hit.Instance:HasTag(Config.SwingableTag)) then
		return nil
	end
	local toPoint = hit.Position - root.Position
	local distance = toPoint.Magnitude
	if
		distance > Config.GrappleRange
		or distance < Config.GrappleMinRange
		or toPoint.Y < math.max(Config.GrappleMinHeight, distance * minRise)
		or distance * Config.RopeReelMin - toPoint.Y > Config.GrappleMaxDip
	then
		return nil
	end
	-- The camera can see round corners the character can't.
	local blocker = workspace:Raycast(root.Position, toPoint * 0.98, params)
	if blocker and (blocker.Position - hit.Position).Magnitude > 2 then
		return nil
	end
	return { part = hit.Instance :: BasePart, point = hit.Position }
end

-- `ignore` is the anchor already in use, if any.
function GrappleTargeting.find(
	root: BasePart,
	origin: Vector3,
	look: Vector3,
	params: RaycastParams,
	ignore: Instance?
): Target?
	-- An exact hit always wins over aim assist.
	local direct = workspace:Raycast(origin, look * (Config.GrappleRange + 40), params)
	if direct and direct.Instance ~= ignore and direct.Instance:HasTag(Config.SwingableTag) then
		local part = direct.Instance :: BasePart
		if rate(part, direct.Position, root, origin, look, params) then
			return { part = part, point = direct.Position }
		end
	end

	local best: Target? = nil
	local bestAngle = math.huge
	for _, instance in CollectionService:GetTagged(Config.SwingableTag) do
		if instance == ignore or not instance:IsA("BasePart") or not instance:IsDescendantOf(workspace) then
			continue
		end
		-- The point on the part nearest to the line the player is aiming along.
		local along = math.max((instance.Position - origin):Dot(look), 0)
		local aimed = instance:GetClosestPointOnSurface(origin + look * along)
		-- On long objects that point can be out of range while a nearer one isn't.
		local nearest = instance:GetClosestPointOnSurface(root.Position)
		for _, point in { aimed, nearest } do
			local angle = rate(instance, point, root, origin, look, params)
			if angle and angle < bestAngle then
				best, bestAngle = { part = instance, point = point }, angle
			end
		end
	end

	if best and bestAngle <= ANCHOR_PRIORITY then
		return best
	end
	local aimed = findSurface(root, origin, look, params, ignore, 0)
	if aimed and not aimed.part:HasTag(Config.BarrierTag) then
		return aimed
	end
	if best then
		return best
	end
	-- Nothing good under the crosshair: sweep upwards for the first thing overhead.
	local right = look:Cross(Vector3.yAxis)
	if right.Magnitude < 0.01 then
		return aimed
	end
	for degrees = SURFACE_STEP, Config.GrappleSurfaceAssist, SURFACE_STEP do
		local raised = CFrame.fromAxisAngle(right.Unit, math.rad(degrees)) * look
		local surface = findSurface(root, origin, raised, params, ignore, SURFACE_MIN_RISE)
		if surface and not surface.part:HasTag(Config.BarrierTag) then
			return surface
		end
	end
	return aimed -- a barrier, if that is what you are looking at
end

return GrappleTargeting
