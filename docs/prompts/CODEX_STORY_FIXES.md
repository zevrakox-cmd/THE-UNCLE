# Task for Codex / GPT-6.1 Sol (extra-high thinking): story bugs, holes, consistency, engagement beats

Project: THE UNCLE, Godot 4.7.2 GDScript horror game at `G:\Games For Playstore\the-uncle`. Hero: Noor
(Noor-ul-Arafat Lashary Baloch); uncle: Chachu Nadeem; police: Sub-Inspector Farhan Ali. Reply in English. Do NOT
commit. One Godot process at a time. Run this AFTER `CODEX_BLOCKERS_UI.md` is finished (same files). Read
`docs/GAP_LIST.md`. sqd = `scripts/systems/story_quest_director.gd`; line numbers are approximate.

## 1. Bugs that break the journey
- Skipping the drive (`scripts/cinematics/intro_director.gd` `_skip_to_night_card` ~1096-1120) leaves Noor at the
  petrol station: on skip, run the same placement as `_seamless_exit` (~1012-1030) so he stands at Briar Lane with the
  right objective; remove the old "BRIAR LANE / An Ordinary Evening" card (~1204, 1217).
- Practice mode: Chachu invisible but hunting - `captive_chapter.gd` (~653) must not re-enable him in Practice; Practice
  must not count nights (sqd ~2783).
- The front door "chained from outside" still opens: lock it at the 3:07 blackout (`house_door.gd` `lock_for_blackout`
  is never called; sqd ~1807 re-enables it).
- The cellar key: put it in the objective ("Find the cellar key - Chachu's room") and do not auto-fire the crash before
  Noor has it (sqd ~2939-2941, 2600-2603).

## 2. Endings
Each escape gets its own epilogue and title card (sqd `ENDING_*_LINES`, the title at ~4298; set `_ending_lines` in
`escape_house.gd` `_start_car` / `_use_door` and the gate ending in `captive_chapter.gd`): gate, side door, car,
police, caught (B). The escape is from a forest house, not Briar Lane / "the street" - fix the epilogues
(sqd ~2786-2803, `escape_house.gd` ~1406). Keep the police ending lines (already written).

## 3. Consistency
"Uncle" -> "Chachu" in prompts / objectives / the speaker name shown in subtitles (keep internal ids). Dadi's diary
(`secret_room.gd` `_read_diary`) signs "- Ammi" -> "- Amma" (Dadi), and make it consistent with where Dadi's house is
(decide one: the captive house IS Dadi's old house in the forest - then Noor's station note must not say Briar Lane is
Dadi's house). Who called whom (sqd ~936 vs `station_opening.gd` ~581) and Ammi in Ending A vs "your mother reported you
missing" - make one coherent version. The cellar box's "a boy, fourteen" / the schoolboy flyer must match one missing
person (Bilal, 17) - or add a fourth victim on the family wall. Update `data/i18n_ur.json` for every changed string.

## 4. Pay-offs (small, buildable)
- The unknown number = Sana's phone: in the captive house, Sana's cracked phone lies with her things on the family wall
  (`captive_story_rooms.gd`); reading it shows the texts Noor received. Use `escape_items` / a note via `Game.open_note`.
- "Mutton from the cold room": a padlocked chest freezer in the cellar on the walk to the box (a prop + a line).
- Imran's electrician tool bag + a note at the fuse box (`escape_house._build_fuse_box`).
- Noor's own photo pinned to the empty slot on the family wall after the first catch (`on_caught`).
- Chachu taunts with what he learned (`hunter_memory.gd` last_hint -> `scripts/ai/chacha_voice.gd` barks / subtitles):
  "Not the car again, beta.", "The gate is mine, Noor." (text + Urdu; voice later).
- The phone is a risk: Farhan's buzz makes noise (`escape_house._tick_police` -> `_noise`, small radius).
- Captive sub-objectives instead of one line for an hour: after the first gate try show what is missing
  ("The gate needs power.", "A chain... cutters."), never a map marker.
- Eat-or-refuse at the microwave (sqd `_on_oven_retrieve`): two prompts; eating = a slower, blurred first minute in
  the captive house (`scripts/fx/sleep_sequence.gd` / a camera blur flag); refusing = Chachu notices ("You didn't eat.").

## 5. Remove legacy leftovers from play
Ravi-era "— R" notes in `scenes/environment/house.tscn` (~136-163) disabled; the grandma lullaby hum
(`guest_ai.gd` ~1075, `audio_manager.gd` ~15) and the per-run Guest size / colour variants (`guest_ai.gd` ~2716-2738)
off for Chachu; "breath_guest" on first torch-off (`scripts/visual/cutscenes.gd` ~258) -> Noor's own breath;
NG+/Challenge/Leaderboard autoloads not shown in menus if not playable.

## Files you may edit
`scripts/systems/story_quest_director.gd`, `scripts/cinematics/intro_director.gd`, `station_opening.gd`,
`scripts/systems/captive_chapter.gd`, `escape_house.gd`, `secret_room.gd` (text only), `captive_story_rooms.gd`,
`phone_story.gd`, `scripts/ai/hunter_memory.gd`, `chacha_voice.gd`, `scripts/enemy/guest_ai.gd` (only the items
named), `scripts/interactables/house_door.gd`, `scripts/visual/cutscenes.gd`, `scripts/fx/sleep_sequence.gd`,
`scenes/environment/house.tscn` (note nodes only), `data/*.json`, `docs/**`. Nothing else.

## Checks
parsecheck, `secretcheck`, `station` harness modes (see `tools/run_godot_check.py`) - no SCRIPT ERROR. Report changes.
