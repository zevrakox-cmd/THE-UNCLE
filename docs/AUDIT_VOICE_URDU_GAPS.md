# Audit: lines with no voice file, and text with no Urdu translation

Made by `python tools/audit/voice_and_urdu_gaps.py` (static: reads the scripts, `assets/audio/voice_final` and
`data/i18n_ur.json`; no Godot).

## No voice file (2)

| Script | Stem | Speaker | Line | en | ur |
|---|---|---|---|---|---|
| story_quest_director.gd | `aarav_hungry_v3` | Noor | Half past eleven. Hardly touched that meat. Tasted sweet. I'll get something from the fridge. Then sleep. | yes | **no** |
| story_quest_director.gd | `aarav_cellar_key_v3` | Noor | A brass key. Says Cellar on the tag. | yes | **no** |

## No Urdu translation (1)

| Script | Kind | English |
|---|---|---|
| story_quest_director.gd | subtitle | \ |
