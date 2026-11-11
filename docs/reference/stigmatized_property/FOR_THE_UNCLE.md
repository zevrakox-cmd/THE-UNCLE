# FOR THE UNCLE — what to copy from the reference (Stigmatized Property)

Source: `Qwen_4_Max+MiniMax.md` (full-video contact sheets + measured audio; confidence-tagged) is the base. `GEMINI_4_ARGON_REVIEW.md` is used only for story detail and is NOT verified (it contradicts Qwen on jump-scare count and shrine count). Read this file first; open the long reviews only for a specific timestamp.

## What the reference does (the proven formula)
1. ~30 min, 2 endings (bad = possessed card, good = saved but the friend is erased from everyone's memory). The horror lands in the epilogue text, not a monster.
2. ONE true jump scare (silence floor ~-55 dB -> burst ~+40 dB -> hard cut to black, at 28:35, 9 s after a corrupted-photo beat). Everything else is dread: static figures that are gone when you look back (presence -> absence), a blackout, an empty peephole held ~19 s, a blood pool, a corpse.
3. Silence is the main instrument: 3-6 s near-silent windows before reveals; hard audio dropouts; no continuous music score.
4. Practical-light only (lamps, vending machines, streetlamps), cold-blue exterior vs warm interior, one blown-out highlight per room, no volumetric fog.
5. Diegetic objectives: inner-monologue subtitles, torn-page count, notes, a world marker. No quest log/minimap.
6. Calm middle (~7 min of fetch chores) with only ambiguous low-key shapes, then a dense cluster at the end.
7. Toggleable grain/head-bob; crisp 2D text over a low-res 3D view.

## Where THE UNCLE stands (status as of this commit)
| Rule | THE UNCLE | Action |
|---|---|---|
| Low-res PSX + crisp UI | PSX shader + settings exist | keep |
| Grain / head-bob toggles | exist in settings (`psx_effects`, `settings_menu`) | verify they persist |
| Diegetic objectives | persistent dimmed objective text (alpha .68) | keep dim; consider fading after 8 s unless Tab |
| Presence -> absence | window figure, menu diorama Uncle, hallway Uncle | add 2-3 static "seen once, gone on look-back" figures in the calm middle (dining -> upstairs) |
| Scare budget | `scare_scheduler` + `horror_ambience` (intervals already doubled) | cap loud stingers to ~3 per act; keep one earned jump scare per act |
| Engineered silence | ambience ducks only for voice | add a `Audio.silence_window(seconds)` that drops ambience/music to near-silence 3-6 s before scripted reveals (window figure, hallway, catch) and a hard cut after the stinger |
| One-two punch | catch = grab + red flash + fade (this commit shows the grab) | precede the catch with a 2-3 s silence and end on a hard cut to black |
| No continuous music | act themes play | lower music to near-silence in calm exploration; stingers only |
| Epilogue twist | endings A-D exist | make the good ending bitter: a short black-screen text epilogue about what was lost/erased |
| Short runtime / hard cuts | ~ok | keep transitions as cuts/fades, no long animations |

## Do / Don't
- DO make every scare a build -> silence -> burst -> hard cut. DON'T add random loud noises.
- DO show a figure under-framed first (tiny/backlit), anchored, never chasing in calm sections.
- DO let the player stare at nothing (empty peephole/window) for 10+ s once per act.
- DON'T stack stingers closer than ~2 min outside the finale; DON'T add a quest log.
- DO keep one clear "bait" economy/fetch loop in the calm middle so chores carry story (THE UNCLE: food, key, cellar key).

## Next implementation steps (in order)
1. `Audio.silence_window()` + use before window figure, hallway Uncle, catch.
2. Presence->absence figures (2-3) in the calm middle.
3. Cap stingers per act in `scare_scheduler`.
4. Bitter epilogue text for the good ending.
