# Scripts — overview

This directory holds every gameplay script in the project. The tree is flat by
*role* (one folder per concern), not by scene. Most files are kept under 500
lines so a new developer can read them end-to-end.

> If you want to add a feature, find the matching folder below first. If it
> doesn't fit, add a new folder rather than dumping the file into the root.

---

## Folder layout

```
scripts/
├── systems/      # Autoloads + scene builders + gameplay systems
├── player/       # Player controller (off-limits to most agents)
├── enemy/        # The Guest (off-limits to most agents)
├── ai/           # Guest behavior / navigation / personality / vocalizer
├── interactables/# Things the player can target with E (extend Interactable)
├── ambient/      # Cheap, always-on dread layers (auto-attached via groups)
├── props/        # Specific named props (TV static, fuse box, photos)
├── ui/           # Menu, settings, ending card, mobile controls, intro
├── build/        # Editor / CI helpers (icon gen, version bump)
└── tools/        # @tool scripts run from the editor
```

The scene tree (`scenes/`) keeps the `.tscn` assets; `scripts/` keeps the logic
that runs inside them.

---

## Autoloads (Project > Project Settings > Autoload)

These are loaded in this exact order before any scene runs. Order matters:
downstream autoloads assume earlier ones exist.

| Name        | Script                                              | Purpose                                                |
|-------------|-----------------------------------------------------|--------------------------------------------------------|
| **Game**    | `scripts/systems/game_manager.gd`                   | Global state (inventory, tapes, prompts, jumpscares, notes, ending flow, settings modal, save/load). The "controller" the rest of the code talks to. |
| **Night**   | `scripts/systems/night_clock.gd`                    | Owns elapsed time + Act phase. Fires `phase_changed` at every Act boundary. Drives the HUD clock. |
| **Audio**   | `scripts/systems/audio_manager.gd`                   | Procedural audio: humming, stingers, footsteps, ambient, wind, TV static, heartbeat, door creaks. |
| **Tension** | `scripts/systems/tension_manager.gd`                | Hidden 0..1 tension meter. Adds noise / flashlight / hide / Guest-saw / drift; subtracts from stillness / notes / hiding. Fires `threshold_low/mid/high` signals. |
| **A11y**    | `scripts/ui/accessibility.gd`                       | Persistent accessibility / input-remap / haptics singleton. Read from everywhere; never write to it from gameplay. |
| **NGPlus**  | `scripts/systems/ng_plus.gd`                        | Persistent New Game+ progression (run_count, modifiers, endings_unlocked, stats). |
| **Perf**    | `scripts/systems/perf_monitor.gd`                   | F1 overlay + rolling per-second log to `user://perf.log`. Targets Snapdragon 7-series / 60fps. |

There are also **non-autoload** singletons referenced by class name:
- `TranslationManager` — `scripts/systems/translation_manager.gd`
- `AchievementManager` — `scripts/systems/achievement_manager.gd`
- `DialogueDatabase` — `scripts/systems/dialogue_database.gd`
- `Challenge`, `Leaderboard` — also referenced as autoload-style (in addition to Game/Night/etc.) but created lazily by their consumer code.

---

## Scene flow

```
main_menu.tscn
    │
    │  START (optional mode select: hard / speedrun / permadeath / no-hide / daily)
    ▼
intro.tscn       (optional 30s cinematic; only first time)
    │
    ▼
house.tscn      (the whole game)
    │
    │  Triggered by an ending condition:
    ▼
ending card (in EndingCard overlay or main_menu "PLAY AGAIN" flow)
    │
    ▼
main_menu.tscn
```

The house scene builds everything procedurally: `HouseBuilder` walks every
ground-floor / upstairs / basement room via `RoomBuilder`, then
`StoryDetails` adds wall clocks, photos, calendar and steam. After build,
the perf pass merges meshes into combined `ArrayMesh`es and marks steady
lights BAKE_STATIC.

---

## The 4 endings

Each ending has a unique narrative payoff and a unique trigger. See
[`docs/ENDING_GUIDE.md`](../docs/ENDING_GUIDE.md) for the full reference.

| Ending | Trigger                                              | One-line vibe |
|--------|------------------------------------------------------|----------------|
| **A — The Survivor** | Reach 6:00 AM with no catch.                         | "Dinner's getting cold. (Again.)" |
| **B — The Loop**     | Be caught 3 times.                                   | The house cheats; you wake on the couch at 2:13 AM. |
| **C — The Watch**    | Sit in the dinner chair in Act 4.                    | The chair waits. The phone rings. You type "Just come home." |
| **D — Forgiveness**  | Answer the upstairs landline 3 times across the run. | The door was never locked. The house was always yours. |

