# 04 | Core gameplay loop and Guest AI vs. house-escape genre conventions

Read-only source review, 27 Nov 2026. Godot was not run, so every runtime claim below is inferred from source. The reference games (Granny, Evil Nun, Ice Scream, Mr. Meat) are used only for genre conventions, never as content to copy.

## 1. Genre conventions used as the yardstick

- **Day/strike budget.** Granny gives 5 days and the Nun gives 5 lives. A catch costs one strike and sends the player back to a known room. The run keeps its progress, but the item in hand is lost.
- **Readable senses.** Noise gets investigated. Sight leads to a chase the player can outrun. Hiding works unless the enemy saw the player go in.
- **Several exits** (door, car, sewer, etc.), each with its own item chain. Exits double as replay value and difficulty choices.
- **Practice/ghost mode** for learning the house, plus a sense that the house is "fair": items are always reachable.
- **Short sessions on mobile**: 5 to 15 minutes per attempt, and resume is immediate after a catch.

## 2. Current state (with file paths)

**Story structure.** `scripts/systems/story_quest_director.gd` (6130 lines) runs a linear `StoryStage` enum. Stages 0 to 13 are porch, dinner, TV, bedtime, kitchen/oven, police, door locked, oven retrieved and upstairs startle. From stage 21 (`STEALTH_SURVIVAL`) the game is stealth, and `CAPTIVE_ESCAPE` hosts the Granny-style night loop. The first roughly 13 stages are narrative with little threat. TEAM-PLAN M1 puts the "first earned scare" at the bedroom handle (12 to 13).

**Escape layer.** `scripts/systems/escape_house.gd` is set up by `scripts/systems/captive_chapter.gd`.
- `ITEMS_TO_HIDE` holds 15 items. They are seeded and placed in zones (`ground`/`up`) across containers and open spots (`OPEN_SHARE 0.45`, with a glint and a 1.5x world scale for phone readability).
- Lock chains are `LOCKED` (toolbox to hammer, desk drawer to car key).
- Barriers are the cellar grille and the planks.
- The patio gate needs chain + padlock + winch bolt + power (`try_gate`).
- Reachability is checked with `_reach_count` and `_reachable` when spots are picked.
- `on_caught()` takes `last_taken` away and re-hides it away from the player (Granny convention).

**Exits and endings.** `ENDING_TITLES` in `story_quest_director.gd` lists five endings: gate (A), caught (B, bad), door (C), car (D) and police (E), all chosen through `select_escape_ending`. The car route lives in `escape_house.gd` (`_use_car`, `CAR_ACTIONS`). Sequences are in `scripts/systems/ending_sequences.gd` and `scripts/ui/ending_card.gd`.

**Strike budget.** `captive_nights()` sets nights per difficulty: easy 6, normal 5, hard 4, nightmare 3, practice 0. A catch shows "NIGHT n OF m" plus a `night_hint`, respawns the player, and ends hiding cleanly. The last strike triggers Ending B.

**Guest AI.** `scripts/enemy/guest_ai.gd` (3843 lines) plus helpers in `scripts/ai/` (navigation, behavior, personality, grid agent, `hunter_memory.gd`, `hunter_director.gd`).
- **FSM:** DORMANT, PATROL, CHASE, SEARCH, ENCOUNTER. On top of that sit hunt modes: DORMANT_HUNT after the player has stood still 300 s, CORRIDOR_HUNT after 3 noises in 60 s, and HIDE_HUNT.
- **Senses:** `view_distance` 14 m, 100° cone, `hearing_radius` 18 m, crouch 6 m, flashlight click 14 m and thrown-object distractions 22 m. Each of the 9 `GuestVariant`s scales these.
- **Chase speed:** `chase_speed` 4.2 vs. player sprint about 7.2 (comment at L380). It is multiplied by difficulty (hard 1.2, nightmare 1.4), the memory bump (x1.18 at 3 catches, x1.28 at 4+) and fatigue (x0.75 after 600 s without contact).
- **Catch guards** (`_catch_player`, L2263): no catch during a story cinematic, an active catch, game end, the safe bedroom, open UI, no clear line of sight, a stagger, or while the player is hidden. Recovery uses a 4 s timer that ignores time scale, so only one catch can happen at a time. The 20 Nov double-catch fix is in both files.
- **Hiding:** `scripts/systems/story_hide_spot.gd`. A second use in one night sets `hunter_suspects`, and spots remembered across nights get `hunter_remembers`. The Guest's spot check (`_tick_spot_check`, L1560) finds a hidden player with chance `search_check_chance`, 0.8 if suspected or 0.92 if remembered. Holding breath multiplies that by 0.35, and running out of breath raises it to 1.0. The breath hint is shown once, with mobile-specific text.
- **Ambient "presence" verbs:** light flips, wall knocks, door whispers, steam writing, object rearranging and once-per-run encounters (closet, bathroom, window, and so on).

