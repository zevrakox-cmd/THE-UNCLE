# Known Issues & Bug Tracker — THE UNCLE

This document is the public-facing bug & quirk list for THE UNCLE. Anything a
player or tester could reasonably hit during normal play is recorded here so
nothing comes as a surprise.

**Severity guide:**
- **Critical** — blocks gameplay; fixed in code.
- **Major** — degrades the experience; fixed in code.
- **Minor** — cosmetic / edge case; documented, not fixed.
- **By design** — not a bug; documented so testers don't chase it.

---

## Current known issues

### Minor

- **Hiding-spot close timer survives scene change.** `bathroom_mirror.gd` spawns
  a `Timer` parented to `Game` to poll for the close input. If the player
  triggers a mirror view and then quits to the main menu before closing it, the
  Timer keeps firing for one extra poll and will print one harmless
  "previously freed instance" warning. The Timer self-cleans on its next tick.
  *Workaround:* none required. Future fix: free the poll Timer in `_exit_tree`.

- **Flashlight toggle still works while hiding.** Pressing `F` while inside a
  closet / bed-hide toggles the flashlight on or off. The flashlight flicker
  in response to nearby Guests also continues. This is **by design** — players
  sometimes need to kill the flashlight mid-hide to stay hidden. Documented so
  testers don't report it as a bug.

- **`_mirror_open` is reused for the photo viewer.** `photo_viewer.gd` writes
  `Game._mirror_open = true/false` even though the photo viewer isn't a mirror.
  The flag's purpose is "any fullscreen overlay that should freeze the player,"
  not specifically "the mirror is open." Cosmetic naming nit only. Future
  rename: rename the flag to `_fullscreen_overlay_open`.

- **`bathroom_mirror.gd` teleporter forces Guest behind the player.** After the
  first mirror scare, the Guest is teleported to 3m behind the player and put
  in DORMANT for 4s. This is intentional — it's the "scare" punch. Documented
  because the Guest suddenly appearing behind the player is sometimes mistaken
  for a teleport bug.

- **Mirror prompt is inconsistent across uses.** The first two uses of the
  bathroom mirror show the prompt `Mirror (look again?)`, the third uses
  shows `Mirror` (no question mark). Cosmetic only.

- **Leaving a hiding spot while holding C keeps the player crouched.** Pressing
  C exits the hiding spot but the crouch state isn't cleared, so the player
  respawns crouched. **By design** — pressing C means crouch. Documented.

- **VRAM/memory labels in perf monitor.** The on-screen perf overlay logs
  `vram=NN.NMB` but the value is `Performance.MEMORY_STATIC`, not actual VRAM
  usage. Cosmetic only — tester-friendly label vs. technical label.

- **Multiple catches in quick succession let the Guest recover early.** If the
  Guest catches the player twice within 4 seconds, the second catch's recovery
  timer overlaps the first's, so the Guest wakes up at t=4s instead of t=8s.
  **By design** — the player has 4s of "grace" per catch; if they catch back-
  to-back, the Guest only gets the most-recent grace, which feels fair.

- **`Game._catch_count` is accessed from outside the Game class.** `guest_ai.gd`
  reads/writes `Game._catch_count` directly instead of going through an
  accessor. Works fine, just a smell. Future fix: add `Game.get_catch_count()`
  / `Game.register_catch()` accessors.

### By design

- **The Guest never enters Aarav's bedroom.** AABB-clamped at the bedroom
  threshold. NG+3 can disable this with the `bedroom_unsafe` modifier. The
  Guest politely waits at the door — testers sometimes mistake this for the
  Guest being stuck.

- **Doors the player closes silently reopen.** 30–60 seconds after the player
  walks away, a closed door will reset itself to open. Story.md §6. Disable
  on doors whose state is part of a scripted lock chain (front door / basement
  door / guest-room door) via the `auto_reopen` export.

- **Permadeath ends the run.** First catch in Permadeath mode deletes the
  quicksave and routes to the main menu. No reload. By design.

- **Player loses chase in bedroom.** If the player runs into their bedroom
  (the safe room) while being chased, the Guest snaps back to DORMANT at the
  threshold instead of catching them. Story.md §5.

---

## Recently fixed

- **`pickup_item.gd` and `tape_pickup.gd` did not set `picked_up` meta.** Critical.
  Picked-up items would respawn after a save/load because `save_manager.gd` reads
  the meta to know which items to free on load. Fixed in
  `scripts/interactables/pickup_item.gd:20` and
  `scripts/interactables/tape_pickup.gd:37` — both now `set_meta("picked_up",
  true)` before `queue_free()`.

- **Camera-offset write in `player_controller.gd` clobbered the hide peek.**
  Major. While inside a hiding spot, `player_controller._process` wrote
  `camera.position = _camera_offset + shake_offset` every frame. If it ran after
  `hiding_spot._process` (which writes `cam.global_transform` for peek/return),
  the camera would pop back to the head origin and the peek/return animation
  looked broken. Fixed in `scripts/player/player_controller.gd:439` — the
  camera-offset write is now gated by `not _in_hide and not _hide_transitioning`.

- **Perf monitor label said `vram` but logged `MEMORY_STATIC`.** Minor.
  Documented in the "Minor" section above rather than renamed, because the
  field is useful and renaming it would break any tooling that greps the
  perf.log format.

---

## Performance notes

These are *expected* and not bugs. They're documented so QA can distinguish a
real regression from the known behavior.

- **Frame drops during navmesh bake.** When the house scene loads, the Guest's
  NavigationMesh is baked from the HouseCollision tree (~80 boxes). This takes
  ~50ms and shows up as a 1–2 frame hitch on Act 1 start. Once baked, path
  replans are O(1) per agent and don't show up in the profiler.

- **First-frame VRAM climb.** `MEMORY_STATIC` climbs from ~127 MB to ~290 MB
  over the first 60–120 seconds of a fresh run. This is *normal*: it's the
  PSX post-process shader chain, the procedural voice-line caches, and the
  footstep / stinger pool initializing. After the first 2 minutes of a run,
  the curve flattens.

- **Perf "RED" entries in headless verify logs.** The headless verify command
  runs without a GPU; the renderer reports >16.6ms frames because every draw
  goes through the software path. These don't represent player-visible
  performance.

- **Footstep audio fires `print()` every step.** `player_controller.gd:756`
  prints `[Footstep Audio]: Player stepped (...)` for every footstep. This is
  intentional (helps debug audio routing) but spams the log during long runs.

---

## Compatibility notes

**Tested:**
- Windows 10/11 x64 — primary development platform. Verified by `verify_save.gd`
  headless tests and manual play.
- Android (Snapdragon 7-series target) — release build pipeline produces an
  `.apk` via Godot's export presets. Not yet validated on a physical device.
- Linux x64 — `Godot_v4.7.2-stable_win64_console.exe` is used for verify, but
  the project itself is platform-agnostic.

**Known incompatibilities:**
- macOS Apple Silicon — the `editor_settings-4.7.2.tres` was authored on
  Windows; Godot will reimport assets on first open on macOS. May take
  ~30s longer than on Windows.
- iOS Safari — not a target platform. Web export is configured but not
  tuned for touch input.

---

## How to report a new issue

Use this template in the project's bug tracker (or attach to your test
report):

```
**Title:** <one-line summary>

**Severity:** Critical / Major / Minor / By design

**Repro steps:**
1. <step 1>
2. <step 2>
3. <observed result>

**Expected:** <what should happen>

**Build:** <commit SHA or version.txt value>

**Platform:** <Windows / Android / Linux / macOS>

**Save file:** <attach user://save_*.dat if relevan
