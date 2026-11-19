# Prompt for Sol / Qoder: mobile UI rework (20 Nov 2026)

You work on THE UNCLE, a Godot 4.7 first-person horror game (GDScript), project at `G:\Games For Playstore\the-uncle`.
Testers played the Android build on a POCO C75 (20:9 landscape). They reported:
- the mobile HUD is useless: it should work like Granny / Evil Nun style mobile horror games
- the mobile view is too small
- in Settings everything is too big
- the "SAVED" notification looks cheap and does not match the game's art style
- the loading screen should feel like Resident Evil (calm, dark, a single image or object, a hint line, slow fades)

Rules:
- Only edit the files listed under each task. Do not touch 3D, AI, audio or story scripts.
- One Godot process at a time: run `tasklist | findstr /i godot_v` first and wait if one is running.
- No commits. When done, list every file you changed and what you checked.
- Final-product quality only, in the game's own style: `scripts/ui/chilla_ui.gd` (IM Fell English SC titles, Inter UI, Noto Nastaliq for Urdu, the BONE / BLOOD / DIM colours), eased fades. Do NOT add scanlines or CRT lines anywhere (the developer removed them on purpose).
- Every new on-screen string goes through `I18N.t()`. Add an Urdu entry for it at the end of the last section of `data/i18n_ur.json` (Pakistani spoken Urdu; keep the JSON valid).
- Check the result: run `python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --args <mode> qa_touch --resolution 2400x1080`, look at the screenshots in `evidence/shots/`, and fix anything that looks plain.

## 1. Mobile HUD (scripts/ui/mobile_controls.gd, and `_layout_hud` in scripts/systems/story_quest_director.gd only for where the objective and subtitles sit)
Read `docs/research/MOBILE_HUD_REFERENCE.md` first and follow its recommended layout:
- a floating joystick on the left
- the right side is a drag-to-look area
- frequent actions in a bottom-right thumb cluster: run, crouch, and use/interact (shown only when something is usable)
- hide appears only next to a hiding spot
- flashlight sits above the cluster
- the bag and pause buttons sit in the top corners
- the held-item slot appears only when an item is held
- every button is at least 13 % of the screen height, with 3 % gaps and the safe-area insets respected
Use clear icons (bag, torch, hand, crouch figure) drawn in the game's bone colour on a dark disc at 70-80 % opacity, never plain letters. The pause button opens the pause menu on finger release (already fixed: keep that behaviour).

## 2. Mobile view scale and Settings size (scripts/ui/settings_menu.gd, scripts/ui/pause_menu.gd)
- **Settings and pause menu on phones:** text and rows are too big. On a phone (`GraphicsSettings.is_mobile()`), use one column, body text about 4.2 % of the screen height, rows about 9 % of the screen height. Tabs go across the top as a single line.
- **Phone font budget:** the title should be no more than 7 % of the screen height.
- **Pause menu:** its items must not sit under the top-left pause button. Leave a margin of at least 18 % of the screen width on the left.

## 3. Save notification (scripts/systems/game_manager.gd `_build_save_indicator`, `flash_save_indicator` only)
Replace the 180x36 box with something quiet in the game's style:
- **Placement and look:** bottom-right, no background panel, a small hand-drawn-looking ring or a slowly turning page icon, and the word SAVED in IM Fell English SC, BONE colour at 85 %.
- **Motion:** fade in 0.25 s, hold 1.2 s, fade out 0.6 s.
- **Phones:** keep it clear of the touch buttons (above the thumb cluster).

## 4. Loading screen (scripts/ui/loading_screen.gd only)
Resident Evil style:
- **Background:** black.
- **Centre:** one dim story image or object, from `assets/story_art/` (use what exists; pick by the scene being loaded, else a random one), very slowly zooming 3 % over the load.
- **Hint:** one hint or lore line in IM Fell English SC under it.
- **Progress:** a thin progress line at the bottom.
- **Corner:** "LOADING" in small Inter letters in a corner.
- **Remove:** the big logo.

Keep the existing threaded load and the HOLD_AFTER timing.
