# THE UNCLE - priority pass, 18 Nov 2026

Branch `feature/phase-c-gameplay-quality`, Godot 4.7.2 (GL Compatibility), dev rig Intel iGPU (40-150 ms
frames, ~7 fps under the harness). Four items from `docs/prompts/OPENCODE_PRIORITY_FIXES_2026-11-18.md`;
the first three are code changes, the fourth is a read-only audit.

Gates after every edit: `run_godot_check.py ... --args parsecheck` passed, `tools/audit/bug_hunt.py`
HIGH 0 / MED 0. One full run at the end: `--args full textmode`.

---

## Task 1 - the black screen at the start of the game

### What it was
Two black layers stacked at boot, plus an exposure ramp that started from the wrong zone:

1. The intro holds its own `_black_overlay` at alpha 1.0 through the first title line (`_start_arrival`),
   and only fades it under the *second* line - roughly 14-17 s of a picture that is correctly rendered
   underneath. The loading screen's fade-out uncovers an already-black scene, so the player sees a second,
   redundant black screen after the loader.
2. `atmosphere.gd` started from the colony exposure (`exp=1.30`) and crawled to the road value (`exp=1.75`)
   at `delta * 0.6`, so the first seconds of the night road were darker than the designed look.
3. There was no single "the world is allowed to be seen" moment: the loader could finish while the intro
   overlay was still opaque.

### Fix (3 small changes)
- `scripts/cinematics/intro_director.gd:168` (`_start_arrival`): the black overlay now fades to 0 over 0.9 s
  as the arrival starts. The title still types over the picture; the old fade at line 200 is a no-op.
- `scripts/ui/loading_screen.gd:109` + `:125` (`_clear_intro_black`): before the loader fades out it finds
  the intro's `_black_overlay` and fades it (0.5 s) if it is still opaque, so the loader's own fade
  uncovers the lit world, not a second black frame.
- `scripts/systems/atmosphere.gd:232` (`_process`): the first processed frame snaps `_cur` to the current
  zone's settled target instead of blending up from the colony value. Later zone changes still blend.

### Evidence (`evidence/shots/t1_arr.console.txt`)
```
[C1] [BLACKWATCH] low lum=0.0232 t=14.5 ... intro=0.70 zone=road exp=1.75
[C1] [BLACKWATCH] low lum=0.0356 t=14.9 ... intro=0.36 zone=road exp=1.30
[C1] [BLACKWATCH] ok  lum=0.0779 t=15.1 ... intro=0.00 zone=road exp=1.75
[C1] [BLACKWATCH] ok  lum=0.0790 t=15.4 ... intro=0.00
...
[C1] [BRIGHTCHECK] after hand-over min=0.250 mean=0.251 over 9 samples
```
- No `BLACKOUT` line and no `lum=0.0000` sample in the whole run (before: B22 measured 0.0000-0.0098 at
  boot). The only sub-15 % frames left are the 0.6 s designed reveal.
- The night road then sits at ~0.075 luminance (its intended look); the porch after the hand-over is 0.25+.

---

## Task 2 - the station -> house hand-over hitch

### What it was
`intro_launcher._on_finished` called `_station.queue_free()` in one go. The station is ~1,000 nodes (its own
models, lights, colliders, batches); Godot freed the whole subtree in the frame control came back, and the
first-person arms/torch materials compiled immediately after. Measured before: a single 140 ms frame
(`[HO] station tree freed at t=4.75 frame=140 ms`, worst 149 ms).

### Fix
- `scripts/cinematics/intro_launcher.gd:179` (`_free_in_chunks`), awaited from `_on_finished` (`:142`):
  `process_mode` is disabled first (scripts/timers/tweens stop), then the 1,031 leaves go 48 per frame over
  ~22 frames; the root is freed last. Because `_on_finished` awaits, the launcher outlives the batches (a
  coroutine of a freed node would stop and leave the station in the tree).
