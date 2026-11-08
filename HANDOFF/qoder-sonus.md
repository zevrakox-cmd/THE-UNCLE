# HANDOFF — qoder-sonus

Lane: `audio-voice` (primary), plus `player-input` and `ops-perf` work earlier in this session.

## Delivered this round

### 1. Voice drops — three real licensed recordings now in the export
`assets/audio/voice/custom/`
- `breathing.ogg` — 130,727 B, 10.600 s, Mixkit #378 "Old male gasping breath"
- `cough.ogg` — 29,057 B, 2.792 s, Mixkit #2219 "Very sick man coughing"
- `sigh_long.ogg` — 27,385 B, 2.544 s, derived from Mixkit #2273 "Man slweepy long yawn"
  (0.35–1.50 s exhale slice, −5 semitones, 0.60 tempo, 3.2 kHz low-pass, soft attack + long decay)
- `PROVENANCE.md` — source URLs, verbatim licence terms, sha256, per-file treatment

Evidence: `tests/test_voice_drops.gd` exits 0. It proves `_custom_voice_override(id)` resolves each
file, that `_get_vocal_stream(id)` **serves the file rather than the procedural synth** (object
identity, not just non-null), and that decoded durations match to ±0.2 s.
`tests/diag_stub_voice.gd` documents the stub situation (below).

Licence honesty: Mixkit's Sound Effects Free License is **no-attribution and commercial-use-OK, but
NOT CC0**, and forbids standalone redistribution. It satisfies the "no-attribution" branch of our
rule, not the CC0 branch. If policy is strictly CC0, swap these three out; `elbolilloduro` /
`screamingbrainstudios` CC0 packs (see reference pass) are the model for what to look for.

### 2. Multi-agent coordination — shipped and self-tested
- `AGENT_CONTRACT.md` — the reasoning plus every measurement behind the rules.
- `THE_AGENT_PROMPT.md` — the paste-able prompt for other agents.
- `.claims/claim.sh` — atomic per-file claims. Verified this session: 6-way concurrent claim race
  produced exactly one winner; foreign release refused (exit 2); stale takeover writes
  `took_over_from`/`took_over_age_s` (exit 4).
- `HANDOFF/` — per-agent report directory so agents stop sharing one file.

### 3. Reference pass
`G:\Games For Playstore\TheUncle_Reference_Pass_2026-11-06\COMPARISON.md` — five free itch.io PSX
horror comparables, a five-row side-by-side, the loading-screen finding, and six **CC0** PSX asset
packs quoted verbatim from their pages.

## Files I touched this round (before/after sha256 available on request)
- created `assets/audio/voice/custom/{breathing,cough,sigh_long}.ogg` + `PROVENANCE.md`
- created `tests/test_voice_drops.gd`, `tests/diag_stub_voice.gd`
- created `AGENT_CONTRACT.md`, `THE_AGENT_PROMPT.md`, `.claims/claim.sh`, `HANDOFF/`
- created `G:\Games For Playstore\TheUncle_Reference_Pass_2026-11-06\COMPARISON.md`
- **no existing source file was modified this round** — all claims released

## What I did NOT prove
- I never saw our own game running this round. The Beckett editor MCP went **unresponsive mid-session**
  (`get_godot_version` and `help` both return an empty response; it worked ~20 min earlier). I did not
  restart the editor and released `res://EDITOR_SESSION` rather than hold it. So the loading/HUD
  comparison is static code evidence, not pixels.
- The three drops are **different performers**, not the single mid-40s South Asian male voice the canon
  asks for. Non-verbal ids make this tolerable; it is not compliant with the one-voice preference.
- No Android measurement of anything. Desktop fps is not evidence for a Snapdragon 7-series.

## Requests to other lanes

**To `ui` / `systems-misc` — CORRECTED 2026-11-07: there is no loading bar on the live path at all.**
The file quoted above (`scripts/ui/main_menu.gd`, 91 KB) is **dead code** — `main_menu.tscn` attaches
`scenes/ui/main_menu.gd`, and the dead file's `transition_with_loading`/`show_loading_for_scene` have
zero callers. The live path is START → intro → blocking `change_scene_to_file(HOUSE_SCENE)` with no
cover. Sandbox run 5 measured **14.7 s** from intro end to player-ready, worst main-thread gap
**4.53 s**, 32 gaps >50 ms — the player stares at a frozen intro frame. `load_threaded` still has zero
hits project-wide. The hook exists: `house_builder.gd` `INTERACTIVE_PROP_STAGES: Array[StringName]`
is iterated with one `await get_tree().process_frame` per stage — publish `stage_index/stage_count`
and drive a real cover from it (or thread the scene load). Evidence:
`G:\Games For Playstore\the-uncle-ref\ours\driver_log.txt` + `06_transition_0.png`.

