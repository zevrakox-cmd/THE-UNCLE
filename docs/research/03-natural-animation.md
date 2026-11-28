# 03 - Natural Character Animation (pipeline research)

Goal: character motion that reads as AAA survival horror (RE-class *feel* only; nothing copied), on low-end Android
(GL Compatibility renderer, `project.godot:160`). Scope: Chachu/Guest, officer and NPCs, the player's body and
first-person arms. Research date 2026-11-27. Web search was unavailable during this pass, so Godot API names come from
the code that already runs in this repo plus knowledge of 4.4-4.6 releases: **check each against the 4.7 class reference
before building on it.**

## 1. What exists today

| Area | File | What it does |
|---|---|---|
| Enemy clip bridge | `scripts/enemy/guest_ai.gd:3053-3330` | A bare `AnimationPlayer` with `play(clip, 0.22)` cross-fades. Clips are picked by substring match on names (`ANIM_CLIP_NAMES`), with a speed-threshold choice of idle/walk/run/lurk and hysteresis. One-shots (`grab, attack, search_door, search_low, flinch`) hold the rig until they finish. `speed_scale = speed / 1.27` (walk) or `/ 2.94` (run) to stop foot sliding. Clips are loaded at runtime from `.glb` files, and the zeroed hips track is patched (`_bake_zeroed_hips`). |
| Enemy clips | `assets/animations/guest_{idle,walk,chase,grab,attack,lurk}.glb`, `assets/animations/retargeted/uncle_*.tres` (12 clips: idle, walk, run, crouch_idle, crouch_walk_forward, open_door, pick_up, hit, sit, sit_down, stand_up, talk) | Mixamo-rig clips, all in place (no root motion). Mixamo provenance is noted in `docs/ARGON_PLAYTEST_REPORT.md:255`. |
| Officer/NPC | `scripts/characters/officer_actor.gd` | `retarget()` rewrites track paths and applies a +90 deg X hips correction (the source was exported lying down). `stand_clip()` builds a 1 s loop from the rest/T-pose and `ActorActing` lowers the arms. `play()` is a plain cross-fade. |
| Procedural layers | `scripts/characters/head_look.gd` (custom `SkeletonModifier3D`, neck 35% / head share, eased), `uncle_gait.gd` (limp, hip drop, stiff knee, head tilt, `step_scale()`), `actor_acting.gd` (breathing, glances, speech beats), `face_rig.gd` (jaw morph only, no eyes), `uncle_posture.gd`, `pose_fade.gd`, `sleep_pose.gd`, `dinner_pose.gd` | Good bespoke additive work, but every layer is hand-written bone math (`set_bone_global_pose`). |
| Built-in modifiers in use | `scripts/ai/hunter_head_look.gd` (`LookAtModifier3D` on `mixamorig_Head`, limits 140/70 deg), `scripts/ai/hunter_body.gd` (`TwoBoneIK3D` grab reach with pole nodes, tweened) | Shows that the 4.6+ IK/LookAt nodes work on this rig. Note that two head-look systems exist (`head_look.gd` and `hunter_head_look.gd`). |
| Player body | `scripts/characters/player_body.gd` | Aarav FBX (28 bones): stand/walk/run/crouch/crouch_walk clips, shadow-only meshes, `fp_hide_bones.gd`. |
| FP arms | `scripts/player/player_controller.gd:326-1060`, `scripts/characters/viewmodel_grip.gd`, `assets/player/arms/arms_rig.glb` (clips `grab_R/L, relax, rest, guard_idle`; probe `evidence/probes/arms_rig.gd`) | The hold pose is built by sampling clips at runtime (`advance()`). Two-bone wrist/elbow placement. Bob/sway is code-driven. |
| Doors | `assets/animations/door_open*.glb`, `door_close*.glb` | Prop animation only. No synced character door interaction. |
| Unused libraries | `assets/animations/argon_cc0/universal_animations_cc0.glb` (CC0), `assets/animations/psx_library/` (15-bone PS1 rig, itch licence) | Not referenced by gameplay code. |

