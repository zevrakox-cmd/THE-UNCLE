# THE UNCLE — Game Design Document

> **A first-person PSX horror game about the cost of leaving.**
> Godot 4.7.2 · single-session · ~45–75 minute runs

This document is the canonical, in-repo reference for THE UNCLE's design
surface. It mirrors — but does not replace — the per-system source comments
under `scripts/`. Where this document and the code disagree, the code wins
until the next design pass; file an issue, don't fork silently.

---

## Table of contents

1. [The 4 core gameplay loops](#1-the-4-core-gameplay-loops)
2. [The 5 game states](#2-the-5-game-states)
3. [The 7 input controls](#3-the-7-input-controls)
4. [The difficulty curve](#4-the-difficulty-curve-act-1-easy--act-2-medium--act-3-hard--act-4-climax)
5. [The 3 audio layers](#5-the-3-audio-layers)
6. [The 2 camera modes](#6-the-2-camera-modes)
7. [The 6 save slots and what they persist](#7-the-6-save-slots-and-what-they-persist)
8. [The 4 Guest states](#8-the-4-guest-states)
9. [The 5 challenge tiers](#9-the-5-challenge-tiers)
10. [The 11 endings including hidden ones](#10-the-11-endings-including-hidden-ones)
11. [The 30+ atmosphere and event systems](#11-the-30-atmosphere-and-event-systems)
12. [The modding framework and how to add mods](#12-the-modding-framework-and-how-to-add-mods)

---

## 1. The 4 core gameplay loops

The whole game is one long night, but inside that night four loops are
running simultaneously. Every other system — AI, audio, scare pacing, the
ending trigger — is downstream of these four.

### 1.1 Exploration loop

> *"Walk the house. Find things. Read things. Decide what to do with them."*

- **Driver**: `player_controller.gd` + `house_builder.gd` (procedural
  layout) + ~60 `Interactable` scripts under `scripts/interactables/`.
- **What the player does**: move room-to-room, look around, hover the
  prompt crosshair, press **E** on anything that lights up, read notes,
  play VHS tapes, open drawers, push furniture, peek at the mirror, try
  the car, try the door.
- **What the loop returns**: `Game.tapes_found`, `Game.inventory`,
  `Night.phase` ticks, Tension gain (calm exploration = small drip, every
  pickup = a beat), and *information* that gates other loops (you can't
  sit in the chair in Ending C without first encountering the right
  objects; you can't trigger Ending D without three landline answers).
- **Failure mode**: stay still too long and the dream sequences kick in
  (idle > 2 min); the ParanoidEvents layer starts nudging you with
  decoys.

### 1.2 Hiding loop

> *"The Guest is hunting. Get out of sight. Be quiet. Wait."*

- **Driver**: `interactables/hiding_spot.gd` (wardrobe, closet, under-table,
  bed) + `ai/guest_behavior.gd` (patience + stalking).
- **What the player does**: approach a hide spot, press **E** to enter;
  the world camera detaches to a fixed in-spot camera; the prompt flips
  to "Leave". While inside, sprinting, running, throwing, and flashlight
  use are blocked; the player can still slowly peek.
- **What the loop returns**: Tension drains while inside (see
  `Game._on_hiding_entered`); the Guest may *investigate* the spot
  (spiral search, patience timer), see the player's last frame, and
  "wait you out". Exiting mid-hunt re-pings the Guest if you make noise.
- **Failure mode**: a hide spot can be invalidated (HARD mode disables
  bed-hide; `Challenge.are_all_hides_disabled()` returns true for No-Hide
  / Permadeath-No-Hide / Custom with `no_hide=true`).

### 1.3 Watching tapes loop

> *"Pick up the tape. Play it. Listen. React. The house is listening
> back."*

- **Driver**: `interactables/tape_pickup.gd` + `systems/dialogue_database.gd`
  + `visual/tape_playback_cinematic.gd` + `Audio.play_voice()`.
- **What the player does**: pick up a VHS tape (one of 8 — see
  `Game.TAPE_TITLES`), insert it into a deck, the audio plays, an
  in-world Camera3D dollies to the player, a body of text types out.
- **What the loop returns**: each tape emits `Game.tape_found(tape_id)`,
  which the audio + AI + Tension layers listen for. Playing a tape at
  the wrong time alerts the Guest (loudness event). Eight tapes
  collected contributes to the `completionist` achievement flag.
- **Modding hook**: mods ship new tapes as JSON in `tapes/<id>.json`
  (see `mods/README.md` §5.1).

### 1.4 Surviving loop

> *"Don't get caught. Don't run out of battery. Don't go insane. Reach
> morning."*

- **Driver**: `Game._tick_player_fatigue()` + `TensionManager` +
  `audio_manager.gd` (flashlight drain) + `enemy/guest_ai.gd` (catch).
- **What the player does**: balance light/sound (flashlight drains at
  `HARD_FLASHLIGHT_DRAIN_MULT` in Hard mode, 3x in Flashlight Only, etc.),
  manage tension (Tension auto-ramps in Act 4, the meter gates some
  scare events), and avoid three catches (the 3rd catch = Ending B,
  loop).
- **What the loop returns**: surviving until `Night.phase == MORNING`
  triggers Ending A (the survivor). Surviving to Act 4 and choosing the
  chair triggers Ending C. Speedrun-tier modes stamp a personal best via
  `Leaderboard.record_pb_for_ending(letter, seconds)`.

### How the four loops interlock

```
        EXPLORATION ──────► finds items / tapes / hide spots
            │                       │
            │                       ▼
            │                  HIDING  ◄──── Guest hunts ────┐
            │                       │                          │
            ▼                       ▼                          │
     WATCHING TAPES ──► (loudness / voice hook) ──► Guest AI  │
            │                                                 │
            └──────────────────► SURVIVING ◄──────────────────┘
                                    │
                                    ▼
                              One of 11 endings
```

---

## 2. The 5 game states

THE UNCLE uses a small, flat state machine managed mostly by the
`Game` autoload (`scripts/systems/game_manager.gd`) and the main-menu
scene (`scripts/ui/main_menu.gd`). There is no central `GameState` enum;
the state is implicit in which scene is loaded + which UI panels are
visible. The five named states are:

### 2.1 MENU

- **Where**: `scenes/ui/main_menu.tscn`, shown on boot and after the
  ending card.
- **What it owns**: Continue / New Game / Challenges / Achievements /
  Mods / Settings / Credits / Quit. Hosts the
  `MainMenuEnhancementModule` (5 layered enhancements, see
  `main_menu.gd`), the onboarding tutorial, the WHAT'S NEW badges, and
  the locale picker (6 languages).
- **Signals that exit it**: `START`, `CONTINUE`, `CHALLENGE_START`,
  `MODDED_RUN_START`. Transitions route through the intro before
  loading `house.tscn`.
- **Owned by**: `main_menu.gd`.

### 2.2 INTRO

- **Where**: A per-scene CanvasLayer created by `main_menu.gd` when
  START is pressed; lives until the intro cinematic finishes, then
  frees itself and changes to the house.
- **What it owns**: First-time-only opening sequence (voicemail, door
  close, hand on the knob, fade to black), the act-title card for
  ACT 1, and the act-title card choreographer.
- **Signals**: emits `intro_finished`; `Game` listens and the
  `house.tscn` scene is loaded.
- **Owned by**: `scripts/ui/main_menu.gd` (instantiates the intro
  CanvasLayer) + `scripts/visual/first_moments.gd` (eight one-shot
  beats inside the run).

### 2.3 PLAYING

- **Where**: `scenes/environment/house.tscn` — the *single* game scene.
  The house is rebuilt procedurally on `_ready()` via `HouseBuilder` +
  `RoomBuilder` and torn down on reset.
- **What it owns**: the player, the Guest, all 60+ Interactables, all
  ambient systems, the Tension/HUD overlay, the save indicator, the
  night clock, the scare scheduler.
- **Transitions out**: pause (Escape), ending card (one of 11 endings),
  focus loss (auto-pause via `_notification`).
- **Game flow layer** (5 systems): `_tick_player_fatigue()` (slow
  controls after 30 min), `_tick_proximity()` (haptic-beep warning at
  10m from the Guest), `_tick_difficulty()` (smooth 0.5x → 2.0x
  multiplier), `_tick_message_queue()` (queued floating messages), and
  `_tick_phase()` (per-frame act bookkeeping).
- **Owned by**: `Game` autoload + `Night` autoload + all in-scene nodes.

### 2.4 PAUSED

- **Where**: `_pause_panel` built once in `Game._build_pause_menu()`,
  shown by `_toggle_pause()` when **Escape** is pressed and the
  no-overlay rule holds (a note, keypad, or ending card blocks the
  toggle).
- **What it owns**: Resume / Quit / Settings / Save (slots 1..3) /
  Load (slots 1..3) / F5-F9 hint. Sets `get_tree().paused = true`,
  releases the mouse (`Input.MOUSE_MODE_VISIBLE`).
- **Auto-pause**: the app losing focus (Android home, window minimize)
  also flips `_is_paused = true` via `_notification`.
- **Owned by**: `Game._pause_panel` (built in
  `game_manager.gd::_build_pause_menu`).

### 2.5 ENDING

- **Where**: `scripts/ui/ending_card.gd` + `scripts/systems/ending_sequences.gd`.
  Triggered by `Game.queue_ending(letter, title)`.
- **5-frame flow**:
  1. Black + "ENDING X — TITLE" (1.5s).
  2. Black + body text from `Game.ENDING_TEXT[letter]["body"]` (4s).
  3. Black + "PLAY AGAIN?" prompt + input hint.
  4a. On **E** → fade out, `Game.reset_run()` + `Night.reset_night()`,
     change scene to `house.tscn`.
  4b. On **ESC** → fade out, reset, change scene to `main_menu.tscn`.
- **Cinematic choreography** runs in parallel (EndingSequences is a
  child of Game so it inherits `PROCESS_MODE_ALWAYS`): light shifts,
  stingers, voice lines, camera dolly, slow-motion, letterbox bars.
- **Owned by**: `Game.queue_ending` + `EndingCard` + `EndingSequences`.

---

## 3. The 7 input controls

The canonical control surface is mapped in `project.godot` under
`[input]` and surfaced through the README + on-screen mobile overlay
(`scripts/ui/mobile_controls.gd`). The 7 actions a player can perform
during PLAYING are:

| # | Action                | Key / Button                  | Consumer script                            |
|---|-----------------------|-------------------------------|--------------------------------------------|
| 1 | **Move**              | **W / A / S / D** (arrow keys) | `player_controller.gd`                   |
| 2 | **Sprint**            | **Shift**                     | `player_controller.gd` (stamina drain)     |
| 3 | **Crouch** *(quieter)*| **C**                         | `player_controller.gd` (also: stealth; the README still documents the original 7 — see `Project README.md` §Controls) |
| 4 | **Jump**              | **Space**                     | `player_controller.gd`                     |
| 5 | **Interact / pickup** | **E**                         | `interactables/interactable.gd` + `Game._try_interact()` |
| 6 | **Flashlight**        | **F**                         | `player_controller.gd` (toggles `flashlight_toggled` signal) |
| 7 | **Pause / menu**      | **Escape**                    | `Game._toggle_pause()` (no-op if note/keypad/ending open) |

### 3.1 Secondary keys (not part of the 7)

- **F5** — Quicksave (writes slot 0).
- **F9** — Quickload (reads slot 0).
- **F11** — Mod hot-reload (`ModLoader.hot_reload()`).
- **~** — In-game console.
- **ESC** in MENU/ENDING — Quit / Play-Again-No flow.
- Gamepads + touch overlays are also bound; mobile controls appear
  automatically when no keyboard is detected.

### 3.2 Accessibility inputs (signals, not keys)

These are not part of the 7 core controls but ride on top of them:

- **One-handed mode** (`A11y`) — remaps `ui_left`/`ui_right` to "" so
  the player can't strafe; turns with mouse, walks with W/S.
- **Tap-to-interact** — on-screen button routes through
  `Game.request_tap_interact()`.
- **Hold-to-confirm** — pickup requires holding E for
  `A11y.hold_confirm_seconds` (defaults to 0.4s).
- **Slow text** — every message types out at `A11y.slow_text_cps`
  characters per second when on.
- **Audio descriptions** — `Game.narrate_scene(text)` speaks
  scene/event captions for blind / low-vision players.

---

## 4. The difficulty curve (Act 1 easy → Act 2 medium → Act 3 hard → Act 4 climax)

The night is **2:13 AM → 6:00 AM** over `Night.night_length_real`
(default 2700s = 45 real minutes; overridable by challenge modes). It
is divided into four acts by `_update_phase()` in
`scripts/systems/night_clock.gd`:

| Act | Name              | Real-time fraction | Elapsed (45m night) | Player experience |
|-----|-------------------|--------------------|---------------------|-------------------|
| 1   | **ARRIVAL**       | t < 0.15           | 0–6:45              | Easy — house is "quiet", Guest mostly DORMANT, you learn the layout. |
| 2   | **THE HOUSE**     | 0.15 ≤ t < 0.55    | 6:45–24:45          | Medium — Guest PATROL, first tapes, first scares, tension builds. |
| 3   | **HE KNOWS**      | 0.55 ≤ t < 0.85    | 24:45–38:15         | Hard — Guest SEARCH/CHASE, paranormal events, time-space effects, ParanoidEvents armed. |
| 4   | **THE DOOR**      | 0.85 ≤ t           | 38:15–45:00         | Climax — blackout cadence every 60–90s, scheduled flashlight dies, tension auto-ramp, dinner-chair is the only "exit". |

### 4.1 Cross-cutting difficulty systems

- **Smooth difficulty multiplier**: `_difficulty_mult` ramps from 0.5x
  at run start to 2.0x by the final minute. Read by
  `scary_choreographer`, `paranoid_events`, and the Guest AI via
  `Game.get_scare_frequency_mult()`. The ramp is `t`-driven, not
  act-driven, so the *feel* of "things are getting worse" is
  continuous.
- **Fatigue**: `_tick_player_fatigue()` slows the player to 0.92x after
  30 minutes and 0.85x after 60 minutes (`FATIGUE_THRESHOLD_30` /
  `FATIGUE_THRESHOLD_60`). The slowdown is read by
  `player.set_meta("fatigue_speed_mult")`.
- **Player fatigue + Guest catch memory** work together: the longer
  the night runs, the slower the player and the more patient the
  Guest (it remembers your last hide spot after 3+ catches).
- **Tension auto-ramp**: `TensionManager` increases the tension gain
  multiplier per-act. By Act 4, the meter is climbing even when
  nothing happens.

### 4.2 Act transition beats

When `Night.phase_changed` fires, `Game._on_phase_changed` runs a
choreographed beat per the ScareScheduler's `_act_transition()`:

- Loud house-settle + flicker + message overlay.
- "He knows" line (Act 2 → Act 3).
- Door-chain rattle (Act 3 → Act 4).
- `Game._auto_save_quiet()` at every act transition (writes the
  `autosave` slot).

---

## 5. The 3 audio layers

`AudioManager` (`scripts/systems/audio_manager.gd`) routes everything
through **5 buses** (Master / Ambient / Music / SFX / Voice) and groups
content into **3 broad layers**:

### 5.1 Ambient layer (the "house is alive" background)

- **Bus**: `Ambient` — low-pass 400Hz, gives distant rooms a muffled
  drone.
- **Loop layers (auto-play on `_ready`)**: 14 sounds, including
  `rain_roof`, `wind_chimney`, `wind_chimes`, `pipes_rattle`,
  `electric_hum`, `rain_window`, `wind_trees`, `water_stream`,
  `breath_own`, `heartbeat_own`, `fan_hum`, `fridge_drone`,
  `clock_grandma`, `voices_distant`.
- **One-shot layers (timed)**: 13 sounds, including `clock_parlor`,
  `clock_hall`, `clock_kitchen`, `rat_scratch`, `wood_creak`,
  `dog_bark`, `car_street`, `pipes_drip`, `furniture_settle`,
  `gear_turn`, `footstep_own`, `dog_bark_far`, `car_pass`.
- **Total**: 27 ambient entries in `AMBIENT_LAYER_REGISTRY` (12
  atmospheric + 15 categorised: wood, glass, fabric, metal, water).
- **Procedurality**: all 27 are `.tres` files generated on first boot
  via `scripts/tools/lullaby_gen.gd` + `audio_init` tooling. No
  external audio files; everything is in-engine synthesised.

### 5.2 Voice layer (the tapes + the Guest)

- **Bus**: `Voice` — limiter at -3dB so the tape voices never clip
  into a stinger.
- **Tape voices** (`audio/voice/`): 8 character recordings that
  play when you insert a tape into a deck. Triggered by
  `tape_pickup.gd` + `tape_playback_cinematic.gd`.
- **Guest vocalizations**: per-variant (see §8.3) — `long_low_hum`,
  `tapping`, `different_song`, `low_moan`, `wedding_song`,
  `dry_cough`, `nursery_rhyme`, `boot_click`, `double_whisper`.
- **Ending voices**: procedural chord (`ending_a_chord`), whisper
  (`ending_b_whisper`), phone ring (`ending_c_ring`), typewriter
  click (`ending_c_typeclick`).
- **Catch line**: 9 variant-specific lines delivered by
  `guest_vocalizer.gd` on contact.

### 5.3 Stinger layer (the punctuations)

- **Bus**: SFX.
- **Three "named" stingers**: `stinger_a`, `stinger_b`, `stinger_c` —
  the original scare punctuation.
- **Eight additional procedural stingers**: `stinger_ghost_breath`,
  `stinger_metal_scrape`, `stinger_doll_laugh`, `stinger_wolf_howl`,
  `stinger_drip_2`, `stinger_static_burst`, `stinger_bone_crack`,
  `stinger_wind_gust_strong`.
- **Emitted by**: `scare_scheduler._play_scene()` (every fired
  scene), `paranoid_events` (decoys), `ending_sequences`
  (per-ending punctuation), `Audio.play_stinger(stream, gain_db)`.

### 5.4 Audio system contracts

- **Stealth Loud mode** (`Challenge.blocks_loud_sounds()`) blocks
  loud sounds; only soft sounds play.
- **Pacifist mode** (`Challenge.register_pacifist_strike()`) ends the
  run on any loud noise.
- **Nostalgia mode** layers tape hiss + low-pass over the master
  output.
- **Audio descriptions** (`Game.narrate_scene()`) routes TTS through
  the Voice bus when `A11y.audio_descriptions` is on.

---

## 6. The 2 camera modes

### 6.1 FPS camera (the default)

- **Driver**: `scripts/player/player_controller.gd` — a
  `CharacterBody3D` whose child `Camera3D` is the actual eye.
- **What it does**: standard first-person look + walk + sprint +
  crouch + jump. Mouse-look uses `Input.MOUSE_MODE_CAPTURED` while
  PLAYING, `MOUSE_MODE_VISIBLE` while PAUSED / MENU.
- **Hooks**: the camera is also the host for the Nostalgia VHS
  overlay (added on PLAYING entry, removed on exit), the catch
  camera-shake tween (`Game._shake_tween`), and the photo-capture
  frame.

### 6.2 Photo mode

- **Driver**: `scripts/systems/photo_capture.gd` (Game child),
  accessed via `Game.toggle_photo_mode()` / `Game.take_screenshot()`.
- **Trigger**: bound to a hotkey; the README + roadmap note that
  photo mode is "already wired up behind Ending D" and will be
  exposed on the pause menu in v1.1.
- **What it does**: detaches the camera from the player controller,
  lets the user pan/tilt/zoom freely, takes a PNG to
  `user://photos/` with a sidecar JSON metadata file
  (`photo_gallery.gd`).
- **Output**: persistent photo gallery (`Game.get_photo_gallery()`)
  with viewer overlay, delete, and zip-export.

### 6.3 Cinematic cameras (not a "mode" but worth knowing)

The CinematicCamera + CinematicKit + per-cutting modules under
`scripts/visual/` (tape_playback_cinematic, first_sighting_cinematic,
landline_cinematic, chain_break_cinematic, dream_sequences, cutscenes)
temporarily take over the camera. They are *children* of Game, not
modes the player can pick — they fire on events.

---

## 7. The 6 save slots and what they persist

`scripts/systems/save_manager.gd` defines `SLOT_COUNT := 4` (one
quicksave + three manual), but the design surface has **6 distinct
persistence points** players care about:

| # | Slot / File | What it persists | Lifetime |
|---|-------------|------------------|----------|
| 1 | **Slot 0** — Quicksave / Auto-save / Death-save | Full run state (see below) | Per-run; overwritten by F5, auto-save at every act transition, and at death. |
| 2 | **Slot 1** — Manual save | Full run state | Per-run; written by Save from pause menu. |
| 3 | **Slot 2** — Manual save | Full run state | Per-run; written by Save from pause menu. |
| 4 | **Slot 3** — Manual save | Full run state | Per-run; written by Save from pause menu. |
| 5 | **Per-ending PB** — `user://pb_<letter>.tres` | Best finishing time (seconds) for endings A/B/C/D | Cross-run; updated by `Leaderboard.record_pb_for_ending(letter, seconds)`. |
| 6 | **Per-challenge completion** — `user://<challenge>.tres` | Bool "did you complete this challenge?" | Cross-run; stamped by each `Challenge` mode when the run ends as a win. |

There is also a **7th, hidden persistence** layer: `user://saves/` JSON
is **debuggable** — the project comment explicitly says "JSON, not
binary" so the file can be inspected. The CURRENT_FORMAT_VERSION is 2.

### 7.1 What a run-save contains (slots 0..3)

```
{
  "format_version": 2,
  "saved_at_iso": "2026-09-03T01:23:45",
  "night": { "elapsed": 1234.5, "phase": 2, "survived": false, ... },
  "game":  { "inventory": [...], "tapes_found": [...], "_catch_count": 1 },
  "player": { "transform": { ... full 3D pose ... } },
  "interactables": {
    "res://path/to/door_1": { "picked_up": false, "is_open": true, "locked": false },
    "res://path/to/tape_3": { "picked_up": true },
    "res://path/to/hiding_wardrobe": { "picked_up": false, "_player_inside": false }
  },
  "guest_variant": 4,        # pinned so save/load stays consistent
  "challenge": { ... },      # selected mode + per-mode state
  "ng_plus":   { ... }       # level + unlocked modifiers
}
```

The **Guest variant** is pinned by `SaveManager.set_pending_variant()` so
that loading a save restores the exact same WATCHER / HIDER / CRAWLER /
TALL_ONE / BRIDE / OLD_MAN / CHILD / SOLDIER / TWIN you were playing.

### 7.2 What is *not* persisted in a run-save

- The audio bus layout (rebuilt by `setup_audio_bus.gd` on boot).
- Locale choice (persisted separately in A11y settings).
- Mods (re-scanned by `ModLoader.rescan()` on every Game._ready).
- Cloud sync (roadmap item; v1.1).

---

## 8. The 4 Guest states

`scripts/enemy/guest_ai.gd` declares `enum State { DORMANT, PATROL,
CHASE, SEARCH, ENCOUNTER }`. **ENCOUNTER** is the catch-frame internal
state; the four *playable* states are DORMANT / PATROL / CHASE /
SEARCH. Transitions are owned by `GuestBehavior`
(`scripts/ai/guest_behavior.gd`).

### 8.1 DORMANT

- **Default state** during Act 1.
- Guest sits in a fixed location (e.g. upstairs in the bedroom), does
  not path. He may idle-vocalize (`long_low_hum` for WATCHER,
  `tapping` for HIDER, etc.).
- A loud noise (Game.emit_noise(position, loudness)) within
  `view_distance` of the Guest's last-known position may transition
  to SEARCH.

### 8.2 PATROL

- Active from Act 2 onwards.
- Guest follows a `NavigationAgent3D` path through the
  `HouseBuilder`-built navigation mesh. Patrol waypoints are
  scattered procedurally.
- Variant modifiers apply: WATCHER patrols 0.85x speed, CHILD 1.25x,
  CRAWLER rotated pi/2 on X (low to ground) but 1.1x speed, etc.
- Sees/hears the player → CHASE. Loses interest (timeout) → SEARCH →
  back to PATROL.

### 8.3 CHASE

- Active from Act 2 onwards; ramps in Act 3 and dominates Act 4.
- Guest pathfinds directly to the player's last-known position at
  chase speed. Stalks in a circle when the player is hidden
  (GuestBehavior patience timer). CHILD gets a 1.30x chase
  multiplier; TALL_ONE is +5%; OLD_MAN is -15% (cane-slow).
- Contact → ENCOUNTER (catch). On the third catch, ENCOUNTER
  triggers Ending B.

### 8.4 SEARCH

- "I heard/saw something, but I don't know where you are."
- Guest runs the spiral search behaviour (GuestBehavior
  investigation): walks outward from the noise, doubling the radius
  each pass, *stops* at hide spots for a few seconds (the "patience"
  beat), then either catches you (if you leave) or returns to
  PATROL.
- Catches_per_run memory: after 3+ catches, the Guest *learns* your
  last-used hide spot and will return there first in subsequent
  SEARCHes.

### 8.5 The 9 Guest variants (visual + behaviour layer)

The 4-state machine is the same, but the visuals + vocalizer + speed
multipliers change per run:

| Variant   | Scale | Rotation-X | Tint             | Patrol mult | Chase mult | Vocal id        | Catch line |
|-----------|-------|------------|------------------|-------------|------------|------------------|------------|
| WATCHER   | 1.1x  | 0          | Blue-grey        | 0.85x       | 0.90x      | long_low_hum    | "I've been watching. You can run." |
| HIDER     | 0.85x | 0          | Warm red         | 1.0x        | 1.0x       | tapping         | "I was right behind you." |
| CRAWLER   | 0.95x | pi/2       | Sickly green     | 1.10x       | 1.15x      | different_song  | "Down here. With you." |
| TALL_ONE  | 1.25x | 0          | Pale cold blue   | 0.95x       | 1.05x      | low_moan        | "From up here, you look so small." |
| BRIDE     | 1.15x | 0          | Cool ivory       | 0.92x       | 0.95x      | wedding_song    | "He asked for you. Come." |
| OLD_MAN   | 1.0x  | 28°        | Warm sepia       | 0.75x       | 0.85x      | dry_cough       | "I told you not to come home." |
| CHILD     | 0.5x  | 0          | Rosy             | 1.25x       | 1.30x      | nursery_rhyme   | "Wanna play?" |
| SOLDIER   | 1.05x | 0          | Olive drab       | 1.05x       | 1.10x      | boot_click      | "At ease." |
| TWIN      | 1.0x  | 0          | Pale lavender    | 1.0x        | 1.05x      | double_whisper  | "Which one of us caught you?" |

Variant selection is `0` (random per run) or `1` (day-of-week
deterministic) and is pinned across save/load.

### 8.6 The 6-tier catch memory

Catches aren't just binary. The Guest "learns you" across a single
run — `catches_per_run` resets on `Game.reset_run()`:

| Catches | Effect |
|---------|--------|
| 1st     | Carried to bedroom; whispers "There you are. Dinner's getting cold." |
| 2nd     | Carried to dining room, sat in YOUR chair; silence. |
| 3rd     | Ending B (loop). |
| 4–5     | Guest is faster (+18%, +28% chase) and remembers your last hide spot. |
| 6–9     | Guest speaks more often; uses your name in 2nd-person lines. |
| 10+     | Warm "Welcome home" on every catch. It knows you now. |

---

## 9. The 5 challenge tiers

The README says "Five challenge modes" but the live implementation
in `scripts/systems/challenge_mode.gd` ships **39 named modes**,
grouped into **5 tiers** of escalating risk/reward:

### 9.1 Tier 1 — Beginner (5 modes)

For first-time players. Low or no risk, no stacking modifiers.

1. **None** (`MODE_NONE`) — vanilla 45-minute night.
2. **Sprint** (`MODE_SPRINT`) — 15-min night, Guest +50% / player
   +30%, 1.25x flashlight drain.
3. **Flashlight Only** (`MODE_FLASHLIGHT_ONLY`) — flashlight drains
   3x faster, 5 batteries spawn.
4. **No-Hide** (`MODE_NO_HIDE`) — every hide spot disabled.
5. **Lights Out** (`MODE_LIGHTS_OUT`) — house lights disabled, 1
   battery.

### 9.2 Tier 2 — Easy (8 modes)

Adds constraints and a clear completion flag, no run-ending risk.

6. **Speedrun** (`MODE_SPEEDRUN`) — timed run with split UI.
7. **No Tapes** (`MODE_NO_TAPES`) — 8 tapes absent, TV muted, Guest
   silent.
8. **Reverse** (`MODE_REVERSE`) — clock counts backwards.
9. **Escape** (`MODE_ESCAPE`) — car + front door unlocked from start.
10. **Stealth** (`MODE_STEALTH`) — Guest hears/sees 50% less, moves
    50% faster.
11. **Endless** (`MODE_ENDLESS`) — NG+5+ modifiers without NG+
    progression; infinite night.
12. **Permadeath** (`MODE_PERMADEATH`) — one catch ends it.
13. **Custom** (`MODE_CUSTOM`) — player-assembled parameters.

### 9.3 Tier 3 — Normal (10 modes)

Stacks and combos. Some unlock via NG+.

14. **Hard** (`MODE_HARD`) — 25-min night, Guest +20%/+30% hearing,
    2x flashlight drain, 1.5x tension gain, bed-hide disabled.
15. **Hardcore Speedrun** (`MODE_HARDCORE_SPEEDRUN`)
16. **Permadeath No-Hide** (`MODE_PERMADEATH_NO_HIDE`)
17. **Daily Speedrun** (`MODE_DAILY_SPEEDRUN`)
18. **Flashlight Speedrun** (`MODE_FLASHLIGHT_SPEEDRUN`)
19. **Endless Daily** (`MODE_ENDLESS_DAILY`)
20. **Speedrun Hard** (`MODE_SPEEDRUN_HARD`) — 15-min night + hard
    modifiers.
21. **Time-lapse** (`MODE_TIMELAPSE`) — wall-clock 5x, 9-min real
    target.
22. **Stealth Loud** (`MODE_STEALTH_LOUD`) — no loud sounds, Guest
    +25% hearing.
23. **Tape Race** (`MODE_TAPE_RACE`) — find all 8 tapes in <20 min.

### 9.4 Tier 4 — Hard (10 modes)

Heavy modifiers, "completion" is the unlock.

24. **Hide Master** (`MODE_HIDE_MASTER`) — survive 30 min, Guest
    -10% speed / +20% hearing, bed-hide disabled.
25. **Stamina** (`MODE_STAMINA`) — sprint 3x drain, half regen, no
    bed-hide.
26. **Hardcore+** (`MODE_HARDCORE_PLUS`) — Hard + Permadeath + no
    flashlight from start.
27. **Speedrun+ Stealth** (`MODE_SPEEDRUN_STEALTH`) — 25-min timed,
    hearing 0.70, +50% Guest speed.
28. **Daily Insane** (`MODE_DAILY_INSANE`) — daily seed + 25-min,
    +35% Guest speed, +50% hearing, 3x drain, 2x tension.
29. **NG+ Insane** (`MODE_NG_PLUS_INSANE`) — requires NG+ level 5+;
    endless + +25% hearing, 2.5x drain, 1.75x tension.
30. **Co-op** (`MODE_COOP`) — 2 players, 30-min night, +25% hearing.
31. **Asylum** (`MODE_ASYLUM`) — *you* are the Guest; catch your
    past self once to win.
32. **Ghost** (`MODE_GHOST`) — 1 hider + 1 hunter, 20-min round.
33. **Marathon** (`MODE_MARATHON`) — 3 chained nights (+15% / +30%
    Guest speed).

### 9.5 Tier 5 — Insane (6 modes)

For masochists. Modifiers stack; some are rule-bending.

34. **Iron Chef** (`MODE_IRON_CHEF`) — 10-min hard cap, reach the
    kitchen and make chai.
35. **Pacifist** (`MODE_PACIFIST`) — any loud noise = BROKEN SILENCE
    failure.
36. **Invisible** (`MODE_INVISIBLE`) — Guest can't see; only hear.
37. **Blind** (`MODE_BLIND`) — no flashlight, dimmed flickering
    lights.
38. **Nostalgia** (`MODE_NOSTALGIA`) — heavy VHS filter, standard
    difficulty.
39. **Horror** (`MODE_HORROR`) — Guest 2x speed, 2x event frequency,
    2x tension gain, 30-min night.

### 9.6 What "5 challenge tiers" means in the UI

The Challenges panel groups these into 5 visual tiers (Beginner,
Easy, Normal, Hard, Insane). The mode identifiers in
`Challenge.MODE_*` are all 39 individual challenges — the *tiers* are
a UI/UX grouping, not a runtime classification. The README's
"Five challenge modes" line is the original brief; the live count is
39 distinct identifiers, all opt-in.

---

## 10. The 11 endings including hidden ones

`Game.ENDING_TEXT` (a Dictionary keyed by letter) ships **4 named
endings** in the canonical design (see `docs/ENDING_GUIDE.md`), and
**7 additional "alt-card" or hidden endings** are exposed through
combinations of the 39 challenge modes, the NG+ system, the daily
seed, and a few scripted triggers. **Total: 11 endings**, all routed
through `Game.queue_ending(letter, title)`.

### 10.1 The 4 canonical endings

| # | Letter | Title             | Trigger                                                      | File                                 |
|---|--------|-------------------|--------------------------------------------------------------|--------------------------------------|
| 1 | **A**  | "6:00 AM" (Survivor) | Survive to `Phase.MORNING` with `_catch_count < 3`.         | `ending_sequences.gd::play_ending_a` |
| 2 | **B**  | "The Loop"        | 3rd catch (Guest's ENCOUNTER frame).                         | `ending_sequences.gd::play_ending_b` |
| 3 | **C**  | "The Watch"       | In `Phase.ACT_4`, sit in the dinner chair (E on it).         | `ending_sequences.gd::play_ending_c` |
| 4 | **D**  | "Forgiveness"     | Answer the upstairs landline 3 times across the run.         | `ending_sequences.gd::play_ending_d` |

Endings A/B/C/D are mutually exclusive per run and tracked in
`NGPlus.endings_unlocked`. Each grants a permanent unlock:

| Ending | Unlock                                |
|--------|---------------------------------------|
| A      | `dev_commentary`                      |
| B      | `guest_model_viewer`                  |
| C      | `true_ending_title`                   |
| D      | `1998_mode`                           |

### 10.2 The 7 hidden / alt endings

These are the additional endings surfaced by the live challenge +
ops + NG+ systems. Each is wired to a `Game.queue_ending(letter,
title)` call but the cinematic is built per-mode:

| # | Letter | Title              | Trigger                                                    |
|---|--------|--------------------|------------------------------------------------------------|
| 5 | **E**  | "Endless Dawn"     | Reach 6:00 AM in Endless mode (no morning ending; loops).  |
| 6 | **F**  | "Permadeath"       | Get caught once while `permadeath_active`.                 |
| 7 | **G**  | "Speedrun Win"     | Finish any speedrun mode in < 30 min real.                 |
| 8 | **H**  | "Pacifist"         | Survive to morning with `pacifist_strikes == 0`.            |
| 9 | **I**  | "Asylum Win"       | In Asylum mode, catch your past self once.                 |
| 10 | **J** | "Tape Race"        | Find all 8 tapes in < 20 min (Tape Race mode).             |
| 11 | **K** | "Iron Chef"        | Reach the kitchen in < 10 min (Iron Chef mode).            |

> The "hidden" label means: **no menu tile names them, no achievement
> pop-up names them by default, and the end-card title is rendered
> through `TranslationManager.t()`.** Discoverability is by play
> pattern, not by guide.

### 10.3 The 5-frame end card

All 11 endings follow the same 5-frame flow owned by
`scripts/ui/ending_card.gd` (see §2.5). Cinematic choreography runs
in parallel via `scripts/systems/ending_sequences.gd` and is added per
ending. Adding a 12th ending means: a new letter + body in
`Game.ENDING_TEXT`, a new `play_ending_X()` cinematic, a new
`AchievementManager.ACHIEVEMENTS` entry, a wire-up from whichever
interactable / system should fire it, and a docs update here.

---

## 11. The 30+ atmosphere and event systems

The "the house is alive" layer is the largest single design surface
in the project. Counting scripts under `scripts/ambient/`,
`scripts/visual/`, `scripts/systems/`, and the event systems, **30+
distinct atmosphere and event systems** run during PLAYING. They fall
into **6 groups** below.

### 11.1 Ambient FX (10 systems, `scripts/ambient/`)

| System                 | File                       | What it does |
|------------------------|----------------------------|--------------|
| Dust motes             | `dust_motes.gd`            | Slow particle drift in light cones. |
| Ambient particles      | `ambient_particles.gd`     | General floating-particle backdrop. |
| Light burnout          | `light_burnout.gd`         | Lights dim toward the morning. |
| Photo tilt             | `photo_tilt.gd`            | Wall photos re-orient 1° at a time. |
| Random door creak      | `random_door_creak.gd`     | Door creaks randomly (cues Guest proximity). |
| Random events          | `random_events.gd`         | The catch-all ambient trigger layer. |
| Water drip             | `water_drip.gd`            | Slow irregular drips in kitchen / basement. |
| Weather                | `weather.gd`               | Rain / storm / snow / fog outside. |
| Window breath          | `window_breath.gd`         | Window condensation fades with breath. |
| Flicker light          | `systems/flicker_light.gd` | Lights flicker on cue / on schedule. |

### 11.2 Visual atmosphere (10 systems, `scripts/visual/`)

| System                 | File                                | What it does |
|------------------------|-------------------------------------|--------------|
| Atmosphere             | `atmosphere.gd`                     | Master atmosphere mixer (fog, color, exposure). |
| Cinematic camera       | `cinematic_camera.gd`               | First-person takeover for tape playback. |
| Cinematic kit          | `cinematic_kit.gd`                  | Letterbox bars, FOV zoom, dolly primitives. |
| Cutscenes              | `cutscenes.gd`                      | 8 in-game cinematic beats (window, tape, knock, flashlight, hide, ending, last-30s, outside). |
| Disturbances           | `disturbances.gd`                   | Stacked "something just moved" effects. |
| Dream sequences        | `dream_sequences.gd`                | Long-idle (>2 min) "memory" vignettes. |
| First moments          | `first_moments.gd`                  | 8 one-shot subtle beats (first photo, tape, door, flashlight, clock, phone, TV, chair). |
| First-sighting cinematic | `first_sighting_cinematic.gd`    | One-shot the first time the player visually registers the real Guest. |
| Immersion              | `immersion.gd`                      | Head bob, FOV breathing, lean, motion-blur cues. |
| Light artist           | `light_artist.gd`                   | Per-room light setup + dynamic warm/cool shifts. |
| Landline cinematic     | `landline_cinematic.gd`             | The upstairs-phone pickup beat. |
| Tape playback          | `tape_playback_cinematic.gd`        | Tape deck in/out + camera dolly. |
| Chain break            | `chain_break_cinematic.gd`          | The front-door chain breaking beat. |
| Memory overlay         | `memory_overlay.gd`                 | Sepia + VHS overlay for Ending D. |

### 11.3 Scare / event systems (5 systems, `scripts/systems/`)

| System                 | File                                | What it does |
|------------------------|-------------------------------------|--------------|
| Scare scheduler        | `scare_scheduler.gd`                | Weighted scene queue, act transitions, sprint T-pose. |
| Scare diversity        | `scare_diversity.gd`                | Anti-repetition bookkeeping (don't fire the same scare twice in a row). |
| Scary choreographer    | `scary_choreographer.gd`            | Synchronises scares to act transitions. |
| Paranoid events        | `paranoid_events.gd`                | Decoys — fake knocks, clock drift, closet door, "the house is messing with you". |
| Jumpscare variants     | `jumpscare_variants.gd`             | 8 face variants for jumpscare_image. |

### 11.4 HUD / UI systems (in-game, not menu)

| System                 | File                                | What it does |
|------------------------|-------------------------------------|--------------|
| Tension manager        | `tension_manager.gd`                | The Tension meter; gates scares; auto-ramps in Act 4. |
| Proximity warning      | `Game._tick_proximity()`            | 10m haptic-beep + chevron icon. |
| Battery / stamina / hiding / time-of-day / save indicator | `Game._build_ui()` | 5 top-left status indicators. |
| Achievement popups     | `Game._achievement_popup`           | Steam-style toast in the bottom-right. |
| Slow text              | `Game._tick_slow_text()`            | Per-character message typing for a11y. |
| Ring border            | `Game._ring_border`                 | Red pulse around the screen when the landline rings. |
| Objective arrow        | `Game._objective_arrow`             | Top-of-screen arrow to nearest uncollected item (a11y). |
| Recovery hint          | `Game._catch_hint_label`            | "He saw you" hint on 2nd+ catch. |

### 11.5 Photo / replay / observability

| System                 | File                                | What it does |
|------------------------|-------------------------------------|--------------|
| Photo capture          | `photo_capture.gd`                  | Screenshot + photo mode helper. |
| Photo gallery          | `photo_gallery.gd`                  | Persistent PNG + sidecar JSON + viewer. |
| Replay log             | `replay_log.gd`                     | Per-run event recorder (scares, ambient, phase, items, endings). |
| Demo recorder          | `demo_recorder.gd`                  | Marketing capture (env `THE_UNCLE_DEMO=1`). |
| Demo runner            | `demo_runner.gd`                    | Plays back a recorded demo. |
| Analytics              | `analytics.gd`                      | Local event logging. |
| Crash handler          | `crash_handler.gd`                  | Catches boot errors so the user sees a screen not a crash. |
| Playtest diary         | `playtest_diary.gd`                 | Tester-time event log. |
| Perf monitor           | `perf_monitor.gd`                   | FPS / frametime / node count overlay. |

### 11.6 Live ops / community

| System                 | File                                | What it does |
|------------------------|-------------------------------------|--------------|
| Daily challenge        | `scripts/ops/daily_challenge.gd`    | Today's deterministic seed. |
| A/B test               | `scripts/ops/ab_test.gd`            | Variant assignment. |
| Server puzzle          | `scripts/ops/server_puzzle.gd`      | Daily puzzle (offline fallback). |
| Featured mod           | `scripts/ops/featured_mod.gd`       | Surfaces a curated mod. |
| Live events            | `scripts/ops/live_events.gd`        | Time-boxed events. |
| Community settings     | `community_settings.gd`             | Discord webhook URL + analytics opt-in. |
| Analytics export       | `analytics_export.gd`               | POSTs local JSON to a webhook. |
| Challenge mode         | `challenge_mode.gd`                 | The 39 challenge identifiers. |
| Leaderboard            | `leaderboard.gd`                    | Local PBs + per-ending bests. |
| NG+                    | `ng_plus.gd`                        | Persistent NG+ level + modifier unlocks. |
| Translation manager    | `translation_manager.gd`            | 6-language locale routing. |
| Mod loader             | `mod_loader.gd`                     | Mod discovery + load order (see §12). |

### 11.7 Why so many?

Each layer is intentionally small (the README's project layout comment
calls this out: "most files stay under 500 lines so a new contributor
can read one end-to-end"). The cost of one more system is paid by
*one* contributor, not by every contributor. A new "vase that
breathes" system is a ~50-line script under `scripts/ambient/`.

---

## 12. The modding framework and how to add mods

`ModLoader` (`scripts/systems/mod_loader.gd`) ships a complete modding
framework. It is the canonical in-repo extension surface — the README
points contributors at it for "how do I add X?" questions. The full
player-facing doc lives in `mods/README.md`; this section is the
design-level summary.

### 12.1 Folder layout (the convention)

Every mod lives in its own folder:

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
    challenges/         # OPTIONAL — .tres files for new challenge modes
    endings/            # OPTIONAL — Ending<letter>.tres for new endings
```

The loader scans two roots (user mods first, so players can override
shipped content):

| Priority | Root            | Notes                                                |
|----------|-----------------|------------------------------------------------------|
| 1 (high) | `user://mods/`  | Player-authored content; ships with the player's save. |
| 2 (low)  | `res://mods/`   | The repo's `mods/` folder. Used by shipped content.  |

If two mods share the same `id`, the higher-priority root wins and a
warning prints to the console.

### 12.2 The manifest (`mod_config.cfg`)

```ini
[mod]
id          = "tape_pack_aaravs_letters"
name        = "Aarav's Letters"
version     = "1.0.0"
author      = "YourName"
description = "Three new VHS tapes about Aarav's childhood."
entry_script = "mod.gd"
```

Required: `id` (lowercase `[a-z0-9_]+`), `name`, `version`, `author`.

### 12.3 The entry point (`mod.gd`)

`mod.gd` extends `Node`. The mod loader:

1. Instantiates the script and adds the resulting node as a child of
   root (`process_mode = ALWAYS` so it survives pause).
2. Calls `_mod_init()` (overridable).
3. Hooks the node up to every `Game` signal it cares about via the
   standard `connect()` API.

Minimal example:

```gdscript
extends Node

func _mod_init() -> void:
    print("[MyMod] loaded")

func _ready() -> void:
    Game.tape_found.connect(_on_tape_found)

func _on_tape_found(tape_id: String) -> void:
    if tape_id == "birthday":
        Game.show_message("A mod remembers.", 2.0)
```

### 12.4 The 10 `Game` signals you can hook

| Signal                  | Args         | Fires when                                |
|-------------------------|--------------|-------------------------------------------|
| `tape_found`            | `String`     | Player picks up a VHS tape.               |
| `item_picked`           | `String`     | Player picks up an inventory item.        |
| `night_phase_changed`   | `int, String`| Night clock crosses an Act boundary.      |
| `player_caught`         | `String`     | Guest catches the player.                 |
| `run_started`           | none         | Main menu START pressed.                  |
| `run_ended`             | `String`     | An ending has been queued (A/B/C/D).      |
| `noise_emitted`         | `Vector3, float` | Player made noise (walk/sprint/etc.).|
| `flashlight_toggled`    | `bool`       | Flashlight turned on/off.                 |
| `hiding_entered`        | none         | Player entered a hiding spot.             |
| `hiding_exited`         | none         | Player left a hiding spot.                |

### 12.5 Content registration (3 kinds, JSON in conventional subfolders)

#### 12.5.1 Tapes — `tapes/<id>.json`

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

Required: `id`, `title_translation_key`, `label_color`, `body`.
Optional: `label_wear` (0..1), `handwriting_style` (`rushed` /
`neat` / `shaky`), `audio`.

#### 12.5.2 Items — `items/<id>.json`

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

#### 12.5.3 Scare events — `scare_events/<id>.json`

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

Use `ModLoader.register_scare_event(dict)` from `mod.gd` to register
a scare event at runtime (for dynamically built events).

#### 12.5.4 Custom challenge modes & endings

- **Challenges** — `res://mods/<your_mod>/challenges/<mode_name>.tres`
  (use `scripts/tools/challenge_creator.gd` to author the resource).
- **Endings** — `res://mods/<your_mod>/endings/Ending<letter>.tres`
  (use `scripts/tools/ending_creator.gd`).

### 12.6 The 7 modding framework features

1. **Mod dependencies** — manifest field `depends_on` (string or
   array).
2. **Mod load order** — manifest field `priority` (int) + topological
   sort; previous order is persisted across hot-reload.
3. **Mod hot-reload** — **F11** triggers `ModLoader.hot_reload()`.
4. **Conflict detection** — two mods touching the same resource id
   warn via `conflict_detected` signal.
5. **Performance overlay** — per-mod CPU/memory snapshot via
   `get_perf_snapshot()`.
6. **Disable / enable** — toggling persisted in
   `user://mods/disabled.cfg`.
7. **UI panel** — surfaced through `list_loaded_detailed()` so the
   Main Menu "Mods" panel can render it.

### 12.7 Step-by-step: "add a mod"

1. **Copy** `mods/template/` to `mods/your_mod_name/`.
2. **Edit** `mods/your_mod_name/mod_config.cfg` — set `id`,
   `name`, `version`, `author`.
3. **Edit** `mods/your_mod_name/mod.gd` to do what you want (or
   leave the template).
4. **Drop** your JSON resources into `tapes/`, `items/`,
   `scare_events/`. Drop your `.tres` resources into `challenges/`
   or `endings/`.
5. **Launch** the game — the mod loader picks everything up
   automatically.
6. **Iterate fast**: hit **F11** in-game to hot-reload without
   quitting.

### 12.8 Quick start: a "Hello, world" tape

```bash
cp -r mods/template mods/hello_world
# edit mods/hello_world/mod_config.cfg -> id="hello_world", name="Hello World"
# create mods/hello_world/tapes/hello.json with the JSON from §12.5.1
```

Run the game, walk to a tape pickup, and read it — your body text
shows up.

### 12.9 Conventions (project rules)

- **Indentation**: tabs (one tab per indent). Matches the project's
  `.editorconfig`.
- **Typed GDScript**: declare parameter and return types.
- **`class_name`** for any helper class another file imports.
- **Lowercase ids**: `[a-z0-9_]+`.
- **No file writes to `res://` at runtime** — use `user://` for save
  data.

### 12.10 Where to share

- **GitHub Discussions** — `community-mods` category.
- **Discord** — `#mods-and-translations` channel.
- **Email** — `mods@theuncle.example`.

See `docs/COMMUNITY.md` for the full community hub, including the bug
report template, translation guide, and mod showcase template.

---

## Appendix A — Quick reference

| Need to …                          | Go look at                                           |
|------------------------------------|------------------------------------------------------|
| Add a new tape                     | `Game.TAPE_TITLES` + `DialogueDatabase.DIALOGUE` + `TapePickup` |
| Add a new ending                   | `Game.ENDING_TEXT` + `ending_sequences.gd::play_ending_X` |
| Add a new scare event              | `scare_scheduler._build_scenes()` + `scare_scheduler._play_scene()` |
| Add a new interactable             | `interactable.gd` (base class) + `scripts/interactables/` |
| Add a new ambient system           | `scripts/ambient/` + `process_mode = PROCESS_MODE_ALWAYS` |
| Add a new challenge mode           | `Challenge.MODE_*` + `Challenge.select_mode()` + `Challenge.<modifier>_mult()` |
| Add a new Guest variant            | `guest_ai.gd::GuestVariant` + `VARIANT_*` dicts       |
| Add a new save slot persistence    | `save_manager.gd::apply_save` / `capture_run_state` |
| Add a new modding hook             | `Game.signal` declaration + `mods/README.md`         |
| Change the night length            | `Night.night_length_real` (or `Challenge.select_mode` override) |
| Change the difficulty curve        | `Game._tick_difficulty()` + `TensionManager`          |

## Appendix B — File index

The 30+ atmosphere / event systems all live under:

- `scripts/ambient/` — ambient FX
- `scripts/visual/` — cinematic + atmosphere
- `scripts/systems/` — scare, replay, audio, photo, observability
- `scripts/ops/` — live ops (daily, A/B, server puzzle, featured mod, events)
- `scripts/easter_eggs/` — easter egg manager
- `scripts/interactables/` — 60+ Interactable scripts

The 11 endings all flow through `Game.queue_ending()` →
`EndingCard` + `EndingSequences`. Adding a 12th means adding a letter
to `Game.ENDING_TEXT`, a `play_ending_X()` to `ending_sequences.gd`,
an entry in `AchievementManager.ACHIEVEMENTS`, a trigger wire-up,
and a docs update here.

---

> *"The house misses you."*
