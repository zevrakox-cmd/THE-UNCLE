# 08 - Android Release Readiness and Stability

Scope: Google Play release of "The Uncle" (Godot 4.7.2, GL Compatibility). Read-only audit, 2026-11-27.
Note: the live web search failed during this pass. The Play policy facts below come from known 2025-2026 Play rules.
Check each one against Play Console > Policy status before you submit.

## 1. Current state (with file paths)

**`export_presets.cfg`, preset "Android" (the release one)**
- Gradle build is ON. `export_format=1`, so it builds an AAB. Good: Play only accepts AAB for new apps.
- `min_sdk=24`, `target_sdk=36` (Android 16). This meets the 2026 Play rule: new apps and updates must target API 35 or higher from 31 Aug 2025, and API 36 is expected from about Aug 2026.
- Architecture is `arm64-v8a` only; v7a, x86 and x86_64 are off. Play's 64-bit rule is met. 32-bit-only devices are dropped, which is fine for a 3D game.
- `package/unique_name="com.theuncle.game"`. `version/code=1`, `version/name="1.0"`.
- **Signing: the release keystore is `user://debug.keystore` with alias `androiddebugkey` and password `android`.** `package/keystore_release=""`. Play rejects bundles signed with a debug key.
- `permissions/custom_permissions=[]` and no extra permissions are listed. That keeps the Data Safety form small (INTERNET is the default; confirm whether it is needed).
- `screen/immersive_mode=true`. `support_small=false`.
- The exclude filter strips the `addons/godot_ai`, `beckett`, `godot_mcp*` and `ziva_agent` folders, plus docs, tools and source art.
- Encryption is not set.
- Preset "Android Review": no Gradle, APK, empty min/target SDK. Use it for sideloading only, never for upload.

**`project.godot`**
- `config/version="1.0.0"` is not tied to `version/code` and `version/name`. Keep the three in sync by hand.
- `config/quit_on_go_back=false`. Back is handled in `scripts/systems/game_manager.gd:7096` (`NOTIFICATION_WM_GO_BACK_REQUEST`).
- `window/handheld/orientation=4` (sensor landscape). Stretch is `canvas_items` / `expand`. `window/size/mode=3` with borderless (harmless on Android).
- **The autoload `_mcp_game_helper="*res://addons/godot_ai/runtime/game_helper.gd"` points into a folder that the export filter EXCLUDES.** This is a boot-time autoload load failure in a release build: an error at best, a broken start at worst.
- `debug/file_logging/enable_file_logging=true` also writes logs on device in release (small cost to storage and I/O).
- The `ModLoader` and `Leaderboard` autoloads exist. If either reads external storage or the network, it must be declared in Data Safety. If neither is used on mobile, gate them.
- `editor_plugins` enables `godot_ai`. This is editor-only, but the autoload above is not.
- No `android/plugins` is present. The `android/build` Gradle template is installed. There is no Play Billing, Play Games or Ads SDK, which keeps the Data Safety answers simple ("no data collected" is possible).

**Lifecycle, input and layout (already present)**
- Pause/focus: `game_manager.gd:7108` autosaves on `NOTIFICATION_APPLICATION_PAUSED` or `FOCUS_OUT`. `mobile_controls.gd:960`, `touch_drive_hud.gd:233` and `drive_pause_touch.gd:82` release touches on focus loss. `phone_ui.gd:409` also reacts.
- Safe area: `DisplayServer.get_display_safe_area()` is used in `mobile_controls.gd:327`, `phone_ui.gd:663`, `touch_drive_hud.gd:75`, `loading_screen.gd:183` and `drive_pause_touch.gd:18`.
- Size: `assets/` is about 460 MB on disk before import and compression. The target is a base AAB of 200 MB or less after compression.

## 2. Blockers (must fix before upload)
1. **Release signing uses the debug keystore** (`export_presets.cfg` keystore/release*). Create an upload key, enrol in Play App Signing, and keep the passwords out of the repo: use the editor settings or the env vars `GODOT_ANDROID_KEYSTORE_RELEASE_*`.
2. **The dead autoload `_mcp_game_helper` is stripped by the export filter** (`project.godot [autoload]`). Remove it from the release build (or make it debug-only) so the exported game does not fail at boot.
3. **Base AAB size against Play's limit of 200 MB compressed per base module.** Measure the real AAB. If it is over the limit, use Play Asset Delivery install-time packs (Godot's Gradle template does not set up PAD out of the box, so this is manual Gradle work) or trim textures and audio.
4. **Main-thread load stalls cause ANRs.** Play's bad-behaviour thresholds are a user-perceived ANR rate of 0.47% or more and a crash rate of 1.09% or more overall (8% per device model). Long synchronous `load()` or `instantiate()` calls in `game_manager.gd` and scene transitions must move to `ResourceLoader.load_threaded_request` with a progress UI (`loading_screen.gd`). This work is in progress. Note that an ANR from input fires after 5 s with no frame.
5. **Store listing compliance:** a privacy policy URL is mandatory (even with no data collected). Also needed: the Data Safety form, the IARC content rating questionnaire, the target audience form, and the Ads declaration ("no ads").

