# Blockers and story pass — 15 November 2026

## Execution order

1. Complete CODEX_BLOCKERS_UI.md, then validate it.
2. Apply CODEX_STORY_FIXES.md to that checked implementation.
3. Check compilation, secret room, station, and targeted story branches.

## First pass completed

- Stage-26 periodic and progress-triggered autosave, queued until StoryCheckpoint.can_save permits it; application-pause save.
- Stable rounded hinge keys, legacy door fallback only when counts match, triggered bucket persistence, re-equipped shotgun without duplicate gun creation.
- Android Back closes phone/bag/number lock/note/settings first; main-menu subpanels accept ui_cancel.
- Sprint/crouch/torch settings wired, persisted mouse/touch sensitivity and gyro opt-in, mobile controls preferences, scaled subtitle/objective text and small UI fonts, matched brightness ranges.
- Seven-second sprint with recovery delay, limited held breath with audible gasp, double-back/X quick turn and contextual Q/E lean (Q still throws while carrying; E still interacts at a target).
- Release fences for debug controls and server-puzzle HTTP startup.
- Shader parameter value cache, bounded node discovery, shadowless spill/Low torch/mobile Medium torch, no mobile inventory MSAA, CPU/unshaded mobile dust. Atmosphere edits confined to dust.

Validation: parsecheck passed; secretcheck GL Compatibility passed with no errors/leaks. Forward+ secretcheck had no SCRIPT ERROR, but reported the existing light indexing engine error. The external functional suite finished with zero assertion failures, including a real title-menu Continue, but its wrapper rejected reflection-probe cleanup leaks. Those renderer resources are owned outside this brief. Failed earlier suite attempts are retained in the external task history; final assertions supersede their test-cast/timing problems.

## Story implementation plan

- Share normal/skip arrival placement; protect Practice and the 3:07 front-door lock; gate the crash on the cellar key.
- Select gate, side-door, car, police and caught epilogues and titles at their terminal triggers.
- Keep Noor and Chachu display names; Dadi/Amma signs her diary; align the forest-house history, family calls and Bilal age 17.
- Add Sana phone evidence, the chained freezer, Imran tool bag, the post-catch Noor portrait and learned-route taunts; make phone notifications audible to the hunter.
- Offer explicit eat/refuse buttons. Persist the decision through the already serialized microwave state; eating causes a bounded first-minute movement/blur effect in captivity, refusal gets a later reaction.
- Disable the old R notes and Chachu's legacy hum/size/tint variations; verify unfinished modes are absent from the menus.
- Translate every added/changed display string into Urdu. New dialogue without a matching recording remains text-only and is listed for a later voice pass; never play contradictory older audio.

## Story pass completed

- A3: normal exit and drive skip share placement beside the aligned parked car. Skip consumes cancel so Pause does not also open; the knock objective is reinstated after the launcher's callback. The obsolete arrival card is blank/bypassed.
- A4: Practice keeps the captive hunter hidden with process/physics disabled and never spends a night.
- A5: the 3:07 front-door seal closes collision immediately, survives checkpoint reconstruction and blocks open/toggle/legacy escape interactions.
- The downstairs crash waits for the cellar key; the objective explicitly sends Noor to Chachu's room.
- Five terminal selections: gate **A / The Open Gate**, caught **B / Family Stays**, side door **C / Through the Trees**, car **D / No Looking Back**, police **E / The Last Bar**. Car commitment also blocks late catches and saving during the departure.
- Canon: Chachu's address is Briar Lane; the captive forest house belonged to Dadi. Ammi called him on Sunday and he called back that evening. Ammi remembers Noor and waits for him. Bilal is 17, a schoolboy doing evening deliveries. His lifted school ID is reprinted at runtime with that identity and the existing Bilal portrait; the unrelated Daniyal source texture stays untouched. Dadi signs her diary Amma.
- Sana's cracked phone and readable outbox identify the unknown number. A locked freezer pays off the cold-room line. Imran's empty tool bag, cable offcuts and work note sit at the breaker.
- After the first captive catch, the empty wall pin gets Noor's portrait, rendered once from his existing model; Continue reconstructs it from the catch count. The readable Polaroid note changes with it. The police epilogue keeps its original lines except the face count changes to four after a catch.
- Hunter memory chooses new car/gate/side-door/hiding taunts. Farhan's notifications emit a small noise event. Gate inspections update text subobjectives without adding a marker.
- The microwave offers Eat / Leave untouched, supports Back without silently selecting, pauses the world and saves the decision through microwave states 10/11. Eating applies 22% slower walking/sprinting and a mild blur for 60 playable seconds in captivity; remaining time is saved and speed fully restores. Reduce Motion omits the blur. Refusal gets Chachu's later reaction. Reactions wait until the wake-up/phone captions finish.
- Legacy Note4/Note6/Note15 are disabled with disabled collision shapes. Chachu keeps authored size/materials and breath instead of the legacy hum. First torch-off plays Noor's recorded breath. Current menus already omit NG+/Challenge/Leaderboard; their unused autoload APIs were preserved.
- Large phone captions clear visible touch targets; compact Urdu retains I18N's size factor. The optional speaker header yields before dialogue shrinks. Modal screens hide captions/objectives. The redundant Original/Deepgram voice picker was replaced by truthful cast information; the stored setting remains compatible.

