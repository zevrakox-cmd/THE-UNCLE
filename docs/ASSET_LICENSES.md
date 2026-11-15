# THE UNCLE — Asset Source & Licensing Record

Developer / credit: **ABDUL MUEED LASHARY (Mueed)** — Lashary Studio.
Last updated: 2026-11-15. VERIFIED means the identified publisher's terms were checked, not blanket clearance of all third-party dependencies. SUPPLIED means provenance/terms remain unresolved. GENERATED assets can retain source-asset restrictions.

## Current source findings (supersede older unknown/blanket claims below)

Exact SHA-256 matches for player Character_12, officer Character_17_Police, House.fbx and the shotgun are recorded in `evidence/codex_2026_11_11/supplied_asset_matches.json`.

- **Player/officer:** Elbolilloduro's [Characters PSX](https://elbolilloduro.itch.io/characters-psx), including the matching archive names. The live page now grants commercial/noncommercial project use without required attribution, but restricts re-uploading the assets themselves. Cached search text calls it CC0; that is **not** the current live-page wording. Record the current custom terms, credit the author voluntarily, and do not redistribute a standalone character pack. Existing embedded Mixamo-style animation provenance remains separate.
- **House:** Elbolilloduro's [House](https://elbolilloduro.itch.io/house) identifies its models as CC0. Its page names Pexels/textures.com as texture sources; individual texture provenance is not established by the model grant.
- **Captive environment:** [Abandoned House](https://elbolilloduro.itch.io/abandoned-house) identifies its models as CC0 and names ambientCG/Texturelib texture sources. Track texture conditions separately. No commercial-game artwork was copied.
- **Shotgun:** [Doctor_sci3nce's exact pack](https://doctor-sci3nce.itch.io/psx-shotgun-asset-pack) has restrictive custom text alongside a CC-BY heading: free use is noncommercial; commercial use requires purchasing the pack. No purchase receipt was recovered and no purchase made. Credit Doctor_sci3nce and retain this as a commercial-release blocker.
- The newer DissonantVoid modular interior pack is a separate supplied pack; its page restricts AI-related uses. It has not been sent to ImageGen or substituted for the existing house.

Car exterior/cabin, animation library and fonts are documented below with their verified source grants. Free-plan ElevenLabs recordings and Edge Urdu service rights remain unresolved for commercial distribution; processing/loudness normalization does not change those rights. This project and planned executable are for local review pending remaining clearance.

| Asset | Where used | Source | Licence / terms | Status |
|---|---|---|---|---|
| Police officer rig, Character_17_Police (+ texture) | `assets/characters/police/` (Officer Farhan Ali) | `TheUncle_Assets/02_Characters/Models/Rig/Male` | Identified Characters PSX custom project-use terms, above | SOURCE IDENTIFIED |
| Uncle / Guest character + Mixamo-style clips (idle, walk, chase, attack, grab, lurk) | `assets/characters`, `assets/animations/guest_*.glb` | `TheUncle_Assets/02_Characters` + Mixamo clips already in the project | Mixamo clips: Adobe Mixamo terms (royalty-free for games, not redistributable as standalone clips) | SUPPLIED |
| First-person arms rig + flashlight models | `assets/player/arms`, `assets/player/flashlight` | `TheUncle_Assets/03_FirstPersonArms`, `23_PSX Style FlashLights` | Pack licence not included — confirm | SUPPLIED |
| House, neighbourhood, props, trees, car, shotgun, interior packs | `assets/environment`, `assets/models` | `TheUncle_Assets/01…28` | Pack licences not included — confirm | SUPPLIED |
| Set-dressing props: pot, cup, cup2, plate2, wallLight, clock, carpet, doormat, painting2 (plus shelves, bucket, ceilingLight, pallet, broom, trashBag) | `assets/interior/props/` | `TheUncle_Assets/11_psx-retro-interior-pack/props` (supplied pack) | Pack licence not included - confirm | SUPPLIED |
| Escape tools: crowbar, claw hammer, screwdriver, wrench, tyre iron (+ 13 more in the FBX, unused); diffuse maps shrunk to 256 px | `assets/items/tools/pbr/` | [Set of 18 PBR Tools](https://opengameart.org/node/101125) (OpenGameArt; listed by SirDraco65) | CC0 (shown on the page, checked 2026-11-13) | VERIFIED |
| Escape tools: adjustable wrench, handsaw, tape measure (textures shrunk to 256 px with `tools/build/shrink_glb.py`) | `assets/items/tools/*.glb` | [Tool Pack 1](https://opengameart.org/content/tool-pack-1) (OpenGameArt) | CC0 (shown on the page, checked 2026-11-13) | VERIFIED |
| Escape tools: pliers (used scaled up as the bolt cutters), mallet, utility knife | `assets/items/tools/*.glb` | [Tool Pack 2](https://opengameart.org/content/tool-pack-2) (OpenGameArt) | CC0 (shown on the page, checked 2026-11-13) | VERIFIED |
| Keys and padlock (Retro Horror Kit v2.0; textures shrunk to 256 px) | `assets/items/horror_kit/horror_kit.glb` | `TheUncle_Assets/26_Horror Player Item Pack` ([3Dexter, itch.io](https://3dexter.itch.io/retrohorrorkit)) | Readme has no licence text - confirm on the itch page before release | SUPPLIED |
| Escape containers (box, box2, box3, cabinetLow, sideboard), gunpowder bottle | `assets/interior/props/` | `TheUncle_Assets/11_psx-retro-interior-pack/props` (supplied pack) | Pack licence not included - confirm | SUPPLIED |
| Captive plot brick wall + side door (wallBrick, wallDoorBrick, doorWood) | `assets/interior/geometry/` | `TheUncle_Assets/11_psx-retro-interior-pack/geometry` (supplied pack) | Pack licence not included - confirm | SUPPLIED |
| Interaction sounds (Resident Evil-style cues layered in `scripts/systems/item_sfx.gd`) | `assets/audio/ui`, `assets/audio/sfx/impacts` | Kenney Interface Sounds + Impact Sounds | CC0 (`LICENSE.txt` in both folders) | VERIFIED |
| Captive gate leaf, cellar grille, dead trees (Fence_Metal_04/05, Tree*), WoodPlanksOld texture | `assets/environment/halloween/` | `TheUncle_Assets/13_Halloween` (supplied pack) | Pack licence not included - confirm | SUPPLIED |
| Chacha's hunting voice (barks) + Gemini re-voice of the dialogue (EN + UR) | `assets/audio/voice_final/<lang>/barks/`, `TheUncle_Assets/voice_gemini_<lang>/` | Google Gemini API, `gemini-2.5-flash-preview-tts` (voices Orus / Achird / Charon / Schedar / Rasalgethi), generated 2026-11-13 with `tools/gemini_revoice.py` | Gemini API Additional Terms: the developer may use generated output; preview model - re-check the terms before release | GENERATED |
| English voice set "Deepgram" (49 lines; Chacha = Draco, Arham = Orion, officer = Neptune, anchor = Orpheus, radio = Odysseus) | `assets/audio/voice_final/en_dg/` | Deepgram Aura-2 TTS (developer's account), generated 2026-11-13 with `tools/deepgram_tts.py`, paced with `voice_pacing.py --deepgram` | Deepgram terms for the developer's plan: check that generated audio may ship in a paid game before release | GENERATED |
| Cellar box: schoolbook `book2.glb` (inside the open carton) | `assets/interior/props/book2.glb` | `TheUncle_Assets/11_psx-retro-interior-pack/props` (supplied pack) | Pack licence not included - confirm | SUPPLIED |
| Cellar carton cardboard tile `Carton_plain.png` (128 px crop of the plain panel of `Carton.jpg`) | `assets/environment/cellar/` | `TheUncle_Assets/08_Abandoned House/Textures/Carton.jpg` | Same pack as the cellar textures below — confirm | SUPPLIED |
| Cellar surface textures (Ladrillos, Piso2, Madera4, Muro) | `assets/environment/cellar/` | `TheUncle_Assets/08_Abandoned House/Textures` | Same pack as above — confirm | SUPPLIED |
| Pixel blood sprite sheet (source of the dried-blood textures, upscaled and re-shaded in code) | `assets/fx/blood/blood_red.png` | [Blood Splatters, AntumDeluge](https://opengameart.org/content/blood-splatters) | CC0; publisher search index identifies the exact filename; direct page crawl blocked by robots | SOURCE IDENTIFIED |
| Fonts: IM Fell English SC, Inter, Noto Nastaliq Urdu, Noto Naskh Arabic | `assets/ui/fonts` | Google Fonts | SIL Open Font License 1.1 | VERIFIED |
| English dialogue — Uncle Nadeem, Sub-Inspector Farhan Ali (16 key lines) | `assets/audio/voice_or/*.wav` | ElevenLabs `eleven_multilingual_v2`, voices "Bill" and "Daniel" (stock voices), generated 2026-11-10 with `tools/eleven_tts.py` | Free-plan output is noncommercial. A later subscription does not retroactively license it: regenerate under commercial terms or secure rights | GENERATED — noncommercial |
| English dialogue — all other lines | `assets/audio/voice_or`, `assets/audio/voice` | Piper (`hfc_male`) / earlier project TTS | Executable and individual model/dataset rights differ; not all source recordings have established provenance | SUPPLIED / model clearance unresolved |
| Urdu source dialogue | `assets/audio/voice_ur/*.mp3` | Microsoft Edge neural TTS through `edge-tts` (`tools/urdu_tts.py`) | Consumer service rights unresolved; replace/regenerate with a commercially licensed Urdu service before release | GENERATED — review only |
| Music, ambience, SFX (menu, acts, endings, rain, dogs, iron, footsteps, glass, sparks…) | `assets/audio/**/*.tres` | Procedural numpy DSP, `tools/audio_forge.py` | Own work | GENERATED |
| Menu UI sounds (hover/click) | `scripts/ui/chilla_ui.gd` | Procedural | Own work | GENERATED |
| Tube-light burst, rain (column-occluded), sleep sequence, talk camera, acting layer | `scripts/fx`, `scripts/characters` | Written for this project | Own work | GENERATED |

## Rules followed
* Nothing was ripped from commercial games. Chilla's Art, Shift at Midnight and Resident Evil were used only as art-direction reference (mood, blood placement, lighting), never as asset sources.
* Supplied models, hands, vehicles, animation and environment packs were used first. Generated art was applied to actual supplied UVs. Publisher pages were researched separately from model integration.
* Mixamo / Poly Haven / ambientCG remain the preferred sources for anything added later (humanoid clips, PBR textures) — record each addition in this table.

## Open items (owner action)
1. Confirm commercial terms of the `TheUncle_Assets` packs (no licence files were found next to them).
2. Regenerate ElevenLabs takes under commercial terms or secure rights; upgrading alone does not clear prior free takes.
3. Replace Edge-TTS Urdu with a licensed Urdu voice for release.

## Verified takeover additions / corrections — 11 November 2026

| Asset or adaptation | Actual source / treatment | Licence evidence and state |
|---|---|---|
| PSX Animation Library Free | Supplied `29_Psx-Animation-library-free`; original GLB and atlas under `assets/animations/psx_library/`; 36 adapted animation clips under `assets/animations/retargeted/` | **CC BY 4.0**, complete supplied licence copied alongside source. Creator **heyheythere**, [source](https://heyheythere.itch.io/psx-animation-library-free). Changes: retargeted at 30 Hz onto existing officer, Arham and Uncle rigs, target proportions preserved, root motion kept in place and feet prevented from sinking. Credit added in English and Urdu. |
| Character_12 | Supplied `02_Characters`, previously copied by Claude; now also drives the player's animated full-body shadow | Identified Characters PSX project-use terms, above. No new primitive player body was created. |
| New FP hands | Supplied `30_Fp hands`, copied FBX and two textures into `assets/player/hands_v2/` for compatibility/visual comparison | No licence/readme supplied in that folder. **SUPPLIED / not commercially verified**. Includes idle/drinking/cold actions; a flashlight-holding clip was not identified by name. Existing functioning flashlight rig retained pending comparison. |
| Actual-chin facial motion | Runtime morphs of existing skinned vertices in `face_rig.gd`, preserving source textures/materials | Own code; derivative mesh retains underlying character-pack licence. No mouth card, teeth/cavity shader or painted mouth is used. Per-recording amplitudes are derived from the existing licensed-status recordings. |
| Menu recordings | Existing `assets/audio/ui/tick_001.wav`, `click_001.wav`, `back_001.wav` | Kenney Interface Sounds, CC0, already recorded in `docs/asset_provenance.csv`. Reused in place of procedural menu tones. |
| Uncle abduction line | Regenerated with the existing ElevenLabs Bill voice to match the other Uncle recordings (35 characters, 24 kHz PCM, dry/normalized); previous file preserved in `evidence/voice_piper_backup/` | Account metadata checked: **free tier**. Same noncommercial restriction as the other free-plan takes; this does not solve commercial licensing. No subscription/purchase made. |

The official [ElevenLabs publishing policy](https://elevenlabs.io/docs/help-center/legal/can-i-publish-the-content-i-generate-on-the-platform) was checked: free-plan output cannot be used commercially, and paying later does **not** retroactively license earlier free-plan recordings. The earlier advice to simply upgrade before shipping was incomplete: regenerate during a commercially licensed plan or secure appropriate rights to the existing recordings. The development project preserves these recordings for review.

The [Adobe Mixamo FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html) confirms use of its characters/animations in games, but does not prove where every pre-existing clip came from. The supplied pack licences/receipts must still identify the original character/environment publishers. Piper executable licensing alone does **not** establish the licence of each voice dataset/model; the [Alan model card](https://huggingface.co/rhasspy/piper-voices/raw/main/en/en_GB/alan/medium/MODEL_CARD) delegates its dataset licence to a separate source. Earlier blanket VERIFIED (Piper) wording is therefore not a complete commercial-clearance claim.

Noto Nastaliq Urdu's [upstream OFL](https://github.com/notofonts/nastaliq/blob/main/OFL.txt) was checked. Font licences must accompany distribution. The user's reference screenshots are visual direction only; no commercial-game artwork, logos, characters or audio were copied into game assets.

## Later generated art and vehicle adaptation — 11 November 2026

- Generated character frontal references: `assets/characters/source_art/face_{officer,player,uncle,monster}.png`, created with OpenAI ImageGen against actual model projections, fictional identities, closed neutral expression, PSX texture style. Native `debug_tools/bake_face_atlases.gd` projects these onto original head UVs and normalizes the generated clothing atlases. Final `_baked.png` textures preserve supplied mesh/rig provenance; generated art does not clear the original pack's rights. Draft source art is excluded by `.gdignore`. Monster variant is non-graphic ashen Nadeem.
- Brown arrival sedan exterior and engine/door recordings: supplied GGBotNet Car05 from `new/PSX_Style_Cars_by_GGBot_(August2023).zip`; publisher's [original asset page](https://ggbot.itch.io/psx-style-cars) explicitly licenses this pack **CC0 1.0**. Adaptation: scale normalized, windows made transparent, four wheel pivots, driver-door seams/hinge. Source scale was inconsistent; final body dimensions approximately4.42×1.78×1.45metres.
- Cabin, seats, dashboard, pedals, steering wheel and inner door panel reuse the already supplied `19_Red Suv - PSX Car/suvinterior.glb`. **Licence now verified separately:** [som_natalino's original Red SUV page](https://som-natalino.itch.io/red-suv) explicitly marks both interior/exterior versions CC0 1.0. This component is covered by that author's grant, independently of GGBot's grant. No paid Blender-source download was needed.
- Cabin recolor: OpenAI ImageGen edit `exec-93365e71-abd1-421b-a443-81f9aee345f5.png`, source existing `pixelated.png` atlas. Requested unchanged UV layout with muted brown painted surfaces, charcoal vinyl, subdued cream gauges; normalized to256px and embedded by Blender. Source retained in ignored `arrival_sedan/source_art/cabin_brown.png`. Final mesh and shader render must be checked; generation alone is not visual acceptance.


## Added 2026-11-11 (Claude)
| Asset | Where | Source | Licence |
|---|---|---|---|
| Arham's car: retro 80s sedan with full interior (body, hood, 4 doors, trunk, 4 wheels, steering wheel; 4 colours + emissive headlights) | `assets/models/vehicles/retro_car/` (`retro_car.fbx`, `retro_car_*.png`) | [Retro Car With Interior - PSX asset (Free) by Bricchi Games](https://bricchi-games.itch.io/retro-car-with-interior), downloaded 2026-11-13 | CC BY 4.0 (author's comment on the page: "it's under CC 4.0 ... just credit me"). **Credit required: "Retro Car With Interior" by Bricchi Games** (in-game credits) |
| Petrol station (building, canopy, pumps, shop interior, props) for the opening | `assets/environment/gas_station/` (`Models/Gas_station.fbx`, `Models/Gas_station_Props.fbx`, `Textures/`) | [Gas station by Elbolilloduro](https://elbolilloduro.itch.io/gas-station), downloaded 2026-11-13 | CC0 (stated on the page; some textures from pexels.com / textures.com as noted by the author) |
| Family wagon (body + wheels, red texture) | `assets/models/vehicles/ggbot_wagon/` (`wagon.obj`, `car_red.png`), `scenes/vehicles/wagon_model.tscn` | [PSX Style Cars by GGBot](https://opengameart.org/content/psx-style-cars) (Car 01), downloaded 2026-11-11 | CC0 1.0 (page states CC0; attribution to GGBot / ggbot.net given here anyway) |
| Forest trees for the intro road (Super Low Res GLBs: tree_rt_1, tree_rt_2, tree_rt_2_1, tree_rt_3, small_tree_rt_1, dead_tree_rt_2) | `assets/props/trees/slr/` | `TheUncle_Assets/05_Trees/Models/Super Low Res/GLB` (supplied pack) | Pack licence not included - confirm (same status as the other supplied packs) |
| Procedural: jungle road asphalt/dirt/ground textures, news-bulletin TV picture (`scripts/fx/tv_news_screen.gd`), roadside sign | generated at runtime | own code | n/a |

The previous Red SUV (`suvinterior.glb`) is no longer used by the intro or the parked car (the user rejected it: missing textures / look).

## Added 2026-11-11 (Phase 1-3: PSX look, blood, sound) — all verified on the source page before use

| Asset | Used in | Source | Licence |
|---|---|---|---|
| PS1/PSX Visuals GD4 Port (Bayer matrix, snap/affine approach) | `assets/shaders/psx/*` (adapted, own code) | https://github.com/scolastico/psx_visuals_gd4 | MIT, © 2026 Joschua Becker — `assets/shaders/psx/LICENSE_psx_visuals_gd4.txt` |
| Horror Texture Pack, Stains 01–06 and 10–14 (processed) | `assets/fx/blood/stains`, `assets/fx/blood/streaks` | https://opengameart.org/content/horror-texture-pack (Screaming Brain Studios) | CC0 |
| Liquid splatter pixel texture (processed) | `assets/fx/blood/stains/stain_07.png` | https://opengameart.org/content/liquid-splatter-pixel-texture | CC0 |
| Blood Overlay | `assets/fx/blood/screen_overlay.png` | https://opengameart.org/content/blood-overlay (1up Indie) | CC0 |
| Splat Pack | not shipped (downloaded for evaluation only) | https://kenney.nl/assets/splat-pack | CC0 |
| Impact Sounds (footsteps, impacts) | `assets/audio/sfx/footsteps`, `assets/audio/sfx/impacts` | https://kenney.nl/assets/impact-sounds | CC0 — `assets/audio/sfx/LICENSE_kenney_impact_sounds.txt` |
| Free Horror SFX Vol. 1 (Creaking Door 1–12, Ambient Wind 1 and 6) | `assets/audio/sfx/doors`, `assets/audio/ambience/wind_outside_*` | https://liminal-space-dev.itch.io/free-horror-sfx-sounds | CC0 — `assets/audio/sfx/LICENSE_liminal_horror_sfx.txt` |
| Crickets ambient noise loopable | `assets/audio/ambience/crickets_night.ogg` | https://opengameart.org/content/crickets-ambient-noise-loopable | CC0 |
| Dark Rainy Night (ambience) | `assets/audio/ambience/rain_night.ogg` | https://opengameart.org/content/rain-and-thunders | CC0 |

## Freesound + Kenney SFX (added 2026-11-12)

Downloaded via the Freesound API as the HQ OGG preview (~192 kbps); each file's licence was re-checked through the API at download time. All CC0 1.0 — no attribution required. Courtesy credit: "Additional sound effects from freesound.org (CC0)."

| File | Freesound title | Author | Source page | Licence | Length (s) |
|---|---|---|---|---|---|
| `assets/audio/foley/fs_microwave_run.ogg` | microwave.wav | gallagho | https://freesound.org/people/gallagho/sounds/27367/ | CC0 1.0 | 10.11 |
| `assets/audio/foley/fs_microwave_door.ogg` | Opening/Closing Microwave and Beep | justamudkip | https://freesound.org/people/justamudkip/sounds/840879/ | CC0 1.0 | 15.84 |
| `assets/audio/foley/fs_microwave_ping.ogg` | Microwave Ping | LewisEmmott5 | https://freesound.org/people/LewisEmmott5/sounds/732667/ | CC0 1.0 | 0.39 |
| `assets/audio/ambience/fs_fridge_hum.ogg` | Fridge hum 1 | FOSSarts | https://freesound.org/people/FOSSarts/sounds/740088/ | CC0 1.0 | 20.78 |
| `assets/audio/foley/fs_fridge_door.ogg` | Fridge Door Open & Close | The_Isot_is_Back | https://freesound.org/people/The_Isot_is_Back/sounds/643537/ | CC0 1.0 | 1.88 |
| `assets/audio/ambience/fs_clock_tick_loop.ogg` | Clock Tick 10sec (Precise Loop, CC0) | modusmogulus | https://freesound.org/people/modusmogulus/sounds/790486/ | CC0 1.0 | 10.0 |
| `assets/audio/ambience/fs_rain_window_interior.ogg` | Stereo Interior Rain on Window (loopable) | AderuMoro | https://freesound.org/people/AderuMoro/sounds/845591/ | CC0 1.0 | 286.68 |
| `assets/audio/foley/fs_padlock_unlock.ogg` | Door - Metal Grate, Lock/Unlock | colinpoh | https://freesound.org/people/colinpoh/sounds/146348/ | CC0 1.0 | 3.83 |
| `assets/audio/foley/fs_padlock_drop.ogg` | metal clink | waheegle | https://freesound.org/people/waheegle/sounds/738634/ | CC0 1.0 | 1.0 |
| `assets/audio/foley/fs_stick_swing.ogg` | whip02.wav | snowflakes | https://freesound.org/people/snowflakes/sounds/72190/ | CC0 1.0 | 0.67 |
| `assets/audio/foley/fs_body_hit.ogg` | body_hit.wav | insanity54 | https://freesound.org/people/insanity54/sounds/276600/ | CC0 1.0 | 0.84 |
| `assets/audio/ambience/fs_old_man_breathing.ogg` | asthmatic_breathing.wav | harleto | https://freesound.org/people/harleto/sounds/204469/ | CC0 1.0 | 20.51 |
| `assets/audio/ambience/fs_dogs_distant.ogg` | Distant Dogs | IENBA | https://freesound.org/people/IENBA/sounds/820267/ | CC0 1.0 | 15.57 |
| `assets/audio/foley/fs_stairs_creak_climb.ogg` | Wooden Stairs | NachtmahrTV | https://freesound.org/people/NachtmahrTV/sounds/553210/ | CC0 1.0 | 19.99 |
| `assets/audio/foley/fs_light_switch.ogg` | Light Switch (on / off) | Breviceps | https://freesound.org/people/Breviceps/sounds/457037/ | CC0 1.0 | 0.6 |
| `assets/audio/ambience/fs_tv_static.ogg` | TV static | MieckevanHoek | https://freesound.org/people/MieckevanHoek/sounds/765159/ | CC0 1.0 | 10.43 |
| `assets/audio/foley/fs_car_door.ogg` | Car Door open and close 3.wav | NachtmahrTV | https://freesound.org/people/NachtmahrTV/sounds/556690/ | CC0 1.0 | 5.45 |
| `assets/audio/ambience/fs_car_idle_interior.ogg` | car_idle_loop.wav | AndrewAlexander | https://freesound.org/people/AndrewAlexander/sounds/369053/ | CC0 1.0 | 15.14 |
| `assets/audio/foley/fs_alt_fridge_door.ogg` | Fridge Door open:close_1-2.aif | lucaslara | https://freesound.org/people/lucaslara/sounds/154460/ | CC0 1.0 | 7.05 |
| `assets/audio/ambience/fs_alt_clock_tick_short.ogg` | Loopable Ticking Clock | OwlStorm | https://freesound.org/people/OwlStorm/sounds/212181/ | CC0 1.0 | 3.99 |
| (moved out of the build, unused) `fs_alt_rain_roof_window.ogg` | Soft rain on roof window | Metadex | https://freesound.org/people/Metadex/sounds/235827/ | CC0 1.0 | 196.0 |
| `assets/audio/foley/fs_alt_padlock_chain_sequence.ogg` | Padlock Chain Lock Unlock | leonelmail | https://freesound.org/people/leonelmail/sounds/330635/ | CC0 1.0 | 48.81 |
| `assets/audio/foley/fs_alt_padlock_clang.ogg` | Basic Metal Clang Free | AardsReal | https://freesound.org/people/AardsReal/sounds/842171/ | CC0 1.0 | 0.69 |
| `assets/audio/foley/fs_alt_stick_swing.ogg` | whip01.wav | snowflakes | https://freesound.org/people/snowflakes/sounds/72189/ | CC0 1.0 | 0.78 |
| `assets/audio/foley/fs_alt_body_hits.ogg` | Punches/hits | Wigglesworth | https://freesound.org/people/Wigglesworth/sounds/853588/ | CC0 1.0 | 15.69 |
| `assets/audio/foley/fs_alt_wood_creak_single.ogg` | Wood Creak Single V9 | Rudmer_Rotteveel | https://freesound.org/people/Rudmer_Rotteveel/sounds/506664/ | CC0 1.0 | 1.14 |
| `assets/audio/foley/fs_alt_light_switch_modern.ogg` | Room Light Switch Click | SiriusS19YT | https://freesound.org/people/SiriusS19YT/sounds/868099/ | CC0 1.0 | 0.41 |
| `assets/audio/ambience/fs_alt_tv_static_loop.ogg` | TV Static Looping | dotY21 | https://freesound.org/people/dotY21/sounds/335203/ | CC0 1.0 | 5.59 |
| `assets/audio/ambience/fs_alt_engine_idle_outside.ogg` | engine_idle_loop_1.wav | RichieMcMullen | https://freesound.org/people/RichieMcMullen/sounds/386793/ | CC0 1.0 | 8.81 |
| `assets/textures/props/cellar/photo_arham.png` | Photo of Arham (10x15 cm domestic print) | Gemini API (Imagen 3) | generated with Gemini API, Imagen 3, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/cellar/id_card_boy.png` | School ID Card (Daniyal Tariq, 14yo boy) | Gemini API (Imagen 3) | generated with Gemini API, Imagen 3, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/cellar/bus_pass.png` | Commuter Bus Pass (Route 11-B, Shazia Bano) | Gemini API (Imagen 3) | generated with Gemini API, Imagen 3, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/cellar/box_label.png` | Cardboard Box Flap Label ("گھر والے") | Gemini API (Imagen 3) | generated with Gemini API, Imagen 3, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/house/family_dadi.png` | Framed Portrait of Dadi (Grandmother) | Gemini API (Imagen 3) | generated with Gemini API, Imagen 3, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/house/family_chacha_young.png` | Framed Portrait of Young Uncle Nadeem (1980s) | Gemini API (Imagen 3) | generated with Gemini API, Imagen 3, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/house/ayat_ul_kursi.png` | Framed Gold Calligraphy on Black Velvet | Gemini API (Imagen 3) | generated with Gemini API, Imagen 3, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/house/calendar_urdu.png` | Pakistani Commercial Wall Calendar | Gemini API (Imagen 3) | generated with Gemini API, Imagen 3, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/house/family_parents.png` | Framed Wedding Portrait of Parents | Gemini API (Imagen 3) | generated with Gemini API, Imagen 3, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/house/family_group.png` | Framed Rooftop Family Snapshot | Gemini API (Imagen 3) | generated with Gemini API, Imagen 3, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/house/flyer_missing.png` | Missing Child Street Flyer (Daniyal Tariq) | Project Asset Generator | generated with Gemini API & Project Typography, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/house/colony_plaque.png` | Gulshan Enclave Block C Entrance Plaque | Project Asset Generator | generated with Project Typography & Marble Engine, 2026-11-12 | Project Commercial Terms | N/A |
| `assets/textures/props/house/house_number_12.png` | House Number 12 Enameled Steel Plate | Project Asset Generator | generated with Project Typography & Enamel Engine, 2026-11-12 | Project Commercial Terms | N/A |


## Recorded SFX replacement — 14 November 2026

Each row is one shipped processed recording. All are CC0 1.0, verified against source metadata or the already retained Kenney/Freesound licence evidence. Public HQ Vorbis previews were used for new Freesound sources; original sources and API metadata are cached outside the export tree. No API credential is recorded here.

**Correction to older source descriptions:** the current Liminal Games pack page explicitly says its sounds are AI-generated. Its old wind/door files are retained, but active legacy loads are redirected to field/foley recordings. None of this section's outputs use Liminal material. The OpenGameArt rain source also describes plugin-generated thunder; the new outdoor-rain replacement uses a direct field recording.

Processing: 44.1 kHz mono, Vorbis q5, silence/tail edits, short anti-click fades on one-shots, crossfaded loop boundaries (native timing retained for the already loopable clock), about -3 dBFS one-shot peaks / about -20 LUFS loops. Exact measured values, processing offsets, author descriptions and SHA-256 hashes: `docs/real_sfx_manifest_2026-11-14.json`.

| New file | Author | Source recording / pack | Licence | Treatment |
|---|---|---|---|---|
| `assets/audio/real/footsteps/step_wood_0.ogg` | SpliceSound | [Footsteps, Solid Wood, Female Socks, Flat-Footed, Medium Pace.wav ](https://freesound.org/people/SpliceSound/sounds/148792/) | CC0 1.0 | one-shot / trimmed; 0.13 s |
| `assets/audio/real/footsteps/step_wood_1.ogg` | SpliceSound | [Footsteps, Solid Wood, Female Socks, Flat-Footed, Medium Pace.wav ](https://freesound.org/people/SpliceSound/sounds/148792/) | CC0 1.0 | one-shot / trimmed; 0.22 s |
| `assets/audio/real/footsteps/step_wood_2.ogg` | SpliceSound | [Footsteps, Solid Wood, Female Socks, Flat-Footed, Medium Pace.wav ](https://freesound.org/people/SpliceSound/sounds/148792/) | CC0 1.0 | one-shot / trimmed; 0.12 s |
| `assets/audio/real/footsteps/step_wood_3.ogg` | SpliceSound | [Footsteps, Solid Wood, Female Socks, Flat-Footed, Medium Pace.wav ](https://freesound.org/people/SpliceSound/sounds/148792/) | CC0 1.0 | one-shot / trimmed; 0.19 s |
| `assets/audio/real/footsteps/step_wood_4.ogg` | SpliceSound | [Footsteps, Solid Wood, Female Socks, Flat-Footed, Medium Pace.wav ](https://freesound.org/people/SpliceSound/sounds/148792/) | CC0 1.0 | one-shot / trimmed; 0.18 s |
| `assets/audio/real/footsteps/step_carpet_0.ogg` | daboy291 | [walking_and_running_footsteps_tennis shoes_carpet_floor.wav ](https://freesound.org/people/daboy291/sounds/138065/) | CC0 1.0 | one-shot / trimmed; 0.44 s |
| `assets/audio/real/footsteps/step_carpet_1.ogg` | daboy291 | [walking_and_running_footsteps_tennis shoes_carpet_floor.wav ](https://freesound.org/people/daboy291/sounds/138065/) | CC0 1.0 | one-shot / trimmed; 0.55 s |
| `assets/audio/real/footsteps/step_carpet_2.ogg` | daboy291 | [walking_and_running_footsteps_tennis shoes_carpet_floor.wav ](https://freesound.org/people/daboy291/sounds/138065/) | CC0 1.0 | one-shot / trimmed; 0.55 s |
| `assets/audio/real/footsteps/step_carpet_3.ogg` | daboy291 | [walking_and_running_footsteps_tennis shoes_carpet_floor.wav ](https://freesound.org/people/daboy291/sounds/138065/) | CC0 1.0 | one-shot / trimmed; 0.13 s |
| `assets/audio/real/footsteps/step_carpet_4.ogg` | daboy291 | [walking_and_running_footsteps_tennis shoes_carpet_floor.wav ](https://freesound.org/people/daboy291/sounds/138065/) | CC0 1.0 | one-shot / trimmed; 0.55 s |
| `assets/audio/real/footsteps/step_concrete_0.ogg` | sturmankin | [concrete_03a_slippers_walk.wav ](https://freesound.org/people/sturmankin/sounds/272248/) | CC0 1.0 | one-shot / trimmed; 0.56 s |
| `assets/audio/real/footsteps/step_concrete_1.ogg` | sturmankin | [concrete_03a_slippers_walk.wav ](https://freesound.org/people/sturmankin/sounds/272248/) | CC0 1.0 | one-shot / trimmed; 0.55 s |
| `assets/audio/real/footsteps/step_concrete_2.ogg` | sturmankin | [concrete_03a_slippers_walk.wav ](https://freesound.org/people/sturmankin/sounds/272248/) | CC0 1.0 | one-shot / trimmed; 0.55 s |
| `assets/audio/real/footsteps/step_concrete_3.ogg` | sturmankin | [concrete_03a_slippers_walk.wav ](https://freesound.org/people/sturmankin/sounds/272248/) | CC0 1.0 | one-shot / trimmed; 0.55 s |
| `assets/audio/real/footsteps/step_concrete_4.ogg` | sturmankin | [concrete_03a_slippers_walk.wav ](https://freesound.org/people/sturmankin/sounds/272248/) | CC0 1.0 | one-shot / trimmed; 0.55 s |
| `assets/audio/real/footsteps/step_grass_0.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Grass_Mono.wav ](https://freesound.org/people/Nox_Sound/sounds/556042/) | CC0 1.0 | one-shot / trimmed; 0.12 s |
| `assets/audio/real/footsteps/step_grass_1.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Grass_Mono.wav ](https://freesound.org/people/Nox_Sound/sounds/556042/) | CC0 1.0 | one-shot / trimmed; 0.15 s |
| `assets/audio/real/footsteps/step_grass_2.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Grass_Mono.wav ](https://freesound.org/people/Nox_Sound/sounds/556042/) | CC0 1.0 | one-shot / trimmed; 0.15 s |
| `assets/audio/real/footsteps/step_grass_3.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Grass_Mono.wav ](https://freesound.org/people/Nox_Sound/sounds/556042/) | CC0 1.0 | one-shot / trimmed; 0.12 s |
| `assets/audio/real/footsteps/step_grass_4.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Grass_Mono.wav ](https://freesound.org/people/Nox_Sound/sounds/556042/) | CC0 1.0 | one-shot / trimmed; 0.12 s |
| `assets/audio/real/foley/wood_impact.ogg` | Kenney | [impactWood_heavy_001.ogg ](https://kenney.nl/assets/impact-sounds) | CC0 1.0 | one-shot / trimmed; 0.31 s |
| `assets/audio/real/foley/body_impact.ogg` | insanity54 | [fs_body_hit.ogg ](https://freesound.org/people/insanity54/sounds/276600/) | CC0 1.0 | one-shot / trimmed; 0.47 s |
| `assets/audio/real/impacts/metal_impact.ogg` | Kenney | [impactMetal_heavy_000.ogg ](https://kenney.nl/assets/impact-sounds) | CC0 1.0 | one-shot / trimmed; 0.16 s |
| `assets/audio/real/impacts/metal_ring.ogg` | waheegle | [fs_padlock_drop.ogg ](https://freesound.org/people/waheegle/sounds/738634/) | CC0 1.0 | one-shot / trimmed; 0.14 s |
| `assets/audio/real/impacts/glass_clink.ogg` | sokworks | [Glass Clink 2 ](https://freesound.org/people/sokworks/sounds/868467/) | CC0 1.0 | one-shot / trimmed; 0.20 s |
| `assets/audio/real/impacts/glass_ring.ogg` | Joshua_van_Zyl | [GLASImpt-Int_Glass Wine Glass 2_JvZ_OwSFX ](https://freesound.org/people/Joshua_van_Zyl/sounds/763639/) | CC0 1.0 | one-shot / trimmed; 0.27 s |
| `assets/audio/real/impacts/glass_break.ogg` | ElevatorFan2020 | [Glass Break 4 ](https://freesound.org/people/ElevatorFan2020/sounds/848285/) | CC0 1.0 | one-shot / trimmed; 0.55 s |
| `assets/audio/real/impacts/bone_crack.ogg` | kleanthism | [KleAudio_CrackingBone2_msST.wav ](https://freesound.org/people/kleanthism/sounds/145363/) | CC0 1.0 | one-shot / trimmed; 0.65 s |
| `assets/audio/real/impacts/metal_scrape.ogg` | deerlord | [MetalScrape_1.wav ](https://freesound.org/people/deerlord/sounds/534850/) | CC0 1.0 | one-shot / trimmed; 3.00 s |
| `assets/audio/real/doors/wood_creak_a.ogg` | Rudmer_Rotteveel | [fs_alt_wood_creak_single.ogg ](https://freesound.org/people/Rudmer_Rotteveel/sounds/506664/) | CC0 1.0 | one-shot / trimmed; 0.81 s |
| `assets/audio/real/doors/door_creak_0.ogg` | rambler52 | [Heavy Door Creaking_03.wav ](https://freesound.org/people/rambler52/sounds/455320/) | CC0 1.0 | one-shot / trimmed; 5.60 s |
| `assets/audio/real/doors/door_creak_1.ogg` | rambler52 | [Heavy Door Creaking_02.wav ](https://freesound.org/people/rambler52/sounds/455321/) | CC0 1.0 | one-shot / trimmed; 4.92 s |
| `assets/audio/real/doors/door_creak_2.ogg` | rambler52 | [Heavy Door Creaking_04.wav ](https://freesound.org/people/rambler52/sounds/455319/) | CC0 1.0 | one-shot / trimmed; 5.26 s |
| `assets/audio/real/doors/door_slam.ogg` | kyles | [door wood apartment interior open close fast slam.flac ](https://freesound.org/people/kyles/sounds/637482/) | CC0 1.0 | one-shot / trimmed; 2.45 s |
| `assets/audio/real/doors/handle_rattle.ogg` | _stubb | [Door Handle Rattle_Quiet_Near_Mono.wav ](https://freesound.org/people/_stubb/sounds/406229/) | CC0 1.0 | one-shot / trimmed; 3.00 s |
| `assets/audio/real/doors/door_knock.ogg` | Ligidium | [Door Knock - 26.wav ](https://freesound.org/people/Ligidium/sounds/193863/) | CC0 1.0 | one-shot / trimmed; 0.53 s |
| `assets/audio/real/doors/doorbell.ogg` | fabiopx | [doorbell.wav ](https://freesound.org/people/fabiopx/sounds/640766/) | CC0 1.0 | one-shot / trimmed; 2.11 s |
| `assets/audio/real/ui/light_click.ogg` | Breviceps | [fs_light_switch.ogg ](https://freesound.org/people/Breviceps/sounds/457037/) | CC0 1.0 | one-shot / trimmed; 0.22 s |
| `assets/audio/real/ui/type_click.ogg` | cabled_mess | [Typewriter snippet 02 ](https://freesound.org/people/cabled_mess/sounds/360602/) | CC0 1.0 | one-shot / trimmed; 0.15 s |
| `assets/audio/real/ui/phone_ring.ogg` | oldbunny | [8746.wav ](https://freesound.org/people/oldbunny/sounds/431669/) | CC0 1.0 | one-shot / trimmed; 2.61 s |
| `assets/audio/real/ui/tape_rewind.ogg` | kyles | [cassette tape deck rewind +start, stop clicks.flac ](https://freesound.org/people/kyles/sounds/452901/) | CC0 1.0 | one-shot / trimmed; 0.94 s |
| `assets/audio/real/foley/cloth_move.ogg` | zazz.sound.design | [Cloth Rustle 6.wav ](https://freesound.org/people/zazz.sound.design/sounds/435293/) | CC0 1.0 | one-shot / trimmed; 1.80 s |
| `assets/audio/real/foley/blanket_move.ogg` | zazz.sound.design | [Cloth Rustle 3.wav ](https://freesound.org/people/zazz.sound.design/sounds/435289/) | CC0 1.0 | one-shot / trimmed; 2.00 s |
| `assets/audio/real/foley/paper_move.ogg` | StarTowerStudio | [paper_rustle_2.wav ](https://freesound.org/people/StarTowerStudio/sounds/426815/) | CC0 1.0 | one-shot / trimmed; 1.50 s |
| `assets/audio/real/foley/wood_scratch.ogg` | Joao_Janz | [Light Wood Surface Soft Scratching 1_1 ](https://freesound.org/people/Joao_Janz/sounds/477709/) | CC0 1.0 | one-shot / trimmed; 1.22 s |
| `assets/audio/real/foley/pipe_rattle.ogg` | newagesoup | [VSH-34-knuckle-rattle-metal pipe-short.wav ](https://freesound.org/people/newagesoup/sounds/369134/) | CC0 1.0 | one-shot / trimmed; 1.20 s |
| `assets/audio/real/foley/pipe_rattle_loop.ogg` | soundandmelodies | [SFX-Radiator 4, Water Flow, Hiss ](https://freesound.org/people/soundandmelodies/sounds/776188/) | CC0 1.0 | loop / seamless edit; 17.65 s |
| `assets/audio/real/foley/radiator_hiss.ogg` | flood-mix | [Radiator - Steam ](https://freesound.org/people/flood-mix/sounds/413475/) | CC0 1.0 | one-shot / trimmed; 0.80 s |
| `assets/audio/real/water/drip.ogg` | xkeril | [Water dripping mono clean ](https://freesound.org/people/xkeril/sounds/609772/) | CC0 1.0 | one-shot / trimmed; 1.00 s |
| `assets/audio/real/water/water_splash.ogg` | qubodup | [Waboba Moon Ball Water Splash 5 ](https://freesound.org/people/qubodup/sounds/867460/) | CC0 1.0 | one-shot / trimmed; 0.99 s |
| `assets/audio/real/water/water_run.ogg` | OwlStorm | [Tap Water 1 ](https://freesound.org/people/OwlStorm/sounds/212177/) | CC0 1.0 | one-shot / trimmed; 4.90 s |
| `assets/audio/real/water/water_loop.ogg` | OwlStorm | [Tap Water 1 ](https://freesound.org/people/OwlStorm/sounds/212177/) | CC0 1.0 | loop / seamless edit; 8.65 s |
| `assets/audio/real/water/stream_loop.ogg` | kyles | [water stream under small bridge tunnel sewer3.flac ](https://freesound.org/people/kyles/sounds/454333/) | CC0 1.0 | loop / seamless edit; 17.65 s |
| `assets/audio/real/water/flush.ogg` | giddster | [Toilet flushing 2 ](https://freesound.org/people/giddster/sounds/437346/) | CC0 1.0 | one-shot / trimmed; 7.00 s |
| `assets/audio/real/appliances/gas_burner_loop.ogg` | happy_boozer | [Gas stove.wav ](https://freesound.org/people/happy_boozer/sounds/411532/) | CC0 1.0 | loop / seamless edit; 11.65 s |
| `assets/audio/real/appliances/ignition.ogg` | leosalom | [Stove electric ignition ](https://freesound.org/people/leosalom/sounds/234882/) | CC0 1.0 | one-shot / trimmed; 0.48 s |
| `assets/audio/real/appliances/fridge_loop.ogg` | FOSSarts | [fs_fridge_hum.ogg ](https://freesound.org/people/FOSSarts/sounds/740088/) | CC0 1.0 | loop / seamless edit; 13.65 s |
| `assets/audio/real/appliances/fridge_hum.ogg` | FOSSarts | [fs_fridge_hum.ogg ](https://freesound.org/people/FOSSarts/sounds/740088/) | CC0 1.0 | one-shot / trimmed; 0.91 s |
| `assets/audio/real/appliances/fan_loop.ogg` | greatsoundstube | [Extractor fan low speed.wav ](https://freesound.org/people/greatsoundstube/sounds/630553/) | CC0 1.0 | loop / seamless edit; 17.65 s |
| `assets/audio/real/appliances/tv_static_loop.ogg` | MieckevanHoek | [fs_tv_static.ogg ](https://freesound.org/people/MieckevanHoek/sounds/765159/) | CC0 1.0 | loop / seamless edit; 7.65 s |
| `assets/audio/real/appliances/tv_static_burst.ogg` | MieckevanHoek | [fs_tv_static.ogg ](https://freesound.org/people/MieckevanHoek/sounds/765159/) | CC0 1.0 | one-shot / trimmed; 0.40 s |
| `assets/audio/real/appliances/clock_loop.ogg` | modusmogulus | [fs_clock_tick_loop.ogg ](https://freesound.org/people/modusmogulus/sounds/790486/) | CC0 1.0 | loop / seamless edit; 9.99 s |
| `assets/audio/real/appliances/clock_tick.ogg` | modusmogulus | [fs_clock_tick_loop.ogg ](https://freesound.org/people/modusmogulus/sounds/790486/) | CC0 1.0 | one-shot / trimmed; 0.15 s |
| `assets/audio/real/appliances/clock_chime.ogg` | 3bagbrew | [grandfather_clock_chimes.wav ](https://freesound.org/people/3bagbrew/sounds/73351/) | CC0 1.0 | one-shot / trimmed; 4.00 s |
| `assets/audio/real/ambience/rain_outside_loop.ogg` | FOSSarts | [raining in the city - 1 ](https://freesound.org/people/FOSSarts/sounds/789161/) | CC0 1.0 | loop / seamless edit; 17.65 s |
| `assets/audio/real/ambience/rain_window_loop.ogg` | AderuMoro | [fs_rain_window_interior.ogg ](https://freesound.org/people/AderuMoro/sounds/845591/) | CC0 1.0 | loop / seamless edit; 21.65 s |
| `assets/audio/real/ambience/wind_soft_loop.ogg` | keirofinch | [Strong Wind Recorded with Soundfield Microphone Manchester 2 ](https://freesound.org/people/keirofinch/sounds/376534/) | CC0 1.0 | loop / seamless edit; 17.65 s |
| `assets/audio/real/ambience/wind_gust_loop.ogg` | keirofinch | [Strong Wind Recorded with Soundfield Microphone Manchester 2 ](https://freesound.org/people/keirofinch/sounds/376534/) | CC0 1.0 | loop / seamless edit; 17.65 s |
| `assets/audio/real/ambience/wind_gust.ogg` | keirofinch | [Strong Wind Recorded with Soundfield Microphone Manchester 2 ](https://freesound.org/people/keirofinch/sounds/376534/) | CC0 1.0 | one-shot / trimmed; 5.00 s |
| `assets/audio/real/ambience/room_tone_loop.ogg` | IENBA | [Very Quiet Indoor Roomtone ](https://freesound.org/people/IENBA/sounds/761024/) | CC0 1.0 | loop / seamless edit; 21.65 s |
| `assets/audio/real/ambience/leaves_loop.ogg` | silencyo | [Silencyo_CC_Wind Mistral_Rustling_Gusts_High Grass.aif ](https://freesound.org/people/silencyo/sounds/81793/) | CC0 1.0 | loop / seamless edit; 15.65 s |
| `assets/audio/real/ambience/leaf_move.ogg` | falcospizaetus | [LeavesRustling08 ](https://freesound.org/people/falcospizaetus/sounds/489932/) | CC0 1.0 | one-shot / trimmed; 1.98 s |
| `assets/audio/real/ambience/wind_chimes_loop.ogg` | giddster | [Wind chimes 2 (loud) ](https://freesound.org/people/giddster/sounds/437336/) | CC0 1.0 | loop / seamless edit; 19.65 s |
| `assets/audio/real/ambience/wind_chime.ogg` | Anthousai | [wind chimes - single 01.wav ](https://freesound.org/people/Anthousai/sounds/398494/) | CC0 1.0 | one-shot / trimmed; 3.39 s |
| `assets/audio/real/ambience/thunder.ogg` | Fission9 | [Thunder, Close ](https://freesound.org/people/Fission9/sounds/505113/) | CC0 1.0 | one-shot / trimmed; 11.99 s |
| `assets/audio/real/ambience/dog_distant.ogg` | IENBA | [fs_dogs_distant.ogg ](https://freesound.org/people/IENBA/sounds/820267/) | CC0 1.0 | one-shot / trimmed; 1.37 s |
| `assets/audio/real/ambience/car_pass.ogg` | Vsalmi | [car_18 ](https://freesound.org/people/Vsalmi/sounds/715378/) | CC0 1.0 | one-shot / trimmed; 5.53 s |
| `assets/audio/real/ambience/neighbours_loop.ogg` | SpliceSound | [Medium house party walla, ambience, chatter.wav ](https://freesound.org/people/SpliceSound/sounds/338114/) | CC0 1.0 | loop / seamless edit; 17.65 s |
| `assets/audio/real/animals/cat_meow.ogg` | Lukey1028 | [Young Cat Meow ](https://freesound.org/people/Lukey1028/sounds/732520/) | CC0 1.0 | one-shot / trimmed; 0.74 s |
| `assets/audio/real/animals/cat_meow_b.ogg` | tuberatanka | [cat meow II ](https://freesound.org/people/tuberatanka/sounds/110010/) | CC0 1.0 | one-shot / trimmed; 0.81 s |
| `assets/audio/real/animals/wolf_howl.ogg` | betchkal | [Cooper Creek 20160313_014852 solitary wolf howl very clear.wav ](https://freesound.org/people/betchkal/sounds/500646/) | CC0 1.0 | one-shot / trimmed; 10.00 s |
| `assets/audio/real/animals/rooster.ogg` | BenjaminNelan | [Rooster Crow 2 ](https://freesound.org/people/BenjaminNelan/sounds/435507/) | CC0 1.0 | one-shot / trimmed; 1.68 s |
| `assets/audio/real/body/breath_guest.ogg` | harleto | [fs_old_man_breathing.ogg ](https://freesound.org/people/harleto/sounds/204469/) | CC0 1.0 | one-shot / trimmed; 2.60 s |
| `assets/audio/real/body/breath_player_loop.ogg` | exe2be | [Man breathing regularly then faster ](https://freesound.org/people/exe2be/sounds/512741/) | CC0 1.0 | loop / seamless edit; 6.65 s |
| `assets/audio/real/body/breath_player.ogg` | exe2be | [Man breathing regularly then faster ](https://freesound.org/people/exe2be/sounds/512741/) | CC0 1.0 | one-shot / trimmed; 3.00 s |
| `assets/audio/real/body/heart_beat.ogg` | kathol | [real heartbeat.wav ](https://freesound.org/people/kathol/sounds/43621/) | CC0 1.0 | one-shot / trimmed; 0.80 s |
| `assets/audio/real/body/heart_loop.ogg` | kathol | [real heartbeat.wav ](https://freesound.org/people/kathol/sounds/43621/) | CC0 1.0 | loop / seamless edit; 7.65 s |
| `assets/audio/real/body/weep.ogg` | SnowFightStudios | [Man sobbing, crying, or whimpering.mp3 ](https://freesound.org/people/SnowFightStudios/sounds/643669/) | CC0 1.0 | one-shot / trimmed; 5.00 s |
| `assets/audio/real/body/groan.ogg` | dvdiso | [ManGroaning ](https://freesound.org/people/dvdiso/sounds/786286/) | CC0 1.0 | one-shot / trimmed; 2.31 s |
| `assets/audio/real/body/gasp.ogg` | jawbutch | [Male Gasp 1.wav ](https://freesound.org/people/jawbutch/sounds/344407/) | CC0 1.0 | one-shot / trimmed; 0.54 s |
| `assets/audio/real/body/sigh.ogg` | Drkvixn91 | [Sigh_2_Male ](https://freesound.org/people/Drkvixn91/sounds/318081/) | CC0 1.0 | one-shot / trimmed; 3.58 s |
| `assets/audio/real/body/cough.ogg` | aldenroth2 | [Male cough ](https://freesound.org/people/aldenroth2/sounds/272029/) | CC0 1.0 | one-shot / trimmed; 0.74 s |
| `assets/audio/real/body/laugh.ogg` | deleted_user_2104797 | [Laugh_old_man_3.wav ](https://freesound.org/people/deleted_user_2104797/sounds/166140/) | CC0 1.0 | one-shot / trimmed; 0.46 s |
| `assets/audio/real/body/child_laugh.ogg` | Teumova | [Child_laughing_1.wav ](https://freesound.org/people/Teumova/sounds/439666/) | CC0 1.0 | one-shot / trimmed; 1.50 s |
| `assets/audio/real/body/child_scream.ogg` | onehugeeye | [Child Scream ](https://freesound.org/people/onehugeeye/sounds/511320/) | CC0 1.0 | one-shot / trimmed; 2.50 s |
| `assets/audio/real/body/human_hum_loop.ogg` | mahakush | [male_hum.wav ](https://freesound.org/people/mahakush/sounds/368817/) | CC0 1.0 | loop / seamless edit; 4.03 s |
| `assets/audio/real/body/human_hum.ogg` | mahakush | [male_hum.wav ](https://freesound.org/people/mahakush/sounds/368817/) | CC0 1.0 | one-shot / trimmed; 3.00 s |
| `assets/audio/real/body/finger_tap.ogg` | Kenney | [impactWood_light_000.ogg ](https://kenney.nl/assets/impact-sounds) | CC0 1.0 | one-shot / trimmed; 0.13 s |
| `assets/audio/real/weapons/shotgun.ogg` | ONgiaunbg | [shotgun Gunshot.mp3 ](https://freesound.org/people/ONgiaunbg/sounds/687399/) | CC0 1.0 | one-shot / trimmed; 1.35 s |
| `assets/audio/real/weapons/dry_fire.ogg` | serøutōnin--deprivəd | [A rifle being dry fired once ](https://freesound.org/people/ser%C3%B8ut%C5%8Dnin--depriv%C9%99d/sounds/725402/) | CC0 1.0 | one-shot / trimmed; 0.26 s |
| `assets/audio/real/foley/chair_scrape.ogg` | Joao_Janz | [Wooden Chair Dragged Across Floor 3_2 ](https://freesound.org/people/Joao_Janz/sounds/485141/) | CC0 1.0 | one-shot / trimmed; 1.78 s |
| `assets/audio/real/foley/plate_clink.ogg` | bilal.techie | [Ceramic Plate and Spoon Scratching While Eating ](https://freesound.org/people/bilal.techie/sounds/799630/) | CC0 1.0 | one-shot / trimmed; 0.61 s |
| `assets/audio/real/ui/phone_vibrate.ogg` | SpliceSound | [Cell phone vibrate, on table hard surface.wav ](https://freesound.org/people/SpliceSound/sounds/369839/) | CC0 1.0 | one-shot / trimmed; 0.67 s |
| `assets/audio/real/doors/lock_turn.ogg` | colinpoh | [fs_padlock_unlock.ogg ](https://freesound.org/people/colinpoh/sounds/146348/) | CC0 1.0 | one-shot / trimmed; 0.45 s |
| `assets/audio/real/appliances/oven_ping.ogg` | LewisEmmott5 | [fs_microwave_ping.ogg ](https://freesound.org/people/LewisEmmott5/sounds/732667/) | CC0 1.0 | one-shot / trimmed; 0.41 s |


## Story prop textures — 15 November 2026

Nine fictional story textures generated with OpenAI built-in image_gen from the developer brief. Face/room references are other images generated in this same batch, not third-party photographs. Output sizes were normalized for the game; generation provenance and hashes: evidence/story_art_generation_2026-11-15.json. No store artwork was generated.

| File | Creator / source | Status |
|---|---|---|
| assets/story_art/missing_bilal.png | OpenAI image_gen; developer brief docs/prompts/IMAGE_TASKS.md | AI-generated fictional artwork; no third-party source photograph |
| assets/story_art/missing_sana.png | OpenAI image_gen; developer brief docs/prompts/IMAGE_TASKS.md | AI-generated fictional artwork; no third-party source photograph |
| assets/story_art/missing_imran.png | OpenAI image_gen; developer brief docs/prompts/IMAGE_TASKS.md | AI-generated fictional artwork; no third-party source photograph |
| assets/story_art/polaroid_bilal.png | OpenAI image_gen; developer brief docs/prompts/IMAGE_TASKS.md | AI-generated fictional artwork; no third-party source photograph |
| assets/story_art/polaroid_sana.png | OpenAI image_gen; developer brief docs/prompts/IMAGE_TASKS.md | AI-generated fictional artwork; no third-party source photograph |
| assets/story_art/polaroid_imran.png | OpenAI image_gen; developer brief docs/prompts/IMAGE_TASKS.md | AI-generated fictional artwork; no third-party source photograph |
| assets/story_art/polaroid_room.png | OpenAI image_gen; developer brief docs/prompts/IMAGE_TASKS.md | AI-generated fictional artwork; no third-party source photograph |
| assets/story_art/newspaper_daily_awaz.png | OpenAI image_gen; developer brief docs/prompts/IMAGE_TASKS.md | AI-generated fictional artwork; no third-party source photograph |
| assets/story_art/phone_wallpaper.png | OpenAI image_gen; developer brief docs/prompts/IMAGE_TASKS.md | AI-generated fictional artwork; no third-party source photograph |


## Police ending siren — 15 November 2026

| File | Recording / author | Source | Licence | Processing / use |
|---|---|---|---|---|
| assets/audio/real/ambience/police_siren.ogg | Police Sirens.wav — chimerical | https://freesound.org/people/chimerical/sounds/385867/ | CC0 1.0 | Actual backyard/iPhone6 mono field recording, source3–19s, 1s fades,100Hz low-cut,44100Hz mono Vorbisq5; decoded peak -3.23dBFS; EscapeHouse police ending. |


## Local TTS audition tooling — 15 November 2026

These models and runtimes are installed only in G:/Games For Playstore/tts_local/. Their weights are not included in the game. Auditions are in evidence/tts_compare/local/ and TheUncle_Assets/voice_local_en or voice_local_ur; production voice_final files are unchanged. The following are publisher-declared model/runtime licences, not an independent audit of every training recording.

| Model / component | Author | Source | Licence / use |
|---|---|---|---|
| Kokoro-82M v1.0 | hexgrad | https://huggingface.co/hexgrad/Kokoro-82M | Apache-2.0; English audition weights, official ONNX export by thewh1teagle |
| kokoro-onnx | thewh1teagle | https://github.com/thewh1teagle/kokoro-onnx | MIT; local inference runtime |
| Kitten TTS 2 Mini | KittenML | https://huggingface.co/KittenML/kitten-tts-2-mini | Apache-2.0; English candidate, model/voice packs/bundled G2P per model card |
| Urdu Matcha TTS | Ahsan Talal | https://huggingface.co/AhsanTalal/urdu-matcha-tts | Apache-2.0; one native Urdu speaker, audition only |
| Vocos mel22kHz universal vocoder | BSC Language Technologies Laboratory | https://huggingface.co/BSC-LT/vocos-mel-22khz | Apache-2.0; k2-fsa ONNX export used with Urdu Matcha |
| Vocos ONNX export/runtime source | k2-fsa | https://github.com/k2-fsa/sherpa-onnx/releases/tag/vocoder-models | Apache-2.0 repository; upstream BSC-LT vocoder licence applies to the weights |
| UrduSpeech (training provenance noted by model author) | Humair Awan | https://huggingface.co/datasets/humairawan/UrduSpeech | CC BY4.0 metadata; dataset not downloaded or redistributed; native voice identity/production suitability still needs review |

Commercial-use candidates were selected from permissive model licences. Meta MMS Urdu is CC BY-NC4.0 and was not installed for this commercial-game pipeline. XTTS-v2 uses the Coqui Public Model License and was not selected. Gated Indic Parler/Indic-Speak checkpoints were not downloaded or accessed through mirrors.