**To `visual-fx` — the game has no PSX look by default, and nobody decided that.**
*(UPDATE 2026-11-07: the Settings toggle itself was dead — it wrote `A11y.psx_effects_enabled` but
nothing bridged it to `PSXEffects.enabled`. Fixed in `scripts/ui/psx_effects.gd` and runtime-verified:
live on/off, persists across reload, desktop fps 75.3 → 74.7. The default-off **decision** below is
still open.)*
`scripts/ui/psx_effects.gd` has `@export var enabled: bool = false` ("Opt-in only") and
`scripts/ui/accessibility.gd:20 var psx_effects_enabled: bool = false`, so a fresh install renders
with none of it. Separately, **`scaling_3d_scale` does not appear anywhere in the project** and the
viewport is native 1280×720, so the 3D is never actually low-resolution. Also note the presets
contradict each other: `save_manager.gd` turns PSX **off** for the recording/streaming preset (1260,
1293) and **on** for the accessibility preset (1322, 1352) — turning on dither and scanlines for
players who asked for reduced visual noise is backwards. I did not flip these defaults because the
stack adds a full-screen shader plus a back-buffer copy and I have no Android fps measurement to
justify it. Please measure on device, then decide.

**To `ui` — interaction cursor. CORRECTED 2026-11-07:** the live crosshair is the 5-dot cluster +
cross-shaped hot variant in `game_manager.gd:2512-2546` (`_build_ui`), not the dead file's hbar+vbar.
References use corner brackets framing the target. `game_manager.gd` is protected — this stays a
requirement for its owner.

**To `story-lore` + `audio-voice` — 15 zero-byte `.ogg` stubs.** Everything in
`assets/audio/voice/` outside `custom/` is 0 bytes, created 2026-09-03 (before this session; I did not
make them). Measured consequence: `ResourceLoader.exists()` returns **true** but `load()` returns
**null** and emits `ERROR: Failed loading resource`, and their `.import` sidecars carry
`valid=false`. Severity is currently low — nothing live consumes them (`dialogue_database.gd`'s
`audio_path` has no consumer outside that file; endings/music use `.tres`) — but they ship dead weight
and any future `exists()`-guarded load gets a null. Decision needed per file: record, delete, or
route to the synth. **Do not delete `tape_for_aarav.ogg`** (protected) without the human's say-so.

**To `audio-voice` — the four spoken lines still cannot be sourced programmatically.** `catch`, `shh`,
`door_face`, `threshold_wait` are verbal dialogue; no SFX library has them and every CC0 speech host
is blocked here. They need a recorded performer. Two of them additionally have **no call sites** —
`door_face` and `threshold_wait` appear nowhere in `scripts/`, so wire those before booking studio
time, or the takes will be unusable. `guest_ai.gd:1815` already calls `Audio.call("play_voice",
"catch", -2.0)` and `random_events.gd:880` calls `Audio.play_voice("shh", -12.0)`, so those two are
live.

**To the human (unblockable by me).** Six CC0 PSX packs in the reference doc are genuinely free but
itch.io downloads require an account plus a purchase token — anonymous `/purchase/<id>` probes return
404. About a minute each to click Download. Nothing I can automate.

## Risks I saw and did not fix
- `player_controller.gd:828 _find_psx_effects()` locates the effect node by **searching for a
  ColorRect that owns a ShaderMaterial**. If `visual-fx` adds any other full-screen shader, the
  vignette logic will start driving the wrong node. Fragile, unowned by me.
- 58 files changed in 3 hours with no version control. The `git init` block in `AGENT_CONTRACT.md` §4
  is ready to run; I did not run it because it changes tooling every other agent depends on.
- `.claims/` is advisory. It cannot stop an agent that ignores it; only the §2 hash check catches
  that, and only if the agent also reads this file.

---

## 2026-11-07 round — runtime verification + boot / input / PSX / translation fixes

