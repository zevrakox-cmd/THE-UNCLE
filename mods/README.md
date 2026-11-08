# THE UNCLE — Modding API

Welcome to the modding API for **THE UNCLE**. This document describes how the
community can extend the game without touching any of the shipped systems.

> **Audience**: players who want to add tapes, items, challenge modes, endings
> or new scare events. Read this end to end before writing a mod.

---

## 1. Folder layout

Every mod lives in its own folder under `mods/`:

```
mods/
  my_mod/
    mod.gd              # REQUIRED — the entry point (loaded as a Node)
    mod_config.cfg      # REQUIRED — id, name, version, author
    scenes/             # OPTIONAL — packed scenes (.tscn) you ship
    scripts/            # OPTIONAL — extra GDScript helpers
    tapes/              # OPTIONAL — JSON files (one per tape) for in-game VHS
    items/              # OPTIONAL — JSON files (one per item)
    scare_events/       # OPTIONAL — JSON files (one per scare event)
```

At runtime the mod loader scans **two** roots (user mods first so players can
override shipped content):

| Priority | Root          | Notes                                                   |
|----------|---------------|---------------------------------------------------------|
| 1 (high) | `user://mods/`| Player-authored content; ships with the player's save.  |
| 2 (low)  | `res://mods/` | The repo's `mods/` folder. Used by shipped content.     |

If two mods share the same `id` the higher-priority root wins and a warning
is printed to the console.

---

## 2. `mod_config.cfg` — the manifest

The manifest is a Godot-style ConfigFile. Use the `[mod]` section:

```ini
[mod]
id          = "tape_pack_aaravs_letters"
name        = "Aarav's Letters"
version     = "1.0.0"
author      = "YourName"
description = "Three new VHS tapes about Aarav's childhood."
entry_script = "mod.gd"
```

| Field          | Required | Description                                            |
|----------------|----------|--------------------------------------------------------|
| `id`           | yes      | Lowercase, `[a-z0-9_]+`. Used as a folder-safe handle.  |
| `name`         | yes      | Display name shown in the in-game Mods panel.         |
| `version`      | yes      | SemVer (`MAJOR.MINOR.PATCH`).                         |
| `author`       | yes      | Free text.                                             |
| `description`  | no       | One-line description.                                  |
| `entry_script` | no       | Defaults to `mod.gd`. Path is relative to the mod dir. |

---

## 3. `mod.gd` — the entry point

`mod.gd` is a GDScript file that extends `Node`. The mod loader:

1. Instantiates the script and adds the resulting node as a child of root
   (process mode = ALWAYS so it survives pause).
2. Calls `_mod_init()` (overridable).
4. Hooks the node up to every Game signal it cares about via the standard
   `connect()` API.

Minimal example (see `mods/template/mod.gd` for a full, commented one):

```gdscript
extends Node

func _mod_init() -> void:
    print("[MyMod] loaded")

func _ready() -> void:
    # Listen for any tape the player picks up.
    Game.tape_found.connect(_on_tape_found)

func _on_tape_found(tape_id: String) -> void:
    if tape_id == "birthday":
        Game.show_message("A mod remembers.", 2.0)
```

---

## 4. Game signals you can hook

All signals are declared on the `Game` autoload. Mods can `connect()` to any
of them with no special API:

| Signal                  | Args         | Fires when                                |
|-------------------------|--------------|-------------------------------------------|
| `tape_found`            | `String`     | Player picks up a VHS tape.               |
| `item_picked`           | `String`     | Player picks up an inventory item.        |
| `night_phase_changed`   | `int, String`| Night clock crosses an Act boundary.      |
| `player_caught`         | `String`     | Guest catches the player.                 |
| `run_started`           | `none`       | Main menu START pressed.                  |
| `run_ended`             | `String`     | An ending has been queued (A/B/C/D).      |
| `noise_emitted`         | `Vector3, float` | Player made noise (walk/sprint/etc.).|
| `flashlight_toggled`    | `bool`       | Flashlight turned on/off.                 |
| `hiding_entered`        | `none`       | Player entered a hiding spot.             |
| `hiding_exited`         | `none`       | Player left a hiding spot.                |

```gdscript
# Example: greet the player after the first phase change of a run.
func _ready() -> void:
    Game.night_phase_changed.connect(_on_phase)

func _on_phase(phase: int, name: String) -> void:
    if phase == 0:
        Game.show_message("Good luck.", 2.0)
```

