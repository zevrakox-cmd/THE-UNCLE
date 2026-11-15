# Task for Codex / GPT-6.1 Sol (extra-high thinking): save, Android back, settings, debug fence, player feel, phone perf

Project: THE UNCLE, Godot 4.7.2 GDScript horror game at `G:\Games For Playstore\the-uncle` (paid Android + PC; PC
Forward+, phones GL Compatibility). Reply in English. Do NOT commit. One Godot process at a time. Read
`docs/GAP_LIST.md` first. Line numbers below are from an audit - re-find them, they may have moved.

## 1. Save the captive house (blocker)
- `scripts/systems/story_quest_director.gd` (~line 255) autosaves once per stage; the whole escape is stage 26.
  While in stage 26 autosave every ~60 s and right after: item pickup / container found (escape_house `_take`,
  `_search`), barrier opened, fuse, door / car steps, police state change, secret room opened, gun cabinet opened
  (only when the existing `can_save` rules allow - never during a catch or an ending).
- `scripts/systems/game_manager.gd` (~6866): on `NOTIFICATION_APPLICATION_PAUSED` call `SaveManager.auto_save()` when saving is allowed.
- Continue fixes: `captive_chapter.gd` restores door states before `escape_house.setup()` removes the secret room's
  doorway door -> every later door gets its neighbour's state. Key the saved door states by hinge position (rounded
  Vector3) in `scripts/systems/captive_doors.gd` capture/restore instead of by index. Traps (`captive_traps.gd`) re-arm
  on Continue: save which were triggered. Re-equip the shotgun after Continue (`escape_house.gd` restore end).

## 2. Android Back (blocker)
`game_manager.gd` (~6858) toggles pause on Back. If an overlay is open (phone UI, inventory, the secret room's number
lock, a note) send `ui_cancel` to it instead; Back on the main menu must close its sub-panels (`scenes/ui/main_menu.gd`
~522 only handles raw Esc).

## 3. Settings that do nothing / missing
- Toggle sprint / toggle crouch (`settings_menu.gd` ~242) and toggle flashlight (forced at `player_controller.gd` ~479,
  490) - read the A11y values (latch like jump). Remove hard-coded `KEY_C` / `KEY_SHIFT` (~1466, 1476): use actions.
- Subtitle size setting (never read): subtitles and objective (`story_quest_director.gd` ~3763-3786) must scale by
  `MC.dp_scale()` * subtitle size (1.0 / 1.25 / 1.5) and keep the Urdu factor of `I18N.style_text`; keep subtitles above
  the touch buttons. Same dp scaling for small fonts in `inventory_menu.gd` (~159, 174) and `settings_menu.gd`.
- Add look sensitivity (mouse, touch) sliders; on mobile show Large buttons, Haptics, Touch sensitivity, Gyro look
  (`Input.get_gyroscope()`, not the accelerometer) and hide key-rebind rows; hide "Tab / Esc: close" hints on mobile.
- First-run brightness range must match settings.
- Number lock (`secret_room.gd` `_try_code`): a wrong code also shakes the wheels / flashes red (deaf players).

## 4. Debug fence + privacy (before any tester)
`game_manager.gd` (~2397-2445): F10 free camera, F11 overlay / gallery, +/-/0 time scale, F9 quickload -> only in
`OS.is_debug_build()`. `mod_loader.gd` F11 hot-reload: debug only. `scripts/ops/server_puzzle.gd` makes an HTTP request
at boot (set up in `game_manager.gd` ~1019): do not create it in release builds (first-run promises nothing is sent).
Wrap remaining player-visible English in I18N: `story_quest_director.gd` ~239/247, `player_controller.gd` ~997/1011/1023.

## 5. Player feel
- Stamina: 30 s sprint -> about 7 s with a recovery delay (keep a tuning const).
- Hold breath while hiding (a held button / touch button; lowers the hunter's hearing of you, limited, gasp when it
  runs out - `scripts/player/fear_breath.gd` already has the breathing loop).
- Quick 180 turn (double-tap back on PC; a touch button) and a small lean (Q/E on PC; optional on touch).

## 6. Phone performance
- Torch spot shadow off on Low / phones-Medium (`player_controller.gd` ~640), spill light shadowless.
- `scripts/fx/psx_effects.gd` (~195-230): push shader params only when they change.
- Cache instead of per-frame lookups: `audio_manager.gd` (~4839-4870 guest node + heartbeat stream),
  `phone_ui.gd` ~404, `mobile_controls.gd` ~371/408/621, `game_manager.gd` ~2299/2318/3226, `player_controller.gd`
  ~1230/1399, `horror_ambience.gd` ~90, `night_audio.gd` ~72.
- Inventory 3D SubViewport MSAA off on mobile (`inventory_menu.gd` ~189).
- `scripts/systems/atmosphere.gd` dust: on mobile use CPUParticles3D, unshaded, no turbulence (do not change anything
  else in that file).

## Files you may edit
Those named above plus `scripts/ui/*.gd`, `scenes/ui/*.gd`, `scripts/systems/accessibility.gd`, `data/i18n_ur.json`
(add Urdu for new strings, format `ensure_ascii=False, indent=1`). Nothing else.

## Checks
`python tools/run_godot_check.py parsecheck res://debug_tools/c1_harness.tscn --timeout 200 --args parsecheck` and
`python tools/run_godot_check.py secretcheck res://debug_tools/c1_harness.tscn --timeout 400 --args secretcheck` -
no SCRIPT ERROR. Report what you changed.
