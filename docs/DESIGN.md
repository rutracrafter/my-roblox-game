# Game design

An obby where you swing instead of run and jump. Players cross themed stages; the start of each stage is a permanent checkpoint.

**Every 30 seconds:** read the gap ahead, pick an anchor, swing, release at the right moment, keep your speed into the next move.

## Mechanics

| Mechanic | Rule |
| --- | --- |
| Swing | Hold grapple to hang from a swingable object, let go to fly. The rope swings you; it does not pull you to the anchor. Steering while swinging builds speed. |
| Bunny-hop | Jumping again as you land keeps your speed and adds a little, up to a cap. Holding jump works. Running normally bleeds extra speed off. |
| Wall-run | Touch a wall in the air while moving along it. Lasts up to 2.4 seconds. Jump to leap off. The same wall can't be run twice in a row. |
| Ledge catch | Arriving slightly low at a platform still lands. Arriving lower becomes a climb that costs your speed. |
| Checkpoints | Stage starts and rest platforms both set where you respawn. Falling costs no life. |
| Other players | Players pass through each other. |

Tuning numbers: `ReplicatedStorage/Shared/Config.luau`.

## Level 1 (greybox)

1. One swing
2. Three swings in a row
3. Bunny-hop runway, then pads too far apart for a walking jump
4. Wall-run right, jump across, wall-run left
5. Wall-run into two swings, up to the finish (start of stage 2)

## Out of scope for now

Theming, sound, saving progress between sessions, touch controls, monetization, other players seeing your rope, stages beyond the first.