`AnimationTree`, blend spaces, root motion, foot IK and any animation LOD/throttling: **none in game code** (grep finds
them only in `addons/`).

## 2. Gaps against the quality bar

1. **No locomotion blending.** The rig snaps between discrete clips with a fixed 0.22 s cross-fade. There is no
   walk/run blend by speed, no start/stop/turn-in-place clips and no lean into turns. This is the biggest "game-y" tell.
2. **Feet are not planted.** Speed scaling fixes the stride but not stairs, thresholds or rugs: no foot IK and no
   pelvis drop. The limp modifier makes this worse on uneven floors.
3. **No root motion** for one-shots (lunge, grab, door open, stoop). The code moves the body while the clip plays in
   place, so the lunge and grab slide.
4. **Interactions are not synced.** `search_door` plays without the door, without warping to a hand target and without
   aligning to the door hinge. Player hiding/door/pickup has no matching body or arm animation.
5. **Reactions are thin.** There is one `hit` clip: no directional flinch, no stagger blend-out, no "hear a sound"
   head-snap, and no anticipation pose before the chase other than the head tilt.
6. **Eyes do not exist.** Head-look only (`face_rig.gd` animates the jaw). AAA tension comes from eye contact first,
   with the head following about 150 ms later.
7. **Arms feel.** No procedural recoil/inertia spring on camera turns, no breathing or fear tremor tied to the stalker's
   distance, no hand reach to doors or drawers, and the hold pose is rebuilt by sampling at start-up (fragile).
8. **Pipeline fragility.** Substring clip lookup, runtime retargeting/patching (hips 0-baking, lying-down correction,
   +90 deg yaw fixes in 3 places), and bespoke bone math that duplicates engine modifiers.
9. **No cost controls.** Every skeleton and modifier runs every frame, even off-screen or 20 m away.

## 3. Prioritised steps