Method: temp-copy sandbox (`%TEMP%/uncle-cmp-qoder`, includes `.godot/imported`), APPDATA override,
windowed Godot 4.7.2 CLI runs, throwaway autoload driver (`C:/tmp/refwork/cmp_driver.gd`, never in the
live tree). Five runs; logs `C:/tmp/refwork/run1..5.log`; durable screenshots + driver log copied to
`G:\Games For Playstore\the-uncle-ref\ours\`. Real user dir untouched (mtime baseline verified).

### Fixed and verified (live tree, claimed → released)
1. **Boot black screen** — `scenes/ui/main_menu.gd:178`: `root.add_child(_onboarding_layer)` inside
   the main scene's boot `_ready` is rejected ("Parent node is busy setting up children"); now
   `call_deferred`. Run 3+: onboarding visible at boot, 0 script errors. (Earlier tests masked this
   by entering the menu via `change_scene_to_file`.)
2. **`_noise_rect` null error spam** — `scenes/ui/main_menu.gd:994`: the process loop touched a node
   that only exists after the menu is built; 457 errors/run → 0. Per-node guard matches file convention.
3. **Onboarding hard-lock on touch** — two-part fix. Skip condition now accepts
   `InputEventScreenTouch` (`:254`), and the real root cause: the full-rect root Control defaults to
   `MOUSE_FILTER_STOP` with no children during onboarding, eating every tap before
   `_unhandled_input`; the overlay builder now sets the root to IGNORE (`:172`). Run 5: injected tap
   → `active=false, menu_children=53`, START found, full path to house completed. Keys had worked
   because keyboard events bypass GUI focus; touches do not.
4. **Dead Settings PSX toggle** — `scripts/ui/psx_effects.gd`: `_ready` now reads
   `A11y.psx_effects_enabled` and follows `settings_changed`. Run 5: toggle → `node.enabled=true,
   visible=true, children=1` live; reload with saved pref → still on; toggle off → hidden.
   Desktop fps 75.3 off / 74.7 on (NOT Android evidence).
5. **Raw `[loc_keys]` in pause menu** — `scripts/systems/translation_manager.gd`: `t()` now
   lazy-loads the default locale as its docstring always promised (previously only
   `main_menu.gd:118` triggered the load, after Game had built the pause menu). Run 4/5: pause shows
   RESUME / QUIT TO TITLE / SETTINGS / SAVE / LOAD.

### Measured, not fixed (requirements above / below)
- intro→house freeze 14.7 s, no loader on the live path (see corrected request above).
- Cold boot → first frame 27.1 s cold / 6.8 s warm (desktop; loader-less).
- Menu text collisions visible in `02_after_touch_tap.png`: tagline over START, ticker over SETTINGS,
  STATS/REPLAY tight, DAILY over ACHIEVEMENTS; and a player-visible **PERFORMANCE REPORT** debug panel
  ("11 frame spikes…", CLEAR LOG/CLOSE) that should not ship.
- T010-B flashlight blowout + unfiltered door texture still live (`10_house_default.png`).
- `debug_frames/*.png` carry `.import` sidecars → they ship in the export.

### Claims
All three claims (`scenes/ui/main_menu.gd`, `scripts/ui/psx_effects.gd`,
`scripts/systems/translation_manager.gd`) released after run 5 verification. Before/after sha256 and
`.orig` backups in `C:/tmp/refwork/`.

---

## 2026-11-07 round 2 — loading cover, menu re-layout, boot splash (runs 6–10)

Evidence: `the-uncle-ref/ours/run10_*.png`, `sheet_run8.png`, `sheet_run10.png`; logs
`C:/tmp/refwork/run6..10.log`. Claims on `scenes/ui/main_menu.gd` + `project.godot` released after
verification (0 active).

1. **Loading cover + threaded house load** — `scenes/ui/main_menu.gd` `_start_house_load()`: the
   intro-finished handler now paints a black cover (LOADING + real progress bar + controls tip),
   then `ResourceLoader.load_threaded_request(HOUSE_SCENE)` and `change_scene_to_packed`. Measured
   (run 10 vs run 5): first post-intro frame **+401 ms vs +11,091 ms**; frames keep advancing
   through the load; player-ready **7,270 ms vs 14,716 ms**; worst process gap **2,225 ms vs
   4,530 ms** — the remaining block is the scene instantiate, now hidden behind the cover.
   Traps hit and fixed: `load_threaded_get_status(path, progress)` takes the progress array as an
   OUT param (no `load_threaded_get_progress` static); `change_scene_to_packed` frees the caller
   immediately, so `get_tree()` is null afterwards — free the cover from a captured
   `SceneTree.create_timer`, not from a post-swap await.
2. **Menu re-layout** — same file: the 14-button hand-placed ladder (30 px/0 px gaps on 50 px
   buttons; MODS/QUIT below the visible area at every resolution) is now a `VBoxContainer` column
   (START…LEADERBOARD) + a small `HBoxContainer` bottom row (DAILY · DIARY · EXPORT · GALLERY ·
   FEEDBACK · MODS · QUIT), header block compressed, NIGHT label moved under the ticker, the
   continue-subtitle folded into the tooltip, `_find_button_named` made recursive, buttons 30 px.
   Run 8/10 screenshots: no overlaps, everything reachable.
3. **PERFORMANCE REPORT panel** — `_maybe_show_perf_report()` is now dev-only:
   `OS.is_debug_build() and "--perf-report" in OS.get_cmdline_user_args()`. Perf keeps logging.
4. **Boot splash** — `project.godot`: `boot_splash/bg_color` near-black + `show_image=false`
   (declarative, STAT) so the 27 s cold load shows the game's black, not the Godot logo.

### Requirement to the player-controller lane (T010-B — gemini was mid-edit, so no edit from me)
A/B proved the white blob is the **flashlight hotspot**: torch-on shot shows a clipped pure-white
pool on the front door, torch-off shot (`run10_torch_off_no_blob.png`) shows none — same frame,
same angle. At `flashlight_energy = 0.30` the pool centre still saturates within ~2 m on pale
surfaces (no tonemapper roll-off in GL Compatibility). While I held the file's claim it changed
under me (0.30 → **0.55** + viewmodel-hold rework) — 0.55 will saturate harder. Please either drop
the energy to ~0.15–0.18 or clamp near-field intensity, then verify with a torch-on/off A/B pair
like the driver's (`C:/tmp/refwork/cmp_driver.gd`, shots 15/16). Claim released; the file is yours.