- `scripts/cinematics/intro_launcher.gd:75` (`_begin`): the house's shader warm-up
  (`scripts/fx/shader_warmup.gd`) now also runs here, during the opening drive behind the loader, instead of
  the first arms/torch draw at the hand-over.

### Evidence (`ho_before` vs `ho_after3`, both `handover` mode = arrival + watch)
```
before: [C1] [HO] station tree freed at t=4.75 frame=140 ms draws=714
after:  [Handover] station free: 1031 leaves, 48 per frame
        [C1] [HO] station tree freed at t=7.05 frame=100 ms draws=930
```
Per-frame worst over the 15 s window: before 149 ms, after 148 ms - but that is the dev rig's saturated
baseline (the same window logs 40-67 ms frames before the station even exists). The related one-frame
teardown spike is gone: the station's disappearance is now a 100 ms frame (still the dev-rig baseline plus
the final root free), not the 140 ms single drop. The spread free runs while the loader/first look is still
covering the screen. This is a mitigation, not a 60 fps fix: the rig's baseline (40-150 ms) is the floor.

---

## Task 3 - interior draw/shadow cost

### What it was
`perf_tuner` turns `cast_shadow` off on small props, but it runs **after** the static batcher: by then those
props are merged into big batch meshes and no longer exist as `MeshInstance3D`s, so their shadow passes rode
along in the big house batches. Census before: 924-943 visible meshes / 952-975 surfaces, of which 861
meshes / 887 surfaces still cast shadows.

### Fix
- `scripts/systems/static_geometry_batcher.gd:109` (`_small_prop`): largest scaled AABB side < 0.6 m.
  `_collect_jobs` (`:147-149`) forces `SHADOW_CASTING_SETTING_OFF` for those house props and puts the value
  in the batch key, so they merge into no-shadow batches. Counted in `[StaticBatch] small_off` (`:243`).
  Only geometry inside `HOUSE_AABB` with `use_colony_zones` (the story house) is touched; the station and
  the captive house keep their own rules. The AABB includes the porch/driveway edge, so the occasional small
  outdoor prop is covered too - the driveway diff (below) shows no shadow difference there beyond the rain.

### Measurements (three spots, 45 s after the async batch + tuner, `run_census3`)
| spot | draws before | draws after | meshes/surfaces (shadow) before | after |
|---|---|---|---|---|
| driveway | 745 | **694** (-51, -6.8 %) | 861 / 887 | **815 / 841** |
| dining room | 229 | 230 (+1) | 861 / 887 | **815 / 841** |
| upstairs hall | 533 | **523** (-10, -1.9 %) | 861 / 887 | **815 / 841** |

`[StaticBatch] { "sources": 792, "batches": 687 }` -> `{ "sources": 792, "batches": 697, "small_off": 99 }`
(10 extra no-shadow batches, 99 props re-baked).

Frame time is **not** a usable signal on this rig: avg 12.4-18.0 ms in every run, before and after, with
occasional 100-170 ms outliers from background work; the runs above differ by more than the change. Draws and
shadow-caster counts are deterministic and are what improved.

### Room-lamp shadows
The review asked that only the nearest room lamp keep `shadow_enabled` ("RED 14 of 47"). The census shows the
scene is already stricter: **no room lamp has shadows at any of the three spots** - the only shadow-casting
light is `Sunlight` (moonlight), 14.3 m away at the driveway (`shadow_lights=1`, `within15m=1`), and 17 m /
out of range at dining and upstairs (`within15m=0`). `[Perf] tuner: ... "shadows_off": 0, "casters_off": 196`
confirms the lamps ship shadowless, so no lamp change was made (making one lamp cast again would *add* cost).

### Visual check
Before/after captures at the three spots (`c3b_*` / `c3a_*`, sheet `evidence/shots/sheet_c3.png`) and a pixel
diff:

