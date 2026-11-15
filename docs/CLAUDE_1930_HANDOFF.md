# Claude continuation — user visual/horror QA, 15 November 2026

The user gave Codex this request directly: continue improving THE UNCLE until
19:30 Asia/Karachi while Claude's quota resets. They authorized two GPT-6 Luna
reviewers at high reasoning. Both reviewed the live checkout; no commits.
Codex cannot see remaining weekly quota. Preserve all existing dirty changes.

## Copy-paste continuation prompt

Continue in `G:\Games For Playstore\the-uncle`. Read this report and
`docs/RIG_COLLISION_REVIEW_2026-11-15.md` first. Reply in English. Do not commit.
Do not launch the editor GUI or compete with another Godot process. The console
and its child game executable can belong to the same running test: inspect command
lines before deciding ownership. Never kill someone else's run.

The user reports: station/colony exterior lights absent during opening; journeys
too short; empty world/black sheet visible at colony entrance; effects appear only
after leaving the car; slow loading; malformed Chachu/attendant shoulders and
flipped hands; too few animations; window/closet collision; early upstairs scare;
loose latch escape passes through closed geometry; falling cellar lock disappears;
fridge/Chachu visual disappearance around lights-out; car texture issues (last
sentence was unfinished). Screenshot shows a broad black upper wall/ceiling strip
above the TV. Its mesh/material cause has NOT been identified. Do not announce it
fixed without reproducing that exact viewpoint.

Canonical names: Noor-ul-Arafat Lashary Baloch (Noor), Chachu Nadeem. English TTS
must be British/American only; Urdu delivery exclusively for Urdu. Local auditions
are pending human acceptance; do not publish rejected voices or regenerate all
dialogue based on an automated critic. See `docs/VOICE_V2_AUDITIONS.md`.

## This pass changed code — NOT runtime verified

1. `scripts/cinematics/intro_director.gd` (Luna world reviewer): arrival initial/
   road cap 11 -> 7.5 m/s, retains 4.5 m/s turns; departure auto and maximum
   manual speed 12.5/11 -> 8 m/s. Nominal 550 m auto leg ~69 s vs ~44 s.
   Route geometry is unchanged. Check pacing against radio/dialogue and all turns.
2. `scripts/systems/story_quest_director.gd`: removed stair-coordinate polling
   of upstairs scare. Added `try_bedroom_startle(door_body)` guarded by stage,
   upstairs player height, front-bedroom leaf bounds and player proximity.
   `scripts/interactables/house_door.gd` calls this before ordinary non-front-door
   interaction. First matching door attempt stays closed, triggers the existing
   conversation, checks behind Noor first for clear spawn room and adds a short
   dark-red flash through the existing accessibility-aware JumpScareFX helper.
   VERIFY the actual guest-room leaf matches the y/z guard, is closed, and the
   existing camera/talking behavior is comfortable. No runtime screenshot yet.
3. Same director: kitchen latch needs three interactions, keeps the player inside
   for first two, then opens real sliding patio door before moving through its
   west opening. Temporarily preserves/restores cine_lock; movement begins after
   door animation lead-in. Story advancement delay 1.2 -> 2.2 s. VERIFY actual
   opening clearance and latch mesh. This uses the existing patio representation;
   it is not a newly modeled animated window latch. Update harness interactions
   to tap three times instead of assuming first-tap success.
4. `scripts/world/cellar_world.gd`: padlock is detached from door into a persistent
   RigidBody3D, mass .3, continuous collision detection, world collision mask,
   small box shape and angular velocity. Replaces downward tween + queue_free.
   VERIFY it rests on the landing and stays visible after door opens.
5. `scripts/systems/house_collision_builder.gd`: window/glass name prefixes now
   receive exact trimesh collision, instead of being omitted by the whitelist.
   Does not add a giant AABB across multiple windows. VERIFY actual imported names,
   glass pane coverage, both collision sides, patio clearance and hide spots.

No changes were made to character rigs, lighting, loading, world size, scene
files, project settings or bus layout in this pass. Do not attribute earlier
Claude/Codex edits to this pass. No success/compile claim is warranted yet.

## Validation and immediate priorities

At ~19:25, processes 16988 (console) /12192 (game child) were running
`c1_harness.tscn -- full qa-background qa-no-autosave`, log
`evidence/shots/full_after.log`. They predate this pass's changes. The log already
showed repeated walk_to failures at (7.845425,.645468,-9.345795), stage DOOR_LOCKED,
and disabled chained-door/window interactions. Treat that existing run as failing,
not evidence these new edits pass. Recheck process state; IDs may change.

