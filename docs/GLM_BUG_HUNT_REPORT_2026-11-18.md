# GLM pre-review bug hunt — 18 Nov 2026

Branch `feature/phase-c-gameplay-quality`, engine Godot 4.7.2, GDScript. Six tasks in the order given,
every code change gated with `p1_parse` (harness parsecheck), `bug_hunt.py` (HIGH 0 / MED 0) and a targeted
harness run. One Godot process at a time; no `.tscn`, `project.godot` or bus-layout edits.

Verification protocol: logs first, screenshots reviewed as 4-column PIL contact sheets, small fixes with dated
comments. `run_godot_check.py` treats any `ERROR:` line as a failure.

---

## Task 1 — Item reachability sweep (40 seeds) — DONE

**Bug.** On seed 41504827 the screwdriver was placed at spot 24 `(366.3, -2.4, -127.8)`, half inside the
proxy of the *later-created* empty container `EscSearch54` `(366.3, -2.7, -127.8)`. The real interact probe
only ever targeted the crate, so the item could not be picked up, although the game's own cache said
`game_reach=true`. Placement-time rays were also blind: the physics space does not flush objects created in
the same synchronous `setup()`, and the surface branch's ray mask was `1` (interactables are layer 8).

**Fix — `scripts/systems/escape_house.gd`** (dated 18 Nov comments):
- `_proxy_segment_blocked()` / `_proxy_box_blocks()` after `_reachable()`: space-independent AABB segment
  tests against already-created search containers and placed items (unrotated `BoxShape3D`, child 0). Both
  `_reachable` branches use them; the search branch accepts a hit inside the grown mesh box, the surface
  branch within 0.3 m of the target — the same rule the ray applies (the existing bed-box pattern).
- All search containers are now created **before** `_place_items()` in `setup()` (`_make_container` consumes
  no RNG, so the seeded layout stream is unchanged). Creating the empty crate after placement was the actual
  burier.
- `idx` threaded `_pick_spot` → `_reachable(s, idx)` → `skip_container`, so a search spot's own box does not
  block its own aim. `_take()` frees the taken item's proxy, so re-hides in `on_caught()` need no item exclusion.
- Harness: sweep suffix now says "no walkable aim cell; see SWEEPDIAG/SWEEPPROBE" for any failure (the old
  text named only one cause).

**Before → after (same seed):** screwdriver spot 24 `(366.3, -2.4, -127.8)`, unreachable → spot 68
`(375.83, -2.99, -132.6)` "Open the sideboard", reachable; `unreachable=1` → `unreachable=0`.

**40-seed batch** (`k*7919+13 mod 2147483647`, one Godot process per seed, sequential driver):
`SEEDSWEEP 40 seeds: items=520 unreachable=0 seeds_with_unreachable=0`; every seed a full 13-item chain
spread over ground/up/cellar; no `[Escape] no ... spot` warnings; all 40 runs `passed=True`.
Summary: `C:\Users\error\AppData\Local\Temp\opencode\seedsweep_summary.txt`, evidence `evidence/shots/sw01..40.console.txt`.

**Not fixable here:** none found.

---

## Task 2 — "Ground and background suddenly go fully black" — instrumented, see task 6 for verdict

Static analysis first: every `_fade_rect` writer is a designed cut (restore, sleep wake, abduction, catch,
hard cuts); ZONES presets are mild (road exp 1.75, colony 1.3, captive 1.35); `storm.is_enclosed()` needs a
roof plus 3 of 4 walls; `_strike()` is flash-only. No static smoking gun.

**Instrumentation — `debug_tools/c1_harness.gd`** (`watch` user arg, usable with any mode, `full` included):
- `BLACKWATCH`: viewport image → 64×36 downscale → mean luminance at ~3 Hz, logged with `t`, `stage`,
  `torch`, `pos`, `zone`, `_indoor`, exposure and fade alpha. `fade>=0.5` is tagged `cut=1` (designed, no
  shot); a real blackout (`fade<0.2` and `lum<0.01`) saves `bw_NN.png` evidence.
- `HITCH`: every frame over 40 ms logged with the same context; frames landing right after a brightness read
  are tagged `bwread=1` because `get_image()` stalls the GPU→CPU bus and is not a game stutter.

