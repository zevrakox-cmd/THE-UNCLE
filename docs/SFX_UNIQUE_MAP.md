# SFX ownership map (loops, beds, breath, weather)

Rule: each sound has ONE owner. If a second system wants it, it asks the owner (calls / Engine meta). It never starts its own copy.
Written 15 Nov 2026 by Claude (audit plus fixes).

## Weather (rain, thunder, wind, lightning)

| Sound | Owner | Others (now silent) |
|---|---|---|
| Rain beds: outside, forest, window, inside, car, gutter | `scripts/world/storm.gd` (7 beds; mixed by area: outside / inside / car / cellar) | `weather.gd` stops when `storm_active` is set (**fixed**); `ambience_beds.gd` rain and rain_in are forced to -80 dB under the storm; the `audio_manager` `rain_window` loop is never started |
| Thunder plus lightning flash | `storm.gd` (3-player pool; streams **preloaded**) | `weather.gd` thunder and flash are off under the storm (**fixed**); `story_quest_director._start_rain` calls `Storm._strike` |
| Window rattle on a close strike | `storm.gd` `ItemSfxShim.rattle` | - |
| wet_asphalt shader parameter | `storm.gd` | `weather.gd` stopped writing it under the storm (**fixed**) |
| Main-menu rain and thunder | `scripts/ui/menu_storm.gd` (thunder **preloaded**) | - |
| Wind (captive house) | `captive_ambience.gd` | `audio_manager._wind` is never started, so the random_events wind boost has no audible effect |

## Room and night beds

| Sound | Owner |
|---|---|
| Crickets (Briar Lane) | `ambience_beds.gd` (muted under rain or the storm) |
| Crickets, clock, drip, hum (captive house) | `captive_ambience.gd` (crickets turned down to -21 dB under the storm) |
| Jungle silence, deep room drone | `night_audio.gd` |
| Enemy-proximity dread drone | `audio_manager._tick_dread_audio` (proximity only, so it does not compete with the room drone) |
| TV static | `audio_director.gd` |
| One-shot house noises (dog, iron, steps, creaks, bangs) | `horror_ambience.gd` (a new player per event, freed when it finishes) |
| Random events | `random_events.gd` via `Audio.play_sfx`; all `*_PATH` streams are **warmed on a thread in `_ready`** |

## Breath

| Sound | Owner |
|---|---|
| Continuous breath that follows fear, held breath, exhale | `scripts/player/fear_breath.gd` |
| Gasp after holding the breath too long; stamina breath | `player_controller._play_heavy_breath` (a one-shot, at most every 1.8 s; the stamina breath is skipped while FearBreath exists) |
| Cutscene and sleep breaths | `cutscenes.gd`, `sleep_sequence.gd` (scripted one-shots only) |
| `audio_manager` "breath_own" loop | dead code: no player is registered for it |

## Stall sources fixed

- `storm.gd`: thunder `.ogg` files were loaded on every strike; they are now preloaded in `_ready`.
- `storm.gd`: a full-tree `find_child("WorldEnvironment")` ran every frame when there was no sky shader; it now runs every 2 s.
- `menu_storm.gd`: thunder is preloaded.
- `random_events.gd`: about 23 event sounds were loaded on first use mid-play; they are now warmed by a threaded load at start.

## Still open (low risk; check only if the developer hears a problem)

- `police_car.gd:119,129`, `escape_house.gd:887,1671`, `story_quest_director.gd:4074` and `audio_manager.gd:1335,1357,1849,1883` create players with no visible `queue_free`. Check that each is a reused member rather than a leak.
