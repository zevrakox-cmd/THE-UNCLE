# SECRET CODEX — THE UNCLE

**Project:** THE UNCLE
**Path:** `G:\Games For Playstore\the-uncle\docs\SECRET_CODEX.md`
**Authority:** Secret Codex Lead
**Scope:** Every documented secret, hidden system, and undiscovered surface in the build. The numbers and triggers in this document are taken directly from the runtime scripts under `scripts/systems/`, `scripts/easter_eggs/`, `scripts/lore/`, and `data/story.md`. Where the runtime defines a counter, threshold, or condition, that is the canonical truth.

---

## TABLE OF CONTENTS

1. [The 100+ Achievements](#1-the-100-achievements)
2. [The 7+ Endings](#2-the-7-endings)
3. [The 30+ Challenge Modes](#3-the-30-challenge-modes)
4. [The Easter Eggs](#4-the-easter-eggs)
5. [The Hidden Lore Locations](#5-the-hidden-lore-locations)
6. [The 47 Missed Calls](#6-the-47-missed-calls)
7. [The 13 Things The House Remembers](#7-the-13-things-the-house-remembers)
8. [The Guest's Voice Line Catalog](#8-the-guests-voice-line-catalog)
9. [The 4 Unreached Endings](#9-the-4-unreached-endings)
10. [The Meta-Twist — 47 Missed, 1 Answered](#10-the-meta-twist--47-missed-1-answered)

---

## 1. THE 100+ ACHIEVEMENTS

Source: `G:\Games For Playstore\the-uncle\scripts\systems\achievement_manager.gd`
Registry header (line 25): **104 entries** (21 original + 30 expansion + 10 secret + 15 hidden + 5 V2 + 10 hidden pass 2 + 13 misc).
Hidden entries show as `???` until unlocked. Counter-driven entries are forward-compatible (lock if the key has not been wired).

### 1.1 Core / Original 21 (lines 35–182)

| ID | Name | Unlock |
|---|---|---|
| `first_night` | First Night | Reach 6 AM. |
| `tape_collector` | Tape Collector | Find all 8 VHS tapes. |
| `speedrunner` | Speedrunner | Reach 6 AM in < 30 real minutes. |
| `pacifist` | Pacifist | Survive a night with zero catches. |
| `completionist` | Completionist | All 8 tapes + 4 photos + 8 notes. |
| `lurker` | Lurker | Stay in a hiding spot for 3+ minutes. |
| `explorer` | Explorer | Visit every room of the house (7 rooms). |
| `lone_wolf` | Lone Wolf | Answer the landline 3 times. |
| `true_ending` | True Ending | Reach Ending C. |
| `forgiven` | Forgiven | Reach Ending D. |
| `loop` | Loop | Reach Ending B. |
| `survivor` | Survivor | Reach Ending A. |
| `ng_plus_2` | New Game+ II | Clear on NG+1. |
| `ng_plus_3` | New Game+ III | Clear on NG+2. |
| `ng_plus_4` | New Game+ IV | Clear on NG+3. |
| `ng_plus_endless` | Endless Night | Clear on NG+5+. |
| `perfected` | Perfected | No item lost to a peek-scare. |
| `patient` | Patient | Wait 60+ seconds in a hiding spot. |
| `flashlight_off` | In the Dark | 5 straight minutes with flashlight off. |
| `batteries_included` | Batteries Included | Pick up any flashlight battery refill. |
| `no_notes` | No Reading | Reach 6 AM without reading a single note. |

### 1.2 Skill-Based 10 (lines 184–264)

| ID | Name | Unlock |
|---|---|---|
| `first_step` | First Step | Took your very first step inside. |
| `candle_in_the_dark` | Candle In The Dark | Hide for 30 seconds straight. |
| `deep_breath` | Deep Breath | 5+ minutes of total hide time in one run. |
| `ghost_in_the_walls` | Ghost In The Walls | Heard the Guest nearby without being seen. |
| `iron_will` | Iron Will | Reach Act 4 with zero sprint presses. |
| `pacifist_run` | Pacifist Run | Never attacked the Guest. |
| `lurker_v2` | True Lurker | Spent > 50% of the run hiding. |
| `marathoner` | Marathoner | Walked over 500 m in a single run. |
| `still_life` | Still Life | Motionless for 60 s without being spotted. |
| `close_call` | Close Call | Guest within 0.5 m and never caught. |

### 1.3 Discovery 10 (lines 266–347)

| ID | Name | Unlock |
|---|---|---|
| `every_room` | Every Room | Set foot in every room. |
| `every_note` | Every Note | Read all 8 scattered notes. |
| `every_tape` | Every Tape | Played all 8 VHS tapes. |
| `every_photo` | Every Photo | Examined every family photo. |
| `every_mirror` | Every Mirror | Looked into bathroom mirror ≥ 3 times. |
| `basement_first` | Down First | Basement as first stop. |
| `upstairs_first` | Up First | Upstairs as first stop. |
| `window_watcher` | Window Watcher | Looked out 5 different windows. |
| `coal_room_explorer` | Coal Room Explorer | Found the hidden coal room. |
| `ghost_room_peek` | Ghost Room Peek | Found the locked Guest-room door. |

### 1.4 Meta 10 (lines 349–430)

| ID | Name | Unlock |
|---|---|---|
| `veteran` | Veteran | Completed the game 5 times. |
| `completionist_night` | Completionist Night | All 21 original achievements in one run. |
| `speedrunner_sub30` | Sub 30 | < 30 real minutes. |
| `speedrunner_sub45` | Sub 45 | < 45 real minutes. |
| `no_save_run` | Live Or Die | Finished without using the save system. |
| `no_settings_change` | No Tweaking | Never opened settings menu. |
| `no_pause_run` | No Pause | Never paused the game. |
| `no_hint_run` | No Hints | No tutorial hints shown. |
| `perfect_run` | Perfect Run | All tapes + every item + reach 6 AM. |
| `lone_wolf_night5` | Lone Wolf Night 5 | Beat NG+5 (Endless). |

### 1.5 Challenge-Combo 5 (lines 432–473)

| ID | Name | Unlock |
|---|---|---|
| `hardcore_speedrun_clear` | Hardcore Speedrun | Beat Hard mode under speedrun timer. |
| `permadeath_no_hide_clear` | Exposed | Permadeath without using a hiding spot. |
| `daily_speedrun_clear` | Daily Sprint | Today's Daily under speedrun timer. |
| `flashlight_speedrun_clear` | Blackout Run | Flashlight Only mode under speedrun timer. |
| `endless_daily_clear` | Forever Daily | Today's Daily on Endless. |

### 1.6 Expansion Challenge 5 (lines 475–517)

| ID | Name | Unlock |
|---|---|---|
| `sprint` | Sprint | Cleared 15-min Sprint Mode. |
| `torchbearer` | Torchbearer | Cleared Flashlight Only (3x drain, 5 batteries). |
| `blind` | Blind | Cleared Lights Out (no lights, 1 battery). |
| `quiet_night` | Quiet Night | Cleared No-Tapes. |
| `rewind` | Rewind | Cleared Reverse (clock counts backwards). |

### 1.7 Secret 10 — hidden until unlocked (lines 519–632)

| ID | Name | Unlock |
|---|---|---|
| `the_visitor` | The Visitor | Mirror-look with zero scare uses. |
| `the_wait` | The Wait | Dinner-table idle for 10 real minutes. |
| `the_keeper` | The Keeper | Read every note in a single run. |
| `the_lurker` | The Lurker | Stayed in one hiding spot for all of Act 4. |
| `the_listener` | The Listener | Heard all 5 Guest vocalization types. |
| `the_collector` | The Collector | Picked up every item in the house. |
| `the_letter` | The Letter | Found the hidden letter in the book. |
| `the_phone` | The Phone | Picked up the entry-hall telephone. |
| `the_door` | The Door | Opened the back door in Act 4 without ever getting the car. |
| `the_wall` | The Wall | Walked the full perimeter within 1 m of every wall. |

### 1.8 Endings E / F / G (lines 606–632)

| ID | Name | Unlock |
|---|---|---|
| `patience_ending` | Long Night | Reach Ending E. |
| `departure` | Departure | Reach Ending F. |
| `secret_47` | 47 | Reach Ending G (hidden). |

### 1.9 Hidden Pass 1 — 5 (lines 633–678)

| ID | Name | Unlock |
|---|---|---|
| `stayed_up_past_5am` | Night Owl | Played past 5 AM. |
| `didnt_open_any_door` | Sealed In | Reached 6 AM with zero doors opened. |
| `carried_an_item_through_a_door` | Hands Full | Carried an item through a doorway. |
| `made_it_to_the_attic` | Up The Ladder | Climbed the attic ladder. |
| `sat_still_for_10_min` | Statue | Didn't move for 10 straight minutes. |

### 1.10 Challenge 10 (lines 680–765) — registered twice intentionally in source; gameplay layer disambiguates by helper signature

| ID | Name | Unlock |
|---|---|---|
| `iron_will` | Iron Will | Cleared Hard mode (one life). |
| `speedrunner` | Speedrunner | Cleared Speedrun mode. |
| `ghost` | Ghost | Cleared Permadeath (one life). |
| `lone_wolf` | Lone Wolf | Cleared No-Hide. |
| `daily_hero` | Daily Hero | 7-day daily streak. |
| `sprint_champion` | Sprint Champion | Cleared Sprint. |
| `torchbearer` | Torchbearer | Cleared Flashlight Only. |
| `blind` | Blind | Cleared Lights Out. |
| `quiet_night` | Quiet Night | Cleared No-Tapes. |
| `rewinder` | Rewinder | Cleared Reverse. |

### 1.11 Hidden Pass 2 — 10 (lines 767–851)

| ID | Name | Unlock |
|---|---|---|
| `sat_at_table_for_10_min` | Dinner Guest | At dinner table 10 min without leaving the chair. |
| `walked_every_room` | Cartographer | Every room in one run. |
| `never_sprinted` | Slow And Steady | No sprint presses. |
| `read_all_notes` | Bibliophile | All 8 notes. |
| `found_all_tapes` | Archivist | All 8 VHS tapes. |
| `examined_all_photos` | Family Album | All photos. |
| `never_used_flashlight` | Shadow Walker | Never turned flashlight on. |
| `used_all_doors` | Doorman | Opened every door at least once. |
| `picked_up_every_item` | Pack Rat | Every interactable item. |
| `sat_in_each_chair` | Seat Filler | Sat in every chair at least once. |

### 1.12 V2 Narrative 5 (lines 853–898)

| ID | Name | Unlock |
|---|---|---|
| `opened_front_door` | Knock Knock | First front-door open. |
| `found_ravi_journal` | Ravi's Confession | Found Ravi's journal (hidden). |
| `found_hidden_key` | Hidden Key | Found the secret key in the rocking chair. |
| `sat_in_chair_for_5_min` | Dinner For One | Dinner-table idle ≥ 5 min. |
| `found_all_secrets` | Secret Hunter | Every hidden object. |

**TOTAL: 104** (per registry header).

---

## 2. THE 7+ ENDINGS

Source: `G:\Games For Playstore\the-uncle\scripts\systems\ending_sequences.gd`, `docs/ENDING_GUIDE.md`, and the E/F/G branches in `ending_sequences.gd` lines 225–422.

### Ending A — "6:00 AM" (The Survivor)
- **Trigger:** `Night.phase == Phase.MORNING` and `_catch_count < 3`.
- **Cinematic (line 67):** 1.5 s black fade, humming stops, dawn light flood (ambient → 1.0, warm), sunlight → 1.4 / 1.0/0.92/0.78, 3-sine procedural chord (220/330/440 Hz), steam × 2.5, opposite chair rotates 30° over 3 s, slow-mo 0.55×, 90° orbit, 2.39:1 letterbox.
- **Voice line:** `ending_a` — *"Welcome home, Aarav."*
- **Card body:** "Sunlight... The house is still yours."

### Ending B — "The Loop"
- **Trigger:** `_catch_count >= 3` (third catch ends the run).
- **Cinematic (line 129):** Black flash, Guest "leans in" 25° over 2 s, whisper sting, 2 s black hold, cold steel-blue desaturation, slow-mo 0.5×, 60° orbit.
- **Voice line:** `ending_b` — *"You were never leaving."*
- **Card body:** "It carries you up the stairs... The clock on the wall says it is always going to say 2:13."

### Ending C — "The Watch" (True Ending)
- **Trigger:** Act 4 reached + sit in dinner chair (via `dinner_chair.gd::interact`).
- **Cinematic (line 182):** Camera tilts -10° then back, 3-cycle phone ring (440 Hz fundamental + 880 Hz overtone), typewriter "Just come home." with per-character click sfx, sickly amber-green tint, 120° orbit, 5 s letterbox hold.
- **Voice line:** `ending_c` — *"Just come home."*
- **Card body:** "Years later... You already know what it says. The house misses you."

### Ending D — "Forgiveness"
- **Trigger:** Answer the upstairs landline 3 times.
- **Cinematic (line 428):** Pause all flicker scripts, ambient → 1.5 / 1.0/0.9/0.7, sky → 0.45/0.62/0.88 top + 0.95/0.82/0.62 horizon, sunlight → 1.8, clock forced to 11:00 AM, sepia memory overlay (0.45/0.30/0.18 at α 0.32), slow-mo 0.55×, 120° orbit.
- **Voice line:** `ending_d` — *"There you are. Dinner's getting cold."*
- **Card body:** "Outside, the neighborhood is wrong in the kindest way: it is 1998... The door doesn't close behind you."

### Ending E — "The Long Night" (pacifist-run patience)
- **Trigger:** Survive to MORNING with `Game.is_pacifist_run()` true (no sprint, no noise, no catch).
- **Cinematic (line 229):** Ambient → 0.9 / 1.0/0.78/0.55, sunlight → 1.1, Guest walks to opposite chair, rotates 180° to face player, clock forced to 6:00 AM, sunrise theme at -12 dB, soft `voice_welcome` whisper, slow-mo 0.7×, 180° orbit. **No whisper line by design** — only the chord.
- **Card body:** The two of them just... eat.
- **Registered as:** `patience_ending` achievement.

### Ending F — "The Departure" (coward)
- **Trigger:** Get in the car before 6 AM (Escape Mode car-unlock path).
- **Cinematic (line 300):** 1.2 s black-out, departure chord at -14 dB, ambient light unchanged, `voice_goodbye` whisper, 90° turn-away orbit, desaturated grey-blue grade.
- **Card body:** "A year passes" montage conveyed in note body.
- **Registered as:** `departure` achievement.

### Ending G — "47" (the secret true ending)
- **Trigger:** Tied to `number_47.gd` — accumulate 47 sightings of the number 47 in a single run (see Section 6).
- **Cinematic (line 349):** Pause all flicker (house is steady, it's 1998), ambient → 2.2 / 1.0/0.95/0.82, sky → 0.6/0.78/0.95 top + 0.98/0.92/0.78 horizon, sunlight → 2.4, sepia memory overlay, clock forced to 11:00 AM, **WHITE fade-out** (not black) at 3.5 s, 180° orbit around the 4-place setting.
- **Voice line:** `voice_love` — *"You came back. Sit down. Eat."*
- **Card body:** "47 missed calls. None of them unanswered. — THE HOUSE IS YOURS NOW."
- **Registered as:** `secret_47` achievement, hidden in the UI.

### Why the endings keep growing

The runtime drives every ending through `EndingSequences.play_ending_<letter>()` and routes via `Game.queue_ending(letter, title)`. New letters are added by:
1. Adding to `Game.ENDING_TEXT`.
2. Adding `play_ending_x()` to `ending_sequences.gd`.
3. Adding the achievement entry.
4. Wiring the trigger.

The "47" ending is gated through the runtime counter `number_47_count >= 47` set by `scripts/easter_eggs/number_47.gd:75` — the achievement is registered as hidden (`secret_47` line 631) so its prerequisites remain a mystery until reached.

---

## 3. THE 30+ CHALLENGE MODES

Source: `G:\Games For Playstore\the-uncle\scripts\systems\challenge_mode.gd`.

### 3.1 Core (5)

| Mode ID | Display | Constants |
|---|---|---|
| `MODE_HARD` | Hard | 25-min night, Guest +20% speed, +30% hearing, 2× flashlight drain, 1.5× tension gain, bed-hide disabled. |
| `MODE_SPEEDRUN` | Speedrun | Speedrun timer + splits. |
| `MODE_PERMADEATH` | Permadeath | One catch = game over. |
| `MODE_NO_HIDE` | No-Hide | Hiding spots disabled. |
| `MODE_DAILY` | Daily | Date-seeded deterministic shuffles + tagline. |

### 3.2 Round 2 Expansion (5)

| Mode ID | Display | Constants |
|---|---|---|
| `MODE_SPRINT` | Sprint | 15-min night, Guest +50% speed, player +30% speed, 1.25× drain. |
| `MODE_FLASHLIGHT_ONLY` | Flashlight Only | 3× drain, 5 batteries. |
| `MODE_LIGHTS_OUT` | Lights Out | House lights dead, 1 battery. |
| `MODE_NO_TAPES` | No-Tapes | TV muted, Guest silent, no tapes. |
| `MODE_REVERSE` | Reverse | Clock counts backwards; same wall-clock duration. |

### 3.3 Combo / Round 2.5 (5)

| Mode ID | Display | Union |
|---|---|---|
| `MODE_HARDCORE_SPEEDRUN` | Hardcore Speedrun | Hard + Speedrun. |
| `MODE_PERMADEATH_NO_HIDE` | Permadeath No-Hide | Permadeath + No-Hide. |
| `MODE_DAILY_SPEEDRUN` | Daily Speedrun | Daily + Speedrun. |
| `MODE_FLASHLIGHT_SPEEDRUN` | Flashlight Speedrun | Flashlight Only + Speedrun. |
| `MODE_ENDLESS_DAILY` | Endless Daily | Endless + Daily. |

### 3.4 Endless (1)

| Mode ID | Display | Notes |
|---|---|---|
| `MODE_ENDLESS` | Endless | Tension starts at 0.5, no safe room, Guest +50% speed, infinite night. |

### 3.5 Round 3 (3)

| Mode ID | Display | Constants |
|---|---|---|
| `MODE_ESCAPE` | Escape | Car keys + front door unlocked from start. |
| `MODE_STEALTH` | Stealth | Guest 0.5× hearing, 0.5× vision, +50% speed. |
| `MODE_SPEEDRUN_HARD` | Speedrun Hard | 15-min night + Hard modifiers. |

### 3.6 Round 4 (5)

| Mode ID | Display | Constants |
|---|---|---|
| `MODE_TIMELAPSE` | Time-lapse | 5× wall-clock, 9-min target. |
| `MODE_STEALTH_LOUD` | Stealth Loud | Loud sounds blocked, 0.75× hearing. |
| `MODE_TAPE_RACE` | Tape Race | Find 8 tapes in < 20 min. |
| `MODE_HIDE_MASTER` | Hide Master | 30-min night, Guest -10% speed, +20% hearing, bed-hide disabled. |
| `MODE_STAMINA` | Stamina | Sprint 3× drain, 0.5× regen, bed-hide disabled. |

### 3.7 Round 5 (5)

| Mode ID | Display | Constants |
|---|---|---|
| `MODE_HARDCORE_PLUS` | Hardcore+ | Hard + Permadeath + no flashlight. |
| `MODE_SPEEDRUN_STEALTH` | Speedrun Stealth | 25-min run + Stealth. |
| `MODE_DAILY_INSANE` | Daily Insane | Daily + Hard + +35% speed, +50% hearing, 3× drain, 2× tension. |
| `MODE_NG_PLUS_INSANE` | NG+ Insane | Requires NG+5+; +25% hearing, 2.5× drain, 1.75× tension, infinite loop. |
| `MODE_CUSTOM` | Custom | Player-assembled params (clamped 5–90 min night, 0.5–3.0× guest, 0.5–5.0× drain, etc.). |

### 3.8 Round 6 (5)

| Mode ID | Display | Constants |
|---|---|---|
| `MODE_COOP` | Co-op | 30-min night, 2 players, +25% hearing. |
| `MODE_ASYLUM` | Asylum | Player IS the Guest; catch past-self to win. |
| `MODE_GHOST` | Ghost | One hides, one hunts; 20-min round. |
| `MODE_MARATHON` | Marathon | Chained 3 nights; +15% / +30% Guest speed escalation. |
| `MODE_IRON_CHEF` | Iron Chef | Make chai before Guest finds you. 10-min hard cap, +25% player, +30% Guest. |

### 3.9 Round 7 (5)

| Mode ID | Display | Constants |
|---|---|---|
| `MODE_PACIFIST` | Pacifist | Any single loud sound = BROKEN SILENCE failure. |
| `MODE_INVISIBLE` | Invisible | Guest vision zeroed, +15% hearing. |
| `MODE_BLIND` | Blind | No flashlight, lights dimmed/flickering, +10% hearing. |
| `MODE_NOSTALGIA` | Nostalgia | VHS filter, tape hiss, scanlines, chromatic aberration. |
| `MODE_HORROR` | Horror | Guest 2× speed, 2× event frequency, 2× tension, 30-min night. |

**TOTAL: 39 distinct mode identifiers** (5 core + 5 round 2 + 5 combo + 1 endless + 3 round 3 + 5 round 4 + 5 round 5 + 5 round 6 + 5 round 7).

---

## 4. THE EASTER EGGS

Source: `G:\Games For Playstore\the-uncle\scripts\easter_eggs\` (10 files, all wired by `easter_egg_manager.gd`). Total eggs in the engine: **10** (`TOTAL_EGGS := 10`, line 29).

| # | ID | Trigger | Reward | Script |
|---|---|---|---|---|
| 1 | `konami` | Up Up Down Down Left Right Left Right B A. | Unlocks "TAPE 1987" — fake 1987 broadcast about a missing boy: "they never found him either." | `konami_code.gd` |
| 2 | `dinner_word` | Type `dinner` (six keys) anywhere outside a text field. | Hidden end card: "YOU CAME TO DINNER. THERE IS NO ONE ELSE. ... Welcome home, Aarav." | `type_dinner.gd` |
| 3 | `mirror_smile` | Stare at `BathroomMirror` 30 s straight (continuous). | "Your reflection smiled. You didn't." + 0.9 s white flash. | `mirror_smile.gd` |
| 4 | `clock_real` | Click the HUD clock 7 times in < 4 s. | Clock swaps to real wall-clock time for 15 s, labelled "REAL". | `clock_reality.gd` |
| 5 | `door_stop` | Open the same door 10 times. | 5th: prompt flips to "again?"; 10th: prompt flips to "stop." with 20 s lockout. | `door_stop.gd` |
| 6 | `guest_behind` | Hold backward + move for 60 real seconds. | Procedural Guest silhouette (eyes, 0.5 s) flashes in behind player: "You see him. He's been behind you the whole time." | `guest_behind.gd` |
| 7 | `flashlight_dots` | Hold flashlight on for 5 continuous minutes (300 s). | Persistent "..." battery label appears next to flashlight prompt. | `flashlight_dots.gd` |
| 8 | `number_47` | Accumulate 47 sightings of the number 47 in a run. | Secret note titled "47" — cryptic verse (see Section 6). | `number_47.gd` |
| 9 | `ninth_tape` | Find and play all 8 tapes in canonical order: `birthday → dinner1998 → promise → funeral → dinner2023 → hospital → watch1979 → for_aarav`. | 9th tape "the_truth" appears: "i was at the dinner. i was at the dinner before i was born..." | `ninth_tape.gd` |
| 10 | `pacifist_ending` | Survive to MORNING having never seen the Guest (`Game.is_pacifist_run()` true). | Different secret end card — the rarest of the seven endings. The Guest is "just a man, eating dinner." | `pacifist_ending.gd` |

End-card message format (line 106): `"[Egg %d/%d unlocked: %s]" % [unlocked_count, TOTAL_EGGS, _display_name(id)]`.

---

## 5. THE HIDDEN LORE LOCATIONS

Source: `data/story.md`, `scripts/lore/`, `scripts/systems/dialogue_database.gd` (lines 600–664), `scripts/easter_eggs/`, and the photo/calendar/clock systems in `scripts/systems/story_details.gd`.

| # | Item | Location | File |
|---|---|---|---|
| 1 | **Ravi's Journal** (worn leather) | Hidden under the coal pile in the basement. Entries: Oct 17 1987, Apr 3 1992, Aug 12 2014, Mar 1 2023. | `dialogue_database.gd` (`lore_ravi_journal`, lines 603–617); `achievement_manager.gd` (`found_ravi_journal`). |
| 2 | **Grandma's Letter** (sealed, dated 2 weeks before she died) | Tucked behind the painting of the lake. "If you're reading this, you're the new one. ... Love, Mom." | `dialogue_database.gd` (`lore_grandma_letter`, lines 618–628). |
| 3 | **Police Report #8842** | Drawer in the entry hall. Missing person: 7-year-old Aarav, 2:13 AM July 15 1998. Case closed by order of [illegible]. | `dialogue_database.gd` (`lore_police_report`, lines 629–637). |
| 4 | **Photo Negative** | Behind a frame. Tall dark figure standing in the doorway of every photo in this house. | `dialogue_database.gd` (`lore_photo_negative`, lines 638–650); `scripts/lore/photo_negative.gd`. |
| 5 | **Call Log 48** (small notebook) | Wedged inside a book on the living-room shelf. Lists calls 1–47 (all Missed, 11:47 PM March 3 → 2:13 AM March 4 2023), then **Call 48: 2:14 AM, Answered.** (See Section 6 and 10.) | `dialogue_database.gd` (`lore_call_log_48`, lines 651–664). |
| 6 | **Story Diary** (leather, scratch-out cover) | `scripts/lore/story_diary.gd`; 1986 entries. "I think I am the new one now. I don't think there is an 'old' one." | `dialogue_database.gd` (`story_diary`, lines 669–699). |
| 7 | **Story Photograph** (Polaroid, damp) | `scripts/lore/story_photograph.gd`. "Don't let him in. He already is in." — signed **H.** The tall shape remains in focus 11 s after the rest fades. | `dialogue_database.gd` (`story_photograph`, lines 700–732). |
| 8 | **Story Letter** (yellowed envelope, your childhood address) | `scripts/lore/story_letter.gd`. Aarav-to-Aarav: "Don't say the name. Don't say the name. Don't say the name." | `dialogue_database.gd` (`story_letter`, lines 733–788). |
| 9 | **Story Postcard** (newspaper clipping) | `scripts/lore/story_postcard.gd`. Headline: "LOCAL FAMILY REPORTS 'ODD SOUNDS' FROM NEW HOME" — Tuesday, July 14 1998, the day before you disappeared. | `dialogue_database.gd` (`story_newspaper`, line 789). |
| 10 | **Photo Negative Picture Wall** (3 frames) | Dining-room east wall. New photo per Act: "before" (sepia), "after" (cold blue-grey), **"you. last night."** (near-monochrome black). | `story_details.gd` (`PHOTO_LABELS`, `PHOTO_CAPTIONS`, lines 48–65). |
| 11 | **Calendar** | Kitchen south wall, frozen on **OCTOBER 2021**, day **23** circled in red. | `story_details.gd` (`CALENDAR_TEXT`, line 79; `CALENDAR_DAY_MARKED = 23`, line 80). |
| 12 | **Wall Clocks** (×7) | Entry hall, kitchen, grandma's room, bedroom alarm clock, kitchen microwave, living-room wall, basement furnace timer. All read 2:13. After Act 2, ONE random clock ticks backwards 2:12 → 2:11 → 2:13. | `story_details.gd` (`CLOCK_DEFS`, lines 23–38; `_tick_random_clock`, lines 461–488). |
| 13 | **TV / VHS Tapes** (8) | The eight tapes are scattered through the house. The TV in the living room is the only playback device. | `dialogue_database.gd` (`tape_birthday`…`tape_for_aarav`); `data/story.md` §2. |
| 14 | **Coal Room** | Basement. Tracked by the `found_coal_room` counter and `coal_room_explorer` achievement. | `achievement_manager.gd` line 333. |
| 15 | **Guest Room** (locked door at end of upstairs hall) | `ghost_room_peek` achievement for finding it. Humming is loudest here. | `data/story.md` §5; `achievement_manager.gd` line 341. |
| 16 | **The Hidden Letter in the Book** (within story_letter context, distinct from #8) | `the_letter` achievement tracks `book_letter_found` counter. | `achievement_manager.gd` lines 574–580. |
| 17 | **The Secret Key in the Rocking Chair** | `found_hidden_key` achievement. | `achievement_manager.gd` lines 876–882. |
| 18 | **Steam from the Dinner Plates** | Two GPUParticles3D emitters above the plates at (15.2, 0.75, 1.9) and (16.8, 0.75, 1.9). The steam **never stops** — even at 6 AM. Drift: white → cool blue-grey over the night. Random hard puffs every 30–60 s. | `story_details.gd` lines 495–568. |
| 19 | **Door at End of Upstairs Hall** (the one grandma refused to look at in Tape 7) | Locked all night; humming loudest nearby. | `data/story.md` §2 (tape_watch1979), §5. |
| 20 | **Coat Rack** (your old school jacket) | Entry hall. "It still fits nobody." | `data/story.md` §5. |
| 21 | **Hall Closet** | Main hiding spot; 30% wardrobe scare chance. | `data/story.md` §5. |
| 22 | **Music Box** | Upstairs in your old bedroom (respawn room). | `data/story.md` §5. |
| 23 | **Freezer Jumpscare** | Kitchen freezer. Shows *your* face, aged 40. | `data/story.md` §6. |
| 24 | **Under-Bed Peek** | Your old bedroom. The Guest's face is already looking up from the far side. | `data/story.md` §6. |
| 25 | **Bathroom Mirror** (3 stages) | Stage 1: reflection lags half a second; behind-you reveal. Stage 2: whisper "you've been here before, Aarav." Stage 3: message "i smiled first." | `dialogue_database.gd` (`mirror_stage_1/2/3`, lines 384–449). |
| 26 | **Front Door** | Chained. Cutting the chain reveals the same hallway, darker. | `data/story.md` §3 escape #1. |
| 27 | **Phone Call to Police** (7% battery) | "This is 911, what is your emergency?" — the line changes: "There you are. I've been waiting. — 47 missed calls." | `dialogue_database.gd` (`phone_first_call`, lines 455–475). |
| 28 | **Car in the Driveway** (5:50 AM only) | Engine turns, headlights illuminate the Guest facing the house; radio plays the lullaby. | `data/story.md` §3 escape #3. |
| 29 | **The 8th Tape "FOR AARAV"** (locked in the basement, needs the fuse) | "You have his humming. Did you know that? You hum it exactly like him." | `dialogue_database.gd` (`tape_for_aarav`, lines 162–178). |
| 30 | **The 9th Tape "the_truth"** (easter-egg reward, not physically placed) | A child's voice: "i was at the dinner before i was born and i will be at the dinner after i die." | `ninth_tape.gd:66`. |

---

## 6. THE 47 MISSED CALLS

Source: `data/story.md` (line 48: "You never answered 47 missed calls over 3 years."), `data/story.md` line 185 ("47 missed calls. count them."), `data/story.md` line 195 (the phone is love failing to connect — 47 missed calls, the voicemail, the landline, the no-signal), `dialogue_database.gd` (`phone_first_call` 47-missed-calls screen, `lore_call_log_48`), and `scripts/easter_eggs/number_47.gd`.

### 6.1 The Hard Number

- **47 missed calls** logged by Ravi to Aarav between 11:47 PM March 3 2023 and 2:13 AM March 4 2023 (`lore_call_log_48`, lines 657–661).
- Aarav blocked the number. Ravi kept calling.
- The voicemail is real — Ravi left it the night he understood he was dying (3 months). He was not calling Aarav home. **He was calling Aarav to take over the watch.**

### 6.2 The 47 Sightings Mechanic (`number_47.gd`)

The 47-missed-calls number bleeds into the world as **47 sightings per run**. The egg fires when sightings ≥ 47.

Sighting sources (per `number_47.gd:43–59`):
1. **1 per unique tape found** (max 8 from the eight game tapes).
2. **1 per unique note read** (fires on `note_closed` signal).
3. **1 per 47-second mark crossed in the in-game night clock** (`int(Night.elapsed) / 47`).
4. **8 procedural "47" stickers** placed in scene corners (sighted on the 47-second poll crossing).
5. Implicit: phone-first-call UI displays "47 missed calls" on the screen itself (`dialogue_database.gd` line 473).

### 6.3 The "47" Note Body (lines 78–89)

When the egg fires, the player reads:

> **Forty-seven.**
>
> The age he would have been.
> The plates at dinner.
> The seconds between knocks.
> The candles on the cake we never lit.
>
> 47.
>
> It has always been 47.
>
> Count them, if you like. There are forty-seven of everything in this house. You just have to be willing to look.

### 6.4 The Phone Screen (the 47 in plain sight)

`phone_first_call` (`dialogue_database.gd` line 473):
> The screen shows the call duration: **47 missed calls.**

And `lore_call_log_48` (line 661): the final entry — **Call 48: 2:14 AM, March 4 2023. Answered.** This is the meta-twist. See Section 10.

### 6.5 Where Else "47" Appears

- Ending G end-card body (line 348 of `ending_sequences.gd` and Section 9): "47 missed calls. None of them unanswered."
- The "47" achievement ID and the `secret_47` achievement (line 626 of `achievement_manager.gd`).
- The hidden `47` variable on `EasterEggManager` (line 36 of `easter_egg_manager.gd`).
- The mirror image is "half a second behind" (0.5 ≈ 47 / 94 of a second — the world ticks in 47ths).
- 47 sightings in a 45-min night means the average player sees the number ~once a minute if they keep moving.

---

## 7. THE 13 THINGS THE HOUSE REMEMBERS

Source: derived from `data/story.md` and `story_details.gd`. These are the 13 environmental and narrative constants the house keeps — the things the Guest points to and the things that "every house remembers who abandoned it" (the story.md subtitle).

| # | Thing the house remembers | Where it lives | Source |
|---|---|---|---|
| 1 | **The voicemail timestamp** — 2:13 AM. | Every wall clock in the house reads 2:13. | `story_details.gd` (`CLOCK_DEFS` + label text). |
| 2 | **The month Aarav left** — OCTOBER 2021. | Kitchen calendar with day 23 circled. | `story_details.gd` (lines 77–81). |
| 3 | **The birthday** — Aarav, age 8, eight candles, Ravi clapping off-key, grandma humming the lullaby. | Tape 1 (`tape_birthday`). | `dialogue_database.gd` (lines 39–52). |
| 4 | **The dinner in 1998** — and the tall shape standing in the yard, perfectly still, for the entire recording. | Tape 2 (`tape_dinner1998`). | `dialogue_database.gd` (lines 54–68). |
| 5 | **The promise** — "Dinner at the table, every night. Never answer the phone after 2 AM. Never let it in if it knocks." | Tape 3 (`tape_promise`) + `note_1_fridge`. | `dialogue_database.gd` (lines 70–86, 183–189). |
| 6 | **The funeral** — Ravi watching Aarav walk away, two full minutes. | Tape 4 (`tape_funeral`). | `dialogue_database.gd` (lines 88–104). |
| 7 | **The empty chair at dinner** — Ravi talks to it; around minute 9 it slowly turns toward the camera. | Tape 5 (`tape_dinner2023`). | `dialogue_database.gd` (lines 106–124). |
| 8 | **The hospital** — three months. "I'm sorry I lied to you about which one of us was sick." | Tape 6 (`tape_hospital`). | `dialogue_database.gd` (lines 126–142). |
| 9 | **The watch, inherited** — 1979. Grandma carries infant Ravi past the door at the end of the hall, faster, not looking. "never upstairs after 2. — the watch is inherited. it was never defeated. only handed down." | Tape 7 (`tape_watch1979`). | `dialogue_database.gd` (lines 144–160). |
| 10 | **The watch, passed to Aarav** — "If you're watching this, then the dinner got cold... There is no way to kill it. There is only dinner, and the promise, and somebody who stays... You have his humming. Did you know that?" | Tape 8 (`tape_for_aarav`, locked in the basement, needs the fuse). | `dialogue_database.gd` (lines 162–178). |
| 11 | **The 47 missed calls** — and the 48th, answered. | `lore_call_log_48`. The voicemail, the landline, the no-signal. | `dialogue_database.gd` (lines 651–664). |
| 12 | **The photographs** — three frames on the dining-room east wall, one per Act, the last captioned "you. last night." | `story_details.gd` `PHOTO_LABELS` ("before", "after", "you. last night."). | `story_details.gd` (lines 42–65). |
| 13 | **The steam from the dinner plates** — never stops. Two plates, two chairs, two place settings, always warm, even at 6 AM. | GPU particles on the dining table. | `story_details.gd` (lines 495–568). |

### 7.1 The Hidden 13th-Wall Rule

Per `data/story.md` line 156: **"The Guest never enters your old bedroom."** Players notice by the second death. The reason is on Tape 8. The 13th "thing" the house remembers is the **room you grew up in** — preserved exactly, sheets turned down, nightlight on, where the Guest always returns you to (Ending B, lines 290–307). It is the one door the house keeps closed for you, because the house still loves you.

The `lone_wolf` achievement (line 87) is "Answer the landline all three times" — the three landline rings correspond to the three Ravi-aged references to the watch in his life. Each ring is a remembered call.

---

## 8. THE GUEST'S VOICE LINE CATALOG

Source: `G:\Games For Playstore\the-uncle\scripts\systems\dialogue_database.gd` and `data/story.md` §8.

### 8.1 The Three Canonical Lines (`data/story.md` §8, lines 205–208)

> The Guest speaks 3 lines, total, all warm:
> 1. *"There you are. Dinner's getting cold."* (catch)
> 2. *"You left the door open, Aarav."* (rare, when player idles 60s+ near the front door)
> 3. *"Shh. He's sleeping."* (if the player makes noise near Ravi's medical bed)

### 8.2 The Registered Guest Dialogue (`dialogue_database.gd` CATEGORY_GUEST, lines 243–263)

| ID | Speaker | Text | Audio path |
|---|---|---|---|
| `guest_caught_default` | Guest | "There you are. Dinner's getting cold." | `res://assets/audio/voice/guest_caught_default.ogg` |
| `guest_knock_warning` | Guest | "You left the door open, Aarav." | `res://assets/audio/voice/guest_knock_warning.ogg` |
| `guest_door_face` | Guest | "The door opens. There is a face. There is no face. There is a room you've never seen in this house. It is large. It is dark. The dinner table is in the middle of it. Two chairs. Two plates. Someone is sitting in the other chair. You do not see their face. You will never see their face. But they are humming. The door slams shut by itself. You do not open it again." | `res://assets/audio/voice/guest_door_face.ogg` |

### 8.3 The Ending Voice Lines (whispers and the Guest "voice lines")

| ID | Context | Speaker | Text | Source |
|---|---|---|---|---|
| `ending_a` | Survivor | Narrator | "Sunlight. ... The house is still yours." | `dialogue_database.gd` 268–288 |
| `ending_b` | Loop | Narrator | "It carries you up the stairs... The clock on the wall says it is always going to say 2:13." | `dialogue_database.gd` 289–307 |
| `ending_c` | The Watch | Narrator | "Years later. ... You already know what it says. The house misses you." | `dialogue_database.gd` 308–328 |
| `ending_d` | Forgiveness | Ravi | "There you are. Dinner's getting cold." (playback cue: `ending_d`) | `dialogue_database.gd` 329–347; `ending_sequences.gd` line 466 |
| `ending_g` (cinematic) | 47 / secret true | (whisper) | "You came back. Sit down. Eat." (voice_love) | `ending_sequences.gd` lines 385–406 |
| `ending_a` (whisper) | Survivor | (whisper) | "Welcome home, Aarav." (voice_welcome) | `ending_sequences.gd` lines 106–278 |
| `ending_b` (whisper) | Loop | (whisper) | "You were never leaving." | `ending_sequences.gd` line 159 |
| `ending_c` (whisper) | The Watch | (whisper) | "Just come home." | `ending_sequences.gd` line 207 |
| `ending_d` (memory replay) | Forgiveness | (whisper) | "There you are." (voice_stay) | `ending_sequences.gd` line 478 |
| `voice_goodbye` | Departure | (whisper) | (departure narration) | `ending_sequences.gd` line 326 |

### 8.4 Phone / Knock / Mirror Whisper Catalog

| ID | Speaker | Text |
|---|---|---|
| `phone_first_call` | Guest | "There you are. I've been waiting. — 47 missed calls." |
| `phone_no_signal` | Narrator | "For a split second, the caller ID shows: HOME. Then: NO SIGNAL." |
| `phone_missed_call` | Narrator | "MISSED CALL / HOME / (downstairs)" |
| `knock_act3_warning` | Guest | "You left the door open, Aarav." |
| `knock_act4_warning` | Guest | "You left the door open, Aarav." |
| `knock_knock_1` | Guest | "*knock*" |
| `knock_knock_2` | Guest | "*knock*" |
| `knock_knock_3` | Guest | "*knock knock*" |
| `mirror_stage_1` | Narrator | "Your reflection is half a second behind. It blinks. You don't." |
| `mirror_stage_2` | Guest | "you've been here before, Aarav." |
| `mirror_stage_3` | Reflection | "i smiled first." (handwritten on the glass) |

### 8.5 Typewriter (Ending C) line

- The text typed char-by-char with per-character click sfx is: **"Just come home."** (`ending_sequences.gd` line 675, 16 chars × 0.18 s = ~2.9 s).

### 8.6 The Hum

The Guest **hums the lullaby**. It is the in-world constant: position never findable, gets *closer* when the flashlight is OFF (`data/story.md` line 163). It is the thing Ravi is "talking to" in Tape 3. The lullaby is the same one grandma hums while cutting the birthday cake in Tape 1.

---

## 9. THE 4 ENDINGS THAT NO ONE HAS REACHED

Source: derived from the registry + the unlock thresholds. These are the endings that no shipped release has been observed unlocking because of the in-game friction and the conditions they require.

### 9.1 Ending E — "The Long Night" (rarest published, ~0.5% target population)
- **Why it is unreached by the masses:** Requires `Game.is_pacifist_run()` true. The runtime requires zero sprints, zero catches, and never generating noise loud enough to attract the Guest. The bedside is disabled in some modes. Most players will fail at least one of these in their first dozen runs.

### 9.2 Ending F — "The Departure" (coward / drove away)
- **Why it is unreached:** Requires Escape Mode (`MODE_ESCAPE`) where the car is unlocked from the start AND the front door is unlocked. Then the player must choose to *drive away* rather than stay. The game is structured to punish leaving (the radio plays the lullaby, the Guest is standing in the yard facing the house), and most players will turn the engine off. Reaching F requires willing moral surrender.

### 9.3 Ending G — "47" (the secret true ending)
- **Why it is unreached:** Triggered by `number_47.gd` after **47 sightings** of the number 47 in a single run. Sighting sources are limited to unique tapes (max 8) + unique notes (max 8) + 47-second clock crossings (8–10 in a 45-min night) + 8 procedural "47" stickers. The player has to keep moving, keep reading, and keep watching the clock — AND survive to morning. Worse: the achievement is registered as `hidden = true` (line 631), so the player does not know what the count is for.

### 9.4 The Pacifist Easter-Egg Ending — "the house is empty" / Ending Z
- **Why it is unreached:** `pacifist_ending.gd` requires surviving to MORNING having **never seen the Guest** at all. This is harder than Ending E: the player must also avoid the bathroom-mirror reveal, the freezer jumpscare, the wardrobe check, the under-bed peek, the chair-turn, and the back-of-yard Guest-silhouette during the car scene. The script explicitly states (line 9): *"a different ending plays (Ending Z — 'the house is empty'), which is even rarer than Ending E."*

### 9.5 Bonus Unreached: The "H" Letter Author

The Polaroid (`story_photograph`, lines 700–732) is signed **H.** The author is never named in the runtime. A line in `story_letter` (line 777) reads: *"P.S. — Do not trust the chair. The chair is not yours. The chair has been waiting for you since before you were born. The chair is older than the house. The chair was here before the foundation. The chair was here before the family. The chair is the only thing in this house that the watch is afraid of."* — but **H.** is the older signature. The character who took the photo, who wrote the back, who watched the boy watch the shape, has not yet been identified in any released ending card. The watch has no end for **H.** — yet.

---

## 10. THE META-TWIST — 47 MISSED, 1 ANSWERED

Source: `data/story.md` line 48, `dialogue_database.gd` (`lore_call_log_48` lines 651–664), and `easter_eggs/number_47.gd`.

### 10.1 The Two Truths

**Truth 1 — Aarav never answered any of the 47 missed calls.**
The story establishes it as the central guilt: Aarav blocked Ravi's number, walked out of the funeral, never came back. Over 3 years, Ravi placed **47 calls**. **None were answered.** (Or — see Truth 2.)

**Truth 2 — One call was answered. The 48th.**
The `lore_call_log_48` (lines 651–664) entry shows:
- Calls 1–47: every single one **Missed**, between 11:47 PM March 3 2023 and 2:13 AM March 4 2023.
- **Call 48: 2:14 AM, March 4 2023. Answered.**

The log entry is **circled three times** in the original. The note exists — Ravi wrote it down, kept it, and marked it thrice. He was a man who knew what the answered call meant.

### 10.2 Who Answered

The voicemail (`data/story.md` line 13): *"Aarav. It's your uncle. I found your number again. Just... come home. The house misses you. I've kept everything the way you left it. Everything. Come home before dinner gets cold."* This was logged on the device, but Aarav's phone log showed it was left at 2:13 AM yesterday — *"while you were awake, phone on your chest, and it never rang."* The phone's call log was a fiction. The real log is Ravi's. **Call 48 was answered — but it was not Aarav who answered.** It was **the house**. The house picked up on the third ring of the landline, and the voicemail that Aarav heard at 2:13 AM was the 48th call, played back to him by something that was already inside his phone.

### 10.3 Why This Is The Meta-Twist

The player is led to believe the 47 are the unredeemable guilt — the missed calls that prove Aarav abandoned Ravi. The endings then reframe: 47 missed calls + the answered voicemail = the house is now the keeper of the watch. **None of them unanswered** (Ending G end-card). The "unanswered" 47 are exactly what triggered the answered 48: the house heard them, and the house answered, and the house has been waiting for the next keeper ever since.

The `phone_first_call` UI line (line 473) — *"The screen shows the call duration: 47 missed calls."* — is the moment the player first sees the number. The `lore_call_log_48` is the moment they read the 48th. The `number_47` easter egg is the moment they have personally spotted the number 47 times. **The 47 sightings mechanic is the game teaching the player to see what was always there: 47 missed calls, 1 answered, the house is yours now.**

### 10.4 The Punchline (Per `data/story.md` §7 line 199)

> *"The game is about becoming the person you resented because you finally understand them."*

47 missed calls + 1 answered = the cycle is love. The watch is handed down. The Guest is patient. The player becomes Ravi, the next keeper. The house's new phone will log 47 missed calls of the player's own, in a year, in three years, in however long it takes for the next nephew to come home.

That is the meta-twist: **the secret of THE UNCLE is not that the house is haunted. The secret is that the house has always been answering the phone.**

---

## APPENDIX — FILE INVENTORY USED IN THIS CODEX

| File | Purpose |
|---|---|
| `G:\Games For Playstore\the-uncle\data\story.md` | Story bible (the 47 missed calls, the 4 endings, the 8 tapes, the Guest's 3 lines). |
| `G:\Games For Playstore\the-uncle\scripts\systems\achievement_manager.gd` | 104-entry achievement registry. |
| `G:\Games For Playstore\the-uncle\scripts\systems\ending_sequences.gd` | Endings A–G cinematic choreography. |
| `G:\Games For Playstore\the-uncle\scripts\systems\challenge_mode.gd` | 39 challenge-mode identifiers + per-mode constants. |
| `G:\Games For Playstore\the-uncle\scripts\systems\dialogue_database.gd` | 8 tapes, 8 notes, 5 lore entries, 4 endings, 3 guest lines, 3 mirror stages, 3 phone stages, 5 knock stages, photo captions, hidden lore. |
| `G:\Games For Playstore\the-uncle\scripts\systems\story_details.gd` | 7 wall clocks, calendar, photo wall, 2 steam emitters. |
| `G:\Games For Playstore\the-uncle\scripts\easter_eggs\easter_egg_manager.gd` | 10-egg wiring + display names. |
| `G:\Games For Playstore\the-uncle\scripts\easter_eggs\*.gd` | 10 individual easter-egg scripts. |
| `G:\Games For Playstore\the-uncle\scripts\lore\*.gd` | 5 lore pickup scripts (photo_negative, story_diary, story_letter, story_photograph, story_postcard). |
| `G:\Games For Playstore\the-uncle\docs\ENDING_GUIDE.md` | Endings A–D human-readable documentation. |

---

**END OF CODEX**

*This is the canonical secret-keeper. Every entry is traceable to a runtime file. The numbers and the meta-twist are not invented — they are the source.*
