# Ending Guide — every ending, trigger, and what the player sees

This document lists every ending in **THE UNCLE**, the exact trigger
conditions, the script files that drive it, and the literal text the
player reads on the end card. Spoiler-free hints appear at the end of
each section for a guide that doesn't want to ruin the story.

The endings are mutually exclusive — reaching one resets the others for
that run. They are tracked persistently in `NGPlus.endings_unlocked` so
the menu can show "trophy" indicators across runs.

---

## Ending A — "6:00 AM" (The Survivor)

**Trigger**
- Reach `Night.phase == Phase.MORNING` (survive to 6:00 AM).
- `_catch_count < 3` — fewer than 3 catches (the 3rd catch ends the run
  with Ending B).

**Where it fires**
- `scripts/systems/game_manager.gd::_on_phase_changed` — when phase is
  `MORNING`, the autoload opens the story note and calls
  `Game.queue_ending("A", "ui_ending_a_card_title")`.
- `scripts/systems/ending_sequences.gd::play_ending_a` — cinematic dawn:
  fade-in, ambient light shift, humming stops, procedural chord, steam
  burst, the opposite chair pulls out 30° over 3s.

**Files involved**
- `scripts/systems/game_manager.gd`
- `scripts/systems/ending_sequences.gd`
- `scripts/ui/ending_card.gd`
- `scripts/systems/audio_manager.gd` (`stop_humming`)

**End-card text (body)**
```
Sunlight.

Birds, somewhere. The kind of ordinary sound that feels illegal after a night like this.

The Guest is gone. Even it obeys the morning.

In the dining room, Ravi is asleep in his chair — peaceful, smiling faintly. You shake him. He doesn't wake.

The dinner table: two plates. Steam still rising.

Over one plate, a chair pulls out — slowly, by itself — as if someone just sat down.

You didn't.

The house is still yours.
```

**Achievement unlocked**: `survivor` (always), `first_night`, `speedrunner`
(if you reached morning in <30 min real), `pacifist` (if zero catches),
`no_notes` (if zero notes read), `completionist` (all 8 tapes + 4 photos
+ 8 notes).

**Spoiler-free hint**
> *Stay alive long enough. The morning always comes — but it's not
> always friendly.*

---

## Ending B — "The Loop" (3rd catch)

**Trigger**
- `Game._catch_count >= 3`. The third catch ends the run with Ending B
  regardless of remaining time.
- Driven by `Game.player_caught()` when the Guest AI catches the player.

**Where it fires**
- `scripts/systems/game_manager.gd::player_caught` — third-catch tween
  opens the note and calls `queue_ending("B", "ui_ending_b_card_title")`.
- `scripts/systems/ending_sequences.gd::play_ending_b` — black flash,
  Guest "leans in" 25° over 2s, whispered line, 2s black hold.

**Files involved**
- `scripts/systems/game_manager.gd`
- `scripts/systems/ending_sequences.gd`
- `scripts/ui/ending_card.gd`
- `scripts/enemy/guest_ai.gd` (the catch itself)

**End-card text (body)**
```
It carries you up the stairs, gently, like something breakable.

You don't fight it. You're too tired to fight it.

Your room. Exactly as you left it at ten years old. The sheets are turned down. The nightlight is on.

You don't remember closing your eyes.

You wake at 2:13 AM on the couch, downstairs. The front door chain is intact.

The clock on the wall says it is always going to say 2:13.

Dinner's getting cold. (Again.)
```

**Achievement unlocked**: `loop` (always), `first_night`, `pacifist`
fails (you got caught), `speedrunner` fails.

**Spoiler-free hint**
> *The third time, it doesn't let go. Sometimes the safest choice is to
> never let it touch you at all.*

---

## Ending C — "The Watch" (Sit in the chair)

**Trigger**
- `Night.phase == Phase.ACT_4` (last act, last 15% of the night).
- The player walks to the dinner chair and presses E to sit down.
- `scripts/interactables/dinner_chair.gd::_ready` only enables its
  prompt in Act 4 — by then the car, the front door, and the mobile
  phone have all failed as escape attempts.

**Where it fires**
- `scripts/interactables/dinner_chair.gd::interact` — sets `_sat` and
  calls `Game.queue_ending("C", "ui_ending_c_card_title")`.
- `scripts/systems/ending_sequences.gd::play_ending_c` — camera tilt
  down 10° and back, procedural phone ring (3 cycles), typewriter effect
  with char-by-char clicks typing "Just come home." after 2 seconds.

**Files involved**
- `scripts/interactables/dinner_chair.gd`
- `scripts/systems/game_manager.gd`
- `scripts/systems/ending_sequences.gd`
- `scripts/ui/ending_card.gd`
- `scripts/systems/audio_manager.gd` (`play_stinger`, `play_sfx`)

