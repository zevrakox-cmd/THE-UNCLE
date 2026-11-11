# THE UNCLE — Mobile Touch Controls: Research & Recommended Layout

**Project:** THE UNCLE — PS1-style first-person horror, Godot 4.7, Android
**Scope of this document:** research only. **No source file was modified.** No Godot run, no commit.
**Date of research:** 2026-11-11
**Primary reference device for all numbers:** landscape Android phone, 2400×1080 px @ ~420 dpi
(= 914 × 411 dp). See "dp" definition in §4.1.

---

## 0. TL;DR — the six things to change

1. **The current HUD is sized in raw pixels, not dp.** On a 3× phone the 100 px INTERACT button is ~33 dp and the 76 px secondary buttons are ~25 dp — below Android's 48 dp minimum and WCAG's 24 CSS-px floor. On an mdpi device the *same code* yields 100 dp buttons. Same code, two different games. (`scripts/ui/mobile_controls.gd:12`, `:647-665`)
2. **Eight buttons are always in the bottom-right corner.** On a 1280×720 screen the cluster occupies ~23 % of width × 42 % of height. Successful horror games show **only** the buttons that are currently valid (Granny hides *Shoot* unless you hold a loaded shotgun).
3. **One surface (the right zone) currently means four things**: look-drag, flick-to-look, tap-to-interact, and tap-ambiguity disambiguation. Tap-to-interact should be **armed only when an interact prompt is on screen**.
4. **Sprint by pushing the stick past 88 % is correct** — keep it. It is the documented pattern for "hold-to-crouch-or-sprint" and it frees the thumb.
5. **Add gamepad support.** Four separate, highly-upvoted reviews across two games are literally just "please add controller support".
6. **There is no dedicated "hide" action.** In a game about hiding, hiding must be a first-class, one-tap, discoverable action — not a side effect of looking at a closet.

---

## 1. What the game actually needs

Actions the player must be able to perform simultaneously and how often. Derived from the game's
`InputMap` (`project.godot:99-133`) and the existing touch script (`scripts/ui/mobile_controls.gd`).

| Action | InputMap name | Frequency | Notes |
|---|---|---|---|
| Move / walk | (analog) | Constant | `player._set_mobile_input(dir)` |
| Sprint / run | `sprint` | Frequent (panic) | Currently stick-threshold at 0.88 |
| Look / turn | (custom `apply_look_delta`) | Constant | |
| Interact / pick up / open | `interact` | Very frequent | `player._interact_target()` exists |
| Crouch / sneak | `crouch` | Frequent | Shrinks hitbox, quieter |
| Flashlight / torch | `flashlight` | Frequent | Battery-limited |
| **Hide (enter/leave hiding spot)** | **none — via `interact`** | Frequent | `scripts/player/player_controller.gd:1281`, `Game.notify_hiding_spot()` |
| Jump | `jump` | Rare | |
| Throw | `throw` | Rare | |
| Drop (held item) | `drop` | Occasional | |
| Weapon toggle / fire | `weapon_toggle` / `weapon_fire` | Rare | **Not present in `project.godot` InputMap** |
| Pause / menu | `pause` | Rare | Not in InputMap either; handled by code path |

**Findings that fall straight out of this table:**

- `weapon_toggle` and `weapon_fire` are **not in the InputMap**. `_send_action()` bails on
  `if not InputMap.has_action(action): return` (`scripts/ui/mobile_controls.gd:578`), so both
  weapon buttons are **dead** even when the script shows them (`scripts/ui/mobile_controls.gd:606-608`,
  visibility gated at `:304-306`).
- There is no `hide` action at all. Hiding rides on `interact`, which means it is **not
  discoverable** and **not repeatable** without a prompt.
- The `InputMap` has no gamepad events for any gameplay action, only `ui_*` defaults
  (`project.godot:67-98`). No controller support exists today.

---

## 2. What the current implementation does (audit)

`scripts/ui/mobile_controls.gd` is 665 lines. Current behaviour, condensed:

| Element | Implementation | Line |
|---|---|---|
| Touch-device gate | `OS.get_name()` in {Android, iOS} or debug + `qa_touch` meta; else `queue_free()` | `:63-65` |
| Move stick | Fixed-position stick, bottom-left, radius 100 px, knob 80 px | `:103-125`, `:641-649` |
| Sprint | Stick travel > 0.88 ⇒ `sprint` | `:315`, `:428` |
| Look zone | Transparent rect covering `anchor_left = 0.4` → right 60 % of screen | `:130-139` |
| Look drag | `event.relative * look_sensitivity` (0.0025, **fixed, no slider**) | `:416`, `:13` |
| Flick-to-look | Release with `>32 px` in `<0.5 s` ⇒ clamped impulse (yaw ±25°, pitch ±15°) | `:399-401`, `:434-442` |
| Tap-to-interact | Release with `≤0.35 s` and `< 32*0.6 px` ⇒ `_try_tap_interact()` | `:403-406`, `:451-460` |
| Buttons | 8 buttons on a rigid 3×3 grid in the bottom-right (see below) | `:650-665` |
| Interact highlight | Button alpha pulses while `Game._prompt.visible` | `:332-350` |
| Gyro | Opt-in only, `set_gyroscope_enabled()`, accelerometer-based | `:471-503` |
| Haptics | Presets LIGHT/MEDIUM/HEAVY/TAP/PAUSE/FOOTSTEP/SETTING_CHANGE | `:508-556` |
| Large buttons | `A11y.large_buttons` ⇒ ×1.2 scale | `:77-78`, `:572-574` |
| Focus-loss reset | `NOTIFICATION_APPLICATION_FOCUS_OUT` ⇒ `_reset_touch_input()` | `:596-597` |
| Safe area | `DisplayServer.get_display_safe_area()` margins | `:636-640` |

### 2.1 Concrete problems

