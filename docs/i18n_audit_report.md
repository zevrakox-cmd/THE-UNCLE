# THE UNCLE — Urdu completeness audit

15 November 2026. Run with `python -X utf8 tools/i18n_audit.py --check`.

| Measure | Original dictionary, current scan | Current |
|---|---:|---:|
| Main strings entries | 752 | 1671 |
| Unique visible-text candidates | 1297 | 1297 |
| Missing Urdu | 901 | 0 |
| Placeholder-order errors | — | 0 |

The initial, narrower baseline found 492 missing strings across 829 candidates. The scanner was then expanded to legacy locale text, older lore dictionaries, achievements, items and dynamic UI-copy arrays. The table above compares both dictionaries against the same expanded candidate set; it does not compare incompatible scan totals. Authored bilingual note/bark fields count as existing coverage.

Original strings changed: **0**. Original key order preserved: **True**. Net main-dictionary additions: **919**. Existing dialogue/speaker entries were retained.

Scanned all 213 GDScript files under scripts/ and scenes/, plus player-text fields in data JSON. Comments, debug prints, resource paths and identifiers are excluded. Dialogue coverage uses actual CSV stem/Urdu pairs; note and bilingual JSON fields are counted separately. Phone/station fallback keys are also checked against the main dictionary.

## Missing translations

| English | Locations |
|---|---|
| None in the scanned candidate set | See machine-readable evidence for every source location |

## Presentation changes

- `intro_director.gd`: wrap three remaining literal subtitles with `I18N.sub_str`; preserve independent subtitle language/off settings. No cinematic logic, timing or numbers changed.
- `ending_card.gd`: localize titles, body, replay/input/share labels, clipboard summary and telegram STOP marker; apply Urdu font/direction in text constructors.
- `tutorial_overlay.gd`: bridge the older TranslationManager output into I18N; localize tutorial categories and control labels; apply Urdu font/direction.
- `game_manager.gd`: bridge legacy locale strings, ending/pause/save/achievement/held-item labels and localized formatting; resolve preformatted older item-feedback templates at presentation time.

## Text outside the permitted script-edit boundary

Urdu dictionary coverage does not make an unwrapped caller display Urdu. These remaining raw text assignments are handed to their file owners; no forbidden script was edited. Phone `_tr()` calls already use the phone's localization path. Numeric/clock/unit formats, translated formatting arguments, camera stamps and deliberate lettering inside fictional artwork are not automatically UI defects.

| Location | English / context |
|---|---|
| scripts/cinematics/jungle_road.gd:328 | GULSHAN ENCLAVE<br>1 km |
| scripts/cinematics/station_opening.gd:297 | MISSING |
| scripts/cinematics/station_opening.gd:297 | <br><br><br><br><br><br>BILAL AHMED, 17 |
| scripts/cinematics/station_opening.gd:297 | <br><br>?<br><br>BILAL AHMED, 17 |
| scripts/cinematics/station_opening.gd:297 | DAILY AWAZ |
| scripts/cinematics/station_opening.gd:297 | newspaper |
| scripts/cinematics/station_opening.gd:297 | N. NADEEM<br>40 L - PAID |
| scripts/cinematics/station_opening.gd:343 | CAM 01   13-11   20:21:07 |
| scripts/cinematics/station_opening.gd:373 | CAM 01   13-11   20:%02d:%02d |
| scripts/interactables/compass.gd:139 | COMPASS |
| scripts/interactables/map.gd:93 | THE HOUSE — ARHAM'S MAP |
| scripts/interactables/map.gd:135 | [E] — put the map down |
| scripts/interactables/watch.gd:93 | ACT 1 — ARRIVAL |
| scripts/interactables/watch.gd:105 | WED |
| scripts/interactables/watch.gd:151 | WED — the watch stopped once, at 2:13 |
| scripts/systems/captive_story_rooms.gd:223 | MISSING |
| scripts/systems/captive_story_rooms.gd:269 | ARHAM |
| scripts/systems/captive_story_rooms.gd:269 | FAMILY |
| scripts/systems/house_builder.gd:383 | WELCOME |
| scripts/systems/house_builder.gd:502 | PINK FLOYD<br>1985 |
| scripts/systems/house_builder.gd:1481 | amma & abbu — 1992 |
| scripts/systems/house_builder.gd:2208 | [broken] |
| scripts/systems/house_builder.gd:3748 | Arham |
| scripts/systems/house_builder.gd:3807 | JULY 14, 1998 |
| scripts/systems/house_builder.gd:3820 | ODD SOUNDS — LOCAL |
| scripts/systems/house_builder.gd:3876 | WISH YOU WERE HERE |
| scripts/systems/house_builder.gd:3964 | welcome |
| scripts/systems/house_builder.gd:4406 | MAMA<br>+ PAPA<br>+ ME<br><3 <3 <3 |
| scripts/systems/kitchen_appliances.gd:312 | END |
| scripts/systems/photo_gallery.gd:359 | PHOTO GALLERY |
| scripts/systems/photo_gallery.gd:409 | REFRESH |
| scripts/systems/photo_gallery.gd:419 | EXPORT ZIP |
| scripts/systems/photo_gallery.gd:429 | CAPTURE NOW |
| scripts/systems/photo_gallery.gd:442 | CLOSE |
| scripts/systems/photo_gallery.gd:483 | DELETE |
| scripts/systems/photo_gallery.gd:497 | BACK |
| scripts/systems/photo_gallery.gd:542 | No photos yet — press F9 in-game or click CAPTURE NOW |
| scripts/systems/photo_gallery.gd:544 | %d photo(s) — click a thumbnail for full size + delete |
| scripts/systems/photo_gallery.gd:654 | Exported to: %s |
| scripts/systems/photo_gallery.gd:656 | Export failed — gallery may be empty |
| scripts/systems/story_details.gd:245 | october |
| scripts/visual/cutscenes.gd:92 | The street was quieter, then. |
| scripts/visual/cutscenes.gd:355 | ending %s |
| scripts/visual/cutscenes.gd:482 | The street is empty. |
| scripts/visual/dream_sequences.gd:289 | MEMORY |

## Translation review

New interface copy, prompts, names, short passages and all 22 long legacy ending narratives were translated directly into Urdu. Longer archival lore passages were translated with Google Translate assistance and terminology/number checks; 4 further long lore passages were rewritten directly. The small local OPUS/M2M translation trials were rejected because they changed facts and were not merged. The remaining 57 assisted archival passages still need a fluent editorial read-through for literary tone and gender agreement. Zero missing dictionary entries is coverage evidence, not a claim of publication-quality proofreading. Legacy Tamil/Ravi material was translated as authored rather than silently rewritten into the newer Pakistani story.

## Runtime validation

The required parsecheck and Urdu station harness passed with exit0, no script errors and no shutdown leaks. Logs/results are under `evidence/content_finish_2026-11-15/`. The final station run was repeated after the engine was idle to avoid a concurrent run by the other agent. These checks do not exercise every ending or prove every Urdu layout on Android.

## Review boundaries

Dynamic strings, constructed text, translated formatting arguments, scene-authored text and branches not exercised by a runtime tour still require source review. Raw assignments are candidates, not automatically defects: some are already localized upstream or are symbols/numbers. The complete per-string locations, dynamic expressions and raw assignments are in `evidence/i18n_audit_current.json`. Existing translations are preserved; this tool never changes a game script or a translation.
