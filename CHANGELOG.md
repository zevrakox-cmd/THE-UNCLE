# Changelog

All notable changes to **THE UNCLE** are documented here. The format is
loosely based on [Keep a Changelog](https://keepachangelog.com/), and the
project does not yet follow SemVer strictly — `version/code` is computed
as `MAJOR*10000 + MINOR*100 + PATCH`.

---

## [1.0.0] — "The Watch" — 2026-09-03

The first public release. THE UNCLE is feature-complete for the v1 scope:
a single-session first-person horror story, four endings, full New Game+,
five challenge modes, 21 achievements, persistent saves, six-language
localization, and a single signed APK that runs on phones and desktops.

### Story

- **One house, one night.** Survive from 2:13 AM to 6:00 AM in the house
  your uncle left you.
- **8 VHS tapes** scattered through the house (`birthday`, `dinner1998`,
  `promise`, `funeral`, `dinner2023`, `hospital`, `watch1979`,
  `for_aarav`). Each is a night from a different decade; together they
  tell the buried story.
- **8 hidden notes and 4 photographs** that fill in the family history
  for completionists.
- **The Guest**, a single enemy that patrols when the lights are off,
  follows noise, and returns you to your childhood bedroom on catch
  instead of killing you — the house is not done with you yet.

### Endings

Four distinct, mutually exclusive endings, each with a unique cinematic
and a persistent New Game+ unlock:

- **A — "6:00 AM" (The Survivor).** Reach morning with fewer than three
  catches. The Guest is gone. The dinner table still has steam on it.
- **B — "The Loop" (The Caught).** Be caught three times. You wake on
  the couch. The clock reads 2:13 AM. It is always going to read 2:13.
- **C — "The Watch" (Sit in the chair, true ending).** Reach Act 4, walk
  to the dinner chair, press `E`. The phone rings. You type the message
  you never sent. The house misses you.
- **D — "Forgiveness" (Answer the landline three times, hidden).** The
  upstairs landline rings three times across the night. Answer every
  one. The front door opens. The neighborhood is 1998 and sunny. Ravi
  waves from the porch.

### Game modes

Five challenge modes, selectable from the main menu:

- **None** — standard first run.
- **Hardcore** — 25-minute nights, +20% Guest speed, +30% hearing,
  flashlight drains twice as fast, bed-hiding disabled.
- **Speedrun** — in-game timer + split tracker + personal-best leaderboard
  + a daily-seeded run everyone shares.
- **Permadeath** — one catch ends the run.
- **No-Hide** — hiding spots are removed from the world.
- **Daily** — deterministic seed from today's date. Item shuffles, Guest
  patrol routes, and scare ordering are stable across all players for
  24 hours.

### Achievements (21 total)

`survivor`, `loop`, `true_ending`, `forgiven`, `first_night`,
`speedrunner`, `pacifist`, `no_notes`, `completionist`, `lone_wolf`,
`tape_collector`, `house_key_never_used`, `front_door_breaker`,
`cozy_sprint`, `paranoid_decoy`, `calm_before_storm`,
`died_thrice_smile`, `called_home`, `didnt_answer_phone`,
`ate_dinner_alone`, `slept_in_bed_again` — see the in-game
**Achievements** screen for descriptions and progress.

### Features

- **New Game+ progression** — random item locations, Guest patrol
  variance, escalating scare budgets, persistent endings journal, and
  per-ending unlocks (dev commentary, Guest model viewer, 1998 memory
  mode, true-ending title).
- **Persistent saves** — quick save / quick load on `F5` / `F9`,
  multiple save slots, and a run-restore prompt if the app is killed
  mid-night.
- **Settings overlay** — volume sliders, accessibility (high-contrast
  subtitles, haptics, reduced-motion), input remap, language picker.
- **Mobile touch overlay** — on-screen movement stick, interact,
  crouch, sprint, flashlight buttons. Auto-detected on touch devices.
- **Accessibility** — high-contrast subtitle stream, haptics on Android,
  reduced-motion toggle, controller / touch / keyboard input parity.
- **Photo mode** — exposed from the ending card after Ending D. Pause,
  look around, take a screenshot. The kind of moment people will post.
- **Performance overlay** (`F1`) — FPS, frame time, draw calls, tension
  meter; rolling per-second log to `user://perf.log` for triage.
- **Credits** — full attribution roll, plays at the end of any successful
  run and from the main menu.
- **Leaderboards** — personal-best finishing time per ending, kept in
  `user://pb_<letter>.tres`.

### Localization

Full UI localization (menus, settings, subtitles, end-card text) in:

- English (`en`)
- French (`fr`)
- German (`de`)
- Spanish (`es`)
- Japanese (`ja`)
- Simplified Chinese (`zh`)

Voice lines ship in English only at v1.0.0.

### Platforms

- **Android** — APK + AAB, API 24 (Android 7.0) through API 34. Signed
  AAB is the Play Store deliverable; debug APK is the developer deliverable.
- **Windows / macOS / Linux desktop** — same project, one binary per
  platform via Godot's desktop export presets. Full keyboard + gamepad
  support, no touch overlay.

### Tech

- **Engine**: Godot **4.7.2-stable**, GL Compatibility renderer (mobile
  + desktop).
- **Physics**: Jolt (the bundled Godot 4.7 Jolt module).
- **Audio**: 44.1 kHz, 16 simultaneous voices max, procedural ambient
  layers + sampled voice / SFX.
- **Save format**: per-slot `.tres` files under `user://`; a single
  `settings.tres` for persistent accessibility + audio settings.
- **Build pipeline**: one `bash scripts/build/build_android.sh` command,
  idempotent template installer, auto-generated debug keystore, CI export
  on every push to `main` (`.github/workflows/godot-export.yml`).

### Credits

THE UNCLE was designed, coded, drawn, voiced, and scored by the project's
contributors. The full credits roll at the end of every successful run and
from the main menu → **Credits**. Roles include design, code, audio, voice,
art, music, testing, and the people who stayed up until 4 AM to make sure
the scare catalog was tense enough.

Special thanks to:

- The Chilla's Art catalog, for the template we kept measuring ourselves
  against.
- Everyone who playtested an early build and asked "wait, can you actually
  hide?" (yes, but only sometimes).
- The house on Briar Lane, which doesn't exist, for letting us set the
  whole thing there.

---

## Pre-release history

The v1.0.0 release is the first public build. Internal milestones before
this point (2024-11 through 2026-08) are summarised below for context:

- **0.1 — prototype** (2024-11) — one room, one scare, the basic loop.
- **0.2 — first playtest** (2025-02) — six chapters scaffolded, no Guest
  AI yet, the tapes were silent.
- **0.3 — Guest AI** (2025-06) — the patrol / chase / catch loop landed;
  the house became a maze.
- **0.4 — endings A & B** (2025-10) — the "real" prototype, the build
  the first round of testers finished.
- **0.5 — endings C & D, New Game+** (2026-02) — the true ending and
  the hidden forgiveness ending both shipped.
- **0.6 — challenge modes** (2026-05) — Hardcore, Speedrun, Permadeath,
  No-Hide, Daily.
- **0.7 — localization, accessibility, mobile** (2026-07) — six languages,
  the touch overlay, the accessibility settings panel.
- **0.9 — release candidate** (2026-08) — feature-frozen, polish +
  localization fixes, performance pass on Snapdragon 7-series hardware.
- **1.0.0 — release** (2026-09-03) — this build.

---

## How to read this changelog

- **Added** — new features.
- **Changed** — changes to existing features.
- **Fixed** — bug fixes.
- **Removed** — features that were removed (rare; the v1 is feature-frozen).
- **Known issues** — tracked bugs that ship unfixed in this release.

[1.0.0] is feature-frozen. Bug fixes only until 1.1.