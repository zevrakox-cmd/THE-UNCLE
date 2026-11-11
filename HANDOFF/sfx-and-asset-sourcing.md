# SFX sourcing, asset catalogue and PSX art direction

Phases 1, 4 and 5. **Scope limit, stated up front:** no asset was downloaded in this session.
Both background research agents I dispatched died on the account credit limit (4.69 M and
3.69 M subagent tokens, zero findings returned), so I did the source work myself with a small
number of fetches. Several came back blocked or ambiguous; those are recorded as
**unverified**, not as claims. Per the brief, I have invented no download links and asserted
no licence I could not read.

---

## 1. The actual SFX situation

Every non-music sound in the game is currently **synthesised in GDScript into
`AudioStreamWAV` `.tres` resources** — 128 of them. This is the "repetitive low-quality
generated beeps" the brief asks to replace.

| group | count | examples |
|---|---|---|
| `amb_*` | 27 | `amb_fridge_drone`, `amb_clock_hall`, `amb_pipes_rattle`, `amb_rat_scratch`, `amb_wind_chimney`, `amb_wood_creak`, `amb_dog_bark` |
| `stinger_*` | 18 | `stinger_bone_crack`, `stinger_child_scream`, `stinger_deep_groan`, `stinger_glass_shatter`, `stinger_wolf_howl`, `stinger_static_burst` |
| `vocal/` | 17 | `breathing`, `cough`, `gasp`, `whisper_fear`, `whispered_shh`, `hum_walk`, `mutter` |
| `music/` | 17 | `act1..4_theme`, `panic_strings`, `tense_hum`, `ending_a..d_theme` |
| `sfx/` | 15 | `fabric_blanket/cloth/paper`, `glass_break/clink/ring`, `metal_clank/ring/scrape`, `water_drip/pour/splash`, `wood_door/floor/furniture` |
| footsteps | 5 | `footstep`, `footstep_b`, `footstep_carpet`, `footstep_tile`, `footstep_wood` |
| weather | 7 | `weather_rain_light/heavy`, `weather_thunder`, `weather_wind_storm`, `weather_snow`, `weather_leaves`, `weather_fog` |
| heartbeat | 4 | `heartbeat`, `heart_rest`, `heart_anxious`, `heart_frantic` |
| guest | 5 | `guest_breath`, `guest_door_jiggle`, `guest_recognize`, `guest_thump`, `guest_weep` |
| voice | 5 | incl. `ending_a..d`, tape lines |

**The local asset library contains almost no audio.** Across all 28 packs in
`G:\Games For Playstore\TheUncle_Assets` there are exactly **two** sound files:
`11_psx-retro-interior-pack/extra/background_music.ogg` (1.83 MB) and
`radio_music.ogg` (1.20 MB) — both already shipped in `assets/audio/`. `07_Retro_Music` is
misnamed: it is a PSX jewel-case **3D model** pack by sodaraptor, not music.

So there is **no local source to substitute**. SFX replacement requires downloads.

## 2. The one source already proven to work here

`assets/audio/voice/custom/PROVENANCE.md` is the project's own precedent, and it is the
strongest evidence available:

- **Mixkit (Envato) Stock Sound Free Library** was used, downloaded and shipped on
  2026-11-06 — so Mixkit is *not* network-blocked, contrary to `THE_AGENT_PROMPT.md`.
- Licence per that file: free for commercial and non-commercial use, **no attribution
  required**; **not CC0**; not redistributable standalone or in a competing SFX compile;
  in-game use permitted. It already flags "replace before store launch if strict CC0-only".
- Exact encoder recipe to reuse:
  `ffmpeg -ac 1 -ar 48000 -c:a libvorbis -q:a 6` with `loudnorm I=-16:TP=-1.5:LRA=11`
- Per-file record shape: bytes, duration, sample rate/channels, sha256, source id, source
  page URL, source file URL, treatment applied.

**Recommended path (smallest correction):** extend the existing
`assets/audio/voice/custom/` pattern rather than re-architecting audio. Replace the
highest-exposure groups first, in this order:

1. **footsteps** (5 files, heard constantly) — wood / tile / carpet / gravel variants
2. **doors, keys, locks** — `sfx/wood_door`, `amb_*` jiggle, plus a proper latch/bolt
3. **kitchen** — fridge hum, oven, plates, cutlery, pouring
4. **stingers** (18) — the biggest quality gap; a real horror stinger library replaces all of
   them at once
5. **room tone / ambience** — `ambient`, `wind`, `rain`, `tv_static`
6. **breathing / exertion** — already partly done via Mixkit

Do **not** replace `music/` wholesale; it is thematic and lower-exposure than the above.

## 3. Source verification status — honest ledger