**Full-run verdict (v3_full, `watch`):** BLACKWATCH logged full-black frames in exactly two places, both
designed:
1. boot/loading (t=6.8, 17.6, 30.6–31.6 — before the harness acquires `sqd`/`player`);
2. the ending (t=907–917, stage 25): `_play_epilogue()` (`story_quest_director.gd:3841`) puts its **own**
   full-screen black `ColorRect` on layer 110 and fades it to 1 over 1.4 s. BLACKWATCH only reads the story
   cut's `_fade_rect`, so it correctly recorded `fade=0.00` while that separate overlay did the fading — the
   frames show the car's dashboard against black. `escape_house.gd:1312` documents the intent: "into the trees:
   black, and the story is told (the epilogue fades in over 1.4 s while the car still drives)".

Short near-black moments in the captive yard (t=833–866, stage 26, `fade=0`, torch on, lum 0.006–0.02)
still show a lit doorway / geometry and recover within 1–2 s — the intended dark-night look, not a blackout.
**No unintended full blackout was reproduced** in the measured playthrough; the developer's "ground goes
black for a moment" most likely refers to the epilogue fade over the drive. If it recurs mid-gameplay on
their machine, a follow-up capture there is needed.

---

## Task 3 — Release-like stutter >40 ms at scene hand-overs — instrumented, see task 6

**Before numbers** (`v2_full`, 17 Nov): `[Timing] static batch 4515 ms`, `house collision 629 ms`,
`dressing 97 ms / lighting 39 ms / tuner+occluder 108 ms`, `static batch 6862 ms`,
`captive house build 2357 ms`. These are **wall-time totals across coroutine slices**, not single-frame hitches.

**Structure:** `static_geometry_batcher.build()` merges geometry in ~10 ms slices with `await tree.process_frame`;
`_collect_jobs()` grouping is deliberately a single frame for deterministic output. `build_sync()` (station,
captive house) is synchronous but runs at designed black cuts (`station_opening.gd:132`,
`captive_chapter.gd:424` after the hard cut at line 136).

**Measurement on the dev rig** (`arrw`): steady 60–100 ms/frame baseline with spikes to ~150 ms, including
through the arrival hand-over; `bwread=1` frames are ~30–60 ms above baseline. No isolated multi-second frame
in that pass — the bottleneck on this machine is uniform per-frame cost, not a hand-over freeze.

**Real hand-over crash found by the first `watch` full run (v3_full, wall t≈54, stage 0):**
`SCRIPT ERROR: Invalid type in function '_commit_batches' ... argument 1 (previously freed) ... at: build
(static_geometry_batcher.gd:217)`. Two house setups exist: the main-menu preview and the real house. The
preview's async `build()` coroutine outlived the New Game scene change, then resumed with the freed preview
root. The earlier full run's timing happened to hide it; the sampler's readbacks widened the window.

**Fix — `scripts/systems/static_geometry_batcher.gd`, `build()`** (18 Nov comment): validate `root` at entry,
after every `await tree.process_frame`, and before `_commit_batches`; abort the now-invisible work when the root
has been freed. This also stops the stale preview batch consuming CPU during the hand-over.

**Full-run hitch statistics** (`v3_full`, 15+ min of measured play): 3,775 frames over 40 ms, of which 670 are
sampler readbacks (`bwread=1`); 918 real frames over 80 ms, 259 over 120 ms, **none over 200 ms**. Worst real
frame = 150 ms, and those worst frames are scattered across stages 0–26 (not clustered at hand-overs). This
rig renders at 40–100 ms/frame throughout; there is no multi-second freeze to spread or pre-load. The
developer's own stutter still needs measurement on their idle PC (see B4).

The concrete hand-over defect found was the crash above, now fixed.

---

## Task 4 — Fall-through spots on the forest drive / escape track — DONE

**Measurement — new `floorscan` harness mode** (captive setup as in seedsweep, player's own downward ray,
mask 1, body excluded): plot interior 0.5 m grid, 18 m ring band 1.2 m, track corridor 25 m behind the car
to 100 m ahead, 6 m wide, 1.2 m. Holes are binned 4×4 m and every hole with *nothing* below a 5 m deeper ray
is logged as `VOID`.

