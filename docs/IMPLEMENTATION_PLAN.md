# THE UNCLE — Implementation Plan (2026-11-11)

Goal: the game looks and sounds like a finished PSX horror game (Chilla's Art / Puppet Combo tier), not a prototype.
Rule from the developer: build first, no test runs; check every change with screenshots; he plays it at the end.
Assets: supplied packs first (`TheUncle_Assets`); anything from the internet must be CC0 / MIT and logged in
`docs/ASSET_LICENSES.md` with its URL.

## What is wrong today (found 2026-11-11)

| Area | Root cause |
|---|---|
| Looks "clean 3D", not PSX | `scripts/ui/psx_effects.gd` has a full shader stack but is **off by default** (`enabled = false`). The 3D view renders at full resolution with smooth filtering. |
| Blood looks worse than the room | `scripts/fx/gore_fx.gd` draws 32 px sprite frames or procedural blobs on flat quads; quads are placed by hard-coded coordinates, so some float, clip or sit on the wrong surface. |
| SFX sound fake and out of sync | Most SFX and ambience are synthesized waveforms baked into `.tres` files (`tools/audio_forge.py`), not recordings. Footsteps run on a timer instead of the step cycle; door/appliance sounds start before or after their animation. |
| Pause / settings feel cheap | Pause menu is built in code inside `game_manager.gd` (7,195 lines); settings is a plain panel. |
| Hard to work on | `audio_manager.gd` 7,746 lines, `game_manager.gd` 7,195, `story_quest_director.gd` 4,019; leftover autoloads (Leaderboard, Challenge, NGPlus, ModLoader, ops/*). |

---

## Phase 1 — PSX look (biggest visual win, lowest risk)

1. **Low-res render + nearest upscale** (Godot 4.7 native): `rendering/scaling_3d/mode = Nearest`, `scale = 0.5`
   (try 0.333 for menus/cinematics); UI stays full-res so text is crisp.
2. **Turn the post stack on and retune it** (`psx_effects.gd`): enabled by default; 15-bit colour quantise +
   4×4 Bayer dither in the same pass; grain 0.10; vignette 0.35; CRT curve 0 (PSX, not CRT TV); scanlines off by
   default; keep the jumpscare static burst.
3. **Vertex snap + affine texture warp** from **scolastico/psx_visuals_gd4 (MIT)**: apply its material shader to the
   house model, props and characters through one converter (StandardMaterial3D -> ShaderMaterial copying albedo/
   colour/uv), skipping UI, the sky and transparent glass. Global uniforms: snap resolution, affine strength, fog.
4. **Distance fog + darkness discipline**: depth fog per area (cold blue outside, warm black inside), ambient never 0
   (colour ~0.02, energy 0.05–0.12), one blown-out practical light per room as the focal point.
5. **Texture filtering**: project default texture filter = Nearest with mipmaps; disable VRAM compression on small
   PSX textures (Android).
6. Settings toggles: PSX filter on/off, grain, head-bob, render scale (Sharp / PSX / Crunchy).
   *Check:* screenshot set of 12 fixed angles (menu, porch, dinner, kitchen, upstairs hall, window, cellar, captive).

## Phase 2 — Blood that belongs in the world

1. Replace the procedural blobs with real textures: **Kenney Splat Pack (CC0)**, **Screaming Brain Studios Horror
   Texture Pack stains (CC0)**, **OpenGameArt "liquid splatter pixel texture" (CC0)**. Downscale to 128/256 px,
   nearest filter, dark arterial red (not candy red), slight wet roughness — matching the room texel density.
2. **Placement by raycast, never by hard-coded height**: every splat ray-casts to the real surface, aligns to the hit
   normal, offsets 4 mm, random rotation/scale, rejects hits on props/doors/edges (4-corner check), max N per room.
3. **Story placement pass** (fewer, meaningful): drag trail Uncle's room -> stairs, kitchen back door, yard -> cellar
   door, cellar floor under the chair, one handprint on the cellar door frame. Remove random wall dressing.
4. **Hide-the-seams tricks**: blood only in dim areas, picked out by the torch; tint toward black in shadow;
   screen blood uses the **OpenGameArt CC0 blood overlay** with a 2-frame fade instead of procedural splats.

## Phase 3 — Sound at the "sweet spot"

1. **Replace synthesized SFX with recordings**: **Liminal Games "Free Horror SFX" Vol. 1 (CC0)** (doors, creaks,
   footsteps on concrete/carpet/metal), **Kenney Impact Sounds (CC0)** (wood/concrete footsteps, impacts),
   **OpenGameArt CC0** crickets loop and rain/thunder ambience.
2. **Ambience beds per area**: outside night (crickets + distant traffic + wind), rain (roof vs window by room),
   inside (room tone + fridge hum in kitchen + clock in hall), cellar (low drone + drip). Crossfade 1.5 s on area
   change. No continuous music in calm play.
3. **Sync**: footsteps fired from the head-bob step phase (left/right alternate, surface by raycast material);
   doors play open/creak/latch at the animation's own keyframes; microwave hum/ding from its state machine;
   Uncle's steps from his walk cycle; voice ducks ambience by 6 dB.
4. **Mix targets**: master ≤ −6 dBFS peak, overall −16…−18 LUFS; ambience bed −30 dB; footsteps −14; doors −10;
   stingers only after a silence window, max one per act (cap in `scare_scheduler.gd`, 25–40 s family cooldown,
   no repeats). Every sound gets a level row in `data/audio_mix.json` so tuning is one file.
5. Keep `default_bus_layout.tres` as it is; levels are set by code.

## Phase 4 — Pause and settings menus (original, survival-horror feel)

An original design in the spirit of modern survival-horror menus — **not a copy of any game's layout, art or
branding**:
- Game freezes; the frame behind darkens, desaturates and blurs slightly; thin serif title, left-aligned vertical
  list (Resume, Settings, Controls, Load Last Checkpoint, Quit to Menu), a fine line marks the selection, soft
  low "tick" on move and a muffled confirm.
- Settings as tabs: Display (brightness calibration screen with a "barely visible" symbol, render scale, PSX
  filter, grain, head-bob, FOV), Audio (master/ambience/SFX/voice/music sliders with live preview), Controls
  (rebind, sensitivity, invert), Accessibility (subtitles size/background, reduce gore, reduce flashing),
  Language (English / Urdu UI, voice, subtitles).
- Full keyboard/gamepad/touch navigation; one scene file each (`scenes/ui/pause_menu.tscn`,
  `scenes/ui/settings_menu.tscn`) instead of code-built panels inside `game_manager.gd`.

## Phase 5 — Make the code simple to work on

1. Remove leftover autoloads after a reference check: Leaderboard, Challenge, NGPlus, ModLoader, `scripts/ops/*`,
   easter-egg and achievement systems that the current story does not use.
2. Split `audio_manager.gd` into `audio/ambience.gd`, `audio/sfx.gd`, `audio/voice.gd`, `audio/mix.gd` (one public
   `Audio` facade kept so callers do not change).
3. Move pause/HUD/ending UI out of `game_manager.gd` into the new menu scenes.
4. Split `story_quest_director.gd` by act (`story/act1_arrival.gd` … `act5_captive.gd`) with the director keeping
   only the stage machine; shared helpers (`uncle_control.gd`, `story_ui.gd`) beside it.
   Each step: load check of menu, intro and house + screenshot set. No behaviour changes in this phase.

## Phase 6 — Polish pass

Per-room lighting (one focal practical light), window/door frames dressed, the intro drive's headlights and fog,
a clean title/menu screen, loading screen with a single line of text, Windows review build for the developer.

## Downloads needed (CC0 / MIT, logged in ASSET_LICENSES.md)

| # | What | Source | Licence | Size |
|---|---|---|---|---|
| 1 | PS1/PSX Visuals GD4 Port (shaders) | github.com/scolastico/psx_visuals_gd4 | MIT | < 1 MB |
| 2 | Splat Pack | Kenney (kenney.nl / kenney-assets.itch.io) | CC0 | ~2 MB |
| 3 | Horror Texture Pack (stains) | opengameart.org, Screaming Brain Studios | CC0 | tens of MB |
| 4 | Liquid splatter pixel texture | opengameart.org | CC0 | 10 KB |
| 5 | Blood overlay (screen) | opengameart.org, 1up Indie | CC0 | < 1 MB |
| 6 | Free Horror SFX Vol. 1 | liminal-space-dev.itch.io | CC0 | 13 MB |
| 7 | Impact Sounds | Kenney | CC0 | ~5 MB |
| 8 | Crickets ambient loop; Rain and thunders | opengameart.org | CC0 | ~7 MB |

Each licence is re-checked on its page before the file is used.

## Order and definition of done

Phase 1 -> 2 -> 3 -> 4 -> 5 -> 6. A phase is done when its screenshot set is reviewed (by Claude, then the
developer) and committed. The developer plays the full route after Phase 6.
