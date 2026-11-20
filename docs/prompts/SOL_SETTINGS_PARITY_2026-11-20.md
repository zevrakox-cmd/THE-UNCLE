# Prompt for Sol: settings parity with shipped games (20 Nov 2026)

## Project
THE UNCLE is a Godot 4.7 first-person horror game, at `G:\Games For Playstore\the-uncle`. Claude has added the engine side of the items below. You add the UI.

## Rules
- **Files:** only `scripts/ui/settings_menu.gd`, plus a new `scripts/ui/hud_layout_editor.gd` and `scripts/ui/brightness_calibration.gd`. Don't touch any other scripts.
- **Style:** match the game's style (`scripts/ui/chilla_ui.gd`). No scanlines.
- **Text:** every string goes through `I18N.t()`. Add the Urdu (Pakistani spoken) at the end of the last section of `data/i18n_ur.json`.
- **Godot:** one Godot process at a time. Run `tasklist | findstr /i godot_v` first.
- **Commits:** none. When you're done, list the files you changed and what you checked.

## 1. Frame-rate cap row (Graphics tab)
- **Options:** "30 (battery saver)", "60", "Max".
- **Read:** `GraphicsSettings.d.get("fps_cap", 1 if GraphicsSettings.is_mobile() else 2)`.
- **Write:** `GraphicsSettings.set_option("fps_cap", index, get_tree())`. It applies immediately.

## 2. Field of view slider (Gameplay tab)
- **Range:** 60 to 95 degrees, plus a "Default" position that stores 0.
- **Store:** `A11y.fov_deg`, then save the way the other A11y options are saved.
- **Apply live:** call `Game.player.call("apply_fov_setting")` when `Game.player` is valid.

## 3. Touch HUD layout editor (Controls tab, phones only)
Add a button, "Edit touch layout". It opens a full-screen editor over a dim snapshot of the HUD.
- **Editing:** each touch button from `scripts/ui/mobile_controls.gd` can be dragged, resized (pinch, or a +/- pair) and given its own opacity.
- **Buttons:** "Reset" and "Done".
- **Saving:** save to `user://touch_layout.cfg` as position, scale and opacity per button id.
- **Reading:** `mobile_controls.gd` must read that file when it builds its buttons. This is the one change allowed in `mobile_controls.gd`: read the file and apply the values, nothing else.
- **Reference:** the layout PUBG Mobile and Granny allow.

## 4. Brightness calibration on first launch
On the first launch only, while `A11y.first_run_done` is false, show a screen before the main menu:
- **Content:** a dark symbol on black ("adjust until the left image is barely visible") with the existing brightness slider.
- **Action:** a "Continue" button.
- **Settings:** it can also be reopened from Settings > Display.
- **Reference:** the RE / Outlast calibration screen, but the game's own art.

## 5. From the Android emulator test (21 Nov): first-run and menu polish
**First run (`scenes/ui/main_menu.gd` and its first-run dialogs):**
- **One screen instead of three:** a new player sees five screens before the menu. Merge Language, Voices and Subtitles into one "Before you begin" screen, with three rows of choices and defaults pre-selected: English, Off (recommended), English. Keep brightness and the content warning as they are.
- **Unselected rows too dim:** an unselected row, such as اردو on the language screen, is so dim it reads as disabled. Unselected rows should be BONE at about 75%, not about 35%.
- **Voices default:** nothing is highlighted as the default. Show "Off (recommended)" selected.

**"Choose your night":**
- The focus highlight sits on Practice while the ▶ selection arrow marks Normal. Make the highlight follow the selection, or drop one of the two markers.
