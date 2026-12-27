--!strict
-- Every movement tuning number lives here. Units: studs, seconds, studs/s, studs/s^2.

local Config = {
	-- World
	Gravity = 130, -- lower than Roblox's default 196 so swings are readable

	-- Ground
	WalkSpeed = 28,
	GroundFriction = 12, -- how fast speed above WalkSpeed bleeds off while running
	LandingGrace = 0.25, -- time after landing before friction starts
	CoyoteTime = 0.12, -- can still jump this long after leaving a ledge
	JumpBuffer = 0.15, -- a jump pressed this early still counts on landing
	JumpSpeed = 48,

	-- Bunny-hop (jumping again as you land; holding jump works)
	HopGain = 12, -- speed added per hop...
	HopGainCap = 100, -- ...only up to this speed. Faster entry speeds are kept, not raised

	-- Air
	AirBaseSpeed = 28, -- plain steering can push you up to this
	MaxSpeed = 180,

	-- Strafing (air and rope): holding a direction turns you without losing speed. Holding it
	-- side-on to your travel, by turning the camera the same way, also adds speed.
	StrafeAcceleration = 220, -- how hard steering turns you
	SideSteerAcceleration = 25, -- the same, once past the window, holding only left/right. Low, so a slow camera turn still gains speed
	StrafeWindow = 12, -- speed is gained while you move less than this fast along the held direction.
	-- Best possible gain: speed^2 grows by 2 * StrafeAcceleration * StrafeWindow per second.

	-- Ledges: arriving slightly too low at a platform edge
	LedgeSnapHeight = 2.2, -- feet this far below the top still land with full speed
	LedgeReach = 2.5, -- how far above the character's centre a ledge can be climbed
	MantleSpeed = 34,
	MantleMaxTime = 0.5,

	-- Rope
	GrappleRange = 130,
	GrappleMinRange = 8,
	GrappleMinHeight = 4, -- whatever you grab must be at least this far above you
	GrappleAssistAngle = 20, -- degrees left/right of the crosshair that still lock on
	GrappleVerticalAssist = 2.2, -- up/down aim is this many times more forgiving
	GrappleAnchorPriority = 14, -- a green anchor this many degrees off the crosshair still beats a plain surface on it
	GrappleSurfaceAssist = 45, -- degrees above the crosshair searched for a plain surface to hang from
	GrappleSurfaceMinRise = 25, -- a surface found by that search must be at least this steeply above you
	GrappleMaxDip = 30, -- surfaces so far off and low that the arc would dip further than this are refused
	GrappleBuffer = 0.25, -- a click this early still attaches once something is in reach
	GrappleCooldown = 0.12,
	-- The rope reels in until the bottom of the arc is about level with where you grabbed on,
	-- so a swing from an anchor never dips far below the platform you left.
	RopeSag = 2, -- how far below that point the arc may dip
	RopeReelMin = 0.6, -- but never shorter than this share of the starting length...
	RopeReelMax = 0.85, -- ...and always at least this much shorter
	RopeReelSpeed = 60,
	RopeMinLength = 8,
	SwingGravityScale = 0.9, -- lighter while swinging, so arcs are easier to time
	SwingAcceleration = 36, -- strength of steering/pumping while swinging
	SwingPumpSpeed = 95, -- pumping stops adding speed here; strafing doesn't
	SwingStrafeAcceleration = 130, -- as StrafeAcceleration and StrafeWindow, but on the rope: gentler, with
	SwingStrafeWindow = 20, -- a wider sweet spot, as the rope is bending your path too
	SwingStrafeMinSpeed = 25, -- too slow for strafing below this, so you can't push yourself up from hanging still
	GroundGrappleLift = 26, -- upward pop when grappling from the ground
	ReleaseLift = 8, -- upward bonus when letting go on the upswing
	ReleaseJumpLift = 26, -- upward bonus when jumping off the rope

	-- Wall-run
	WallRunDuration = 2.4,
	WallRunMinSpeed = 14, -- needed along the wall to start
	WallRunSpeed = 44, -- slower entries are raised to this
	WallRunGravityScale = 0.08,
	WallRunReach = 8, -- from the character's centre to the wall
	WallRunStickSpeed = 20,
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
	BarrierTag = "Barrier", -- can't be run on, and the rope takes anything else first
	CharacterCollisionGroup = "Characters", -- players pass through each other
}

return table.freeze(Config)
