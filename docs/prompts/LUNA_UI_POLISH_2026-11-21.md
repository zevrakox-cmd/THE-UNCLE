# Prompt for ChatGPT 6 Luna: UI polish (THE UNCLE, 21 Nov 2026)
*Lean: about one session. Do the tasks in order and stop when you run low.*

You work on THE UNCLE, a Godot 4.7 first-person horror game (GDScript), at `G:\Games For Playstore\the-uncle`.

## Rules
- **Files:** only the files named in each task.
- **Godot:** run `tasklist | findstr /i godot_v` first. If a Godot is running, wait. Never run two at once.
- **Style:** the game's own, from `scripts/ui/chilla_ui.gd`: IM Fell English SC titles, Inter body, BONE / BLOOD / DIM colours, eased fades. No scanlines.
- **Text:** every new string goes through `I18N.t()`. Add its Pakistani-Urdu line at the end of the last section of `data/i18n_ur.json` (keep the JSON valid).
- **Commits:** none. At the end, list the files you changed and what you checked.
- **Checking:** run `python tools/run_godot_check.py luna res://debug_tools/c1_harness.tscn --resolution 1640x720 --args menu`, then look at `evidence/shots/menu3d_*.png`.

## 1. One first-run screen instead of three (`scenes/ui/main_menu.gd`)
**Today:** a new player sees five screens before the menu: language, voices, subtitles, brightness, content warning.
**Change:**
- Merge language, voices and subtitles into one "Before you begin" panel with three rows of choices.
- Defaults pre-selected: English, Off (recommended), English.
- Use the same `A11y` fields they set today.
- Keep the brightness and content warning screens as they are.

## 2. Unselected options readable (same file)
Unselected rows (for example اردو on the language screen) are about 35% and look disabled. Make them BONE at about 75%.

## 3. "Choose your night" shows one selection (same file)
The red focus highlight sits on Practice while the ▶ arrow marks Normal. Make the highlight follow the chosen difficulty.

## 4. Two settings rows (`scripts/ui/settings_menu.gd`)
The engine side is already done.
- **Frame-rate cap** (Graphics tab):
  - **Options:** "30 (battery saver)" / "60" / "Max".
  - **Read:** `GraphicsSettings.d.get("fps_cap", 1 if GraphicsSettings.is_mobile() else 2)`.
  - **Write:** `GraphicsSettings.set_option("fps_cap", i, get_tree())`.
- **Field of view** (Gameplay tab):
  - **Slider:** 60 to 95, plus Default = 0, into `A11y.fov_deg`. Save it the way the other A11y options are saved.
  - **Apply live:** `Game.player.call("apply_fov_setting")` when the player exists.
