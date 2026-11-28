# 05 - Title menu, settings and reading screens: RE Requiem polish bar vs The Uncle

2026-11-27. Refs: 12 captures in `docs/research/refs/re-requiem/` (git-ignored; URLs in its `SOURCES.md`). Used for
**conventions and polish only**: we copy no layout, logo, font, icon, glyph art, colours or wording.

## 1. Reference observations (what makes it feel finished)

**Title menu (01, 02)**
- One left text column on roughly the left third. The right two thirds are a full-bleed, slowly lit 3D/photographic set
  piece (an evidence wall) that tells the story. The logo sits on about 40% of the screen height and the menu starts under it.
- Five items at most, in about 30 px type at 1080p, line pitch about 46 px. Unfocused items are about 55% grey. The focused
  item is white on a short, rough "brush" swatch, so focus is shown by shape, not only by colour.
- The **context line**: one sentence at the bottom left describing the focused item ("Play through the main story...").
  Under it is a **prompt bar** (glyph + verb) that changes with the active device.
- Submenus (Main Story > Continue / Load / New) replace the list in place; logo and background stay, the prompt bar gains
  "Back". Nothing opens in a box. A small dot beside "Bonuses" marks new content.

**Settings (03-09)**
- Full-screen black page, no panel border; margins about 105 px sides / 50 px top; small-caps page title about 34 px.
- Two tab levels: categories (Controls, Camera, HUD, Graphics, Audio, Language, Accessibility, Network) switched with the
  shoulder buttons, then sub-tabs (Basic / Controller / Keyboard and Mouse) switched with the triggers. The bumper glyphs
  sit at both ends of the strip.
- **Grid**: the list uses about 47% of the width. A gap of about 5% follows, then a **description pane** of about 40%,
  top-aligned with the first row. Row pitch is 68 px at 1080p (6.3% of the height). Rows are separated by 1 px rules.
- **Section headers** ("Character Controls", "When Aiming", "Volume", "Output") sit on a dim tab with an angled end.
- **Row types**: stepper (`<  Value  >` plus pip dots showing the position among N choices); tick slider (`< - |||| + >`
  plus a number, with a centre tick marking the midpoint); "opens a sub-screen" row (external-link icon: Display Area,
  Brightness, Button Configuration, Deadzone); disabled row (about 35% alpha, for example output display when not
  applicable); indented child rows that depend on their parent (Assist Level under Aim Assist, speaker levels under
  Audio Device).
- **Focus**: a full-width bright, bevelled bar with a soft sheen. Text turns white. A diamond appears outside the row on
  the right for the slider being edited.
- **Description pane**: what the option does, what each value means ("Toggle: ... Hold: ..."), then
  "(Default: X)". The controller sub-tab shows a **live layout diagram** in this pane.
- **Footer prompt bar** (centred): Reset All / Reset Category (or Subcategory) / Back. Keyboard glyphs swap in on PC (05).
- **Accessibility presets** (08): Visual / Auditory / Motion Sickness / Physical. Choosing one opens a modal listing the
  exact changes it will make, and **No** has focus by default.
- Changes apply live, with no "Apply" button. A long list shows a thin scrollbar between the list and the pane (06, 07).
  HUD has a separate **menu text size** and HUD size (07).
- No per-option performance cost hints are visible in these captures (RE Engine games use a VRAM meter; not verified here).

**Reading screens (10, 11, 12)**
- Files list: location sub-tabs, sort control, unknown entries as "???" (reveals the count), a **live preview** of the
  focused document, page counter "1/2", right-stick "Quick Scroll".
- Reader: centred title over a hairline, short measure (about 45 characters per line) over a dimmed document image,
  "2/2" pager below, Close in the prompt bar; the world stays faintly visible behind a blur.
- Pause (12): a centred list with the same focus bar, context line and prompt bar as the title, so every menu shares
  one grammar. Credits roll: no reputable static capture found (genre norm: slow roll, hold to speed up, then skip).

**Rules:** (1) one grammar everywhere (focus bar, context line, prompt bar, Back); (2) never a box on a box; (3) every
option explains itself and shows its default; (4) glyphs match the device; (5) quiet motion, the background is the drama.