## 3. Policy notes for horror
- IARC: answer honestly on fear, horror, violence and blood/gore. Expect PEGI 16-18, ESRB M (Mature 17+), USK 16-18. Under-rating leads to a forced re-rating or removal.
- Target audience: choose 18+ (or 16+ at the lowest). Do NOT pick under-13 groups; that triggers the Families policy, which a horror game cannot meet.
- Disclose any strong-language Urdu/Punjabi dialogue in the questionnaire (see `docs/research/PAKISTANI_URDU_DIALOGUE.md`).
- New personal developer accounts must run a closed test with 12 or more testers for 14 days before production access.
- Data Safety: with no SDKs and no analytics, "No data collected or shared" is likely. Re-check `Leaderboard` (any network?), `ModLoader` (file access?) and the crash logs (if they are uploaded anywhere, they must be declared).

## 4. Stability and lifecycle guidance
- **Loads:** load threaded and poll in `_process`. Never block for more than about 1-2 s per frame. Warm shaders behind the loading screen. Spread big `instantiate()` calls across frames. Keep the GL Compatibility renderer for wide GPU support.
- **Pause/resume:** on `APPLICATION_PAUSED`, set `get_tree().paused`, save, and mute or pause the music bus. On `RESUMED`, keep the game paused (show the pause menu) and do not auto-resume a chase.
- **Audio focus:** Godot does not request audio focus. Pausing the master bus on PAUSED/FOCUS_OUT covers calls and other apps. Check that the BT headset disconnect does not blast audio through the speaker.
- **Back button:** the handler at `game_manager.gd:7096` must cover every screen (pause → back → menu → confirm quit). Back must never trap the user or exit with no prompt. Android 13+ predictive back is not supported by Godot. That is acceptable.
- **Orientation:** landscape on sensor is good. Test the 180° flip while the loading screen is up, and multi-window/split-screen. Android 16 on large screens (600dp or wider) ignores orientation and resizability locks at targetSdk 36. The UI must survive portrait or free-form windows on tablets and foldables, or at least letterbox cleanly (the `expand` aspect helps).
- **Notch/safe area:** re-query `get_display_safe_area()` on `size_changed` (rotation flips which side the cutout is on). Android 15+ forces edge-to-edge, so the HUD must respect the insets in both landscapes.
- **Low memory:** Android can kill the process in the background. The autosave on PAUSED is the only guarantee, so keep it fast and atomic (write to a temp file, then rename).
- **Thermals:** cap the FPS (30/60 option). `Perf` monitors it; tie quality to it.

## 5. Prioritized checklist
| # | Item | File | Effort |
|---|------|------|--------|
| 1 | Generate upload keystore, set the release keystore, enrol in Play App Signing; no secrets in the cfg | `export_presets.cfg` | S |
| 2 | Remove or gate the `_mcp_game_helper` autoload for export | `project.godot` | S |
| 3 | Finish threaded loading; no main-thread stall over 1 s; loading screen shows progress | `scripts/systems/game_manager.gd`, `scripts/ui/loading_screen.gd` | L |
| 4 | Build the AAB and measure base size; if over 200 MB, trim assets or add PAD install-time packs | `export_presets.cfg`, `android/build` | M-L |
| 5 | Write and host a privacy policy; complete Data Safety, IARC (horror/gore), target audience 18+, ads = none | Play Console | M |
| 6 | Pause the tree and mute the bus on PAUSED/FOCUS_OUT; show the pause menu on RESUMED | `game_manager.gd:7108`, `audio_manager.gd` | S |
| 7 | Audit back-button behaviour on every screen, with a quit confirmation | `game_manager.gd:7096`, UI scripts | S |
| 8 | Recompute safe-area layouts on resize/rotation; test both landscapes, a punch-hole phone and a tablet | `mobile_controls.gd`, `touch_drive_hud.gd`, `phone_ui.gd` | M |
| 9 | Tie the version code/name to `config/version`; bump `version/code` on every upload | `export_presets.cfg`, `project.godot` | S |
| 10 | Make the autosave atomic (temp file + rename) and fast | save code in `game_manager.gd` | S |
| 11 | Turn off release file logging or cap its size; strip debug prints | `project.godot [debug]` | S |
| 12 | Confirm `Leaderboard` and `ModLoader` do no network or external-storage access on Android, or declare it | `scripts/systems/leaderboard.gd`, `mod_loader.gd` | S |
| 13 | Run a closed test (12+ testers, 14 days); watch Android vitals for crashes and ANRs | Play Console | M |
| 14 | Add a 30/60 FPS cap option and a thermal quality fallback | `scripts/systems/perf_monitor.gd` | M |
| 15 | Optional: pre-launch report fixes, Play Integrity, a native debug symbols upload | Play Console | S |
