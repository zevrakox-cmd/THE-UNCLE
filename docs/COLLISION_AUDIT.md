# Collision audit (16 Nov 2026)

Source: the `full` harness run (`evidence/shots/phaseA_full.console.txt`). The harness walker reports `walk_to FAILED/stuck`
when its capsule stops short of a waypoint. All of these recovered: the run ends `failures=0 actual_ending=true`, so no
story route is blocked. The player's step-up limit is 0.32 m (`player_controller.gd` MAX_STEP_HEIGHT) with
`floor_snap_length` 0.35 m.

| # | Where | Stuck at → target | Rise | Cause (from the numbers) | Status |
|---|---|---|---|---|---|
| 1 | Front porch, arrival | (0.82, 0.40, 1.36) → (2.04, 0.70, 1.40) | +0.30 m | Porch lip right at the step limit; the walker hits it at an angle. The player's step logic and the `StairRamp_Porch` ramp take it. | OK in play, watch in the manual test |
| 2 | Kitchen, to the leftovers | (7.29, 0.65, -9.03) → (7.30, 0.62, -9.25) | 0 | Capsule blocked 0.22 m short by the counter or fridge door: the target is inside furniture reach | Harness waypoint too deep; not a gap |
| 3 | Upstairs landing | (5.08, 3.97, -3.74) → (4.65, 5.07, -3.75) | +1.10 m | The planned path aims at a waypoint a storey up: stairs needed, not a step | Harness path, recovers via the stair route |
| 4, 5 | Hall to the upper floor (retry) | (6.07, 0.65, -11.49) → (6.50, 1.65, -11.50) | +1.00 m | Same: a stair waypoint taken straight | Harness path |
| 6 | Captive yard → cellar stairwell | (344.30, -0.19, -128.20) → (344.00, 0.45, -128.21) | +0.64 m | Stairwell entry above the step limit: the stair ramp starts a little inside | Recovers; candidate for a longer ramp |
| 7 | Captive yard | (375.96, -0.19, -120.81) → (376.51, 0.63, -120.79) | +0.82 m | Patio edge / terrace step | Recovers; the terrace has stair ramps elsewhere |

## Fixed in this pass

- Rain-only roof shells (`rain_fx.gd`) are on physics layer 21, which nothing else collides with: they cannot snag the
  player or the AI.
- The escape car's use box wraps the whole car, so it can be reached from either side.
- Pool rainwater has no collision (wading into the pool works as before).

## To check by hand (the developer's play)

- The porch lip (#1) at a run, from both sides.
- The captive cellar stairwell (#6): if it catches, lengthen `STAIR_RAMPS` in `abandoned_house.gd` by 0.5 m.