## 2. Our current state (summary)
- `scenes/ui/main_menu.gd`: left column, IM Fell English SC title 84 px plus a red subtitle. Five serif items at 26 px
  (20 on phone), no boxes, red 2 px focus rule. Footer: tagline, credit and badge at 55% alpha. The 3D house diorama is the
  background (good, on par with the reference idea). Overlays (Choose your night, Credits, Endings, Quit) are **bordered
  panels** on 88% black (`_overlay`, about lines 444-466).
- `scripts/ui/settings_menu.gd`: a bordered panel at most 860x640 on 97% black. Six tabs (Display, Audio, Gameplay, Access,
  Controls, Language). Each row is an uppercase label with an optional 13 px description under it, then a control.
  Options are a single button that **cycles forward only** (`< VALUE >`). Toggles show ON/OFF text. Sliders are a thin red
  bar plus "%". Reset to defaults has **no confirm**. Touch drag scrolling works (`_pass_touch`).
- `scripts/ui/end_credits.gd`: an authored roll (42 px/s at 1080p, any input runs it 5x faster, a second press skips).
  This is already good. `ending_card.gd` has its own 8 s credits frame and Inter buttons.
- Notes: `game_manager.gd` `open_note()` (about line 4162) shows a book layout with two pages on wide screens and one on
  phones. It fades in over 0.3 s. There is **no pager or scroll for overflow** and no notes archive to re-read.
- `scripts/systems/gamepad.gd` already has `glyph(action, fallback)` and `device_changed(using_pad)` (prompt-bar hooks).

## 3. Gap list (ours vs the bar), by severity
| # | Gap | Where | Sev |
|---|---|---|---|
| G1 | No context line on any menu: the focused item is never explained | main_menu, pause, settings | High |
| G2 | No device-aware prompt bar (Confirm/Back/Reset/tab glyphs). Players on a pad or phone guess | all menus | High |
| G3 | Settings is a boxed dialog, while the title is box-less. Two visual grammars | settings_menu `_build` | High |
| G4 | Option rows cycle forward only. Left/right on a pad and tap-left on touch cannot step back | `_option` | High |
| G5 | Descriptions are optional and 13 px under the label. Many rows have none (Reduce motion, Invert, all Audio). No "(Default: X)" | `_row_label`, tabs | High |
| G6 | No row-level focus: focus lands on the inner button/slider, so a focused row is not visibly highlighted as a unit | `_row` | High |
| G7 | Overlays (Choose night, Credits, Endings, Quit) are bordered boxes, and Credits/Quit buttons skip `_style_title_action` | main_menu `_overlay` | Med |
| G8 | Keyboard/pad focus has no step-in (only hover gets the 30 px indent): mouse and pad feel different | `_style_title_action` | Med |
| G9 | No motion grammar: overlays and settings pop in instantly, with no list stagger and no focus transition | main_menu, settings | Med |
| G10 | No section headers inside long tabs (Display mixes look, window and performance) | `_tab_display` | Med |
| G11 | No performance cost hints. "Quality preset" sits below the options it overrides and never shows "Custom" | `_tab_display` | Med |
| G12 | No accessibility presets (Reduce scares/flash/motion/gore are separate toggles) | `_tab_access` | Med |
| G13 | Reset to defaults is instant and global: no confirm, no per-tab reset | `_on_reset` | Med |
| G14 | Settings cover the title scene at 97% black, which hides the live preview for brightness and graphics | `_build` dim | Low |
| G15 | Note reader has no pager or overflow handling (risk on phones with long notes) and no archive to re-read notes | game_manager `open_note` | Med |
| G16 | Credits overlay is a static 620x310 scroll box. The good roll (`end_credits.gd`) is not reused from the title | main_menu credits | Low |
| G17 | No "new" marker (for example a newly found ending) and no locked placeholders in the endings gallery copy | main_menu endings | Low |
| G18 | Labels are all caps in Inter: slower to read than sentence case for 20+ rows | `_row_label` | Low |

## 4. Original design spec: "Ink and Lamplight"
Our own identity: a dark house at night, letters written in ink, one warm lamp. Serif (IM Fell English SC) is for **titles
and the title menu only**. Inter is for everything you read or adjust. Accent: dried blood `#9b2d22` for focus and
`#eddfc6` bone for active text. No bevels, no sheen bars, no brush swatches (those belong to the reference).

