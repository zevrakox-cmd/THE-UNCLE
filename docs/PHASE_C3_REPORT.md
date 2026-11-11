# Phase C.3 Report - post-flashlight story, enemy AI, regressions
Nothing committed. Test harness: `debug_tools/c1_harness.tscn -- <mode>` (`c3`, `aitest`, `post`, `story`, audit modes `audit3`, `aiRoute`, ...). Evidence + logs: `evidence/phase_c1/` (`log_c3_flashlight_to_ending.txt`, `log_ai_patrol_chase_attack.txt`, `log_post_dinner_replay.txt`, `log_story_natural_playthrough.txt`, `log_e2e_c3.txt`, `c3_*.png`, `ai_*.png`).

## Result
The ending was reached through gameplay: flashlight -> light switch -> window -> key/tape -> uncle's room -> crash -> chained door -> kitchen window -> stealth -> cellar -> bolt cutters -> gate -> end screen -> freeze -> button -> main menu.
Real walking/E presses/sprint; setup (state only) is limited to the start of the c3 run (post-blackout state) and the AI test placing the Guest/player for determinism (logged as `!! jump`).

## Old bedroom references (1.6-3.2, -11.8 and friends) - verified purpose, then fixed
| Reference | Purpose | Status |
|---|---|---|
| bed (2.4,-11.8), flashlight (3.2,-11.8) | player bed / flashlight | already moved (C.2) to bed_03 |
| light switch (1.7,4.8,-9.8) | bedroom switch | reachable (audit) - kept |
| window look (2.04,4.8,-5.2) | "front window" | was above the stair landing (player stood at y 2.3) -> moved to the real front window (4.4,5.1,-0.2) |
| wardrobe/hide (1.6,-11.8) | hiding spot | was inside a wall + teleported the player there -> now the hall closet (closet_door_03), hide in place via seated mode |
| catch respawn (2.4,-11.8) | checkpoint | -> (5.3,3.99,-4.3) beside the real bed |
| Guest `BEDROOM_MIN/MAX` (-4..0,-8..-4) | "Guest never enters the bedroom" | measured front bedroom x3.0..7.4, z-3.9..0.6, door x5.8 on its north wall; threshold point added |
| uncle room (6.42,-11.84) | Uncle's room / trigger z<-10,x>5 | active, reachable - kept |
| cellar door (3.5,-14.2), cutters (3.5,-16.0) | backyard | beside a solid block, unreachable -> (5.0,-15.4)/(5.0,-17.3), visible hatch prop |
| gate (2.04,14.5) | colony gate | beyond the invisible perimeter wall at z 6-7 -> gate prop + interact box at (2.04,5.2) |
Props added (simple boxes): colony gate with chain (chain disappears when cut), cellar hatch (lid opens).

## Enemy AI (all verified in-game, see log_ai_patrol_chase_attack.txt)
Root causes found:
1. The runtime NavigationMesh was unusable (238 polygons, interior floors missing) -> every target "unreachable", Guest jittered. Replaced by `scripts/ai/guest_grid_agent.gd`: A* over a lazily built walkability grid on real collision (floor ray + capsule per cell, ledge check, string pulling, wedge recovery with temporary blocks, replan throttle). Same API as NavigationAgent3D.
2. Chase lean tilted the CharacterBody3D capsule 16 deg and jammed it on the porch ramp (stood still in CHASE) -> lean applied to `Visual` only; the body also turns toward the intended direction when blocked.
3. CHASE lasted 0.1 s (field-of-view cone lost sight when the path bent) -> clear-line check ignoring facing + 1.5 s grace.
4. Flight-1 stair ramp stopped 0.27 m under the landing (the player steps up, the Guest cannot) -> bridge ramp; porch ramp raised 4 cm above the stair risers.
5. Attack/lurk clips: attack lunge one-shot at <= 1.9x catch range during CHASE; lurk (looped) while stalking/waiting in SEARCH; grab on catch. Hips baking and model facing from C.2 still hold.
6. Catch handling: story proximity check fired every frame (39 triggers) and `Game.on_player_caught` sent the player to the world spawn -> single `_catch_active` guard, catches go through the Guest (`_catch_player`) which hands to `StoryQuestDirector.on_guest_caught` during stealth.
States exercised: DORMANT, PATROL (28 m routes through rooms, garage, yards, stairs), detection at 4.3 m, CHASE, attack lunge (started at 2.4-3.0 m), catch at ~1.7 m, recovery (4 s frozen -> DORMANT -> PATROL), lost player (CHASE -> SEARCH walk/lurk -> DORMANT -> PATROL), facing vs velocity (<=5% of moving ticks >60 deg off), 0 wall-overlap ticks, no jumps except logged test placements.

## Other repairs
Stand-up: Uncle now exits sideways (north) instead of through the chair back. Upstairs: three dim warm lamps (hidden during blackout). Ending screen: centred (CenterContainer), mouse released, player frozen, Guest stopped, button verified -> main menu. TV spot, Guest respawn (garage) and stealth spawn moved off the stair base.

## Regression results
* `test_e2e_systems.tscn`: ALL 6 PASS (Door_008/001/004 assertions intact), re-run after the last code change.
* Opening+dinner natural run (`story`): passes (knock prompt, door, foyer, Uncle seats, Sit prompt, seated, stand, TV_EVENING).
* Dinner -> flashlight (`post`): passes (TV, kitchen, police, deadbolt, oven, stairs, startle, bed, blackout 1 lamp left, flashlight).
* Flashlight -> ending (`c3`): passes.
* Parser/runtime errors: none in the game scripts in these runs. Only harness errors after the house scene is freed by the end button.

## Remaining defects / not verified
* Uncle's stand-up capsule still overlaps the chair for ~0.6 s at the seat (cosmetic, he has no collider).
* In the c3 ending run the Guest never actually caught the player (the AI test and two earlier c3 runs did, with respawn/recovery); stealth interaction with crouch was not tested (the player has no stealth-specific input in this flow).
* Wardrobe/closet hiding is functional but the Guest's search-of-hiding-spots logic was not exercised with it.
* The cellar is a hatch prop (no interior), the gate/cellar visuals are placeholders.
* Master loudness, 1280x720 hardware capture, `guest_ai` encounter/ENCOUNTER state and night-phase scripting were not tested.
* Blackout sets every house lamp invisible; storm/lightning light left as designed.