## New/internal API and director wiring

Everything is wired automatically; no cinematic director call is needed for this pass. Existing phone methods/signals/variables remain intact.

- `StoryQuestDirector.request_story_checkpoint()` queues a safe progress save. Call it if a future system adds a new progress mutation outside the existing escape capture.
- `StoryQuestDirector.select_escape_ending(route_id)` accepts `gate`, `door`, `car`, `police`, `caught`; all current exits call it.
- `Player.quick_turn()` and InputMap actions `quick_turn`, `hold_breath`, `lean_left`, `lean_right`. Defaults: X/double back, Space while hidden, contextual Q/E. Q keeps throwing when carrying; E keeps nearby interaction. Actions appear in PC bindings; touch has held breath and quick turn.
- `CaptiveTraps.capture()/restore()` persist spent bucket traps by type/rounded position. Glass and floorboards remain repeatable hazards by design. Door captures now use rounded hinge keys. Old index captures apply only when counts match, avoiding a neighbour-state restore.
- A11y persists `mouse_look_sensitivity`, `touch_look_sensitivity`, `gyro_look`. `Game.cached_group()` supplies bounded world-node discovery.
- `CaptiveStoryRooms.on_caught()` and `SleepSequence.make_drowsy_overlay()` are called by the captive chapter.

## New spoken lines awaiting the next audio pass

This brief permits script/data/text edits, not replacement voice assets. These lines currently use captions with complete Urdu, rather than contradictory old recordings:

| Character | English source / cue |
|---|---|
| Noor | Chachu? It's Noor. (the porch call remains caption-only) |
| Noor | Shoes. A school ID. Bilal Ahmed... seventeen. (replaces the old spoken age fourteen) |
| Noor | Just a few mouthfuls. Then bed. |
| Noor | No. I'm not eating this. |
| Noor | My legs... that food. I should have listened. |
| Noor | A padlock on a freezer. 'Mutton from the cold room'... Don't open it. Just go. |
| Noor | It's open... the trees. Go. Now. |
| Chachu | You didn't eat. |
| Chachu | Not the car again, beta. / `cc_memory_car` |
| Chachu | The gate is mine, Noor. / `cc_memory_gate` |
| Chachu | That side door again? I know, beta. / `cc_memory_door` |
| Chachu | I remember where you hide. / `cc_memory_hide` |

The four memory rows in `data/chacha_barks.json` have `voice_pending: true`. Their missing OGGs never get loaded. The corrected Bilal line takes an explicit caption-only path. Existing audio, bus layout and prior voice backups were retained.

## Validation

| Check | Result |
|---|---|
| parsecheck / story_parsecheck | Passed, no script/runtime errors or leaks. |
| secretcheck, GL Compatibility, before and after story changes | Passed, zero failures, no script/runtime errors or leaks. |
| Captive functional suite + real title-menu Continue | Zero assertion failures: periodic/queued safe saves, trap keys, door removal, shotgun, Back, settings, breath and shadow policy. Wrapper still reports reflection-probe cleanup leaks during scene cycling. |
| Story branch functional suite | Passed: five ending selections, door lock, key gate, disabled notes, meal branches/snapshot/timer, Practice, Sana note reader, Imran bag, portrait, learned taunt and post-catch police count. |
| Skipped-drive handoff | Passed through real pump exit/car entry and cancel: driveway position, objective, camera and control restored. |
| phoneui | Passed at 1280x720 and 2400x1080, English and Urdu. |
| Large-caption + inventory bounds | Passed at both sizes/languages; no overlap with visible buttons, caption remains on screen. |
| station, GL Compatibility | Passed, zero failures, no script/runtime errors or leaks. |
| station, Forward+ | Reached `failures=0 station=done`, no SCRIPT ERROR; wrapper failed on the existing engine error `BUG, indexing did not unpair geometries from light`. This is not a clean Forward+ pass. |
| Physical school ID, English / Urdu | Passed: the lifted card uses Bilal, 17, and his existing portrait. Both rendered cards were visually checked. |
| Portrait framing | Rendered and visually checked from the current Noor model; clean standalone check. |
| New display-string audit | Zero new source display strings missing from the Urdu table. Changed JSON parses. Native Urdu proofreading remains recommended. |
| Ownership / whitespace | Non-note house scene bytes preserved against its immediate pre-edit copy; atmosphere edits only affect dust; existing top-level methods preserved; `git diff --check` passed. |

