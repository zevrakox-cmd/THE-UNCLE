# Prompt for Hydrogen: three small voice jobs (16 Nov)

Same rules as before (keys from environment variables only, no commits, one Godot process at a time, don't touch
`scripts/`, `scenes/` or `default_bus_layout.tres`). Same cast, same loudness (-16 LUFS, ≤ -1 dBTP, ≤ 0.15 s silence).

1. **Urdu takes for two older lines** (they play in English in Urdu mode now): `aarav_hungry_v3`, `aarav_cellar_key_v3`
   → `assets/audio/voice_final/ur/<stem>.ogg`. Text: `scripts/systems/story_quest_director.gd` (search the stem).
2. **The empty-container lines** in the captive house (Noor, whispered, scared, close): every line in `EMPTY_LINES` in
   `scripts/systems/escape_house.gd` (23 lines). Their Urdu text is already in `data/i18n_ur.json` (`strings`, key = the
   English line). File names use the escape bark rule: `esc_` + the first seven words, lower case, letters and digits
   only, joined by `_` (e.g. "Rotten milk. A smell like a drain." → `esc_rotten_milk_a_smell_like_a_drain`). English and
   Urdu, in `voice_final/en`, `voice_final/en_dg` and `voice_final/ur`.
3. Run `python tools/audit/bug_hunt.py` afterwards: the "no Urdu voice" rows must be gone. Then `--import` once (only
   when no other Godot runs) and report the files in `docs/HYDROGEN_PLAYTEST_REPORT.md`.