**4.1 Grid and spacing** (design canvas 1280x720. Scale through `MC.dp_scale` and keep 48 dp minimum touch targets on phones)
- Outer margin 72 px desktop, safe area + 24 px on phones; 8 px base unit. Title menu: column on the left 36% (RTL:
  right), context line + prompt bar 40 px above the bottom, the house fills the rest.
- Settings, landscape at 1000 px wide or more: heading row (56 px), category strip (48 px), then **list on 7/12** of the
  content width, a 32 px gutter, and the **note pane on 5/12**. Prompt bar at the bottom (40 px).
- Phones/portrait: one column; the focused row expands an inline 16 px note; category strip scrolls sideways, sticky.
- Rows: 52 px desktop, 56 px phone. A 1 px `LINE` rule at 40% alpha between rows. Section headers are 32 px: small caps
  serif at 15 px plus a 24 px red hairline before the text (our own mark, not an angled tab).

**4.2 Type scale (px at 720p)**: title 84 / screen heading 36 (serif) / title-menu items 26 (serif) / category 16 (Inter
600, letter-spaced 1 px) / row label 18 (Inter, sentence case) / value 18 / note pane 16 (line height 1.45, measure 48
characters at most) / context line 16 / prompt bar 14 / footnote 13. Phone minimum 16 for anything read. Urdu: `I18N.style_text`
at 0.84x size, as the code already does.

**4.3 States** (one table used by title, pause, settings and overlays)
- Normal: bone at 78% (secondary) or 86% (primary).
- Focused (pad, keyboard or hover alike): bone at 100%, an 8 px step-in, a 2 px red rule on the reading-start side, and on
  settings rows a faint warm wash (`#9b2d22` at 10%) across the full row width.
- Pressed: rule thickens to 4 px for 80 ms. Disabled: 40% alpha, the note says *why* ("No save yet", "Desktop only").
- Editing (slider held): the value turns red and the note pane shows the live number plus the default.
- New: a 6 px red dot after the label until the item is viewed.

**4.4 Motion** (Tween, `TRANS_QUART` + `EASE_OUT`. With `reduce_motion` on: fades only and durations halved)
- Title intro: background fades from black over 1.2 s (exists), title at 0.4 s, items fade and rise 8 px with a 60 ms
  stagger, footer last. Focus change: rule, step-in and context-line cross-fade over 120 ms.
- Screen push (title to settings or overlay): the column fades out and moves 12 px towards the reading start (160 ms), the
  new screen fades in from the other side (200 ms), Back reverses in 140 ms. Total under 350 ms.
- Value change: the value text slides 6 px in the step direction (90 ms). Modals (confirm, preset diff): dim to 70% over
  150 ms, box-less content fades in, and default focus is the safe choice.

**4.5 Settings structure**
- Categories: **Display**, **Graphics**, **Audio**, **Controls**, **Accessibility**, **Language** (split today's Display
  into Display (brightness, head-bob, FOV, window) and Graphics (preset first, then options)). Use sub-groups, not
  sub-tabs, to keep the mobile depth shallow.
- Row kinds: stepper (`◂ value ▸`; the whole left or right half of the value is tappable; pips show position for 5
  choices or fewer); slider (track plus number, a small notch at the default); toggle (rendered as a 2-choice stepper so
  every row reads alike); action row (opens a sub-screen: brightness calibration, remap); child row (24 px indent, disabled
  when the parent is off).
- **Note pane**: (a) one-line purpose, (b) what each value does, (c) `Default: X`, (d) for graphics a **cost line**:
  `Cost: GPU ●●○  Battery ●○○` (our own dot meter from a static table in `graphics_settings`), (e) live preview where it is
  cheap. Brightness and FOV already preview in the world. In Graphics, the settings dim drops to 70% on the left half only,
  so the house diorama stays visible on the right as the preview.
- **Presets**: Graphics preset is the first row and changes to "Custom" when any child changes. Accessibility gets
  **comfort presets** (Calm nights: fewer jump scares, flashing reduced, no shake; Low motion; Easy reading: large
  subtitles and prompts, high contrast). Applying one shows a confirm that **lists the exact changes**, with Cancel focused.
- Reset: "Reset this tab" and "Reset everything", both confirmed. Changes keep applying live (no Apply button).

**4.6 Input**
- Prompt bar: device-aware via `Gamepad.device_changed`, our own plain glyphs (rounded key-caps, lettered circles), 2 to
  4 verbs, hidden on touch where on-screen buttons take over.
