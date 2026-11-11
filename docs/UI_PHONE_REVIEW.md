# The Uncle — Phone UI Screenshot Review

**Scope:** the nine supplied PNGs beginning `menu_` and `pause_` in `evidence/shots/`. Reviewed as 1600×900 landscape stills, scaled down conceptually to a six-inch phone. No project files, scenes, or UI code were inspected or run.

**Touch-target limitation:** screenshots show painted bounds, not Control hitboxes or Android density scaling. Therefore no 48 dp target can be certified from these images alone. Where a control looks small, the review flags it as a likely risk; final confirmation requires measuring its interactive rect in dp on a target device. Urdu observations are layout risks only: these English captures cannot establish whether Urdu fonts, BiDi, or shaping are supported.

## Screen findings

### `menu_01_main_menu.png` — Main menu

- **Problem:** “THE UNCLE” and the menu options are legible at desktop size, but the option labels and tiny “Headphones recommended” footer will shrink substantially on a phone. The visible row heights look too short for reliable 48 dp touch areas; actual hitboxes are unverified. No English text overlaps or clips. Urdu menu labels will need right-aligned RTL layout and enough width for longer translations. The scanlines are so dense that they roughen the lettering. **Severity: High** for phone selection/readability; **Med** for style/text effects.
- **One-line fix:** Increase menu row hit areas to at least 48 dp, enlarge the footer, and reduce scanline strength while allowing RTL text to reflow.

### `menu_02_intro_drive.png` — Intro drive, caption visible

- **Problem:** The radio/time label is small at the top; the two-line news caption is much wider and lower, and will be small on a phone despite having contrast. English fits without clipping in this capture, but Urdu will take more lines and needs RTL shaping and a taller safe-area caption box. The scene is nearly black, leaving the van and road barely readable. No visible touch/skip target is present, so touch-target size is not demonstrated. **Severity: High** for caption readability and absent visible touch affordance; **Med** for scene readability.
- **One-line fix:** Use a larger, padded subtitle panel with RTL-aware wrapping and show a clearly sized tap-to-continue/skip control if the intro is touch-driven.

### `menu_03_intro_drive_2.png` — Intro drive, second capture

- **Problem:** Only the small radio/time label is visible; the van and lane markings sit in near-black, and no visible touch control indicates how a phone player advances or skips. There is no English clipping, but Urdu radio text would need right alignment and available width. **Severity: Med.**
- **One-line fix:** Add enough low-level road/vehicle separation to read the scene and provide a large, visible touch affordance for advancing or skipping.

### `menu_04_intro_drive_plain.png` — Intro drive, plain capture

- **Problem:** The plain image remains almost entirely black, so the car silhouette and road are difficult to read on a small, bright phone display. The radio label is small; Urdu may extend beyond the current centered label width. No touch target is visible. **Severity: Med.**
- **One-line fix:** Raise only the road and car midtones, and make the top label responsive to Urdu length and RTL alignment.

### `menu_05_intro_part_materials.png` — Intro drive, material capture

- **Problem:** The frame is very close to `menu_04`: the car remains a dim red shape in a largely black image, with a small radio label and no visible touch affordance. If these are intended as separate story beats, the almost unchanged composition can feel stalled; if this is merely a diagnostic/material capture, it is not a player-facing screen. Urdu text needs RTL-aware sizing. **Severity: Med.**
- **One-line fix:** Confirm this is a shipped intro beat; if so, give the moment a distinct readable visual cue and a visible touch-skip target.

### `menu_06_intro_part_lowres.png` — Intro drive, low-resolution capture

- **Problem:** The car and road markings are heavily subdued, while the radio label is tiny against a large empty black field. Urdu would likely need more width or another line; the still shows no touch target. **Severity: Med.**
- **One-line fix:** Preserve the low-resolution style but lift the car/road silhouette, enlarge the radio label, and allow RTL wrapping within a safe area.

### `pause_01_game.png` — Gameplay beneath pause review set

- **Problem:** This capture shows gameplay rather than a pause panel. The objective text at top-left is small on a phone, and no on-screen movement, look, or flashlight touch controls are visible in this frame. It cannot establish whether mobile controls exist elsewhere or whether any hitbox meets 48 dp. Urdu objective text may grow beyond the current single-line space. The grain is visible but less overwhelming than in the menu capture. **Severity: High** for unverified phone input and objective readability; no clipping is evident in the English HUD.
- **One-line fix:** Verify a phone control layout with measured 48 dp minimum hitboxes and a responsive RTL objective label before treating this capture as mobile-ready.

### `pause_02_pause.png` — Pause menu

- **Problem:** “RESUME,” “SETTINGS,” “LOAD LAST CHECKPOINT,” and “QUIT TO TITLE” are readable on desktop but narrow and low contrast over the visible room; their visible rows do not prove 48 dp hitboxes. The “Esc Resume” hint is tiny and keyboard-only. No English labels clip, but the longer Urdu equivalent of “Load Last Checkpoint” is likely to exceed the row’s current single-line width unless it wraps or the panel grows. The dimmed scene supports the horror mood, though busy furniture remains visible behind the text. **Severity: High** for touch/Urdu fit; **Med** for contrast.
- **One-line fix:** Give each action a measured 48 dp-or-larger hitbox, strengthen the menu backing, replace the keyboard-only hint with a touch-aware cue, and make labels RTL-responsive.

### `pause_03_settings.png` — Settings

- **Problem:** The six tabs (“DISPLAY” through “LANGUAGE”) are compressed into one horizontal strip; at phone scale the tab targets appear too narrow for 48 dp, and the screenshot cannot verify their actual hitboxes. Several labels/descriptions and the brightness sample are small and low contrast under the strong grain. No English text visibly overlaps, but Urdu translations will need RTL ordering, shaping, more vertical room for wrapped descriptions, and a layout that does not assume six tabs fit one row. The dark, grainy treatment fits the intended PS1 mood but currently harms control readability. **Severity: High** for phone touch access and RTL capacity; **Med** for text contrast.
- **One-line fix:** Reflow tabs into a phone-friendly scrollable or paged layout with 48 dp targets, larger contrast-safe labels, and Urdu-aware RTL/wrapping while keeping grain behind the panel subdued.

## Top five fixes

1. Build and verify a real phone input/control layout; measure every interactive target at **48 dp minimum** rather than estimating from screenshots.
2. Rework the settings tab row for phone touch use and Urdu RTL, including wrapped labels and descriptions.
3. Make the pause actions large, high-contrast touch targets; replace the tiny “Esc Resume” hint with a touch-aware cue.
4. Scale up and contain the intro captions in a safe-area panel that supports Urdu shaping, right alignment, and additional wrapped lines.
5. Reduce grain over interface text and lift the intro road/vehicle midtones so the horror look stays dark without hiding information.

## Overall

The dark palette and low-resolution presentation point toward the desired PS1 horror style, but the UI captures are desktop-shaped. The screenshots do not prove touch input, 48 dp hitboxes, responsive layout, or Urdu rendering. Those require a phone-sized layout review and device validation before claiming phone readiness.