---

## The 8 VHS tapes

Each tape is a `TapePickup` (in `interactables/`) with a unique `tape_id`. The
title shown on pickup and in the TV menu comes from `Game.TAPE_TITLES`
(8 keys). The full text bodies are in `DialogueDatabase.DIALOGUE`.

| Tape ID          | Where to find it (hint)                                |
|------------------|----------------------------------------------------------|
| `birthday`       | Aarav's bedroom, on the bookshelf.                      |
| `dinner1998`     | In the basement, near the coal pile.                    |
| `promise`        | On the dining table under one of the plates.           |
| `funeral`        | On the dresser in grandma's room.                      |
| `dinner2023`     | In the freezer (you must have the courage to open it). |
| `hospital`       | Next to Ravi's bed in the partitioned nook.             |
| `watch1979`      | On the nightstand in your upstairs bedroom.            |
| `for_aarav`      | The trick tape — the only one with the ending payoff.  |

The last tape `for_aarav` is the only one that *explains* what's happening;
everything else is foreshadowing.

---

## The 3 items

There are only 3 carried items. Inventory is a flat `Array[String]`
on `Game.inventory`.

| ID             | Use                                          | Resets on respawn? |
|----------------|-----------------------------------------------|--------------------|
| `cutters`      | Unlocks the front-door chain (Front Door).   | No                 |
| `fuse`         | Mounted in the FuseBox to power the TV.       | No                 |
| `house_key`    | The alternative path to the front door.       | No                 |

Pickups live in `interactables/pickup_item.gd` — set `item_id`,
`item_name`, and (for keys) `key_for`.

---

## How to add a new scare event

Scare events live in `scripts/systems/scare_scheduler.gd`. The scheduler
maintains a *catalog* of `Scene` objects with a tension gate, weight, and
cooldown; each frame it picks a weighted random from the catalog whose gate
the current tension has cleared.

1. Open `scripts/systems/scare_scheduler.gd`.
2. In `_build_scenes()`, append a new line:
   ```gdscript
   _scenes.append(Scene.new("my_new_scare", 0.35, 3.0, 80.0, Night.Phase.ACT_2))
   ```
   - `tension_gate`  — minimum tension (0..1) before this scene is eligible.
   - `weight`        — bias vs. other eligible scenes (higher = more likely).
   - `cooldown_s`    — seconds after firing before this scene can fire again.
   - `min_act`       — `-1` = always allowed, else a `Night.Phase` value.
   - `is_big_scare`  — adds a longer post-fire "breath".
3. In `_play_scene()`, add a new `match` arm for `"my_new_scare"`. You can
   show a message, run a tween, call `Game.flash_screen`, etc.

The Tension autoload is your friend — raise it to give the player a real
sense of dread. `Tension.request_quiet(seconds)` blocks further events for
that long if you want a built-in post-scare breath.

---

## How to add a new interactable

Everything the player can target extends `Interactable` (in
`scripts/interactables/interactable.gd`).

1. Create a new `.gd` file under `scripts/interactables/` that extends the
   `Interactable` class:
   ```gdscript
   extends Interactable

   ## One-line description of what this object is.

   func _ready() -> void:
       super._ready()
       prompt = "Open Sesame"

   func interact() -> void:
       # Do something. Most interactables call Game.show_message(...),
       # Game.open_note(...), or Game.add_item("...").
       pass
   ```
2. In the scene, add a `StaticBody3D` with a `CollisionShape3D` child.
   Attach your script to the body. Make sure it's on **physics layer 4**
   ("Interactables") so the player camera raycast can target it.
3. The player's interaction raycast finds the body, the UI shows `prompt`,
   and pressing `E` calls `interact()`. No global registration needed.

Pickups (`pickup_item.gd`) automatically add to `Game.inventory`; doors
(`door.gd`) read/write `is_open` and `locked`; notes (`note.gd`) call
`Game.open_note(...)`. Look at the existing files for patterns.

---

## How to add a new ambient system

Ambient systems are script classes attached at scene root that fire cheap
random events over time. The existing ones (see `scripts/ambient/`) are
good templates:

- `DustMotes` — GPUParticles3D drifting in sunlight.
- `LightBurnout` — one light dies briefly, then recovers.
- `PhotoTilt` — wall photos tilt 1..3 degrees and back.
- `RandomDoorCreak` — doors emit a single creak every minute or so.
- `WaterDrip` — bathroom sink drip every 2..5 minutes.
- `WindowBreath` — condensation "breath" on the windows.

To add a new one:

