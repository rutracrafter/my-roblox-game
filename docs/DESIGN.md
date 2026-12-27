# Game design

An obby where you swing instead of run and jump. Players cross themed stages; the start of each stage is a permanent checkpoint.

**Every 30 seconds:** read the gap ahead, pick an anchor, swing, release at the right moment, keep your speed into the next move.

## Mechanics

| Mechanic | Rule |
| --- | --- |
| Swing | Hold grapple to hang from any solid surface above you, let go to fly. The rope swings you; it does not pull you to the anchor. Pumping (steering along the swing) builds speed up to a point; strafing builds more. |
| Green anchors | Extra swing points placed in open air. They get generous aim assist and win over a plain surface near the crosshair. |
| Strafe | In the air, turning keeps your speed. Holding A or D while turning the camera the same way gains speed, in the air and on the rope. Holding W turns you too, but gains nothing. |
| Bunny-hop | Jumping again as you land keeps your speed and adds a good chunk, up to 100. Past that only strafing and swinging add more, up to the overall cap of 180. Holding jump works. Running normally bleeds extra speed off. |
| Wall-run | Touch a wall in the air while moving along it. Lasts up to 2.4 seconds. Jump to leap off. The same wall can't be run twice in a row. |
| Barriers | Solid panes to steer round. See-through, so you can plan past them, with an opaque frame and bars so they read as solid. You can't run on them, and the rope only takes one when there is nothing else. |
| Ledge catch | Arriving slightly low at a platform still lands. Arriving lower becomes a climb that costs your speed. |
| Checkpoints | Stage starts and rest platforms both set where you respawn. Falling costs no life. |
| Other players | Players pass through each other. |

Tuning numbers: `ReplicatedStorage/Shared/Config.luau`.

## Level 1 (greybox)

1. One swing
2. Three swings, weaving round two barriers
3. Hop slalom round four barriers, then gaps too wide for a plain running jump
4. Wall-run right, jump across, wall-run left
5. Swing from a plain roof, no green anchors, round two hanging barriers
6. Wall-run into two swings round a barrier, up to the finish (start of stage 2)

## Out of scope for now

Theming, sound, saving progress between sessions, touch controls, monetization, other players seeing your rope, stages beyond the first.
