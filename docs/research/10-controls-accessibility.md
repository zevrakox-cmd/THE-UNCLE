# 10 - Controls and Accessibility

Scope: touch, gamepad, haptics, UI scale and safe areas, captions, visual and motion options, Urdu RTL.
This was a read-only code review. Nothing was run on a device, so all feel notes are inferred from the code.

## 1. Current state

### Touch on-foot (`scripts/ui/mobile_controls.gd`, 973 lines)
- Floating stick: it appears where the thumb lands (`STICK_ZONE` x<38% W, y>45% H) and parks at `STICK_REST_DP`.
  Sizes are in dp (`BASE_DPI` 160, `STICK_BASE_DP` 132, knob 56). Sprint triggers past 85% travel (`SPRINT_TRAVEL`).
- Look: drag anywhere at x>40% W (`LOOK_ZONE_X`). `_handle_drag` passes the raw `event.relative` (pixels) times
  `look_sensitivity` (0.0025 x `A11y.touch_look_sensitivity`) to `player_controller.gd::apply_look_delta` (line 167). The response is linear.
- Multi-touch: each finger index maps to one action (`_touch_actions`), with separate `_stick_id` and `_look_id`.
  Fingers are cancelled on focus loss (`_cancel_finger`, `_notification`), and tap slop is 16 dp.
- Buttons: minimum 48 dp, 6 dp gap (`TOUCH_MIN_DP`, `TOUCH_GAP_DP`). There are slot tables for normal, compact and large
  layouts, a left-handed mirror, and `CENTRE_KEEP_OUT` 56%. Labels are contextual verbs (`VERBS`, `_verb_for`), and the
  game also offers tap-to-interact (`_try_tap_interact`).
- Safe area: `_safe_margins` reads `DisplayServer.get_display_safe_area()`.
- Gyro: off by default. It is smoothed with exponential lerp at 0.6 sensitivity (`_process_gyro_look`).
- Haptics: `trigger_haptic(HapticPreset)` and `haptic_for_action` use `Input.vibrate_handheld(ms, amplitude)`.

### Driving (`touch_drive_hud.gd`, `drive_pause_touch.gd`)
- Analog wheel on the left thumb (drag sideways or around the rim, springs back on release), with gas and brake rects on the right.
- Layout size comes from `_drive_layout_for(safe)`, with radius clamped to 84-170 px. Both files intersect the viewport rect with the mapped display safe area.
- `STEER_DRAG_MIN` 0.02 is the only floor. There is no steering deadzone or response curve.

### Gamepad (`scripts/systems/gamepad.gd`, `project.godot [input]`)
- Every action is bound. The right stick injects look events (device 7) into the same look path, with a rescaled deadzone plus a soft curve.
  L3 = sprint, R3 = crouch, LB + stick = lean. Prompt glyphs match the pad brand, and rumble uses `start_joy_vibration`.
- Input map actions: `ui_*`, crouch, sprint, jump, interact, flashlight, throw, drop. Joypad axis deadzones in project.godot are 0.5.
- `modal_focus_navigation.gd` wires focus neighbours for modals and supports RTL reading order. It is opt-in per modal.

### Settings (`scripts/ui/accessibility.gd`, 909 lines; autoload, saved to `user://settings.cfg`)
- Comfort: brightness, vignette, PSX/scanlines (off by default), reduce_motion plus `reduce_motion_strength` and `motion_scale()`,
  screen_shake, fov_deg, reduce_flashing, stinger_flash, reduced_color, horror_intensity, reduce_jump_scares, reduce_gore.
- Input: invert Y, sprint/crouch/jump/flashlight toggles, mouse and touch sensitivity, gyro_look, one_handed_mode,
  large_buttons, tap_to_interact, hold_to_confirm (0.5 s), key remapping (`remap_action`, keyboard only).
- Readability: prompt_size S/M/L, high_contrast_prompts, high_contrast_ui, color_blind_mode (NONE, CYAN, DEUT, PROT, TRIT;
  it recolours the crosshair and prompts), subtitle_size S/M/L, slow_text with cps, dyslexia_friendly_font, letter_spacing_em.
- Audio: six volume buses, audio_descriptions plus volume, voice language, voice set.
- Haptics: haptic_enabled, haptic_footsteps, haptic_strength, plus `HAPTIC_PATTERNS` and `HAPTIC_SEQUENCES`.
- Other: show_direction_to_objective.

### Urdu (`scripts/systems/i18n.gd`)
- `style_text()` sets RTL `layout_direction` and `text_direction`. It uses NotoNastaliqUrdu for subtitles (size x1.25) and
  NotoNaskhArabic for UI (size x1.12). UI, voice and subtitle languages are chosen separately.