**Checkpoints.** `scripts/systems/story_checkpoint.gd` saves `FLAGS` and `PROPS`. At stage 26 it saves the full `captive.capture_state()`: escape items, memory, director, doors and Guest position.

**Tutorialization.** `scripts/ui/tutorial_overlay.gd` uses keyboard wording ("PRESS E", "SHIFT TO RUN", "F TO TOGGLE") and a legacy "VHS TAPES — PLAY THEM ON THE TV" hint that does not fit this game. Touch controls are in `scripts/ui/mobile_controls.gd`.

**Team status.** `docs/remake/TEAM-PLAN.md`: ASW-M2-01 (patrol, hearing, chase cadence, recovery) and ZAI-M2-01 (clue beats, "ordinary player recoveries instead of brittle dead ends") are open. `DONE.md` holds only source integrations plus the TAH-WIN-01 Windows run up to the pay objective. No Guest chase, catch or escape loop has been runtime-verified.

## 3. Gaps and risks

**Pacing**
1. **Late first threat.** Granny-style games are dangerous within about 30 s. Here the station, drive, porch, dinner and kitchen come before any pursuit. For mobile retention (day-1 drop-off), stages 0 to 12 are a long cold open.

**Fairness**
2. **Nightmare chase can out-run the player.** The base path is 4.2 x 1.4 x 1.18 = 6.94 m/s at 3 catches. That is within about 4% of the sprint speed, and if sprint has stamina or friction loss the Guest effectively cannot be escaped. Nightmare ends at 3 catches, so x1.28 only applies on easier modes. Hard reaches 6.45 m/s. Unfair if stamina exists.
3. **Hiding is a dice roll.** With a 0.8 or 0.92 find chance, being found inside reads as random, not readable. The genre rule is "he saw you enter, or you made noise". `on_player_hide_started` exists, but the final roll does not depend on it.
4. **Two catch paths.** Before stage 21 the catch goes to `Game.on_player_caught` (world respawn). From stage 21 it goes to the director. A Guest chase in stages 13 to 20, if one exists, uses the generic handler, which has no strike budget and no story-aware respawn. `_respawn_for_tier` falls back to the hard-coded `Vector3(16,0.5,2)`, which is not valid in the captive house.

