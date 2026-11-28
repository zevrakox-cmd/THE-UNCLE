# 09 - Saves and Checkpoints: Robustness Review

Scope: a read-only code review done 2026-11-27. Nothing was run. Line numbers are approximate.

## 1. Current state

| Area | File | Notes |
|---|---|---|
| Run saves | `scripts/systems/save_manager.gd` | `user://saves/slot_0..3.json`. Slot 0 holds the quick, auto and death saves; slots 1-3 are manual. `CURRENT_FORMAT_VERSION := 3` (l.67). |
| Atomic write | `save_manager.gd` `write_atomic_json` (l.575) | Writes `.tmp`, flushes, re-parses the tmp, copies the current primary to `.bak`, then calls `rename_absolute(tmp, path)`. If the rename fails it restores from `.bak`. |
| Read | `read_slot` (l.609) | Tries the primary, then `.bak`, and validates each with `is_valid_save` (l.618): shape, finite vectors, story stage 0..26 but not 25. |
| Rolling backups | `backup_slot` / `restore_backup` (l.884-970) | Per-slot backup history. Called only after `quick_save` and `save_to_slot`, never after `auto_save`. Uses plain `FileAccess` writes that are not atomic. |
| Story snapshot | `scripts/systems/story_checkpoint.gd` | `capture`/`restore` save the flags, proxies, props, actors, respawn points, ammo and captive state. Inner `version: 1` is checked strictly in `restore` (l.55). `can_save` (l.13) blocks saving during cine_lock, hiding, a catch, a playing voice line, an ended game, a hunting guest (state 2), and inactive captive at stage 26. |
| Autosave triggers | `scripts/systems/story_quest_director.gd` ~l.285 | A settle timer runs: 3 s after entering a stage, 0.4 s after a pickup. It calls `auto_save()` and shows the indicator. A second trigger is in `game_manager.gd` ~l.7108, on `NOTIFICATION_APPLICATION_PAUSED` (Android background); the `qa-no-autosave` arg skips it. |
| Death save | `death_save` / `clear_death_save` (l.816) | Overwrites slot 0 without checking `_story_can_save`. No callers were found, so this is dead code. |
| Load / Pause "Load Last Checkpoint" | `game_manager.gd` quickload ~l.760, `_apply_quickload` l.772 | If the save has `story`, it sets `SaveManager.pending_story_restore` and reloads `house.tscn` through the loading screen. `story_quest_director.gd` l.233 consumes it. Saves without a story key call `apply_save` in place. |
| Continue | `scenes/ui/main_menu.gd` l.318, l.836 | The button is enabled only if `read_slot(0)` returns a dictionary. On press it calls `reset_run`, sets `pending_load_slot = 0` and resets the night. |
| NG+ / meta | `scripts/systems/ng_plus.gd` `_save` l.400 | Plain `FileAccess.WRITE` + `store_string`. No tmp file, no `.bak`, no version key. `_load` silently ignores bad JSON. |
| Settings | `scripts/ui/accessibility.gd` (autoload `A11y`) | `ConfigFile.save("user://settings.cfg")` (l.391), debounced by a timer. The write is not atomic and has no backup. |
| Cloud backup | `export_presets.cfg` l.69 | `user_data_backup/allow=false`, so Android Auto Backup is off. A device change or reinstall loses every save. A separate `cloud_path` folder (save_manager l.1182) is local only. |

## 2. Risks (highest first)

1. **Pause "Load Last Checkpoint" restore is unproven (known open issue).** It depends on a full scene reload plus `StoryCheckpoint.restore` rebuilding presentation by hand for each stage: lights and rain at 15+, stealth at 21-24 and 26, cellar lid and padlock at 22+, a captive at 26. Every stage-specific side effect that is not covered here (scripted actors, audio, timers, one-shot triggers) is lost or replays.
2. **Gaps in format migration.** `is_valid_save` rejects any version above current and accepts anything at or below it. No migration code exists, so a v1/v2 file with missing keys passes validation and then gets default values. `story.version` must equal 1 exactly, so any future snapshot bump makes old saves fail to load (`restore` returns false) instead of migrating them.
3. **Android kill during save.** On Android the PAUSED notification can be the last callback before the process is killed. The autosave there is synchronous, which is good, but `fa.flush()` is not fsync, and `copy_absolute` to `.bak` followed by the rename takes three file operations. If the kill lands between the copy and the rename, `.tmp` is orphaned and the primary is the old one; that is safe but stale. Nothing deletes a stale `.tmp`.
4. **The primary and `.bak` can both be the same bad state.** If a valid but logically broken save is written (for example captured mid-transition, and `can_save` misses a case), the next save copies it into `.bak`. Only manual and quick saves get rolling backups.
5. **Slot 0 is overloaded.** Autosave, quicksave, the dead death_save and Continue all use slot 0. An autosave silently replaces a quicksave the player made on purpose.
6. **`apply_save` order bug.** It calls `restore_difficulty(data)` before the `typeof(data)` check (l.652). The function is typed `Dictionary`, so this is low risk, but it is a sign the code was not reviewed carefully.
7. **NG+ and settings files have no protection.** A truncated `ng_plus` file wipes endings and unlocks without any message, which is the most painful kind of loss in a multi-ending game. A truncated `settings.cfg` resets accessibility options (subtitles, gentle scares).
8. **Unvalidated restore inputs.** `StoryCheckpoint.restore` indexes `saved.position`, `saved.yaw` and `state.props[key]` with no type checks, so a tampered or partial snapshot can crash. `import_share` (save_manager l.1153) accepts external base64 saves.
9. **No cloud backup.** With Auto Backup off, a phone change loses everything. Consider turning it on with rules that include only `saves/`, `ng_plus` and `settings.cfg`.
10. **Continue edge cases.** If slot 0 holds a stage-26 captive save or an ended-game state, Continue may load into a dead end. `can_save` blocks `game_ended`, but there is no check at load time.

