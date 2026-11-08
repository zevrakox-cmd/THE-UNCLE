# Contributing to THE UNCLE

Thanks for caring enough to poke at the source. This guide is the developer-
facing companion to the story bible (`data/story.md`) and the in-repo
overview (`scripts/README.md`). It exists so you can add the next scare, the
next VHS tape, the next ambient layer, or the next ending without having to
reverse-engineer how the existing one works.

If something here is wrong or unclear, please open a PR against this file —
it is the first thing a new contributor reads.

---

## Table of contents

1. [Code style](#code-style)
2. [Project layout — quick reference](#project-layout--quick-reference)
3. [How to add a new VHS tape](#how-to-add-a-new-vhs-tape)
4. [How to add a new scare](#how-to-add-a-new-scare)
5. [How to add a new interactable](#how-to-add-a-new-interactable)
6. [How to add a new ambient system](#how-to-add-a-new-ambient-system)
7. [How to add a new ending](#how-to-add-a-new-ending)
8. [Test before you commit](#test-before-you-commit)
9. [Pull request process](#pull-request-process)

---

## Code style

- **Indentation: tabs** (one tab = one indent level). Godot's default. Do
  not mix with spaces. Editor → Editor Settings → Files → Indent → Type =
  "Tabs".
- **Godot 4 GDScript only.** No Godot 3 APIs (`yield`, `tool`, `OS.get_ticks_msec`,
  `get_tree().connect("tree_exited", ...)` style). Use `await`, `@tool`,
  `Time.get_ticks_msec`, `tree_exited` signals.
- **Typed GDScript.** Declare parameter and return types whenever the
  signature isn't `void` from a polymorphic base:

  ```gdscript
  func interact() -> void:
      ...

  func take_damage(amount: int) -> bool:
      ...
  ```

- **class_name for everything that gets referenced.** Files in
  `scripts/interactables/`, `scripts/systems/`, and `scripts/ambient/`
  should all start with `extends X` and (where the class is referenced
  by another file) `class_name X`.
- **snake_case for files, functions, variables.** PascalCase only for
  `class_name` and signal names.
- **Doc-comments on every public method.** Use `##` (double-hash) so Godot
  picks them up in the inspector tooltip.
- **No global state outside autoloads.** If you need a singleton, ask first
  — there are already ten autoloads (`Game`, `Night`, `Audio`, `Tension`,
  `A11y`, `NGPlus`, `Challenge`, `Leaderboard`, `Perf`, `DialogueDatabase`).
  Adding an eleventh needs a good reason.
- **No file over 500 lines.** Split before you cross it. If a script is
  growing past 500, that's a signal it should become a folder.
- **No third-party GDExtensions.** The whole project must build with a
  vanilla Godot 4.7.2 install. Addons that are pure `.gd` / `.tscn` and
  ship in-tree are OK; native addons are not.
- **No `print()` in shipped code.** Use `push_warning(...)`, `push_error(...)`
  or one of the autoloads' debug helpers. `print()` is fine in
  `scripts/build/` and `scripts/tools/`.
- **English-only code comments.** Story copy / strings go in
  `locales/en.json` (with translations in the other five files).
- **No magic numbers.** Constants live at the top of the file in
  `const` blocks, named in `SCREAMING_SNAKE_CASE`.

---

## Project layout — quick reference

```
the-uncle/
├── scenes/                  # .tscn assets
├── scripts/
│   ├── systems/             # autoloads + gameplay systems (one folder you can talk to)
│   ├── player/              # off-limits for most contributors
│   ├── enemy/  +  ai/       # the Guest
│   ├── interactables/       # everything the player targets with E
│   ├── ambient/             # cheap always-on dread layers
│   ├── props/               # named props (TV, fuse box, photo)
│   ├── ui/                  # menus, settings, ending card, mobile controls
│   ├── visual/              # cameras, light artist
│   ├── tools/               # @tool editor scripts
│   └── build/               # CI helpers (icon gen, version bump, APK build)
├── assets/                  # textures, models, audio resources, icons
├── audio/voice/             # voice recordings (tapes, Guest lines)
├── data/                    # story bible
├── docs/                    # long-form developer docs
├── locales/                 # 6 JSON translation tables
├── scripts/build/           # build pipeline
└── .github/workflows/       # CI
```

The full autoload dependency graph and the scene flow are documented in
[`scripts/README.md`](./scripts/README.md). Skim it before you start.

---

## How to add a new VHS tape

Tapes are the heart of the story. Adding one is mostly data work; the
playback machinery already exists.

1. **Drop the voice file** under `audio/voice/`:
   `tape_<id>.ogg` (where `<id>` is a lowercase snake_case id you'll reuse
   in step 2). Match the gain and noise floor of the existing tapes — the
   TV plays them through the same bus.
2. **Register the title** in `scripts/systems/game_manager.gd` →
   `Game.TAPE_TITLES`:

   ```gdscript
   const TAPE_TITLES := {
       ...
       "my_new_tape": "Tape 9 — [TITLE]",
   }
   ```

   The pickup UI and the TV menu both read from this dict.
3. **Add the body text** to
   `scripts/systems/dialogue_database.gd` → `DialogueDatabase.DIALOGUE`
   under the same `<id>` key. This is the on-screen subtitle stream that
   plays under the audio.

4. **Place the pickup** in the scene. There are two options:

   - **World pickup**: drag a `TapePickup` (from
     `scripts/interactables/tape_pickup.gd`) into the right room in
     `house.tscn` and set its `tape_id`.
   - **TV playback**: if the tape should *only* be played on the TV (e.g.
     you want the player to have to find the fuse first), add it to the
     TV's tape list via `scripts/props/tv_static_overlay.gd`.

5. **Update the achievement tracker** if your tape gates one. The
   `completionist` achievement counts tapes found in
   `scripts/systems/achievement_manager.gd` — bump the threshold there.

6. **Test**: launch the editor, walk to your pickup, press `E`, confirm
   the tape plays, the TV waveform animates, and the subtitle stream
   matches the audio.

That's it — the scare scheduler, the TV, the achievement progress, and the
New Game+ journal all read from the same data.

---

## How to add a new scare

Scares live in `scripts/systems/scare_scheduler.gd`. The scheduler keeps a
**catalog** of `Scene` objects with a tension gate, weight, cooldown, and
minimum act; each frame it picks a weighted random from the catalog whose
gate the current tension has cleared.

1. **Open `scripts/systems/scare_scheduler.gd`.**
2. **Register the scene** in `_build_scenes()` by appending a line:

   ```gdscript
   _scenes.append(Scene.new(
       "my_new_scare",       # id
       0.35,                 # tension_gate:  minimum Tension.value (0..1)
       3.0,                  # weight:        bias vs. other eligible scenes
       80.0,                 # cooldown_s:    seconds after firing before re-fire
       Night.Phase.ACT_2,    # min_act:       earliest Act; -1 = always allowed
       false                 # is_big_scare:  adds a longer post-fire "breath"
   ))
   ```

   - `tension_gate` — minimum tension (0..1) before this scene is eligible.
     The `Tension` autoload is your friend: raise it via
     `Tension.modify(+0.2)` to give the player a real sense of dread before
     the scare lands.
   - `weight` — bias vs. other eligible scenes (higher = more likely).
   - `cooldown_s` — seconds after firing before this scene can fire again.
   - `min_act` — `-1` = always allowed, else a `Night.Phase` value
     (`ACT_1` through `ACT_4`, `MORNING`).
   - `is_big_scare` — adds a longer post-fire "breath" (uses
     `Tension.request_quiet(seconds)`).
3. **Wire the play** in `_play_scene()`. Add a `match` arm:

   ```gdscript
   "my_new_scare":
       Game.show_message("...")
       Game.flash_screen(0.25)
       Audio.play_stinger("stinger_a")
       # ...your tween, light flicker, prop movement, etc.
   ```

4. **Tip**: if your scare involves a visible prop, attach a marker
   `Node3D` to the house scene and reference it from the scheduler so the
   scare knows where to fire.
5. **Test**: run with `Tension.modify(+0.4)` on `_ready()` to force the
   scare early; revert before commit.

The `Tension` autoload is the master clock for all scare rhythm — respect
`Tension.is_quiet()` and `Night.survived`. Never fire during a UI overlay
(`Game.is_ui_open()`) or after 6 AM.

---

## How to add a new interactable

Everything the player can target with `E` extends `Interactable`
(`scripts/interactables/interactable.gd`).

1. **Create the script** under `scripts/interactables/`:

   ```gdscript
   extends Interactable
   class_name MyNewInteractable

   ## One-line description of what this object is.

   func _ready() -> void:
       super._ready()
       prompt = "Open sesame"

   func interact() -> void:
       Game.show_message("Something happened.")
       # Most interactables call one of:
       #   Game.show_message(text)
       #   Game.open_note(text)
       #   Game.add_item("item_id")
       #   Game.queue_ending("X", "title")
   ```

2. **Add the scene node**. In the editor, add a `StaticBody3D` with a
   `CollisionShape3D` child. Attach your script to the body. Make sure
   it's on **physics layer 4** ("Interactables") so the player's
   interaction raycast can target it.
3. **No global registration.** The player's raycast finds the body, the
   UI shows `prompt`, pressing `E` calls `interact()`. That's it.

For specific patterns, look at:

- **`pickup_item.gd`** — auto-adds to `Game.inventory`.
- **`door.gd`** — reads/writes `is_open` and `locked`.
- **`note.gd`** — calls `Game.open_note(text)`.
- **`tape_pickup.gd`** — TV playback, see "How to add a new VHS tape".

---

## How to add a new ambient system

Ambient systems are script classes attached to the house scene root (or a
specific prop) that fire cheap random events over time. The existing ones
in `scripts/ambient/` are good templates:

- `DustMotes` — GPUParticles3D drifting in sunlight.
- `LightBurnout` — one light dies briefly, then recovers.
- `PhotoTilt` — wall photos tilt 1..3 degrees and back.
- `RandomDoorCreak` — doors emit a single creak every minute or so.
- `WaterDrip` — bathroom sink drip every 2..5 minutes.
- `WindowBreath` — condensation "breath" on the windows.

To add a new one:

1. **Create the script** under `scripts/ambient/`:

   ```gdscript
   extends Node
   class_name MyAmbient

   ## What this layer does.

   const MIN_INTERVAL_S: float = 60.0
   const MAX_INTERVAL_S: float = 180.0

   func _ready() -> void:
       process_mode = Node.PROCESS_MODE_ALWAYS
       _schedule_next()

   func _schedule_next() -> void:
       var wait: float = randf_range(MIN_INTERVAL_S, MAX_INTERVAL_S)
       await get_tree().create_timer(wait).timeout
       _fire()
       _schedule_next()

   func _fire() -> void:
       # Your cheap, always-on effect.
       pass
   ```

2. **Attach it** as a child of the house scene root (`house.tscn`), or
   directly to a specific prop via `@tool`. The
   `process_mode = Node.PROCESS_MODE_ALWAYS` line is critical — it lets
   the script keep ticking while the player is paused.
3. **Respect the gates.** Never fire when:
   - `Game.is_ui_open()` is true (note / keypad / ending card open).
   - `Tension.is_quiet()` is true (the player just got a scare, give them
     a breath).
   - `Night.survived` is true (it's 6 AM, the house is empty).
4. **Reset state per run** by hooking `Game.reset_run()` if your ambient
   stores anything (cooldowns, intensity, accumulated drift).
5. **Cheap.** One ambient layer should average under 0.05 ms per frame.
   No allocations in `_process()`.

---

## How to add a new ending

Endings are the cheapest feature to wire because the runtime already has
the full cinematic scaffolding. See `docs/ENDING_GUIDE.md` for the
canonical reference; the TL;DR:

1. **Add the letter + body to `Game.ENDING_TEXT`** in
   `scripts/systems/game_manager.gd`:

   ```gdscript
   const ENDING_TEXT := {
       ...
       "E": {
           "title_key": "ui_ending_e_card_title",
           "body": "..."
       },
   }
   ```

2. **Add a `play_ending_e()` method** to
   `scripts/systems/ending_sequences.gd` for the cinematic. Use the
   existing `play_ending_a/b/c/d` as templates.

3. **Add the achievement** to
   `scripts/systems/achievement_manager.gd` → `ACHIEVEMENTS`:

   ```gdscript
   "ending_e": {
       "id": "ending_e",
       "title_key": "ach_ending_e_title",
       "desc_key":  "ach_ending_e_desc",
       "icon":      "res://assets/icons/ach_ending_e.png",
   },
   ```

4. **Wire the trigger** from whichever interactable / system should fire
   it. The standard incantation is:

   ```gdscript
   Game.queue_ending("E", "ui_ending_e_card_title")
   ```

   Endings are routed by letter only — there is no registry beyond
   `ENDING_TEXT`.

5. **Document it** in `docs/ENDING_GUIDE.md` (existing endings A–D are
   the format; copy one and update).

6. **Add the unlock** for `NGPlus._grant_unlock_for_ending("E")` if the
   new ending should grant a persistent New Game+ modifier (dev
   commentary, model viewer, costume, etc.).

---

## Test before you commit

The repo ships with a one-liner headless smoke test that runs the house
scene under the Godot console binary, no window. Use it as your pre-commit
gate.

```bash
cd "G:/Games For Playstore/the-uncle" && timeout 30 \
  "C:/Users/error/Desktop/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe" \
  --headless --path . res://scenes/environment/house.tscn 2>&1 \
  | grep -vE "Unreferenced static|PagedAllocator|RID allocations|Thread object|wait_to_finish|unref \(core|~Thread|Parent node is busy|WARNING:.*RID.*leaked|WARNING:.*ObjectDB|ERROR:.*resources still"
```

A clean run prints nothing after the scene tree settles — the grep strips
the harmless Godot teardown noise. **Any line that survives the filter is
a real error and a PR blocker.**

If you change a script that drives a system autoload (Game, Night, Audio,
Tension, …), also run it without `--headless` and walk around the house
for at least two minutes. The smoke test catches parse errors; only an
interactive run catches broken game logic.

For the full build pipeline (icons, version bump, signed APK), see
[`BUILD.md`](./BUILD.md). A CI run on `godot-export.yml` does the smoke
test plus a full export.

### Optional: editor-side checks

- **Editor → Project → Tools → Validate Project** (built-in; catches
  missing resources).
- **Editor → Debug → Visible Errors** window (catch errors during
  interactive play).

---

## Pull request process

1. **Fork** the repo and create a branch off `main`. Branch name format:
   `feat/<thing>`, `fix/<thing>`, `scare/<id>`, `tape/<id>`,
   `ending/<letter>`.

2. **Make the change.** Keep it focused — one feature, one bug, one tape.
   Don't drive-by reformat unrelated files.

3. **Update the docs that your change actually changes.** At minimum:
   - `scripts/README.md` if you added a folder, autoload, or new
     interactable pattern.
   - `docs/ENDING_GUIDE.md` if you added an ending.
   - `data/story.md` if you added canon content (a new tape, a new
     room beat, a new ending text).
   - `locales/en.json` (and ideally all the other locales) if you added
     user-facing strings.

4. **Run the smoke test** (above). Output must be silent.

5. **Push the branch** and open a PR against `main`. The PR description
   should answer:
   - **What** did you change and why?
   - **How** can a reviewer trigger it in-game? (room name, button,
     flag, etc.)
   - **Screenshots / clips** for any visible change.
   - **Risk**: did you touch any autoload? Any save format?

6. **CI** runs `godot-export.yml` on the PR. A green check is required
   before merge. The CI smoke test catches parse errors; the full export
   catches Gradle / keystore issues.

7. **Code review** — at least one maintainer approval. Two for changes
   that touch `scripts/player/`, `scripts/enemy/`, `scripts/ai/`, or
   `scripts/systems/game_manager.gd` — these are the load-bearing files.

8. **Squash and merge** with a Conventional Commit message:

   ```
   feat(scares): add wardrobe-knock scare at 0.4 tension
   fix(saves): preserve inventory across respawn after patch 1.0.3
   docs(ending_e): document the hidden forgiveness trigger
   tape(lullaby): add Tape 9 — "Lullaby"
   ```

9. **Post-merge**: the maintainer who merges is responsible for running
   a full `bash scripts/build/build_android.sh` on their machine and
   confirming the APK installs and the new feature works on a real
   device.

---

## A note on tone

THE UNCLE is a game about guilt, grief, and showing up. The in-game
copy, the end cards, the stinger text, and even the debug logs reflect
that — quiet, precise, and human. If you write user-facing strings for
the game, please match the tone. If you write developer-facing copy, the
same rule applies — be kind to the next contributor.

Welcome to the watch.