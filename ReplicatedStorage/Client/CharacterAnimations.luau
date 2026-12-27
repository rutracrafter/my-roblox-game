--!strict
-- The default Animate script goes quiet in the Physics state, so play the
-- avatar's own run and fall animations for the airborne modes.
local CharacterAnimations = {}

export type Animations = { play: (mode: string) -> () }

local function loadTrack(character: Model, animator: Animator, name: string): AnimationTrack?
	local animate = character:FindFirstChild("Animate")
	local holder = animate and animate:FindFirstChild(name)
	local animation = holder and holder:FindFirstChildOfClass("Animation")
	if not animation then
		return nil
	end
	local track = animator:LoadAnimation(animation)
	track.Looped = true
	track.Priority = Enum.AnimationPriority.Action
	return track
end

function CharacterAnimations.load(character: Model, humanoid: Humanoid): Animations
	character:WaitForChild("Animate", 5)
	local animator = humanoid:WaitForChild("Animator") :: Animator
	local fall = loadTrack(character, animator, "fall")
	local run = loadTrack(character, animator, "run")
	local climb = loadTrack(character, animator, "climb")
	local byMode: { [string]: AnimationTrack? } = { Air = fall, Swing = fall, WallRun = run, Mantle = climb }
	local current: AnimationTrack? = nil

	return {
		play = function(mode: string)
			local nextTrack = byMode[mode]
			if nextTrack == current then
				return
			end
			if current then
				current:Stop(0.15)
			end
			if nextTrack then
				nextTrack:Play(0.15, 1, if mode == "WallRun" then 1.6 else 1)
			end
			current = nextTrack
		end,
	}
end

return CharacterAnimations