## 3. Prioritized fixes

| # | File | Change | Effort |
|---|---|---|---|
| 1 | `debug_tools/` + `story_checkpoint.gd` | Add a headless harness. For each stage 0-24 and 26: capture, reload house.tscn, restore, then assert the stage, flags, prop visibility, objective and player position. This closes the "unproven Load Last Checkpoint" item. | M |
| 2 | `story_checkpoint.gd` `restore` | Type-check every nested field (`Dictionary`/`Array`, size 3) before indexing, and return false on a mismatch so `read_slot` can fall back to `.bak`. | S |
| 3 | `save_manager.gd` | Add a `migrate(data)` chain (v1 to v2 to v3) that runs in `read_slot` before validation. Change the snapshot check from `version != 1` to a supported range with its own migration. | M |
| 4 | `ng_plus.gd` `_save`/`_load` | Switch to `SaveManager.write_atomic_json` and `read_json_with_backup`, and add `format_version`. | S |
| 5 | `accessibility.gd` `save_settings` | Write `settings.cfg.tmp`, rename it over the primary, keep a `.bak`, and fall back to it in `load_settings`. | S |
| 6 | `save_manager.gd` `auto_save` | Rotate one autosave history entry by calling `backup_slot(0)` throttled to once per stage change. Or move autosave to its own slot and leave the quicksave alone. | S/M |
| 7 | `save_manager.gd` `ensure_save_dir` | At startup, delete leftover `*.tmp` files. If the primary is invalid and `.bak` is valid, restore from `.bak` and log it. | S |
| 8 | `export_presets.cfg` + `android/` backup rules | Set `user_data_backup/allow=true` and add an XML rule set that includes only the save, meta and settings files. | S |
| 9 | `save_manager.gd` | Delete or wire up `death_save`/`clear_death_save`. If kept, it must respect `_story_can_save`. Move `restore_difficulty` below the type check. | S |
| 10 | `main_menu.gd` `_on_continue` | Before enabling Continue, check `story.stage` against a list of restorable stages, and show a "save unusable, start chapter X" message. | S |

## 4. Test list

- [ ] Restore round-trip for every story stage (0-24, 26). Check the stage, flags, props, actors, ammo, objective and respawn.
- [ ] Pause, then Load Last Checkpoint, from each act and from the captive and escape stage. Make sure no scripted line or trigger replays twice.
- [ ] Continue from the main menu after a cold start for the same stages. Check that difficulty and the guest variant are kept.
- [ ] Truncate `slot_0.json` to half its size: the game should load `.bak` and Continue should stay enabled.
- [ ] Corrupt both the primary and `.bak`: Continue should be disabled and nothing should crash.
- [ ] Leave a stale `slot_0.json.tmp`: it is ignored or cleaned up on boot.
- [ ] Load a save with `format_version` 1 or 2 (from old fixtures): migration works or the game rejects it with a message.
- [ ] Load a save with `format_version` 99: it is rejected and the game falls back to `.bak`.
- [ ] Load a snapshot with a wrong-typed `props.position` or a missing `yaw`: restore returns false and nothing crashes.
- [ ] Background the app on Android (Home) during each `can_save=false` state (catch, cine, voice, hiding, hunting guest): no save is written.
- [ ] Background the app and then `adb shell am kill`: on relaunch, Continue loads the last stable checkpoint.
- [ ] Throttle disk writes or simulate a full disk: `write_atomic_json` returns false, the old primary is intact and the indicator shows the failure.
- [ ] Truncate `ng_plus`: endings and unlocks come back from `.bak`.
- [ ] Truncate `settings.cfg`: accessibility settings come back from `.bak`, or the defaults load with a notice.
- [ ] Quicksave, then autosave: the quicksave is still recoverable (after fix 6).
- [ ] Android backup: run `adb shell bmgr backupnow`, reinstall, and check that saves are restored (after fix 8).
- [ ] Importing a share code with a malformed or tampered payload is rejected cleanly.