**End-card text (body)**
```
Years later.

Your phone screen glows on the nightstand. A number you don't recognize, area code hometown.

You type the message. Slowly. Carefully. In handwriting nobody will ever read:

> Just come home.

The phone buzzes once. VOICEMAIL.

You don't listen to it.

You already know what it says.

The house misses you.
```

**Achievement unlocked**: `true_ending` (always), `first_night`,
`speedrunner`, `no_notes` (if zero notes read), `completionist`.

**Spoiler-free hint**
> *By the end of the night, every escape has failed. The only thing
> left is to take your seat at the table.*

---

## Ending D — "Forgiveness" (Answer the landline 3 times)

**Trigger**
- Answer the upstairs landline 3 times across the entire run.
- `scripts/interactables/landline.gd` increments `rings_answered` on each
  successful answer.
- On the 3rd answer, it sets `_landline_done = true` and
  `Game.queue_ending("D", "ui_ending_d_card_title")`.

**Where it fires**
- `scripts/interactables/landline.gd::interact` — 3rd answer triggers
  the ending.
- `scripts/systems/ending_sequences.gd::play_ending_d` — pauses all
  flickering lights, shifts the sky and ambient to bright warm sepia,
  force-sets the clock to 11:00 AM, sepia memory overlay, voice line
  "There you are. Dinner's getting cold."
- Side effect: the front door is now openable directly (no chain, no
  keypad).

**Files involved**
- `scripts/interactables/landline.gd`
- `scripts/systems/game_manager.gd`
- `scripts/systems/ending_sequences.gd`
- `scripts/ui/ending_card.gd`
- `scripts/systems/audio_manager.gd` (`play_voice` if defined)
- `scripts/interactables/front_door.gd` (chain/keypad auto-clear)

**End-card text (body)**
```
The handle turns. It was never locked.

Morning light — real light, the only light — spills in from the porch.

Outside, the neighborhood is wrong in the kindest way: it is 1998, and it is sunny. The mailboxes are red. The trees are young.

Ravi stands on the porch, young, wiping his hands on a dish towel. He waves, like you were only ever late for dinner.

"There you are," he says. "Dinner's getting cold."

You can walk to him.

The door doesn't close behind you.
```

**Achievement unlocked**: `forgiven` (always), `lone_wolf` (the
landline requirement), `first_night`, `speedrunner`, `pacifist`,
`completionist`.

**Spoiler-free hint**
> *Pick up the phone. The call comes from inside the house.*

---

## How the end card actually plays

All four endings follow the same 5-frame flow owned by
`scripts/ui/ending_card.gd`:

1. **Frame 1** — black, white text "ENDING X — TITLE" (1.5s).
2. **Frame 2** — black, the long-form body text from
   `Game.ENDING_TEXT[letter]["body"]` (4s).
3. **Frame 3** — black, "PLAY AGAIN?" prompt fades in with the input
   hint. Holds until input.
4. **Frame 4a** — on E: fade out, run `Game.reset_run()` +
   `Night.reset_night()`, change scene back to `house.tscn`.
5. **Frame 4b** — on ESC: fade out, reset, change scene to
   `main_menu.tscn`.

Cinematic choreography (light shifts, sounds, chair movement, etc.) is
driven by `scripts/systems/ending_sequences.gd` and runs in parallel
with the card's frame timing — both are children of `Game`, so they
inherit `PROCESS_MODE_ALWAYS` and keep ticking through pauses.

---

## Persistence

- `Game.queue_ending(letter, title)` calls
  `NGPlus.on_run_end(letter)` which:
  - appends `letter` to `endings_unlocked` if not already present,
  - grants the content-unlock tied to that letter (see
    `_grant_unlock_for_ending` in `ng_plus.gd`):
    - `A` → `dev_commentary`
    - `B` → `guest_model_viewer`
    - `C` → `true_ending_title`
    - `D` → `1998_mode`
- `AchievementManager` unlocks `survivor` / `loop` / `true_ending` /
  `forgiven` based on the ending letter.
- `Leaderboard.record_pb_for_ending(letter, seconds)` saves a personal
  best finishing time per ending to `user://pb_<letter>.tres`.

---

## Adding a new ending

If you ever need a fifth ending:

1. Add a new letter + body to `Game.ENDING_TEXT` in `game_manager.gd`.
2. Add a `play_ending_e()` method to `ending_sequences.gd` for the
   cinematic.
3. Add a new `AchievementManager.ACHIEVEMENTS["ending_e"]` entry.
4. Wire the trigger from whichever interactable / system should fire it
   (typically `Game.queue_ending("E", ...)`).
5. Update `docs/ENDING_GUIDE.md` (this file).

Endings are routed by letter only — there is no registry beyond
`ENDING_TEXT`.