**Soft-lock risks**
5. **Re-hidden item.** `on_caught` re-picks a spot with no zone or reach constraint (`g_only=false`). If every pick fails it reuses `old`. Before a barrier (grille/planks) is open, a re-hidden key could land behind that barrier. `_tag_hand_reach()` runs afterwards, but nothing re-validates the full lock chain.
6. **Gate power.** The gate needs `gate_used.power`, which is not set in `try_gate`. Its source must be discoverable, hinted and saved. If it is not in `capture()`, a restore after power-on re-locks the gate.
7. **Checkpoint scope.** `FLAGS` covers stages before 26 only. A save during stages 21 to 25 restores flags but not the inventory or the Guest's hunt or memory state.
8. **Practice mode** gives `captive_nights()` = 0 and turns the Guest off entirely. The "NIGHT n OF 0" card cannot appear, but any code that divides or compares against nights must handle 0. Practice also never teaches hiding, because there is no Guest to hide from (Granny's practice keeps the house traversable but still teaches).
9. **UI-open grab guard.** It blocks a catch while UI is open. The player could shelter in the inventory or inspect screen indefinitely if the Guest keeps simulating. Check whether the tree pauses.

**Tutorialization**
10. **Mobile tutorial gap.** Key names are shown on touch devices. The VHS-tape hint is a leftover. No onboarding covers noise (drops, doors, running), the strike budget, thrown distractions or "items lost on catch". The `night_hint` after a catch is the only teaching moment.

**Replay value and difficulty**
11. **Hidden replay systems.** Nine variants, seeded item layouts and five endings are good replay levers. But variant identity (Hider, Crawler, ...) is not surfaced, so players won't notice it. Ending discovery has a gallery (`ENDING_GALLERY`) but no in-world hint of which exits exist.
12. **Too many simultaneous Guest systems.** Encounters, hunt modes, presence verbs, group flanking and fatigue all run at once. The genre works because the rules are simple, and the stacked systems make cause and effect hard to read. Fatigue also makes long sessions easier, the opposite of the usual escalation.

## 4. Prioritized fixes

| # | File | Change | Gain | Effort |
|---|------|--------|------|--------|
| 1 | `guest_ai.gd` `_effective_chase_speed` | Clamp the final chase speed to at most 0.88 x the player's sprint, read from `player_controller.gd` | Every chase can be won; no nightmare wall | S |
| 2 | `escape_house.gd` `on_caught` | After re-hiding, run `_reachable` against the *current* barrier state and the lock chain. Retry with `ground_only=true`, then fall back to `old` | Removes the main item soft-lock | S |
| 3 | `guest_ai.gd` `_tick_spot_check` | Make the find roll deterministic: found if he saw the entry (`on_player_hide_started` within view), the spot is `hunter_remembers`, or the player made noise / ran out of breath. Otherwise a low chance (≤0.15) | Hiding reads as skill, not luck | M |
| 4 | `tutorial_overlay.gd` | Replace the key text with an input-aware glyph (touch icon / key). Delete `tape_pickup`. Add hints for noise, catch costs an item, nights left, and throwing to distract | First-time mobile players learn the rules | M |
| 5 | `story_checkpoint.gd` | Save escape and Guest memory for every stage ≥21, not only 26. Add `gate_used` (incl. power) and the barrier states to `escape_house.capture()` and confirm restore | No progress loss or re-lock on Continue | M |
| 6 | `guest_ai.gd` `_catch_player` | Route all catches at stage ≥13 through the director. Remove the hard-coded `Vector3(16,0.5,2)` fallback, or assert on a missing group | One coherent catch/strike rule | S |
| 7 | `story_quest_director.gd` early stages | Add a short telegraphed "glimpse" or near-miss before stage 12 (sound plus a silhouette, no catch). Offer Skip for returning players (`ng_plus.gd`) | Earlier hook; faster replays | M |
| 8 | `captive_chapter.gd` / HUD | Show a visible nights/strikes counter (Granny-style day count) and a short exit list in the pause or map screen | Clear stakes; points players to other endings | S |
| 9 | `guest_ai.gd` fatigue | Invert or replace fatigue: keep the speed, but make him *quieter or slower to react* for a period after a catch (mercy window) | Escalation stays readable; less "farm the timer" | S |
| 10 | Variant system | Tell the player which variant is active (name on the night card, one unique behavior) or limit variants to 3 strong ones | Replay value the player can see | M |
| 11 | Practice mode | Keep the Guest present but harmless (catch = message only, no strike) | Practice teaches the real rules | S |

## 5. Preventive checks (soft-lock and fairness test list)

**Run on Windows first, then POCO, using genuine input as TEAM-PLAN requires.**

1. **Item re-hide:** for each of the 15 items, get caught holding it before *and* after each barrier opens. The item must reappear at a spot reachable from the respawn point.
2. **Seed sweep (headless, static):** for 200 seeds, assert that `_reach_count` covers every item and each lock chain (key before locked container). Fail on any unreachable item.
3. **Exit completeness:** every ending (gate, door, car, police) must be reachable from a fresh captive start on every difficulty, and the gate's power source must be found by an untutored tester.
4. **Save/Continue:** save at stages 21 to 26 with the inventory part full, the grille open and the gate partly used. Quit and Continue. The state must match exactly, and the Guest must not spawn within catch distance.
5. **Catch idempotency:** stand still at catch distance for 10 s during the catch card and recovery. Expect exactly one strike and one jumpscare, and no catch while hidden, in the safe bedroom or with UI open.
6. **Outrun test:** on each difficulty at 0, 3 and 4+ catches, sprint down the longest corridor. The gap must grow. Log measured speeds.
7. **Hide fairness:** hide unseen, with no noise and breath held, 20 times. The find rate should be ≤15%. Hide while seen: the find rate should be high.
8. **Stuck Guest:** check the navigation on stairs, cellar and doors. If the Guest makes no progress for 20 s, he teleports or re-paths offscreen.
9. **Inventory shelter:** open the inventory or note with the Guest 2 m away for 60 s. Close it and confirm the outcome is consistent: either the tree paused or a catch is allowed right after.
10. **Practice/nights=0:** no "OF 0" card, no divide-by-zero, and the ending flow still works.
11. **Mobile onboarding:** a first-time tester on POCO with no instructions should hide, distract and survive one catch within 10 minutes. Record where they get stuck.
12. **Last strike:** the final catch plays the whisper, then Ending B, with no extra catch or replayed audio (20 Nov regression).
