# Prompt for Hydrogen: the parts of the 16 Nov voice prompt that are still open

Paste everything below the line into Hydrogen.

---

Good work on the 50 new lines and the diary reading: they are committed (1e6a050) and play in the game. Four parts of
`docs/prompts/HYDROGEN_PLAYTEST_VOICE.md` are still open. Same rules as before (keys from environment variables only,
no commits, one Godot process at a time, CC0 / MIT / CC-BY sounds logged in `docs/ASSET_LICENSES.md` and
`assets/licenses/GAME_CREDITS.txt`, don't touch `scripts/`, `scenes/` or `default_bus_layout.tres`).

## 1. Re-voice Noor everywhere (section 2 of the first prompt)
Every `speaker == "Noor"` entry in `data/voice_v2_script.json` with action `KEEP` or `FIX_LORE`, plus `aarav_arrive_1`,
`aarav_arrive_2`, `aarav_arrive_3` and `aarav_comforting`. You did 10 of them; do the rest. Same stems, same cast
(`flux-cole-en` / `flux-rahul-hi`), natural, tired, scared when the scene is; no newsreader cadence, no doubled words.
Pure spoken Pakistani Urdu, as in your humanized pass.

## 2. The petrol station (section 3)
Re-voice `station_attendant_1`, `station_attendant_2`, `station_attendant_3`, `station_attendant_4`, `aarav_station_reply`
and `aarav_station_after` (text: `scripts/cinematics/station_opening.gd`, around line 730). The attendant: an older
Pakistani man, friendly, then uneasy on "Don't stop in the forest." Tight takes (≤ 0.15 s silence each end). List each
file's length in the report.

## 3. Footsteps (section 5)
5 takes per surface - wood, tile, carpet, concrete, grass, wet - at `assets/audio/footsteps/<surface>/step_01.ogg` …
`step_05.ogg`, and 3 softer crouch takes `crouch_01.ogg` … `crouch_03.ogg`. Mono ogg, ≤ 0.35 s, dry, -18 LUFS.

## 4. Six sound effects (section 6) - the game already plays each one as soon as the file exists
- `assets/audio/sfx/escape/padlock_open.ogg` - a small brass padlock opened with a key
- `assets/audio/sfx/escape/toolbox_open.ogg` - a metal toolbox lid
- `assets/audio/sfx/escape/drawer_locked.ogg` - a desk drawer rattling, locked
- `assets/audio/sfx/house/sofa_pat.ogg` - a hand patting a sofa cushion twice
- `assets/audio/sfx/house/stairs_creak_down.ogg` - a heavy man coming down old wooden stairs (~4 s)
- `assets/audio/sfx/house/bulb_pop.ogg` - a tube light bursting, glass tinkle

## Done when
All files exist at those paths, `python tools/voice_v2_rules_test.py` passes, you ran
`Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` once (only when no other Godot runs), and
`docs/HYDROGEN_PLAYTEST_REPORT.md` lists every file with its length and source / licence.