The bus file SHA256 remains `69290cb8ca319416a2b8982e702326a5fe0b67ed7c2489df7304c4ad9b19d527`. No editor GUI, export-config changes or commits.

Checks and screenshots are under `evidence/shots/` (`*.result.json` and matching logs). External functional suites and task snapshots are under `G:/Games For Playstore/_task_backups/blockers_story_20261115/`. The source/data file inventory and hashes are in `docs/blockers_story_manifest_2026-11-15.json`. `night_audio.gd` has no original task-start snapshot; its small cache edit was reviewed against the pre-edit tool read.

## What still needs a device / full play-through

- Android Back gesture, suspend/kill/Continue, haptic strength, gyro axes and touch ergonomics on a physical phone; desktop QA emulation does not prove Android behaviour.
- A release build to exercise the non-debug fences; the code paths were audited, while these Godot checks use the debug console executable.
- A complete manual traversal of each escape route and both dinner branches. The automated checks above cover state, UI and selected transitions; they do not claim five uninterrupted full play-throughs.
- The renderer owner needs to address the Forward+ light-indexing error and Continue-cycle reflection-probe cleanup. No lighting, probe, bus or unrelated scene changes were made to hide those diagnostics.

## Suggested in-game checks

1. New game: skip the drive after the station, then knock at Chachu's house.
2. Change hold/toggle controls, mouse sensitivity and subtitle size; repeat in Urdu. On Android, test touch sensitivity, gyro, large buttons and haptics.
3. Try both microwave choices. In captivity, verify eating slows/softens the first minute and refusal gets Chachu's reaction.
4. Take/search items, open barriers/fuse/bookcase/cabinet, wait for the safe save indicator, then Continue. Check doors, bucket traps, inventory, weapon and police progress.
5. Use Back from phone, bag/combine, number lock, notes, settings and main-menu subpanels. Each closes/cancels its top state first.
6. Hide and hold Space/the breath button for eight seconds. Try X/double-back and contextual Q/E; sprint should last about seven seconds.
7. Read Sana's phone, Imran's note and inspect the freezer. After a catch, revisit the wall; repeated exit habits should produce the matching taunt.
8. Finish via gate, side door, car, police and catches; confirm the distinct title/epilogue.


## Changed files

- `scripts/systems/story_quest_director.gd`
- `scripts/systems/game_manager.gd`
- `scripts/systems/captive_doors.gd`
- `scripts/systems/captive_traps.gd`
- `scripts/systems/escape_house.gd`
- `scripts/systems/captive_chapter.gd`
- `scripts/player/player_controller.gd`
- `scripts/player/fear_breath.gd`
- `scripts/ui/accessibility.gd`
- `scripts/ui/settings_menu.gd`
- `scripts/ui/mobile_controls.gd`
- `scripts/ui/phone_ui.gd`
- `scripts/ui/inventory_menu.gd`
- `scripts/ui/psx_effects.gd`
- `scripts/systems/mod_loader.gd`
- `scripts/systems/horror_ambience.gd`
- `scripts/audio/night_audio.gd`
- `scripts/systems/atmosphere.gd`
- `scenes/ui/main_menu.gd`
- `scenes/ui/first_run.gd`
- `scripts/cinematics/intro_director.gd`
- `scripts/cinematics/station_opening.gd`
- `scripts/systems/secret_room.gd`
- `scripts/systems/captive_story_rooms.gd`
- `scripts/systems/phone_story.gd`
- `scripts/ai/hunter_memory.gd`
- `scripts/ai/chacha_voice.gd`
- `scripts/enemy/guest_ai.gd`
- `scripts/interactables/house_door.gd`
- `scripts/visual/cutscenes.gd`
- `scripts/fx/sleep_sequence.gd`
- `scenes/environment/house.tscn`
- `data/i18n_ur.json`
- `data/chacha_barks.json`
- `data/notes.json`
- `data/phone_strings_ur.json`
- `data/station_strings_ur.json`
- `docs/BLOCKERS_AND_STORY_WORK_REPORT.md`
- `docs/blockers_story_manifest_2026-11-15.json`
- `docs/GAP_LIST.md` (status banner; original audit retained)
