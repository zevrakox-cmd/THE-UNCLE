# Task for Codex / GPT-6.1 Sol (extra-high thinking): Urdu completeness + hard-coded English

Project: THE UNCLE, Godot 4.7.2 GDScript horror game at `G:\Games For Playstore\the-uncle`. Reply in English.
How translation works: `scripts/systems/i18n.gd` - `I18N.t(english)` looks the English string up in
`data/i18n_ur.json` "strings" (UI language Urdu); dialogue subtitles by voice stem in "dialogue"; speakers in
"speakers"; note texts come from `data/notes.json` title_ur / text_ur (merged at load). `I18N.tf(template, args)`
translates the template, then formats.

## Part 1 - every shown English string has Urdu
1. Write `tools/i18n_audit.py`: scan all `scripts/**/*.gd` and `scenes/**/*.gd` for string literals passed to
   `I18N.t(`, `I18N.tf(`, `set_objective(`, `show_subtitle(` (3rd/2nd arg = text), `_say(`, `set_meta("prompt", `,
   `_create_interactable(` (prompt arg), `push_message(` (text arg), `add_note(`, `offer_replies(` (array items),
   `_set_subtitle(`, `_show_result_card(`, Label `.text =` assignments with literals; plus JSON data files that hold
   player-visible English (`data/*.json`). Report every English string with no entry in "strings" (or dialogue /
   notes) - ignore debug prints and identifiers.
2. Add natural Pakistani Urdu for every missing one to `data/i18n_ur.json` "strings" (load + add + dump with
   `ensure_ascii=False, indent=1` - exactly the file's current format; never reorder or rewrite existing entries).
   Keep `%s` / `%d` placeholders in the same order. Keep names (Arham, Nadeem, Farhan, Gulshan Enclave, Briar Lane)
   in Urdu script.
3. Output `docs/i18n_audit_report.md`: counts before / after, any string you could not decide.

## Part 2 - English that bypasses I18N
Find player-visible text that is NOT passed through `I18N.t()` / `I18N.tf()` (e.g. the radio newsreader subtitle and
"Arham: That's comforting." in `scripts/cinematics/intro_director.gd`, result-card texts, any `.text = "..."` in UI)
and wrap it, adding the Urdu. You MAY edit ONLY these files for Part 2:
`scripts/cinematics/intro_director.gd` (string wrapping only - do not change any logic, numbers, or functions),
`scripts/ui/*.gd` except `scripts/ui/phone_ui.gd` and `scripts/ui/settings_menu.gd`, `scripts/systems/game_manager.gd`,
`scripts/systems/dialogue_database.gd`, `scenes/ui/*.gd`.
Do NOT edit any other script (another agent works on them). Do NOT commit.

## Checks
Godot: one process at a time (check no `Godot_v4.7.2*` process runs first). Then run
`python tools/run_godot_check.py parsecheck res://debug_tools/c1_harness.tscn --timeout 200 --args parsecheck`
and `python tools/run_godot_check.py station res://debug_tools/c1_harness.tscn --timeout 700 --args station ur`
- both must report no `SCRIPT ERROR`. Report what you changed.