| spot | mean luminance delta | pixels > 12/255 | note |
|---|---|---|---|
| driveway | -0.18 / 255 | 1.68 % | moving rain/particles outside |
| dining | +0.35 / 255 | 1.22 % | rain outside the window + torch/light flicker |
| upstairs hall | 0.00 / 255 | 0.02 % | essentially identical |

Reviewed the 2x3 contact sheet: no structural differences; only the small props' contact shadows and the
rain/particles differ between the two captures. Nothing else changed.

---

## Task 4 - did Hydrogen's sounds get wired? (check only, nothing changed)

### WIRED

| Item | Where it plays |
|---|---|
| Monster voice: idle breath | `scripts/ai/guest_vocalizer.gd:162` |
| Monster voice: click breath | `scripts/ai/guest_vocalizer.gd:156` |
| Monster voice: search growl | `scripts/ai/guest_vocalizer.gd:159`, `:191` |
| Monster voice: spot | `scripts/ai/guest_vocalizer.gd:203` |
| Monster voice: chase scream | `scripts/ai/guest_vocalizer.gd:143` |
| Monster voice: lose hiss | `scripts/ai/guest_vocalizer.gd:145` |
| Monster voice: catch shift | `scripts/enemy/guest_ai.gd:2262` |
| Monster cue -> file map | `scripts/audio/recorded_sfx.gd:177-188` (variants `:459-465`) |
| Footsteps: wood / wood_upstairs / tile / wet_tile / carpet / concrete / cellar_stone / grass / gravel / mud | `scripts/player/player_controller.gd:1978` (`_footstep_surface`), `:2019` (`STEP_SET`), `:2041` (pick), `:2049` (play) |
| Footsteps: crouch / run variants | `player_controller.gd:2032-2034` (`kind`, 3 takes each) |
| Footsteps: stairs | `player_controller.gd:2028` (`stairs/stair_%02d.ogg`) |
| Landing | `player_controller.gd:1946-1957` (`landing/land_%02d.ogg`) |
| Breath: calm / scared / exhausted | `player_controller.gd:1969`, `:2384` |
| Breath: hold / release | `player_controller.gd:2357`, `:2361` |
| Cloth (crouch) | `player_controller.gd:1759` |
| Stumble | `player_controller.gd:1700` |
| Whispers while hiding - story lines | `scripts/systems/story_quest_director.gd:458-463` (in `_start_voice_line`, called by `_play_voice_line` :435 and `_say` :543) |
| Whispers while hiding - escape house | `scripts/systems/escape_house.gd:2658-2661` (`_play_bark`, and `_say` :2635 delegates to the director) |
| Station: canopy hum / shop fridge / radio / ceiling fan / crickets | `scripts/cinematics/station_opening.gd:206-210` |
| Station: tube buzz | `station_opening.gd:260` |
| Station: pump motor + fuel flow | `station_opening.gd:696-697` |
| Station: passing vehicles | `station_opening.gd:461-487` |
| Station: shop door bell | `station_opening.gd:495-510` |
| Intro wipers, one swish per stroke | `scripts/cinematics/intro_director.gd:2014` (`_update_wiper_audio`), called from `:681`; stream at `:24/2008` |
| `motif_uncle_warm` / `motif_uncle_broken` | `scripts/systems/story_quest_director.gd:3799` (gated `:3791-3797`) |
| Pakistani soundscape: generator, dawn birds, ceiling fan, water-tank pump | `scripts/audio/ambience_beds.gd:16-17`, `:150`, `:201` |
| Pakistani soundscape: rickshaw, far horn (pre-storm street) | `scripts/audio/night_audio.gd:12-17`, played `:175-178` |
| Pakistani soundscape: shop radio chatter | `scripts/cinematics/station_opening.gd:208` |

All seven files under `assets/audio/pakistani/` are reachable.

### NOT WIRED
Nothing in the five listed groups is missing: every monster cue, every footstep surface, all body foley,
the whisper takes, all station loops, the wipers and both Uncle motifs play from code.