**P1 — Density-blind sizing (the big one).** Every dimension is a raw pixel constant: `joystick_radius = 100.0`
(`:12`), knob `80*scale_factor` (`:648`), button `100`/`76 * scale_factor` (`:655`). Android's own
guidance is explicit that pixel sizing breaks across densities and that 48 dp ≈ 9 mm *regardless of
screen size* — that is the whole point of the unit ([Android Accessibility Help](https://support.google.com/accessibility/android/answer/7101858?hl=en),
[developer.android.com](https://developer.android.com/training/multiscreen/screendensities)).
At 3× density (xxhdpi/480 dpi): 100 px = **33 dp**, 76 px = **25 dp**, knob 80 px = **27 dp**.
At 2.625× (420 dpi): 100 px = 38 dp, 76 px = 29 dp.
Both are **under the 48 dp floor** that Google Play's own Tier 2 adaptive-quality checklist
enforces ("Touch targets are at least 48 dp", test `T-Touch_Targets`:
[developer.android.com](https://developer.android.com/docs/quality-guidelines/adaptive-app-quality/tier-2)).
On a 2400-px-wide phone the whole 8-button cluster spans 300 px = **12.5 % of screen width** and
**~25 % of screen height** while each button is only 3.2 % of screen width — i.e. tiny, tightly packed,
and in the exact place thumbs land.

**P2 — Eight permanent buttons, four of them situational.** The `positions` dictionary (`:650`) pins
`jump`, `throw`, `drop`, `weapon_toggle`, `weapon_fire` to fixed grid cells forever. In a horror game
these are the *rare* actions; the *frequent* actions (torch, hide, sprint, crouch) are squeezed into
whatever space is left. Microsoft's touch-design guidance is the opposite: rank actions by frequency
and place primary actions on the thumb wheels, less-frequent actions in the upper zone, and **change
the layout based on game state** ([Microsoft GDK designer's guide](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/game-streaming/building-touch-layouts/game-streaming-tak-designers-guide?view=gdk-2604)).

**P3 — Right zone means four things at once.** `look` drag, flick-look impulse, tap-to-interact and
tap/drag disambiguation all live in the same 60 % of the screen (`:374-381`, `:396-406`, `:416-419`).
A 32 px / 0.35 s threshold is a hair-trigger: a fast look flick or a slightly-late release fires
"interact" instead of "look". Mobile Free To Play's core rule applies — *"if users are constantly
fighting against the control mechanics or if users cannot understand what to do quickly… it will kill
your game"* ([Mobile Free To Play](https://mobilefreetoplay.com/control-mechanics/)).
Player reviews of comparable games show exactly this failure mode (see §9).

**P4 — Crouch (hold) sits directly under Jump.** Grid cell `(1,0)` = crouch, `(1,1)` = jump, with a
24 px gap (`:655`, `:657`). Crouch is press-and-hold (`_press_crouch` / `_release_crouch`, `:263-270`),
so a thumb that slides upward while crouching lands on Jump. Vertical adjacency of a *held* button and
an *impulse* button is a classic mis-tap generator.

**P5 — Haptics never fire for the three main buttons.** `_configure_touch_actions()` sets every button's
`mouse_filter = MOUSE_FILTER_IGNORE` (`:606`), which means the `button_down`/`button_up` connections
made at `:152-153`, `:177-178`, `:201-202` **never fire**. The real activation path is the manual
hit-test in `_handle_touch()` (`:363-369`), which calls `_send_action()` with **no haptic**.
`trigger_haptic()` is therefore reachable only from the pause button and the tap-to-interact path.
`haptic_for_action()` (`:559`) is dead code. Net effect: the game is silent and vibration-free on the
two most important buttons (interact, torch).

**P6 — `Input.parse_input_event()` duplicates the press.** `_send_action()` calls both
`Input.action_press(action)` and `Input.parse_input_event(event)` (`:580-585`). That fires
`is_action_just_pressed()` twice per touch, which can double-trigger door/flashlight logic.

**P7 — Look sensitivity is not adjustable.** `look_sensitivity = 0.0025` is a fixed export with no
settings entry, no per-axis control, no invert-Y. Every comparable first-person mobile game ships a
sensitivity slider; Slender Rising's own store page advertises *"if you're wondering how to change the
controls go to settings"* ([App Store](https://apps.apple.com/us/app/slender-rising-free/id589534981)).

**P8 — Gestures are not density-aware.** `swipe_threshold = 32.0` (`:14`) is in pixels. Android's
own example in the density guide uses a **16 dp** gesture threshold precisely because a fixed pixel
threshold becomes half as sensitive on a high-density panel
([developer.android.com](https://developer.android.com/training/multiscreen/screendensities)).

**P9 — No left-handed mode, no one-handed mode, no layout mirroring.** ~49 % of people hold a phone
one-handed and 75 % of interactions are thumb-driven
([Smashing Magazine — The Thumb Zone](https://www.smashingmagazine.com/2016/09/the-thumb-zone-designing-for-mobile-users/)).

**Positives worth keeping:** the sprint-as-stick-threshold pattern (`:315`, `:428`); the interact
button pulse on prompt (`:332-350`); gyro opt-in rather than default (`:471-503`); focus-loss input
reset (`:596-597`) — Granny shipped a bug for years whose fix was *"Fixed a bug that could cause the
player to become immobile after a new day"*
([Google Play listing](https://play.google.com/store/apps/details?id=com.dvloper.granny)).

---

## 3. How successful mobile first-person horror games actually do it

### 3.1 Granny (DVloper) — the genre benchmark
**500 M+ downloads, 4.38 M Google Play reviews**
([Google Play](https://play.google.com/store/apps/details?id=com.dvloper.granny)).

Its complete mobile control inventory, from the community wiki
([Granny Wiki — Controls & Symbols](https://granny.fandom.com/wiki/Controls_%26_Symbols)):

| Granny control | Function | Visibility rule |
|---|---|---|
| Walk (Joystick) | Move — "walk or crouch" | always |
| Player icon | **Crouch / stand up (toggle)** | always |
| Hand | Pick up / use item / open door | always |
| Shoot | Fire shotgun or crossbow | **only visible when you pick up a loaded Shotgun or Crossbow** |
| Drop | Drop held item, free your hand | contextual |
| Down arrow / Up arrow | **Hide in / get out of** Chest, Bed, Car | **only at a hiding spot** |
| Gasoline Filler | Fill the car tank | **only when aiming at the tank while holding the can**; hold to use |
| Settings | Pause, **change sensitivity at any time**, exit to menu | always |

Three lessons, all directly transferable:

1. **Crouch is a toggle button, not a hold.** *"Crouching can be toggled on or off using specific
   controls. On the mobile port, the control is pressing the white button depicting a person, the
   button's icon shows what crouching state the Player is in."*
   ([Granny Wiki — Crouching](https://granny.fandom.com/wiki/Crouching)). A toggle frees the thumb;
   a hold does not.
2. **Contextual buttons only exist when they are valid.** Shoot appears with a loaded shotgun; the
   hide arrow appears only at a hiding spot; the fuel filler only appears when aimed at the tank.
3. **Sensitivity is a live settings-menu property**, not a build-time constant.

### 3.2 SlenderMan's Forest (mobile)
Its store description lists the control features verbatim: *"Very responsive controls with layout
options!"* and *"Flashlight control; Switch between Short, Long distances and Off!"*
([App Store](https://apps.apple.com/us/app/slendermans-forest/id572407753)). Note the **torch is a
3-state control**, not a 2-state toggle.

### 3.3 Slender Rising (first-person, mobile, free)
Its reviews prove the market's demand: *"this game needs a joystick or two so you can run away from
the Slenderman"*, *"the only problem I had with the game were the controls. You had to tap and tap and
tap instead of using a joystick"*, *"if you're wondering how to change The controls go to settings"*
([App Store](https://apps.apple.com/us/app/slender-rising-free/id589534981),
[review feed](https://itunes.apple.com/us/rss/customerreviews/id=589534981/sortBy=mostRecent/json)).

### 3.4 Identity V (asymmetric horror, 133 k App Store ratings)
Its control complaint is about **movement feel**, not button count: *"Movement is so clunky…"*
([App Store](https://apps.apple.com/us/app/identity-v/id1347780764),
[review feed](https://itunes.apple.com/us/rss/customerreviews/id=1347780764/sortBy=mostRecent/json)).
Movement quality is the thing players notice.

### 3.5 The Ghost – Multiplayer Horror (first-person, mobile)
Complaints are about **onboarding and layout**, not mechanics: *"The game was super laggy and there was
no clear instructions"*, *"There is no way to know where to actually find the items needed in game"*,
and — critically for us — *"Not working well for iPhone 17 Pro Max"*
([App Store](https://apps.apple.com/us/app/the-ghost-multiplayer-horror/id1557035248),
[review feed](https://itunes.apple.com/us/rss/customerreviews/id=1557035248/sortBy=mostRecent/json)).

### 3.6 What the platform guidance says

| Rule | Source |
|---|---|
| Touch targets ≥ **48 × 48 dp**; ~9 mm physical; separate by ≥ 8 dp | [Android Accessibility Help](https://support.google.com/accessibility/android/answer/7101858?hl=en), [Material 3](https://m3.material.io/foundations/designing/structure) |
| Play Tier 2 checklist: *"Touch targets are at least 48dp"*, test `T-Touch_Targets` | [Android adaptive app quality — Tier 2](https://developer.android.com/docs/quality-guidelines/adaptive-app-quality/tier-2) |
| WCAG 2.2 SC 2.5.8 (AA): target ≥ **24 × 24 CSS px**, or sufficient 24 px-circle spacing | [W3C Understanding 2.5.8](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html) |
| WCAG 2.2 SC 2.5.5 (AAA): target ≥ **44 × 44 CSS px**; *"larger sizes are used to reduce the possibility of unintentional actions"* | [W3C Understanding 2.5.5](https://www.w3.org/WAI/WCAG22/Understanding/target-size-enhanced.html) |
| Touch targets **extend beyond the visual bounds** (a 24 dp icon can have a 48 dp target) | [Android Accessibility Help](https://support.google.com/accessibility/android/answer/7101858?hl=en) |
| Only ~2 simultaneous thumb inputs; primary action on the right wheel; **infrequent actions in the upper zone**; **upper-left reserved for system buttons**; **stay minimal, eliminate unnecessary buttons**; **change layout by game state**; **gyro is optional and must have a non-gyro fallback** | [Microsoft GDK designer's guide](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/game-streaming/building-touch-layouts/game-streaming-tak-designers-guide?view=gdk-2604) |
| Use a **relative joystick** when the game has a walk→run speed threshold (exactly our sprint rule) | [Microsoft GDK](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/game-streaming/building-touch-layouts/game-streaming-tak-designers-guide?view=gdk-2604) |
| Gesture thresholds should be expressed in **dp**, not px | [developer.android.com](https://developer.android.com/training/multiscreen/screendensities) |
| 49 % one-handed use; 75 % of interactions are thumb-driven; keep frequent actions in the easy thumb zone | [Smashing Magazine — Thumb Zone](https://www.smashingmagazine.com/2016/09/the-thumb-zone-designing-for-mobile-users/) |
| Never fight what the audience already knows; user-test early and often | [Mobile Free To Play](https://mobilefreetoplay.com/control-mechanics/) |
| 1 dp = 1/160 inch baseline; `px = dp × (dpi/160)` | [developer.android.com](https://developer.android.com/training/multiscreen/screendensities) |

---

## 4. RECOMMENDED LAYOUT

### 4.0 Design rules (in priority order)

1. **Six visible controls maximum.** Move, Look, INTERACT (primary), TORCH, CROUCH, PAUSE. Everything
   else is contextual or lives behind the MORE button. Rationale: GDK *"start from a template and stay
   minimal… eliminate all unnecessary buttons"* + *"change the touch layout or modify state based on
   the dynamic game state"*.
2. **One primary button whose identity follows the prompt.** The 72 dp INTERACT button shows
   `INTERACT` / `PICK UP` / `OPEN` / **`HIDE`** / `UNHIDE` depending on what the crosshair is on
   (`Game._prompt` already exists — `scripts/ui/mobile_controls.gd:337`). This solves the missing
   `hide` action **without adding a button**.
3. **Size in dp, position in dp-from-edge with % as a sanity clamp.** Never scale HUD with
   `min(view/1280, view/720)` (the current `:634`) — that is resolution scaling, not density scaling.
4. **Hit area ≥ visual + 8 dp padding on every side**, and ≥ 8 dp of empty space between adjacent hit
   areas (WCAG 2.5.8 spacing exception; Android's 8 dp separation guidance).
5. **Never place a hold-button vertically adjacent to an impulse button** (fixes P4).

### 4.1 Landscape layout — position table

Positions are **% of the visible screen rect**, measured from the top-left (x = % width, y = % height).
Sizes are **dp**. The `%` column is the equivalent on the 914 × 411 dp reference phone; the
implementation should anchor to the corner in **dp** and clamp the `%` so that on a tablet the cluster
does not drift toward the middle (per Android's guidance to avoid using physical hardware values for
layout decisions — [developer.android.com](https://developer.android.com/develop/ui/compose/layouts/adaptive/support-different-screen-sizes)).

| # | Control | Visual size (dp) | Hit area (dp) | Position % (W, H) | Anchor | Always visible? |
|---|---|---|---|---|---|---|
| 1 | **Move stick** (floating) | knob 56 Ø, base 132 Ø @ 25 % alpha | activation zone: x < 38 % W **and** y > 45 % H | rest pos (13 %, 77 %) | bottom-left | yes |
| 2 | **Look** (drag) | — | whole right region, x > 40 % W, minus all button rects | — | full-screen right | yes |
| 3 | **INTERACT** (primary) | **72 Ø** | 88 Ø | centre **(92 %, 80 %)** | bottom-right | yes |
| 4 | **TORCH** | 56 Ø | 72 Ø | centre **(92 %, 56 %)** | right column, above interact | yes (after torch acquired) |
| 5 | **CROUCH** (toggle) | 56 Ø | 72 Ø | centre **(77 %, 84 %)** | inner column | yes |
| 6 | **MORE** (radial / action menu) | 48 Ø | 64 Ø | centre **(77 %, 40 %)** | inner column, upper | yes |
| 7 | **PAUSE** | 24 icon | 48 Ø | centre **(4 %, 6 %)** | top-left | yes |
| — | *HIDE / OPEN / PICK UP* | — | — | *same slot as INTERACT (#3); icon + label change* | — | contextual |
| — | *FIRE / RELOAD* | 64 Ø | 80 Ø | centre **(92 %, 56 %)** — replaces TORCH | right column | contextual (weapon equipped) |
| — | *DROP* | 48 Ø | 64 Ø | inside MORE menu | — | contextual (carrying item) |
| — | *THROW* | 48 Ø | 64 Ø | inside MORE menu | — | contextual (holding throwable) |
| — | *SPRINT (toggle alt.)* | 48 Ø | 64 Ø | inside MORE menu | — | accessibility alternative |

**Spacing check on the reference device (914 × 411 dp)** — all hit areas must be ≥ 8 dp apart:

```
INTERACT hit: x 797–885, y 285–373        (right margin 29 dp, bottom margin 38 dp)
TORCH    hit: x 805–877, y 194–266   gap to INTERACT = 19 dp ✓
CROUCH   hit: x 668–740, y 309–381   gap to INTERACT (x) = 57 dp ✓ ; gap to HIDE = 18 dp ✓
HIDE/MORE hit: x 668–740, y 219–291 (HIDE) / 132–196 (MORE) ; gap HIDE↔MORE = 23 dp ✓
```

### 4.2 ASCII diagram (landscape, screen edges)

```
┌──────────────────────────────────────────────────────────────────────────┐
│ ⏸                                        [ HUD: objective / compass ]   │  4%,6% (pause)
│                                                                          │
│                                                                          │
│                          ( look-drag zone : x > 40 % W )                 │
│                                                                          │
│                                                                          │
│                                                  ○ MORE          56 %    │
│                                                  48 dp                  │
│                                                   ○ TORCH       56 %    │
│   ╭───────╮                              72 dp     56 dp                │
│   │  ◎    │                              ○ INTERACT  80 %               │
│   │ stick │              ○ CROUCH 84 %    72 dp                          │
│   ╰───────╯  77 %                                                      │
│    13 %                                                             92 % │
└──────────────────────────────────────────────────────────────────────────┘
```

### 4.3 Moving stick — details

- **Floating (recommended default).** The stick spawns wherever the thumb lands inside the activation
  zone (x < 38 % W, y > 45 % H). This eliminates "I can't find the stick" — a real complaint pattern
  — and lets the player re-grip. The Xbox GDK notes relative joysticks are *"more familiar to players
  who are accustomed to a gamepad"* and that a non-relative stick gives *"a higher skill ceiling"*;
  for a horror game, familiarity wins.
- **Fixed stick as an accessibility alternative** at rest position (13 %, 77 %).
- **Sprint at ≥ 85 % travel** (keep the current 0.88; 0.85 feels better because 0.88 is hard to
  hit exactly with a thumb). GDK explicitly documents the joystick-with-`actionThreshold` pattern for
  "walk to sprint" — [Microsoft GDK](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/game-streaming/building-touch-layouts/game-streaming-tak-designers-guide?view=gdk-2604).
- **Sneak**: stick travel < 35 % ⇒ walk speed; treat "slow" as the default creep speed in a horror
  game (Granny's joystick is documented as *"Used to move (walk or crouch)"* —
  [Granny Wiki](https://granny.fandom.com/wiki/Controls_%26_Symbols)). **CROUCH then becomes a
  separate toggle** for going fully prone/silent.

### 4.4 Look — details

- **Relative drag only.** No flick-impulse. The current flick-look (`:399-401`, `:434-442`) fires a
  ±25° yaw snap that the player cannot aim with, and it competes with tap-to-interact. Delete it.
- **Look zone = x > 40 % W**, minus button hit rects. Keep the current 0.4 split (`:133`); it is fine.
- **No acceleration, no smoothing on drag.** Smoothing belongs to the gyro path only.
- **Gyro** stays opt-in and off by default (current behaviour at `:471-503` is correct), but gains:
  a gyro-sensitivity slider, and a "gyro only while touching" mode. GDK: *"Using a gyroscope with a
  touchpad is preferred"* and *"Always on" style of gyroscope … does not work well for players in
  moving vehicles"* — so never force it on.

### 4.5 Interact — details

- **Primary button, 72 dp visual / 88 dp hit.** It is the single most-used control; it gets the
  largest target and the most reachable slot.
- **Its icon and label are driven by `Game._prompt`** (already read at `:337`). When the prompt says
  "Hide", the button becomes a HIDE button — this is how the missing `hide` action gets a dedicated,
  discoverable, one-tap affordance without adding HUD clutter.
- **Hold-to-use interactions work by holding the same button** (Granny's gasoline filler is a hold).
- **Tap-to-interact survives as a shortcut, but only when armed.** Arm tap-to-interact *only* while
  an interact prompt is visible; otherwise the tap is a look micro-adjust or a no-op. This removes the
  0.35 s / 32 px ambiguity almost entirely.
- **Pulse/highlight on prompt** — keep the existing behaviour (`:332-350`); it is good practice.

### 4.6 Torch, Crouch, Hide

- **TORCH** 56 dp, 3-state (OFF / SHORT / WIDE) if the game's torch supports a cone, otherwise a
  2-state toggle. Copy SlenderMan's Forest's "Short, Long, Off"
  ([App Store](https://apps.apple.com/us/app/slendermans-forest/id572407753)).
- **CROUCH** 56 dp, **toggle by default** (Granny-style), with a *hold* option in accessibility
  settings. Icon shows the current state (Granny changes the icon art).
- **HIDE** uses the INTERACT slot, but **additionally** place a small down-arrow cue in the inner
  column (77 %, 62 %) that appears only within ~2 m of a hiding spot, mirroring Granny's
  down-arrow ([Granny Wiki](https://granny.fandom.com/wiki/Controls_%26_Symbols)). Redundant cues cost
  nothing and help discovery.

### 4.7 Rare actions → MORE menu

`THROW`, `DROP`, `weapon_toggle`, `weapon_fire`, `reload`, `weapon_swap`, and an alternative
`SPRINT` toggle live inside a 48 dp **MORE** button that opens a radial/grid menu (GDK's Sea of
Thieves radial-menu pattern, same source as §3.6). The weapon FIRE button additionally appears as a
64 dp button in the TORCH slot **only while a loaded weapon is equipped** — Granny's *Shoot* rule.

### 4.8 Pause / system

Top-left, 48 dp hit target, 24 dp icon. GDK: *"The upper-left corner is reserved for system buttons.
Players are expecting similar actions that might pause or navigate the game in the upper row."*

---

## 5. Buttons vs gestures — decision table

| Action | Button? | Gesture? | Verdict and reason |
|---|---|---|---|
| **Move** | — | ✗ | **Analog stick only.** Continuous 360°, needs 8-way precision and a deadzone. GDK: the left inner wheel is *"reserved for only one control that moves the character around"*. Reviews explicitly condemn tap-to-move: *"You had to tap and tap and tap instead of using a joystick"* ([Slender Rising](https://apps.apple.com/us/app/slender-rising-free/id589534981)); *"it wouldn't let me move anywhere… I stayed in the same spot"* (same source). **Do not ship tap-to-move.** |
| **Look / turn** | ✗ | **✓ drag** | Relative drag, continuous, analog. A stick would waste the thumb and lose precision. Gyro as an *optional add-on*, never a replacement. |
| **Interact** | **✓ button (primary)** | ✓ *optional* tap shortcut | The button is the reliable path — it can be held, it is visible, it is discoverable, and it survives the prompt system. Tap-on-screen is a **shortcut armed only when a prompt is visible**, never the sole way. |
| **Crouch** | **✓ button (toggle)** | ✗ | A toggle frees the thumb; a hold does not. Granny uses a toggle. Offer hold as an option. |
| **Hide** | **✓ (reuses the INTERACT slot, label changes)** | ✗ | Must be one tap and must be obvious. Never a two-step "look at closet then press the same button you pressed to open it". |
| **Torch** | **✓ button (toggle / 3-state)** | ✗ | High frequency, must be instant, must be state-visible. |
| **Run / sprint** | ✗ *by default* | ✓ *stick threshold* | Stick past 85 % = sprint. Keeps the thumb free. Provide an explicit SPRINT toggle in the MORE menu as an accessibility alternative. GDK documents this exact pattern. |
| **Jump** | ✓ button | ✗ | Infrequent → GDK's upper zone. Do **not** stack it directly under a held button. |
| **Throw / Drop** | ✓ contextual button *or* MORE menu | ✗ | Situational — only meaningful when holding something. |
| **Fire (weapon)** | ✓ contextual button | ✗ | Only exists while a weapon is equipped (Granny's *Shoot* rule). |
| **Pause** | ✓ button (top-left) | ✗ | GDK: upper-left is for system buttons. |
| **Menu navigation** | — | ✓ native UI taps | *"In Fortnite, native touch is supported when playing through Xbox Cloud Gaming."* GDK. Use real UI for menus; do not drive menus with the gamepad emulation layer. |
| ✗ **Pinch-zoom on the play surface** | ✗ | ✗ | Directly conflicts with look-drag. |
| ✗ **Long-press on the look surface** | ✗ | ✗ | Conflicts with drag and with tap-to-interact; nothing in this game needs it. |
| ✗ **Two-finger gestures during play** | ✗ | ✗ | Multi-touch bugs are endemic on mobile (see the comment on [Mobile Free To Play](https://mobilefreetoplay.com/control-mechanics/)). |

---

## 6. Accessibility options to ship

| # | Option | Default | Why / source |
|---|---|---|---|
| 1 | **Control size preset**: Standard / Large / Extra-large (×1.0 / ×1.25 / ×1.4) — scales the **hit area**, not only the art | Standard | ≥ 48 dp floor must hold at every preset ([Material 3](https://m3.material.io/foundations/designing/structure), [Android Accessibility](https://support.google.com/accessibility/android/answer/7101858?hl=en)). The existing `A11y.large_buttons` ×1.2 (`:572-574`) is a good hook but must scale dp, not px. |
| 2 | **Look sensitivity slider**, separate horizontal and vertical, plus **invert-Y** | 1.0 (was fixed 0.0025) | Review demand: *"if you're wondering how to change The controls go to settings"*; Granny exposes sensitivity in its pause menu ([Granny Wiki](https://granny.fandom.com/wiki/Controls_%26_Symbols)). |
| 3 | **Gyro: Off / While-touching / Always**, plus gyro sensitivity | **Off** | GDK: gyro must be optional and needs a non-gyro fallback. Opt-in is already correct in the code (`:471-503`). |
| 4 | **Hold vs Toggle** for crouch, sprint, interact | Toggle | Granny's toggle model; frees the thumb for tremor users. |
| 5 | **Left-handed / mirrored layout** | off | ~49 % one-handed use ([Smashing Magazine](https://www.smashingmagazine.com/2016/09/the-thumb-zone-designing-for-mobile-users/)). |
| 6 | **One-handed mode** (right thumb only: stick on the right, look by drag on the left) | off | Same source; also serves accessibility switch users. |
| 7 | **Haptics: Off / Light / Full** | Light | Some users disable vibration system-wide; also the current code never fires haptics on the main buttons (P5). |
| 8 | **Reduced motion**: camera shake, head-bob, PSX affine warping, grain, flash, jump-scare intensity — all individually disableable | off (full intensity) | PS1-style affine warping + shake is a vestibular trigger; WCAG's "Motion Actuation" and platform "reduce motion" settings exist for this reason. |
| 9 | **Interaction assist**: wider interact cone, snap-to-target, larger pickup window, optional auto-interact on contact | off | Directly addresses *"The graphic is good but I don't like the Controls and camera"*-type friction and low-visibility aiming in a dark game. |
| 10 | **High-contrast HUD + larger UI text + Urdu/RTL** | follows system | The project already has `I18N` with Urdu support and `I18N.style_text()` calls in the touch script (`:628`). Keep and expose a HUD scale. |
| 11 | **Per-input-device prompts** (touch glyphs vs gamepad glyphs) | auto | GDK: *"the UI shows gamepad-specific button prompts when gamepad input is detected … touch prompts when touch input is detected."* |
| 12 | **Remappable / repositionable buttons** (drag in a settings screen) | off | Strongly implied by the Slender review about changing controls; the highest-effort but highest-differentiation option. |
| 13 | **Difficulty-of-controls** (not enemies): auto-walk, auto-interact, aim assist | off | Separates "the game is hard" from "the controls are hard" — the top complaint in §9. |

---

## 7. Five common mistakes to avoid

### Mistake 1 — Sizing the HUD for *your* phone (pixels, not dp)

**The mistake:** Hard-coding pixel sizes and scaling by `min(view.x/1280, view.y/720)`.

**Why it fails:** The same code produces a 33 dp button on a 3× phone and a 100 dp button on an mdpi
one. Google: *"A touch target of 48x48dp results in a physical size of about 9mm, regardless of screen
size"* and *"Consider making touch targets at least 48x48dp, separated by 8dp of space or more"*
([Android Accessibility Help](https://support.google.com/accessibility/android/answer/7101858?hl=en)).
Play's Tier 2 checklist tests it as `T-Touch_Targets` ([link](https://developer.android.com/docs/quality-guidelines/adaptive-app-quality/tier-2)).
WCAG's floor is 24 CSS px with a 24-px-circle spacing rule, and the AAA target is 44 × 44 CSS px
([2.5.8](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html),
[2.5.5](https://www.w3.org/WAI/WCAG22/Understanding/target-size-enhanced.html)).

**Fix:** express every HUD dimension in dp; convert with
`px = dp × (DisplayServer.screen_get_dpi() / 160)`
([Godot `DisplayServer.screen_get_dpi()`](https://docs.godotengine.org/en/stable/classes/class_displayserver.html);
Android's dp definition](https://developer.android.com/training/multiscreen/screendensities));
clamp to a min/max px band; and express gesture thresholds in dp too
([developer.android.com](https://developer.android.com/training/multiscreen/screendensities)).

### Mistake 2 — Cramming every action into the bottom-right corner

**The mistake:** Eight fixed buttons on a rigid grid, all visible, all reachable in the same 300 px
square — which is exactly where the thumb already is for the move stick and the look drag.

**Why it fails:** GDK's placement rules say the lower zone *"is the least frequently used area for
controls"*, the upper zone is for infrequent actions, and — most importantly — *"start from a template
and stay minimal… eliminate all unnecessary buttons"* and *"change the touch layout or modify state
based on the dynamic game state"* ([Microsoft GDK](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/game-streaming/building-touch-layouts/game-streaming-tak-designers-guide?view=gdk-2604)).
Granny, the genre benchmark, shows *Shoot* only with a loaded shotgun, the hide arrow only at a hiding
spot, the fuel filler only when aimed at the tank
([Granny Wiki](https://granny.fandom.com/wiki/Controls_%26_Symbols)).
Adjacent targets are exactly what WCAG 2.5.8's spacing exception exists to prevent
([W3C](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html)).

**Fix:** the 6-button layout in §4.1; everything else contextual or behind MORE.

### Mistake 3 — Hiding core actions inside multi-meaning gestures

**The mistake:** One surface that means "drag = look", "fast flick = snap-look", "short tap = interact",
with a 32 px / 0.35 s heuristic to guess which one the player meant.

**Why it fails:** Mobile Free To Play: *"If users are constantly fighting against the control mechanics
or if users cannot understand what to do quickly… it will kill your game."*
([Mobile Free To Play](https://mobilefreetoplay.com/control-mechanics/)). The observable result is
exactly what the review data shows: *"First you need to get a hang on the controls which is kind of
difficult"* ([Granny on Google Play](https://play.google.com/store/apps/details?id=com.dvloper.granny),
top-voted, 7,804 found helpful); *"Maneuver issues / Hard to play"*
([Granny on the App Store](https://apps.apple.com/us/app/granny/id1323957120?see-all=reviews));
*"The game was super laggy and there was no clear instructions"*
([The Ghost](https://apps.apple.com/us/app/the-ghost-multiplayer-horror/id1557035248?see-all=reviews)).
Discovered-by-accident interactions are also the ones players can never learn.

**Fix:** every core action has a **visible, labelled, dedicated control**. Gestures are only ever an
*additional* shortcut, never the only path. If a gesture is kept, arm it conditionally (tap-to-interact
only when a prompt is visible).

### Mistake 4 — Ignoring other input devices (and forcing gyro on)

**The mistake:** Shipping touch-only, with no gamepad mapping and no per-device prompt swapping —
and/or enabling gyroscope look by default.

**Why it fails:** The single most repeated control complaint in the horror genre's reviews is the
absence of controller support:

- *"Ok so this game is actually so fire, but dvloper PLS ADD CONTROLLER SUPPORT PLS IM BEGGING YOU"*
  — Granny, 4★ ([App Store](https://apps.apple.com/us/app/granny/id1323957120?see-all=reviews))
- *"Want to play on controller / Allow controllers"* — Granny, 3★ (same source)
- *"Controller support? … it'd be cool to play this with my backbone or for someone to be able to
  bluetooth for their iPad"* — Granny, 3★ (same source)
- *"Slender man does not support backbone controller I love this game so much I would love it if it
  supported the controller"* — Slender Rising, 5★
  ([App Store](https://apps.apple.com/us/app/slender-rising-free/id589534981?see-all=reviews))

And GDK is explicit that UI must change per input type (*"the UI shows gamepad-specific button prompts
when gamepad input is detected"*), that gyro must have a fallback
(*"if the gyroscope isn't available on a device, use a touchpad control instead"*), and that gyro's
"always on" mode *"does not work well for players in moving vehicles"*
([Microsoft GDK](https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/game-streaming/building-touch-layouts/game-streaming-tak-designers-guide?view=gdk-2604)).
Play's Tier 2 checklist also treats keyboard/mouse/trackpad support as a tier requirement
([link](https://developer.android.com/docs/quality-guidelines/adaptive-app-quality/tier-2)).

**Fix:** add a gamepad mapping for the existing `InputMap` actions (`crouch`, `sprint`, `jump`,
`interact`, `flashlight`, `throw`, `drop` — `project.godot:99-133`), swap on-screen prompts when a
pad is detected, keep gyro opt-in.

### Mistake 5 — Shipping-and-forgetting: no focus-loss reset, no large-screen adaptation, no input validation

**The mistake:** Assuming the HUD renders correctly everywhere and that input state stays sane.

**Why it fails:** Three concrete failure modes, all observed in the wild:

- **Stuck movement.** Granny's changelog for years carried *"Fixed a bug that could cause the player to
  become immobile after a new day"* ([Google Play](https://play.google.com/store/apps/details?id=com.dvloper.granny)).
  Android reclaims input focus on every notification, call and home-button press. The current script
  already handles `NOTIFICATION_APPLICATION_FOCUS_OUT` (`:596-597`) — **keep that**, and extend it to
  `NOTIFICATION_WM_WINDOW_FOCUS_OUT` and to app resume.
- **Broken on new/large devices.** *"Not working well for iPhone 17 Pro Max."*
  ([The Ghost](https://apps.apple.com/us/app/the-ghost-multiplayer-horror/id1557035248?see-all=reviews));
  Google Play requires the app to lay out correctly on phones, foldables and tablets
  ([Adaptive app quality — Tier 3](https://developer.android.com/docs/quality-guidelines/adaptive-app-quality/tier-3),
  [Tablets](https://developer.android.com/distribute/essentials/quality/tablets)) and specifically that
  *"touch targets maintain a consistent, accessible size and position and are not hidden or obscured by
  other UI elements for all display sizes and configurations"*
  ([Tier 2, `T-Touch_Targets`](https://developer.android.com/docs/quality-guidelines/adaptive-app-quality/tier-2)).
  A rigid bottom-right grid on a 13" tablet is a different control layout, not the same one scaled up.
- **Wrong-looking controls on unusual aspect ratios.** The project targets `gl_compatibility` and runs
  on everything from 16:9 phones to 20:9 phones to tablets; the `%`-based grid in §4.1 plus dp margins
  is the defence.

**Fix:** reset all touch state on focus loss / pause / UI open; re-run `_layout_touch_controls()` on
`size_changed` (already at `:73`) **and** on `DisplayServer.window_get_size()` changes from
multi-window; clamp the HUD into the safe area (already at `:636-640`); and test on a foldable and a
tablet before launch.

---

## 8. Player complaints — verbatim evidence

All App Store quotes below are from the official review feeds
(`itunes.apple.com/us/rss/customerreviews/id=<appid>/sortBy=mostRecent/json`) for the apps named.

| Game | Quote | Rating / date | Source |
|---|---|---|---|
| Granny | *"Maneuver issues"* / *"Hard to play"* | 1★, 2026-11-08 | [App Store](https://apps.apple.com/us/app/granny/id1323957120?see-all=reviews) · [feed](https://itunes.apple.com/us/rss/customerreviews/id=1323957120/sortBy=mostRecent/json) |
| Granny | *"Ok so this game is actually so fire, but dvloper PLS ADD CONTROLLER SUPPORT PLS IM BEGGING YOU"* | 4★, 2026-10-17 | same |
| Granny | *"Want to play on controller"* / *"Allow controllers"* | 3★, 2026-11-06 | same |
| Granny | *"Controller support? … it'd be cool to play this with my backbone or for someone to be able to bluetooth for their iPad"* | 3★, 2026-10-07 | same |
| Granny | *"…every time I'm in a crouch it sees me and turns back as if it were guarding just that one side"* (stealth/crouch legibility) | 5★, 2026-10-08 | same |
| Granny (Play) | *"It's a good game. First you need to get a hang on the controls which is kind of difficult and you should play some practice rounds for being able to understand your position in the game."* — 7,804 found this helpful | top-voted | [Google Play](https://play.google.com/store/apps/details?id=com.dvloper.granny) |
| Granny (Play) | Changelog: *"Fixed a bug that could cause the player to become immobile after a new day."* | — | same |
| Slender Rising | *"the only problem I had with the game were the controls. You had to tap and tap and tap instead of using a joystick"* | 4★, 2021-07-01 | [App Store](https://apps.apple.com/us/app/slender-rising-free/id589534981?see-all=reviews) · [feed](https://itunes.apple.com/us/rss/customerreviews/id=589534981/sortBy=mostRecent/json) |
| Slender Rising | *"this game needs a joystick or two so you can run away from the Slenderman"* | 2★, 2021-01-05 | same |
| Slender Rising | *"Once I download it on my phone it wouldn't let me move anywhere I tried following the rules of tapping anywhere so you can move but it never happened I stayed in the same spot"* | 3★, 2021-01-30 | same |
| Slender Rising | *"The graphic is good but I don't like the Controls and camera."* | 3★, 2020-03-08 | same |
| Slender Rising | *"I really like this game … you have more controls, I do think you shouldn't start the player off with touch to move"* | 5★, 2020-07-16 | same |
| Slender Rising | *"if you're wondering how to change The controls go to settings"* | 5★, 2023-01-14 | same |
| Slender Rising | *"Slender man does not support backbone controller I love this game so much I would love it if it supported the controller"* | 5★, 2024-03-24 | same |
| Identity V | *"Movement is so clunky killers are mostly ai and all they do is target me idk why this game exists and dead by daylight mobile isnt here instead"* | 1★, 2026-10-16 | [App Store](https://apps.apple.com/us/app/identity-v/id1347780764?see-all=reviews) · [feed](https://itunes.apple.com/us/rss/customerreviews/id=1347780764/sortBy=mostRecent/json) |
| The Ghost | *"Not working well for iPhone 17 Pro Max."* | 1★, 2026-08-09 | [App Store](https://apps.apple.com/us/app/the-ghost-multiplayer-horror/id1557035248?see-all=reviews) · [feed](https://itunes.apple.com/us/rss/customerreviews/id=1557035248/sortBy=mostRecent/json) |
| The Ghost | *"The game was super laggy and there was no clear instructions"* | 1★, 2026-07-02 | same |
| The Ghost | *"There is no way to know where to actually find the items needed in game, and how to actually combat the monsters"* | 1★, 2026-08-17 | same |

### What the complaints cluster into

1. **"I don't know how to move"** — the move stick must be unmissable and analogue. (Slender Rising, 3 complaints)
2. **"I don't like the controls / camera"** — feel problems in the look and movement channels.
   (Identity V: *"Movement is so clunky"*.)
3. **"Give me a controller"** — the single most repeated request across the genre.
4. **"Explain the controls"** — discoverability: the game must *show* what a control does.
5. **"It breaks on my phone"** — layout/device adaptation.
6. **"I got stuck"** — input-state hygiene.

---

## 9. Godot implementation notes (for whoever writes the code)

```gdscript
# dp -> px, Godot 4
const BASE_DPI := 160.0
static func dp_to_px(dp: float) -> float:
    var dpi := float(DisplayServer.screen_get_dpi())
    if dpi <= 0.0: dpi = BASE_DPI
    return dp * (dpi / BASE_DPI)   # px = dp * (dpi/160)
# Source: https://developer.android.com/training/multiscreen/screendensities
```

- `DisplayServer.screen_get_dpi()` — *"Returns the dots per inch density of the specified screen"*
  ([Godot docs](https://docs.godotengine.org/en/stable/classes/class_displayserver.html)). It returns a
  platform default when the screen index is invalid, so guard it and fall back to 160.
- **Anchor positions to the corner in dp**, then clamp so a button's centre never lands further in
  than its percentage spec allows: `centre = clamp(corner_pos + dp_margin, 0, view - size)`.
- Keep the existing safe-area handling (`:636-640`) but remember it uses
  `DisplayServer.get_display_safe_area()` — verify it is non-zero on the target devices or the margins
  collapse to 24 px.
- Replace `scale_factor = clampf(minf(view.x/1280.0, view.y/720.0), .65, 1.0)` (`:634`) with a
  density-based scale plus a `minf(view/…, …)` *upper* clamp so the HUD does not become absurd on
  tablets.
- Replace the `_touch_actions`/`mouse_filter = IGNORE` path with real `Control` input (or keep the manual
  path but re-enable the haptic calls) — currently P5 and P6 mean the main buttons are silent and
  double-fire.
- Add `weapon_toggle` / `weapon_fire` to the `InputMap` (`project.godot:99-133`) or delete those buttons.
- Consider adding a `hide` action to the `InputMap` if the HIDE button is to be more than a label on
  the INTERACT button.

---

## 10. Validation plan (do this before shipping)

| # | Test | Pass criterion |
|---|---|---|
| 1 | 5-second test with a first-time player, no tutorial | They can walk, look, open a door and hide without instruction |
| 2 | Grep the store for "control" once released | < 3 % of 1★ reviews mention controls or "can't move" |
| 3 | Reachability audit on a 6.1" 16:9 and a 6.7" 20:9 phone | Every visible button reachable with the thumb without moving the grip; no hit area overlaps another by > 4 dp |
| 4 | Accessibility Scanner on a device | Zero "small touch target" findings |
| 5 | Foldable + 10" tablet | Layout holds; HUD anchored to corners; nothing clipped by the safe area |
| 6 | Focus-loss torture test | 20× notification/recents during movement ⇒ zero stuck inputs |
| 7 | Gamepad cold-plug mid-session | Controls take over, prompts swap, no action is left unbound |
| 8 | Left-handed playtest | Full clear using the mirrored layout |

---

## 11. Source list

**Platform / accessibility**
- Android Accessibility Help — Touch target size (48 dp, 9 mm, 8 dp spacing, touch targets extend past visual bounds): https://support.google.com/accessibility/android/answer/7101858?hl=en
- Material Design 3 — Touch targets (48 × 48 dp): https://m3.material.io/foundations/designing/structure
- Android Developers — Screen densities / density-independent pixels / `px = dp × (dpi/160)` / gesture thresholds in dp: https://developer.android.com/training/multiscreen/screendensities
- Android Developers — Adaptive app quality, Tier 2 (`Touch_Targets` ≥ 48 dp, keyboard/mouse support): https://developer.android.com/docs/quality-guidelines/adaptive-app-quality/tier-2
- Android Developers — Adaptive app quality (overview / tiers): https://developer.android.com/docs/quality-guidelines/adaptive-app-quality
- Android Developers — Tablet app quality (48 dp recommendation): https://developer.android.com/distribute/essentials/quality/tablets
- Android Developers — Support different screen sizes (do not use physical hardware values for layout): https://developer.android.com/develop/ui/compose/layouts/adaptive/support-different-screen-sizes
- W3C WCAG 2.2 Understanding SC 2.5.8 Target Size (Minimum), 24 CSS px: https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html
- W3C WCAG 2.2 Understanding SC 2.5.5 Target Size (Enhanced), 44 CSS px: https://www.w3.org/WAI/WCAG22/Understanding/target-size-enhanced.html
- Godot 4 — `DisplayServer.screen_get_dpi()`: https://docs.godotengine.org/en/stable/classes/class_displayserver.html

**Touch-control design**
- Microsoft GDK — A designer's guide to building touch controls (placement guidelines, minimalism, game-state-driven layouts, joystick `actionThreshold`, gyro guidance, per-input-type prompts): https://learn.microsoft.com/en-us/gaming/gdk/docs/features/common/game-streaming/building-touch-layouts/game-streaming-tak-designers-guide?view=gdk-2604
- Mobile Free To Play — Touch Control Design: Ways of Playing on Mobile (gamer stance, thumb zones, "don't fight what users know"): https://mobilefreetoplay.com/control-mechanics/
- Smashing Magazine — The Thumb Zone: Designing For Mobile Users (49 % one-handed, 75 % thumb-driven, swipe-area sizing): https://www.smashingmagazine.com/2016/09/the-thumb-zone-designing-for-mobile-users/

**Genre comparables**
- Granny — Google Play listing (500 M+ downloads, 4.38 M reviews, "immobile" bug fix, top-voted "get a hang on the controls" review): https://play.google.com/store/apps/details?id=com.dvloper.granny
- Granny — App Store listing + reviews: https://apps.apple.com/us/app/granny/id1323957120?see-all=reviews · feed: https://itunes.apple.com/us/rss/customerreviews/id=1323957120/sortBy=mostRecent/json
- Granny Wiki — Controls & Symbols (full mobile control inventory, contextual visibility rules): https://granny.fandom.com/wiki/Controls_%26_Symbols
- Granny Wiki — Crouching (toggle-button model): https://granny.fandom.com/wiki/Crouching
- SlenderMan's Forest — App Store listing ("responsive controls with layout options", 3-state flashlight): https://apps.apple.com/us/app/slendermans-forest/id572407753
- Slender Rising — App Store listing + reviews: https://apps.apple.com/us/app/slender-rising-free/id589534981?see-all=reviews · feed: https://itunes.apple.com/us/rss/customerreviews/id=589534981/sortBy=mostRecent/json
- Identity V — App Store listing + reviews: https://apps.apple.com/us/app/identity-v/id1347780764?see-all=reviews · feed: https://itunes.apple.com/us/rss/customerreviews/id=1347780764/sortBy=mostRecent/json
- The Ghost – Multiplayer Horror — App Store listing + reviews: https://apps.apple.com/us/app/the-ghost-multiplayer-horror/id1557035248?see-all=reviews · feed: https://itunes.apple.com/us/rss/customerreviews/id=1557035248/sortBy=mostRecent/json

---

*Research document only — no game code, project settings or assets were changed in producing this.*