**Before:** plot 8188 samples / 338 holes / 29 bins; **ring 0 holes, track 0 holes** (the colony is bounded by
its ground slab + OuterLimit walls; the road at z≈1360 is not walkable, and the car rides visual-only strips).
Of the plot holes, the dense south-east cluster is the **designed pool** (deep ray hits `Piso_pisina _col` at
y −1.8…−2.7) and a few hit `Casa_col` below the shallow threshold. ~110 samples were genuine `VOID`s:
thin seams along the west/east yard margins (x≈342.8 / 378.3, z −131…−118), an interior seam at z≈−121.8
and a U-shape by the planter (x 362.8–370.8, z −138…−133). The old `[Safety]` fall logs in `q_arr*` (road
camera dive) and `spk*` (root-toggling spike tests) are test-only; `v2_full` had zero `[Safety]` lines.

**Fix — `scripts/systems/escape_house.gd`, `_build_forest()`** (18 Nov comment): seven thin invisible
`BoxShape3D` seam patches on `ForestGroundBody`, at gate height and positioned relative to the plot AABB.
The pool is deliberately **not** patched — it keeps its own deep collider.

**After:** plot 8188 samples / 222 holes (all designed pool / lower house floor) / **0 VOID**; ring 0; track 0.
Seed smoke `seed=41504827`: `items=13 unreachable=0` (colliders did not disturb item reachability).

**Not fixable here:** none found.

---

## Task 5 — No HUD over any cinematic — DONE

**Bug chain:** `player_controller._interact_target()` has no `cine_lock` gate and `Game.set_prompt()` is
called every frame from `_process` (line 1222). A cinematic camera aimed at a door/proxy therefore kept the
prompt and prompt pill on screen; the objective container had no cine term in its visibility rule either.

**Fix (18 Nov comments):**
- `scripts/player/player_controller.gd`: `Game.set_prompt("" if cine_lock else _get_current_prompt())`.
  Because `set_prompt` is edge-detected, the empty string clears both `_prompt` and `_pill` once when the
  cinematic starts and is a no-op while locked; it keys off the flag itself, so every path that sets
  `cine_lock` is covered. Subtitles remain (they are captions, not HUD).
- `scripts/systems/story_quest_director.gd`: `_process` adds `cine` to the existing `hud_blocked` edge
  detector (so `_layout_hud` re-runs on cine start/stop) and prints one `[CINE-HUD]` line when a cinematic
  takes over with the objective or prompt visible; `_layout_hud` adds the `cine_lock` term to
  `_obj_container.visible`.
- `scripts/systems/game_manager.gd`: `_hide_crosshair_on_black` also hides on `cine_lock` through its
  existing hide path (no new state).

**Verification:** full-run `[CINE-HUD]` lines (below); subtitles were left visible by design.

---

## Task 6 — Full textmode playthrough + every screenshot — DONE

`python tools/run_godot_check.py v3_full res://debug_tools/c1_harness.tscn --timeout 3000 --args full textmode watch`

- **`[C1-RESULT] failures=0 actual_ending=true`**, exit 0, no runtime errors; only the pre-existing 43
  ObjectDB shutdown-leak warning. No `FAILED:`, no `[Safety]` lines (no fall-throughs on any walked path),
  no `SCRIPT ERROR` after the batcher fix.
- Five `[CINE-HUD]` lines fired (`objective=true` each time, `prompt=true` once) — direct confirmation that
  cinematics used to start with HUD visible and that it is now hidden at the source.
- All **51** `c4_full_playthrough_NN_<label>.png` shots were reviewed on four 4-column PIL contact sheets
  (`v3full_sheet_1..4.png`): menu/difficulty, the rainy drive, the arrival and dinner, blackout wake, the
  search/stealth/cellar and gate/car/ending beats, and the post-ending menu. Clean; captions are present as
  story subtitles, objective/prompt HUD is absent from cinematic shots. The end card is intentionally black
  with typed text.

---

## Hand-over notes

- **Licensing (relay to developer, not to fix here):** Hydrogen's 10 new ElevenLabs takes
  (`noor_meal_eat`, `noor_meal_refuse`, `noor_after_meal_effect`, `noor_freezer_discovery`,
  `noor_gate_escape`, EN+UR) are missing from `docs/ASSET_LICENSES.md`. ElevenLabs free-plan takes are
  **non-commercial** and must be regenerated with Deepgram/Gemini before release.
- Commit only own changes: `git add debug_tools scripts docs`; never add art folders, zips or `GEMINI_*.md`.
- Nothing pushed.