Codex's first attempted parse check was stopped by its process guard before launch.
Godot became free around19:28. A standalone check-only of the director then failed
to resolve the existing Game autoload (line217), so it was replaced with the actual
project harness. `horror_1930_parse` passed headless Compatibility: exit0,
failures0, no runtime errors, no shutdown leaks. Log/result are under evidence/shots.
That run built118 structural trimeshes and373 furniture boxes. It does not verify
the new window collision visually. Current CPU timings in that headless run were
352 ms collision,556 ms batching; these are observations, not before/after gains.
The headless station smoke test was started next; see final validation below.
Next run station, night and full harness
runs with console/log SCRIPT ERROR checks. Inspect screenshots, not exit code only.
Do not call a parse pass visual validation. Check both Compatibility and Forward+.
Do not remove accessibility flash/shake controls. Manual bedroom-door interaction
must now replace the old test's automatic stair-trigger expectation.

Investigate the current DOOR_LOCKED stuck position first. Then validate actual
lights/materials from seated car and on foot before changing exposure globally.
Station currently creates five positive-energy OmniLights; that fact does not
prove visible illumination. PerfTuner fades lights from24 m across12 m and caps
ordinary omni range at7.5 m. Colony street lights are deferred and mesh-name based.
PSX effects read saved A11y setting in _ready; duplicate intro effect is removed
when parent effect exists. Diagnose settings, CanvasLayer and active camera timing.

Rig review: attendant substitutes Character_29 into officer_actor but still loads
officer retargeted clips. Check bind-pose compatibility. Chachu has an existing
UnclePosture modifier. Keep the already documented 0-degree hand twist and disabled
collarbone reset until screenshots prove a better correction; do not blindly
restore the previous80-degree twists. Re-export/retarget clips against each actual
skeleton if needed. Validate idle, walk, turn, talk, sit and reach from front/side.

Loading: threaded loader exists, with intentional3.2 s house concealment. Measure
resource load, scene instantiation, collision construction, shader warmup and
post-load dressing separately. Removing the delay alone is not a measured fix.

## Reference-led direction (five verified sources)

Use P.T. as a reference for familiar domestic space becoming wrong, controlled
visibility and anticipation. It is an artistic reference, not an objective ranking
or permission to copy assets/scares. Prefer motivated spatial sound and readable
lighting; avoid arbitrary flashing, volume spikes and a monster visible spawning.
Retain a quiet recovery beat after a scare. Recommendations below are our design
inferences, not claims that the cited pages prescribe this exact implementation.

- [BFI on P.T.](https://www.bfi.org.uk/features/pt-10-years-hideo-kojima-guillermo-del-toros-horror-micro-masterpiece): verified retrospective; domestic repetition/unease reference.
- [Creative Assembly / GDC: Building Fear in Alien: Isolation](https://www.gdcvault.com/play/1021852/Building-Fear-in-Aliens): developer overview emphasizes an underpowered player, sensory creature behavior and visual/aural immersion. Overview read; full video not claimed watched.
- [Remedy's Alan Wake 2 developer talks](https://www.remedygames.com/article/explore-remedys-gdc2024-talks-on-creating-alan-wake-2): official index includes environment, audio, mission and narrative talks. Index verified; linked slide decks not claimed fully studied.
- [Godot: lights and shadows](https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html): emissive surfaces alone do not generally light neighboring objects; verify real light nodes and masks/ranges.
- [Godot: background loading](https://docs.godotengine.org/en/stable/tutorials/io/background_loading.html): threaded_get still blocks if requested before ready; poll status and measure main-thread scene work.

Suggested next improvements after blockers: layered distant roofs/tree lines to
hide world boundaries, selective lit neighbor windows with opaque room backing,
visible canopy tubes plus localized pools of light, unique spatial cues before
reveals, character-specific animation coverage, and a repeatable first-ten-minutes
visual/collision route. Budget these for Android; do not simply add global lights
or make the map enormous. Verify sources for each substantial new design choice.

## Final validation at the 19:30 handoff

- `evidence/shots/horror_1930_parse.result.json`: passed, no script errors or leaks.
- `evidence/shots/horror_1930_station.result.json`: NOT PASSED; the deliberately
  bounded75-second run timed out (exit124), with no script errors before timeout.
  The last dialogue was Noor answering the attendant at72.2 seconds. It did not
  finish the station/journey and is not a successful station regression check.
  Rerun with the normal400-second budget once Godot is free. No active test from
  this pass should remain after the wrapper's timeout cleanup; verify processes.
- Earlier `full_after.log` failures remain separate and require investigation.
- No rendered verification of this pass, no rig/lighting/loading completion claim,
  no commit. Static text checks found no duplicate functions or mixed leading
  tab/space indentation in the five changed scripts; these add no runtime proof.