---

## 5. Registering content

Three kinds of content can be registered by a mod. Each is a JSON file in the
corresponding folder (one resource per file).

### 5.1 Tapes — `tapes/<id>.json`

```json
{
  "id": "aaravs_first_letter",
  "title_translation_key": "tape_aaravs_first_letter_title",
  "label_color": "#aa3322",
  "label_wear": 0.6,
  "handwriting_style": "rushed",
  "body": "Dear future me — don't forget the back door.",
  "audio": "res://mods/my_mod/audio/first_letter.ogg"
}
```

| Field                    | Required | Description                                     |
|--------------------------|----------|-------------------------------------------------|
| `id`                     | yes      | Lowercase `[a-z0-9_]+`.                        |
| `title_translation_key`  | yes      | Key in `locales/en.json` (or fallback string).  |
| `label_color`            | yes      | CSS-style hex color (e.g. `#aabbcc`).           |
| `label_wear`             | no       | `0.0`–`1.0`. Default `0.0` (clean).            |
| `handwriting_style`      | no       | `rushed` / `neat` / `shaky`. Default `neat`.   |
| `body`                   | yes      | Long-form body shown when the tape is read.    |
| `audio`                  | no       | Path to an AudioStreamResource.                |

### 5.2 Items — `items/<id>.json`

```json
{
  "id": "rusty_key",
  "display_name": "Rusty Key",
  "description": "A key that hasn't opened anything in a long time.",
  "icon": "res://mods/my_mod/icons/rusty_key.png",
  "stackable": false,
  "max_stack": 1
}
```

### 5.3 Scare events — `scare_events/<id>.json`

```json
{
  "id": "mirror_glance",
  "display_name": "Mirror Glance",
  "tension_cost": 0.15,
  "cooldown_seconds": 60.0,
  "weight": 0.5,
  "min_phase": 1,
  "max_phase": 3,
  "scene": "res://mods/my_mod/scenes/mirror_glance.tscn"
}
```

Use `ModLoader.register_scare_event(dict)` from `mod.gd` to register a scare
event at runtime (for dynamically built events).

---

## 6. Custom challenge modes

Save the resource generated by the editor tool to
`res://mods/<your_mod>/challenges/<mode_name>.tres`. The mod loader picks it
up automatically and exposes it in the in-game CHALLENGES panel under your
mod's display name.

See `scripts/tools/challenge_creator.gd`.

---

## 7. Custom endings

Save the resource to `res://mods/<your_mod>/endings/Ending<letter>.tres`. The
mod loader registers it with `Game.queue_ending(letter, title)`.

See `scripts/tools/ending_creator.gd`.

---

## 8. Putting it together

1. **Copy** `mods/template/` to `mods/your_mod_name/`.
2. **Edit** `mod_config.cfg` (id, name, version, author).
3. **Edit** `mod.gd` to do what you want (or just leave the template as-is).
4. **Drop** your JSON resources into `tapes/`, `items/`, `scare_events/`.
5. **Launch** the game — the mod loader picks everything up automatically.

### Quick start: a "Hello, world" tape

```bash
cp -r mods/template mods/hello_world
# edit mods/hello_world/mod_config.cfg -> id="hello_world", name="Hello World"
# create mods/hello_world/tapes/hello.json with the JSON from 5.1
```

Run the game, walk to a tape pickup, and read it — your body text shows up.

---

## 9. Conventions

- **Indentation**: tabs (one tab per indent). Matches the project's
  `.editorconfig`.
- **Typed GDScript**: declare parameter and return types.
- **class_name** for any helper class another file imports.
- **Lowercase ids**: `[a-z0-9_]+`.
- **No file writes to `res://` at runtime** — use `user://` for save data.

---

## 10. Where to share

- **GitHub Discussions** — `community-mods` category.
- **Discord** — `#mods-and-translations` channel.
- **Email** — `mods@theuncle.example`.

See `docs/COMMUNITY.md` for the full community hub, including the bug report
template, translation guide, and mod showcase template.

---

## 11. Debugging

- Open the in-game console (`~`) and watch for `[ModLoader]` lines.
- All `mod.gd` errors are non-fatal: a single bad mod does not stop the
  loader from loading the rest.
- Use `ModLoader.list_loaded()` to print all currently loaded mod ids.