- Pad: D-pad/left stick moves focus. Left/right steps a value (hold to repeat after 350 ms, then every 80 ms). LB/RB
  switch categories. A confirm, B back, Y reset tab, right stick scrolls the note pane or reader.
- Keyboard: arrows/WASD, Enter/Space, Esc back, Q/E categories, R reset tab, with mouse hover equal to focus.
- Touch: tap a row to focus it and show its note. Tap the value halves to step. Drag scrolls (keep `_pass_touch`). Android
  back means `ui_cancel`. Back sits in the heading on the reading-start side and is 48 dp or larger.

**4.7 Scroll and reading screens**
- **Notes reader**: keep the paper book. Add a page counter `1 / 3` plus pager arrows (L/R, swipe, tap the page edge) and
  pagination by measured height instead of the fixed 50/50 split. Measure is 60 characters at most. Close goes in the
  prompt bar. Optional "Typed / Handwritten" toggle later.
- **Notes archive** (pause > Notes, and title > Extras when unlocked): list on the left with read/unread dots, unknown
  entries shown as a blank line with "Not found", the reader preview on the right (single column on phones).
- **Credits**: reuse `end_credits.gd` from the title (no box), skip prompt in the bar, red-hairline section headers.
  **Endings gallery**: full-screen, box-less; found endings show a one-line epitaph, locked ones a dim silhouette, "new" dots.

## 5. Prioritised implementation steps
| P | File | Change | Effort |
|---|---|---|---|
| 1 | `scripts/ui/prompt_bar.gd` (new) | Device-aware prompt bar component (verbs list, `Gamepad.glyph`, hides on touch); add to title, pause, settings, reader | M |
| 2 | `scenes/ui/main_menu.gd` | Context line under the column, fed by `focus_entered` on each item (texts in i18n CSV); same for disabled reasons | S |
| 3 | `scenes/ui/main_menu.gd` `_style_title_action` | Give `focus` the same 8 px step-in as hover (fixes G8); 120 ms tween on the rule and indent | S |
| 4 | `scripts/ui/settings_menu.gd` `_option`/`_toggle` | Replace the forward-only cycler with a stepper (`◂ ▸`, left/right input, tap halves, pips); toggles become 2-choice steppers | M |
| 5 | `scripts/ui/settings_menu.gd` `_row` | Make the row the focus target (a `Button`/`Control` wrapping the label and control), with the warm full-width focus wash | M |
| 6 | `scripts/ui/settings_menu.gd` `_build` | Box-less full-screen layout: 7/12 list + 5/12 note pane on landscape, inline note on phones; move descriptions into the pane and add `Default:` | M |
| 7 | `scripts/ui/settings_menu.gd` tabs | Write a description for every row; add section headers; split Display/Graphics; Graphics preset first with "Custom" | M |
| 8 | `scripts/ui/settings_menu.gd` `_input`, `_on_reset` | LB/RB and Q/E switch categories; Y/R reset tab; confirm modal for reset (Cancel focused) | S |
| 9 | `scenes/ui/main_menu.gd` `_overlay` | Box-less overlays (dim gradient + left column), restyle Credits/Quit/Endings buttons with `_style_title_action`, push/back transitions | M |
| 10 | `scripts/ui/settings_menu.gd` + graphics settings script | Cost dots per graphics option (static table) in the note pane; half-screen dim on Graphics for live preview | M |
| 11 | `scripts/systems/game_manager.gd` `open_note` / `_layout_note_book` | Measured pagination + page counter + pager input; verify the longest note (for example `lore_ravi_journal`) on the phone | M |
| 12 | `scripts/ui/settings_menu.gd` `_tab_access` | Comfort presets with a confirm that lists the changes | M |
| 13 | `scenes/ui/main_menu.gd` | Intro stagger (60 ms, 8 px rise, fades only with `reduce_motion`); credits from the title via `end_credits.gd` | S |
| 14 | new `scripts/ui/notes_archive.gd` | Notes archive (pause + title Extras), list + preview, unread dots; needs a "notes read" save field | L |
| 15 | `scenes/ui/main_menu.gd` endings | Full-screen box-less gallery, locked silhouettes, "new" dots | M |

Verify each step: `evidence/verify/` captures at 1280x720, phone landscape and portrait, EN and UR (RTL mirrors rule side
and step direction); drive with pad only, keyboard only and touch only; focus must never be lost after closing a screen.
