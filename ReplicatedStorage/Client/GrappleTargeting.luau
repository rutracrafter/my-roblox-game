--!strict
-- Picks which swingable object, and which point on it, the rope would attach to.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

export type Target = { part: BasePart, point: Vector3 }

local GrappleTargeting = {}

local ASSIST = math.rad(Config.GrappleAssistAngle)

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
	return best
end

return GrappleTargeting