The audit did find unused files elsewhere (see below). The only *audio-feature* gap it exposes is the VHS
tapes: `audio_manager.play_tape_audio()` (`scripts/systems/audio_manager.gd:1629`) has no callers, so the
eight `voice/tape_*.ogg` recordings are never played - the tape scenes show their text only. This matches
`docs/VOICE_HORROR_WORK_REPORT.md:95` ("play_tape_audio has no callers").

### Unused files under `assets/audio/` (runtime references checked across `scripts/`, `scenes/`, `.tres`, `data/`)
| Files | Count | Why unused |
|---|---|---|
| `footsteps/wet/{step,crouch,run}_*.ogg` | 12 | `_footstep_surface` never returns `wet` (bath/tile -> `wet_tile`, which is used); no code path names the `wet` set |
| `real/body/hand_on_door_01..02.ogg` | 2 | no reference |
| `real/body/heart_calm_loop.ogg`, `heart_anxious_loop.ogg`, `heart_frantic_loop.ogg` | 3 | `heart_loop.ogg` and `heart_beat.ogg` are mapped in `recorded_sfx.gd`; these three are not |
| `real/doors/door_creak_0..2.ogg` | 3 | the game's door creaks map to `real/horror/slow_door_*.ogg` (`recorded_sfx.gd:43-45`) |
| `real/horror/actor_boot_0..4.ogg` | 5 | no reference (actor steps use `footsteps/chacha/*` + legacy `sfx/footsteps`) |
| `real/horror/car_gentle_rev.ogg`, `car_stop.ogg` | 2 | the intro car audio is synthesized in code; no reference to these files |
| `storm/gutter_drip.ogg`, `rain_roof_tile.ogg`, `rain_window_b.ogg`, `storm_drain.ogg` | 4 | `scripts/world/storm.gd` uses the other storm takes (gutter_soft, rain_inside, rain_window_a, ...) |
| `ui/click_001.wav`, `close_001.wav`, `glitch_001.wav`, `open_001.wav`, `switch_001.ogg`, `tick_001.wav`, `tick_002.wav` | 7 | the UI uses `click_002`, `back_002`, `confirmation_001`, `switch_002`, `scratch_001` and the `text_tick_*` set |
| `ui_horror/ui_phone_open.ogg`, `ui_phone_close.ogg` | 2 | the phone opens with `phone/unlock.ogg` / `phone/lock.ogg` |
| `voice/tape_birthday|dinner1998|dinner2023|for_aarav|funeral|hospital|promise|watch1979.ogg` | 8 | `play_tape_audio()` has no callers (see above) |

Total: 48 files. (`_soft` scare variants, the CC0 `.tres` randomizers, per-language `voice_final/*` takes and
the `chacha` footstep sets are all resolved dynamically and were checked separately; they are wired.)

---

## Gates

- `parsecheck`: passed after each edit (p1-p11).
- `bug_hunt.py`: HIGH 0, MED 0 after each edit.
- Full run: `final_2026_11_18` - see the result line below and `evidence/shots/final_2026_11_18.console.txt`.

## Full run (final proof)

`python tools/run_godot_check.py final_2026_11_18 res://debug_tools/c1_harness.tscn --timeout 3000 --args full textmode`

```
[C1-RESULT] failures=0 actual_ending=true
```
- `exit_code 0`, no runtime errors; the only shutdown note is the harness's usual 43 leaked ObjectDB
  instances warning (present in every harness run).
- 52 screenshots (`c4_full_playthrough_01..52`), all reviewed via three 4-column contact sheets
  (`evidence/shots/sheet_full_1..3.png`): main menu, difficulty, the two intro car views (lit city at night,
  no black frame), the door/foyer/dinner, sofa + TV, bedtime, kitchen, police, stairs, startle, the designed
  blackout wake with torch, switch/tube burst, uncle's room, chained front door, back garden, cellar, the five
  box beats, the wake-up, the four item pickups, gate, car and the black epilogue - then the main menu again.
  No unintended black screen, missing geometry or washed-out room in any of them.

