--!strict
-- Every movement tuning number lives here. Units: studs, seconds, studs/s, studs/s^2.

local Config = {
	-- World
	Gravity = 130, -- lower than Roblox's default 196 so swings are readable

	-- Ground
	WalkSpeed = 22,
	GroundFriction = 18, -- how fast speed above WalkSpeed bleeds off while running
	LandingGrace = 0.25, -- time after landing before friction starts
	CoyoteTime = 0.12, -- can still jump this long after leaving a ledge
	JumpBuffer = 0.15, -- a jump pressed this early still counts on landing
	JumpSpeed = 48,

	-- Bunny-hop (jumping again as you land; holding jump works)
	HopGain = 8, -- speed added per hop...
	HopGainCap = 46, -- ...only up to this speed. Faster entry speeds are kept, not raised

	-- Air
	AirAcceleration = 70,
	AirBaseSpeed = 24, -- steering alone can never push you past this
	MaxSpeed = 120,

	-- Ledges: arriving slightly too low at a platform edge
	LedgeSnapHeight = 2.2, -- feet this far below the top still land with full speed
	LedgeReach = 2.5, -- how far above the character's centre a ledge can be climbed
	MantleSpeed = 34,
	MantleMaxTime = 0.5,

	-- Rope
	GrappleRange = 95,
	GrappleMinRange = 8,
	GrappleMinHeight = 4, -- the anchor must be at least this far above you
	GrappleAssistAngle = 20, -- degrees left/right of the crosshair that still lock on
	GrappleVerticalAssist = 2.2, -- up/down aim is this many times more forgiving
	GrappleBuffer = 0.25, -- a click this early still attaches once something is in reach
	GrappleCooldown = 0.12,
	-- The rope reels in until the bottom of the arc is about level with where you grabbed on,
	-- so a swing never dips far below the platform you left.
	RopeSag = 2, -- how far below that point the arc may dip
	RopeReelMin = 0.6, -- but never shorter than this share of the starting length...
	RopeReelMax = 0.85, -- ...and always at least this much shorter
	RopeReelSpeed = 45,
	RopeMinLength = 8,
	SwingGravityScale = 0.75, -- lighter while swinging, so arcs are slower and easier to time
	SwingAcceleration = 24, -- strength of steering/pumping while swinging
	SwingMaxSpeed = 75, -- pumping stops adding speed here
	GroundGrappleLift = 26, -- upward pop when grappling from the ground
	ReleaseLift = 8, -- upward bonus when letting go on the upswing
	ReleaseJumpLift = 26, -- upward bonus when jumping off the rope

	-- Wall-run
	WallRunDuration = 2.4,
	WallRunMinSpeed = 14, -- needed along the wall to start
	WallRunSpeed = 32, -- slower entries are raised to this
	WallRunGravityScale = 0.08,
	WallRunReach = 4.5, -- from the character's centre to the wall
	WallRunStickSpeed = 6,
	WallJumpOut = 28,
	WallJumpUp = 44,
	WallJumpSteerLock = 0.25, -- steering is off this long, so holding forward can't cancel the push
	WallCoyoteTime = 0.2, -- can still wall-jump this long after a run ends
	WallRunCooldown = 0.25,

	-- Falling
	KillDrop = 45, -- falling this far below your checkpoint respawns you

	-- Tags and names shared with the level
	SwingableTag = "Swingable",
	CheckpointTag = "Checkpoint",
	NoWallRunTag = "NoWallRun",
	CharacterCollisionGroup = "Characters", -- players pass through each other
}

return table.freeze(Config)
