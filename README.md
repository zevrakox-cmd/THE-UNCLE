# THE UNCLE

> **A first-person PSX horror game about the cost of leaving.**

---

## Pitch

THE UNCLE is a single-session first-person psychological horror game built in
Godot 4.7. You are Aarav, twenty-four, and you haven't been home in three
years. A voicemail at 2:13 AM — your uncle's voice, flat and wrong — drags you
back to a house on Briar Lane where the calendar froze the month you left and
every clock still reads 2:13. The dinner table is set for two, plates clean,
food warm, steam rising. The door locks behind you. There is no uncle. There
is something wearing his shape upstairs.

You have until 6:00 AM. Every tape you play, every note you read, every door
you open or close quietly reshapes which of the four endings is still
available to you. The Guest walks when the lights are off. It listens. It is
polite.

## Story

In the spring of 1987, Aarav was nine. His parents died in a bus accident.
Uncle Ravi — his mother's younger brother — gave up his job, his engagement,
his city life, and raised him in grandma's house. Ravi was not a monster. He
was the person who *saved* Aarav. He was also, slowly, paying a price Aarav
couldn't see. At seventeen, Aarav was ashamed of him. At twenty-one, Aarav
called him insane. Three years later, Aarav gets the voicemail. The game
takes place during the single night he has to find out what his uncle was
actually doing — and whether he can stay.

---

## Screenshots

| House | Tape | Guest | Ending |
|:-----:|:----:|:-----:|:------:|
| [PLACEHOLDER: entry hall screenshot] | [PLACEHOLDER: tape deck UI screenshot] | [PLACEHOLDER: Guest in doorway screenshot] | [PLACEHOLDER: ending card screenshot] |

> Final 1920 x 1080 (or 1080 x 1920 portrait) shots land in `store_assets/`
> per `STORE_ASSETS.md`. The eight required story-beat shots are listed there.

---

## Features

- **A complete single-session horror story** — six chapters, one house, one
  night, roughly 45–75 minutes per run.
- **Four distinct endings** — survivor, loop, the true ending (sit in the
  chair), and the hidden forgiveness ending (answer the landline three
  times). Endings are tracked across runs and unlock persistent New Game+
  modifiers.
- **New Game+ progression** — random item placement, Guest patrol variance,
  escalating scare budgets, and unlockable extras (dev commentary, the Guest
  model viewer, the 1998 memory mode) tied to which ending you reached.
- **Five challenge modes** — Hardcore, Speedrun (with a daily seed and
  leaderboard), Permadeath, No-Hide, and a Daily run that everyone in the
  world shares for one calendar day.
- **21 achievements + persistent save/load** — every run, every tape, every
  photo and note is journaled. Save anywhere, resume anywhere; the game also
  restores your run if you alt-F4 out at 3 AM.
- **6-language localization** — English, French, German, Spanish, Japanese,
  and Simplified Chinese. Voice lines stay English; all UI is localized.
- **Mobile + desktop** — same project, one APK, one desktop binary.
  Touch-screen controls ship in `scripts/ui/mobile_controls.gd`.

---

## Installation

### Run from source

The project is a standard Godot 4.7.2 project. No third-party GDExtensions,
no extra addons.

1. Install Godot **4.7.2 stable** (or `4.7.2-stable_win64.exe` on Windows).
2. Clone or unzip the repo.
3. Open the Godot project manager → **Import** → point at the `project.godot`
   file at the repo root.
4. **F5** runs the main menu. **F6** runs the current scene (`house.tscn`).

You can also run headless from a shell:

```bash
godot --path /path/to/the-uncle
# or directly into the house scene:
godot --path /path/to/the-uncle res://scenes/environment/house.tscn
```

### Install the APK