| source | reachability | licence verified? | notes |
|---|---|---|---|
| Mixkit | proven (already shipped from it) | **yes — by the project's own PROVENANCE.md** | no attribution required; not CC0 |
| Mixamo | login required; **not attempted** | **no** | `helpx.adobe.com/mixamo/help/mixamo-faq.html` → **403**; community FAQ rendered as an empty category. Terms are documented in `animation-sourcing.md:256-274` but I could not re-confirm them |
| quaternius.com | reachable | **ambiguous — recorded as unverified** | fetch returned "© Quaternius / attribution required", which contradicts its widely-cited CC0 posture. Resolve by reading the actual licence text on the asset page before use |
| kenney.nl | reachable (HTTP 200) | **no** — not read this session | Kenney UI pack is already recorded CC0 in `docs/asset_provenance.csv` |
| polyhaven.com | reachable | **no** | CC0 by reputation; verify per asset |
| ambientcg.com | reachable | **no** | verify per asset |
| freesound.org | reachable (HTTP 200) | **no** | licences are **per-file** (CC0 / CC-BY / Attribution-non-commercial). Must be filtered to CC0 at download time; a search page licence is not an asset licence |
| gdc.sonniss.com | reachable | **no** | the GDC bundles are free but individually licensed; verify the bundle's own PDF |
| godotengine.org/asset-library | reachable | **no** | per-addon licence |
| archive.org | reachable | **no** | **not a licence source** — uploads there are frequently unlicensed; do not treat as safe |

`docs/asset_provenance.csv` currently has **3 rows total**: 2 Google Fonts (OFL 1.1) and
Kenney UI (CC0). Everything else in the shipped build is unrecorded.

## 4. Licence gap on the main character art — highest business risk

`02_Characters` is the source of **Uncle Ravi and every police/firefighter/doctor
character**, and it has **no licence file**. Across all 28 packs there are only 6 `.txt`
files:

| pack | author | licence present |
|---|---|---|
| 18_COMPLETE AND FREE PSX UI | rohhsa (itch.io) | **yes — CC0 1.0 Universal**, full `legalcode.txt` |
| 21_Looming Landmarks | 3Dexter (itch.io) | readme only, **no licence** |
| 26_Horror Player Item | 3Dexter | readme only, **no licence** |
| 07_Retro_Music | sodaraptor | readme only, **no licence** |
| 27_PSX Retro TV Setup | — | `SuggestedTextureSetting.txt`, no licence |
| **02_Characters** | **unknown** | **none** |

This is a store-listing risk, not a code defect, and it needs the owner's decision.

## 5. PSX art direction — minimum asset set

Constraint from the brief: **do not replace the whole existing house.** The house is already
built and playable; only gaps should be filled.

What the evidence supports:

- `11_psx-retro-interior-pack` holds **267** models (`.glb`/`.fbx`/`.obj`) — by far the
  largest low-poly interior candidate already on disk, and its style is already PSX.
  `01_House` has only 2, `12_Exploration objects` 8, `22_House Interior PSX Asset Pack` 1.
  **Start there before downloading anything.** Its licence is unverified (see §4).
- The PSX look is currently achieved by a GDScript-embedded full-screen post shader (Bayer
  dither on a 320×240 grid, CRT barrel warp, scanlines, grain, fog) — no `.gdshader` files,
  no engine resolution downscale, no global NEAREST override. **Any new asset inherits that
  pipeline automatically**, so art-direction consistency is mostly a modelling concern, not a
  shader one.
- Coherence rule worth enforcing: the character meshes are 451 verts / 896 tris
  (`Character_17_Police.fbx`) and Ravi's is comparable. A hyperrealistic modern prop with
  20 k tris and PBR specular will read as foreign in this scene. Prefer packs in the same
  polyclass, and **downsample textures to ≤512² with NEAREST filtering per-material** rather
  than globally.

Minimum prop set actually missing (from the brief's own focus list): household eating props
(plates, cutlery, food), key + lock, fridge/oven interiors, hiding furniture (under-bed,
cupboard), and a bed. Check `11_psx-retro-interior-pack` and `12_Exploration objects` for
each before sourcing externally.

Build-size hygiene found in passing (report-only, not fixed):
- four duplicate 289 KB `Character_01.png` extracts (`guest_*_Character_01.png`) ship the
  same texture four times; the corrected GLBs embed the texture once, so these become dead
  weight once Gemini swaps the clips
- `Uncle_Ravi.fbx` is an unused static mesh carrying two duplicate 512×512 images
- `door_open.glb` / `door_close.glb` have zero runtime references

## 6. What I did *not* do

- No 3D asset generated (forbidden by `AGENT_CONTRACT.md` and standing preference).
- No download performed — no source was verified end-to-end enough to ship.
- No claim that any animation is integrated into the game. Everything here lives in the
  worktree; the only engine they have run in is the isolated `rig_probe_isolated` project.
- No modification to the main project tree, `.godot/`, `*.import`, `*.uid`, or
  `assets/audio/**/*.tres`.