## 2. Comparison with the genre
Leading mobile horror games (Granny, Eyes, Evil Nun, Dark Deception, Five Nights at Freddy's (FNaF) ports, Alien: Isolation mobile, Little Nightmares mobile) usually offer:
movable or resizable HUD buttons, separate look sensitivity for X and Y, look acceleration, gyro, controller support, subtitles with a
background box, a photosensitivity warning, a brightness calibration screen, and haptics on scares.
Alien: Isolation mobile also lets players fully customise button positions and opacity.
**The Uncle already meets or beats the genre on most items.** Its main gaps are listed in section 3.

## 3. Gaps and risks
1. **Look is not DPI-normalised.** Raw pixel `relative` means a 1440p phone turns about 2x slower per cm of swipe than a 720p phone.
   Sensitivity should be expressed per dp.
2. **Look has no curve or acceleration, and X/Y share one sensitivity.** Small aiming adjustments and fast 180-degree turns have to compete for the same setting.
   Many players want a lower vertical sensitivity.
3. **The move stick has no inner deadzone** (`_stick_dir = rel / radius`). Thumb jitter causes creep, and the stick never reaches true zero.
   There is also no outer snap; only the sprint threshold acts at the edge.
4. **The steering wheel has no deadzone or curve.** The 0.02 floor only. Players will make twitchy lane corrections at the start of a drive.
5. **The touch HUD cannot be customised.** There is no drag-to-place, per-button scale or opacity. Only large, left-handed and one-handed presets exist.
6. **Remapping is keyboard only** (`DEFAULT_KEYCODES`). Gamepad buttons cannot be rebound.
7. **Joypad deadzone 0.5 in project.godot is high.** Check that `gamepad.gd` rescaling is the only path. Menu navigation through `ui_*` at 0.5 feels sticky.
8. **Focus wiring is opt-in** (`modal_focus_navigation.wire`). Any modal that does not call it can trap a controller or TV user.
9. **No first-launch photosensitivity warning or brightness calibration screen was found.** `reduce_flashing` and `stinger_flash` exist but default to normal.
10. **Captions:** subtitle size exists, but no subtitle background opacity or speaker colour setting was found. There are also no
    directional sound captions (for example "[footsteps, left]"), which matter for deaf players in a horror game with audio stealth.
    `audio_descriptions` covers blind players, not deaf players.
11. **Global UI scale:** only prompt and subtitle size are adjustable. Menus scale per screen (for example `loading_screen.gd` clamps 0.55-1.25).
    There is no single user setting for HUD and menu text size.
12. **Urdu:** the fixed 1.12/1.25 font multipliers may still be small for Nastaliq on a 5-inch phone, and the tall glyphs can clip in
    fixed-height buttons. `style_text` only covers controls that call it, so some UI may stay LTR when it should be RTL.
    The touch HUD (pause top-left, stick left) is not mirrored for RTL. That is correct for games, but it should be a documented decision.
13. **Haptics:** there are three separate `vibrate_handheld` call sites (`mobile_controls.gd`, `accessibility.gd:652`, and
    `phone_ui.gd:1486`). If `phone_ui.gd` skips `haptic_enabled`, the toggle is not honoured there.
14. **Colour-blind mode** recolours only the crosshair and prompts. Any colour-coded puzzle, key or wire item needs a shape or icon backup.

## 4. Prioritised fixes
| # | File | Change | Effort |
|---|------|--------|--------|
| P0 | `mobile_controls.gd::_handle_drag` | Divide `event.relative` by `_dp` before `apply_look_delta`, then retune the 0.0025 base on one reference phone | S |
| P0 | `mobile_controls.gd::_update_knob_pos` | Add a radial deadzone of about 0.12 and rescale to 0..1: `max(0,(l-dz)/(1-dz))` | S |
| P0 | `phone_ui.gd:1486` | Route the call through `A11y` haptic helpers so `haptic_enabled` and `haptic_strength` are honoured | S |
| P0 | new first-run step (`accessibility.gd` `first_run_done`) | Show a photosensitivity warning plus a brightness calibration image, and offer reduce_flashing | M |
| P1 | `accessibility.gd` + `mobile_controls.gd` | Add `touch_look_y_ratio` (default 0.8) and an optional look acceleration curve (`pow(speed, 1.3)` above a threshold) | S |
| P1 | `touch_drive_hud.gd` | Add a steering deadzone of about 0.06 and a 1.5 exponent curve. Optionally add a sensitivity setting | S |
| P1 | `accessibility.gd` + subtitle renderer (`chilla_ui.gd`) | Add subtitle background opacity (0-100%) and speaker name colour | S |
| P1 | `project.godot [input]` | Lower `ui_*` and move-axis deadzones to 0.2-0.25, keeping `gamepad.gd` rescaling for look | S |
| P1 | all modal scripts | Audit that every modal calls `ModalFocusNavigation.wire()`, and add a headless test that walks the focus graph | M |
| P2 | subtitle system + `audio_manager.gd` | Add sound captions for key scare and Uncle sounds, with a direction arrow (opt-in "Sound captions") | M |
| P2 | `accessibility.gd` + theme | Add a global `ui_text_scale` (0.85-1.4) applied to theme default font size, with Urdu multipliers on top | M |
| P2 | `i18n.gd::style_text` | Make Urdu multipliers configurable (UI 1.2, subtitle 1.35). Enforce min-height and autowrap on Urdu buttons | S |
| P2 | `accessibility.gd::remap_action` | Add joypad button remapping with conflict detection | M |
| P3 | `mobile_controls.gd` | Add a HUD editor: drag buttons, per-button scale and opacity, saved to `extra_prefs` | L |
| P3 | puzzle/item scripts | Add a shape or icon backup for every colour cue, and verify under each `ColorBlind` mode | M |

## 5. Verify on device
Check look feel at the same sensitivity on low- and high-DPI phones. Check stick creep with a resting thumb. Check the safe area
on notched and punch-hole phones in both landscape orientations. Check that Urdu subtitles do not clip at LARGE size.