After a build (see [Build](#build)), you have two options:

```bash
# adb
adb install -r build/the-uncle.apk

# or transfer build/the-uncle.apk to the device and tap to install
# (you'll need "Install from unknown sources" enabled)
```

The Play Store distribution is a signed `.aab`; see
[`BUILD.md`](./BUILD.md#6-cicd) for the keystore + CI pipeline.

---

## Controls

| Action              | Key / Button           |
|---------------------|------------------------|
| Move                | **W / A / S / D** (or arrow keys) |
| Sprint              | **Shift**              |
| Crouch (quieter)    | **C**                  |
| Jump                | **Space**              |
| Interact / pickup   | **E**                  |
| Flashlight          | **F**                  |
| Pause / menu        | **Escape**              |
| Quick save          | **F5**                 |
| Quick load          | **F9**                 |

Gamepads and touch-screen overlays are also supported. The mobile control
overlay appears automatically when no keyboard is detected.

---

## Requirements

| Requirement      | Value                                              |
|------------------|----------------------------------------------------|
| Engine           | **Godot 4.7.2 stable** (.NET build NOT required)   |
| Renderer         | **GL Compatibility** (mobile and desktop)          |
| Physics          | Jolt Physics (bundled with Godot 4.7)              |
| RAM              | **2 GB minimum** (mobile); 4 GB recommended for desktop dev |
| Storage          | ~120 MB installed (Android); ~180 MB (desktop)     |
| Display          | 1280 x 720 minimum, 16:9 recommended               |
| Audio            | 44.1 kHz, 16 simultaneous voices max               |
| Android          | API level 24 (Android 7.0) and up, target 34       |

The project does not require any third-party GDExtensions, packages, or
network access at runtime. It does not phone home. The save file lives in
the platform's private storage (`user://`).

---

## Build

The Android build is fully scripted. From a clean checkout:

```bash
bash scripts/build/build_android.sh
```

That single command installs the Android export template (idempotently),
sets up `JAVA_HOME` and `ANDROID_SDK_ROOT`, regenerates launcher icons from
`icon.svg`, generates a debug keystore if one is missing, runs
`godot --headless --export-release "Android"`, and prints the SHA-256 plus
an `adb install` command for the resulting `build/the-uncle.apk`.

### Quick prerequisites

- **Godot 4.7.2-stable** in your `PATH` (or pass `--godot /path/to/godot`)
- **JDK 17** (`brew install openjdk@17`, `choco install temurin17`, etc.)
- **Android SDK** with platform-tools and platforms;android-34
- **adb** on `PATH` (optional, for install verification)

The build script auto-installs the Godot Android export template into the
user's editor profile on first run (`scripts/build/install_android_template.sh`).
For signing a release / Play Store AAB instead of a debug APK, see the
keystore section in [`BUILD.md`](./BUILD.md).

Full build pipeline, troubleshooting, and CI/CD notes live in
[`BUILD.md`](./BUILD.md).

---

## Project Structure

The repo is organised by concern, not by scene. Most files stay under 500
lines so a new contributor can read one end-to-end.

| Folder                          | What it holds                                                                  |
|---------------------------------|--------------------------------------------------------------------------------|
| **`scenes/`**                   | `.tscn` assets (player, enemy, environment, UI). The game world is one scene: `house.tscn`. |
| **`scenes/environment/`**       | The full procedural house — built by `HouseBuilder` from `RoomBuilder` rooms.   |
| **`scenes/player/`**            | `Player.tscn` and its child rigs.                                              |
| **`scenes/enemy/`**             | `Guest.tscn` — the only enemy in the game.                                     |
| **`scenes/ui/`**                | Main menu scene.                                                              |
| **`scripts/systems/`**          | Autoloads, scene builders, and gameplay systems (Game, Night, Audio, Tension, NG+, Save, Achievements, Challenge, Leaderboard, …). |
| **`scripts/player/`**           | First-person controller (off-limits to most contributors).                     |
| **`scripts/enemy/`** + **`ai/`**| The Guest AI, navigation, behavior, personality, vocalizer, paranoid decoy.    |
| **`scripts/interactables/`**    | Anything the player can target with `E` (doors, tapes, mirrors, phones, …).    |
| **`scripts/ambient/`**          | Cheap always-on dread layers (dust, flicker, photo tilt, drips, window breath). |
| **`scripts/props/`**            | Named props: TV static overlay, fuse box, photo viewer, wall photo.            |
| **`scripts/visual/`**           | Cinematic camera, light artist.                                                 |
| **`scripts/ui/`**               | Menus, settings, ending card, credits, mobile controls, accessibility.          |
| **`scripts/tools/`**            | `@tool` editor scripts (audio init, collider post-import, lullaby gen).        |
| **`scripts/build/`**            | CI / release helpers (icon gen, version bump, APK/AAB build, template install). |
| **`assets/`**                   | Textures, models, audio resources, environment art, items, icons.              |
| **`audio/`**                    | Voice recordings for tapes and Guest lines (kept under `audio/voice/`).        |
| **`data/`**                     | Story bible, design notes (`story.md`).                                         |
| **`docs/`**                     | Long-form developer docs (`ENDING_GUIDE.md`).                                  |
| **`locales/`**                  | 6 JSON translation tables (`en, fr, de, es, ja, zh`).                         |
| **`android/`**                  | Generated Android Studio project (do not hand-edit).                          |
| **`build/`**                    | Build output (`the-uncle.apk`, `the-uncle-v*.aab`).                           |
| **`.github/workflows/`**        | CI/CD: `godot-export.yml` builds a signed AAB on every push to `main`.       |

The game is intentionally **one big scene** (`house.tscn`) — the house is
built procedurally on `_ready()` and torn down on reset. See
[`scripts/README.md`](./scripts/README.md) for the full autoload and
dependency graph.

---

## Contributing

We welcome PRs. The codebase is small, the systems are decoupled, and most
"how do I add X?" questions are answered in
[`scripts/README.md`](./scripts/README.md) and
[`CONTRIBUTING.md`](./CONTRIBUTING.md). The TL;DR:

- **New scare event** → add a row to `_build_scenes()` in
  `scripts/systems/scare_scheduler.gd` and a `match` arm in `_play_scene()`.
- **New interactable** → create a script under `scripts/interactables/` that
  extends `Interactable`, attach it to a `StaticBody3D` on physics layer 4.
- **New ambient system** → create a script under `scripts/ambient/` with
  `process_mode = Node.PROCESS_MODE_ALWAYS`, attach it to the house root or
  a specific prop.
- **New VHS tape** → add a voice file under `audio/voice/`, a row to
  `Game.TAPE_TITLES` in `scripts/systems/game_manager.gd`, a body to
  `DialogueDatabase.DIALOGUE`, and a `TapePickup` instance in the scene.
- **New ending** → add a letter + body to `Game.ENDING_TEXT`, a
  `play_ending_X()` cinematic in `scripts/systems/ending_sequences.gd`, an
  achievement entry, and document it in `docs/ENDING_GUIDE.md`.

Full instructions, code style (tabs, Godot 4 GDScript, no Godot 3 APIs), and
the test-before-commit checklist live in [`CONTRIBUTING.md`](./CONTRIBUTING.md).

---

## License

- **Game code** — © the project's contributors. Released under the
  **MIT License**. You can read the text in any standard LICENSE file or at
  [opensource.org/licenses/MIT](https://opensource.org/licenses/MIT).
- **PSX-style art assets** (textures, models, environment art, the lullaby,
  stingers, ambient audio) — released under **CC0 1.0 Universal
  (Public Domain Dedication)**. Use them, modify them, ship them, no
  attribution required. See <https://creativecommons.org/publicdomain/zero/1.0/>.
- **Voice recordings** — © the project's contributors, all rights reserved.
  Used under the project's MIT license for the source, and licensed to end
  users as part of the compiled game only. Please don't re-host the raw
  `.ogg` files.

If you fork, port, or build on top of THE UNCLE, a credit in your README is
appreciated but not required (CC0 covers the assets, MIT covers the code).

---

## Credits

The full credits roll at the end of every successful run and from the main
menu → **Credits**. Roles include design, code, audio, voice, art, and the
people who tested it until 4 AM. Open the in-game credits screen for the
canonical attribution list.

---

## Roadmap

### v1.0.0 — "The Watch" (released)

The initial release. Everything listed under [Features](#features) is live:
the full single-session story, four endings, New Game+ modifiers, five
challenge modes, 21 achievements, persistent saves, six-language localization,
and a single signed APK that runs on phones and tablets from Android 7.0 up
and on Windows / macOS / Linux desktops.

### v1.1 — ideas on the table

- **More scare events** — bring the scare catalog to ~20 with two new "quiet
  dread" layers (a photograph that changes overnight, a clock that runs
  backwards in one room).
- **Voice acting pass** — re-record the tape voices with a proper mic chain
  and post-processing (the v1 takes are scratch / demo quality).
- **iOS port** — Godot 4.7 already supports iOS export; we just need an
  Apple Developer account and a tester pass on iPhone 12 / 15 hardware.
- **Photo mode** — already wired up behind `Ending D`; expose it on the
  pause menu in 1.1.
- **Cloud saves** — opt-in Google Play Games saves on Android, iCloud on iOS.

### Longer-term

- **Steam release** — same project, add achievements + trading cards via
  Godot's Steam plugin.
- **Console ports** — Switch / Steam Deck first; the renderer and input
  stack already target that hardware.

---

> *"The house misses you."*