1. Create `scripts/ambient/my_ambient.gd`:
   ```gdscript
   extends Node
   class_name MyAmbient

   ## What this layer does.

   func _ready() -> void:
       process_mode = Node.PROCESS_MODE_ALWAYS
       # schedule your timers here

   func _process(delta: float) -> void:
       # your cheap, always-on check
       pass
   ```
2. Add it as a child of the house scene root (in `house.tscn`), or attach
   it to a specific prop via `@tool` script. The `process_mode = ALWAYS`
   line is important: it lets the script keep ticking while the player is
   paused.
3. Respect `Game.is_ui_open()`, `Tension.is_quiet()`, and
   `Night.survived` — never fire while a note/keypad is open or after 6 AM.
4. Add the file to the per-run `reset_run` flow if it stores state.

---

## How to test

A "headless verify" runs the house scene in the Godot console binary, no
window:

```bash
cd "G:/Games For Playstore/the-uncle" && timeout 30 \
  "C:/Users/error/Desktop/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe" \
  --headless --path . res://scenes/environment/house.tscn
```

A clean run prints nothing after the scene tree settles; the filter in CI
also strips the harmless `Unreferenced static / RIDC allocations /
ObjectDB / wait_to_finish` lines. Any script-level error will still show.

For per-script unit tests, every script is small enough to exercise from a
fresh `_init` + `_ready` in an editor @tool script.

---

## Script dependencies (one-line graph)

```
main_menu.gd          → Game, Audio, Intro, Challenge, Leaderboard, Accessibility
intro.gd              → Audio, Game
house.tscn            → Player, Guest, HouseBuilder, RoomBuilder, ScareScheduler,
                        StoryDetails, ParanoidEvents, ScaryChoreographer,
                        HouseCollisionBuilder, HouseModelSetup,
                        SaveManager (apply_save), Game
player_controller.gd  → Game (register_player, emit_noise), Audio (footstep)
guest_ai.gd           → Game (on_noise, register_player), Audio (start_humming,
                        play_stinger, play_sfx), Tension (add_noise, modify),
                        GuestNavigation, GuestBehavior, GuestPersonality,
                        GuestVocalizer, NGPlus, Audio (play_footstep)
scare_scheduler.gd    → Night (phase_changed), Tension (request_quiet,
                        endgame_ramp_started), Game (show_message, jumpscare,
                        flash_screen), Audio (play_stinger), MimicRef
paranoid_events.gd    → Game (notify), Tension (add_noise, is_quiet), Audio,
                        Night, Guest (group "guest"), tape_pickup via callable swap
game_manager.gd       → SaveManager, TranslationManager, AchievementManager,
                        A11y, Night, Audio, Tension, NGPlus, ScaryChoreographer,
                        ParanoidEvents, TutorialOverlay, SettingsMenu
tension_manager.gd    → Night (phase), Game (player)
audio_manager.gd      → (procedural; no deps)
ng_plus.gd            → (file I/O; no autoload deps)
night_clock.gd        → NGPlus (modifier queries), Game (player)
accessibility.gd      → InputMap (Godot built-in)
save_manager.gd       → Game (inventory, player), Night (phase)
save_manager.gd       → SaveManager, Engine (FileAccess), Game, Night
ending_sequences.gd   → Game (ui), Night, Audio, WorldEnvironment (in scene)
leaderboard.gd        → NGPlus, Challenge, FileAccess
challenge_mode.gd     → Night, FileAccess
achievement_manager.gd → Game, Night, NGPlus, FileAccess
dialogue_database.gd  → (static; no deps)
translation_manager.gd → FileAccess (locales/*.json)
house_builder.gd      → RoomBuilder (sibling), FuseBox script, StoryDetails groups
house_collision_builder.gd → (reads visible meshes only)
room_builder.gd       → FlickerLight (script attached to lights)
story_details.gd      → Night (phase_changed), WallPhoto script, Audio (play_sfx)
photo_viewer.gd       → Game (UI overlay)
psx_effects.gd        → Game (call_deferred checks), Audio (peek events)
settings_menu.gd      → TranslationManager, Accessibility
tutorial_overlay.gd   → Game (signal hooks)
mobile_controls.gd    → Input (action names from project.godot)
first_launch.gd       → Accessibility (save settings), Game (transition)
intro.gd              → Game (call_deferred), Audio (play_stinger, stop_humming)
credits.gd            → (Input only)
ending_card.gd        → Game (reset_run), Night (reset_night), get_tree().change_scene
ending_card.gd        → Audio, Game, Night
```

The rule of thumb: **systems/** may talk to any other folder; **player/**
and **enemy/** are off-limits for most agents; **interactables/** and
**ambient/** are written *into* (they extend Interactable / Node, don't
own cross-system state).