| # | File / asset | Change | Gain | Effort |
|---|---|---|---|---|
| 1 | new `tools/bake_retargets.gd` (editor/headless tool) -> `assets/animations/retargeted/*.tres` | Bake **all** corrections offline (hips rest fix, lying-down rotation, +X->-Z facing) and stop patching at runtime in `guest_ai.gd:_bake_zeroed_hips` / `officer_actor.retarget`. Better: import through Godot's `BoneMap` + `SkeletonProfileHumanoid` retarget in the `.glb` import settings so every rig shares bone names. | Deterministic clips, faster load, unlocks AnimationTree reuse across characters | M |
| 2 | new `scenes/characters/uncle_anim_tree.tres` + `guest_ai.gd:_sync_animation_state` | Replace `_play_state_clip` with an `AnimationTree`: root `AnimationNodeStateMachine` {Locomotion, Lurk, OneShots, Seated}. Locomotion = `AnimationNodeBlendSpace1D` (idle 0, walk 1.27, run 2.94 m/s; `sync` on). Fill one-shots with `AnimationNodeOneShot` (fade in 0.12 / out 0.25). Drive it from 3 params: `speed`, `alert`, `state`. Keep the clip names as constants, not substring search. | Smooth speed-driven gait, no snapping, editor-tunable transitions | M |
| 3 | same tree, `AnimationNodeTransition` + `xfade_curve` | Per-transition ease curves (chase start 0.15 s ease-in, stop 0.35 s). Add `AnimationNodeAdd2` layers for breathing, fear and a "turn lean" fed by angular velocity. | Weight and anticipation | S |
| 4 | `guest_ai.gd` lunge/grab, `uncle_*` one-shot clips | Re-export lunge/grab/door/stoop **with** root motion. Set `AnimationTree.root_motion_track = "Skeleton3D:mixamorig_Hips"` and apply `get_root_motion_position()` / `_rotation()` to `velocity` in `_physics_process` during one-shots only. Locomotion stays in place plus speed sync. | No sliding on the scariest moments | M |
| 5 | new `scripts/characters/foot_ik.gd` | Two `TwoBoneIK3D` (UpLeg/Leg/Foot) with targets from 2 downward raycasts per foot (PhysicsDirectSpaceState3D, layer = floor only), pelvis offset = lowest foot delta, eased 10/s. Bake foot-lock curves (`l_foot_plant` 0/1) into the walk clips as Bezier/value tracks to set IK weight. Run it **only** when within 8 m and on-screen. | Planted feet on stairs/thresholds: the single biggest "natural" gain | M |
| 6 | merge `head_look.gd` + `hunter_head_look.gd` -> one `LookAtModifier3D` chain | Use engine `LookAtModifier3D` on Neck (35%) and Head (100%) with `influence` eased, `transition_type`/`duration` for natural lag, origin from bone. Add **eye bones** (or UV-offset eye decals on low tier) driven by a second, faster LookAt (eyes lead about 0.15 s, saccade jitter 2-3 deg every 0.4-1.2 s). | Eye contact = dread | M |
| 7 | `scenes/props/door*.tscn` + uncle `open_door` | Synced interaction: a `Marker3D` "hand_anchor" and "stand_point" on each door. Before the clip, the Uncle turns and steps to `stand_point` (0.25 s tween). During the clip, `TwoBoneIK3D` right hand -> handle with weight from a clip curve. The door's own anim starts on a Call Method track at the contact frame. Reuse it for the wardrobe/bed checks (`search_low`). | Believable search/hunt beats | M |
| 8 | reactions | Add directional hit/startle clips (front/back/left/right) in a `BlendSpace2D`, a "hear" head-snap (LookAt at full influence for 0.3 s, then ease), stagger-to-locomotion transitions. Optional low-cost hit wobble: a `SpringBoneSimulator3D` on spine/head with high stiffness. | Life, readability of AI state | M |
| 9 | `viewmodel_grip.gd`, `player_controller.gd` arms | Bake the hold pose to a `.tres` offline (drop the runtime `advance()` sampling). Add a spring (critically damped, k about 120, d about 18) for arm lag on camera yaw/pitch, a footstep-synced bob from the player's speed, a fear tremor (1-2 mm noise, 8 Hz) scaled by `menace`, and hand-reach IK to door handles/drawers via the same `hand_anchor`. | First-person feel, the thing the player sees 100% of the time | M |
| 10 | `player_body.gd` | Move to a small AnimationTree (BlendSpace1D stand/walk/run + crouch BlendSpace1D) so the shadow matches the speed. Shadow-only, so run it at a throttled rate (step 11). | Consistent shadow and body awareness | S |
| 11 | new `scripts/systems/anim_lod.gd` (autoload) | Per-character tiers by distance and `VisibleOnScreenNotifier3D`: **T0** (<8 m, on-screen) full tree + IK + LookAt at 60 Hz; **T1** (8-20 m) tree at 30 Hz (`callback_mode_process = MANUAL`, call `advance(accum)` every 2nd frame), IK off, LookAt on; **T2** (>20 m or off-screen) tree at 10 Hz, all modifiers `active = false`; **T3** (off-screen and the AI is idle) `active = false`. Keep the AI and collision unthrottled. | Cuts CPU skinning/pose cost on low-end SoCs | S |
| 12 | `tools/` import presets | Bone budget per tier: Low <= 33 bones (current Mixamo), no finger bones on NPCs (strip in BoneMap), arms rig fingers only on the viewmodel. Animation import: `Optimizer` on, max error 0.5-1.0 deg, 30 fps keys, `compression` on for long clips; strip scale tracks. | Smaller APK and memory, faster blends | S |

Order: 1 -> 2 -> 11 (the base plus a safety net) -> 5, 6 (the natural feel) -> 4, 7, 9 (interactions/FP) -> 3, 8, 10, 12.

## 4. Godot 4.7 notes (verify in the class reference)
- `SkeletonModifier3D` stack order = child order under the `Skeleton3D`. Modifiers run after the AnimationMixer
  each frame. Put the gait, then foot IK, then LookAt (neck, head), then eyes last.
- IK family (4.6+): `TwoBoneIK3D` (used in `hunter_body.gd`), `FABRIK3D`, `CCDIK3D`, `JacobianIK3D`, `SplineIK3D`,
  plus `LimitAngularVelocityModifier3D` (smooths sudden LookAt snaps). `BoneConstraint3D` subclasses
  (`AimModifier3D`, `CopyTransformModifier3D`) suit eye-to-head and the twist bones. `ModifierBoneTarget3D` exposes a bone as
  a node target. Every modifier has `influence` (0..1) and `active`: blend these instead of toggling.
- `AnimationMixer.callback_mode_process = ANIMATION_CALLBACK_MODE_PROCESS_MANUAL` plus `advance(delta)` is the
  throttle hook. `deterministic = false` saves work on blend trees. `AnimationTree.root_motion_track` plus
  `get_root_motion_*()` are for one-shots.
- `AnimationNodeBlendSpace1D.sync = true` keeps the walk/run footfalls phase-aligned during blends.

## 5. Mocap sources (commercial mobile use)
| Source | Terms (summary; re-read before shipping) | Use for |
|---|---|---|
| **Mixamo** (Adobe) | Free, royalty-free in commercial games incl. mobile; may not redistribute raw files or sell as asset packs; needs an Adobe ID. Already the project's base. | Locomotion, crouch, door, pick-up, zombie/creep sets |
| **Quaternius Universal Animation Library** (`argon_cc0`) | CC0 | Fillers, NPC idles |
| **CMU Graphics Lab mocap** | Free for any use incl. commercial; credit requested; needs cleanup and retargeting (BVH) | Rare motions (crawl, stumble) |
| **Rokoko free library / Rokoko Vision (own capture with a phone)** | Free library under Rokoko terms (check per pack); own captures are yours | Custom "Chachu" limp, stalking, the cultural gestures (prayer/chilla poses) |
| **ActorCore (Reallusion), Fab marketplace packs** | Paid, royalty-free in games; read per-licence engine and redistribution clauses | Polished horror/stealth sets |
| **Bandai Namco / most academic datasets** | Often **CC BY-NC**: **not allowed** commercially | Avoid |
Record every clip's source and licence in `docs/ASSET_LICENSES.md` (one row per clip file).

## 6. Risks and preventive measures
| Risk | Prevention |
|---|---|
| AnimationTree migration breaks AI-driven one-shots (grab timing, catch cut) | Keep `_play_clip_direct` as an API facade that sets tree params. Add a headless test in `debug_tools/` that asserts the state->node mapping and one-shot completion signals. |
| Root motion pushes him through walls or out of the navmesh | Apply root motion through `velocity` + `move_and_slide()` only, clamp per frame, disable it if `NavigationAgent3D` reports off-mesh. |
| IK pops (weights snapping, knees flipping) | Ease `influence`, always use pole nodes, clamp the pelvis offset to 0.25 m, use `LimitAngularVelocityModifier3D` on the head. |
| Double head-look systems fighting | One owner (step 6). Remove `head_look.gd` once parity is shown. |
| Mobile frame drops from raycasts/IK | Tier LOD (step 11), 2 rays per foot at 30 Hz max, profile on the lowest target device before enabling T0 features. |
| Licence contamination (NC datasets, store EULAs) | Licence row per clip; reject anything NC; never ship raw Mixamo FBX unpacked in the APK (imported `.tres`/`.res` only). |
| Uncanny eyes on low-poly faces | Small saccades, limited range (25 deg), blink via `face_rig.gd`. Test with players; fall back to head-only on the Low tier. |
| Retarget drift (facing fixes in 3 places) | Single offline bake (step 1) with a facing convention (-Z forward) documented in the tool header. |
