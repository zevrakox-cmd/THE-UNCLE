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


## Directed horror pass recordings —15 November2026

| File | Recording / author / source / licence | Processing |
|---|---|---|
| assets/audio/real/horror/actor_boot_0.ogg | Freesound - Work boots on wood floor by Stefan021 — Stefan021 — https://freesound.org/people/Stefan021/sounds/798870/ — CC0 1.0 | isolated steel-toe wood step, pitch -1.1st, low-cut; actor pool only |
| assets/audio/real/horror/actor_boot_1.ogg | Freesound - Work boots on wood floor by Stefan021 — Stefan021 — https://freesound.org/people/Stefan021/sounds/798870/ — CC0 1.0 | isolated steel-toe wood step, pitch -1.1st, low-cut; actor pool only |
| assets/audio/real/horror/actor_boot_2.ogg | Freesound - Work boots on wood floor by Stefan021 — Stefan021 — https://freesound.org/people/Stefan021/sounds/798870/ — CC0 1.0 | isolated steel-toe wood step, pitch -1.1st, low-cut; actor pool only |
| assets/audio/real/horror/actor_boot_3.ogg | Freesound - Work boots on wood floor by Stefan021 — Stefan021 — https://freesound.org/people/Stefan021/sounds/798870/ — CC0 1.0 | isolated steel-toe wood step, pitch -1.1st, low-cut; actor pool only |
| assets/audio/real/horror/actor_boot_4.ogg | Freesound - Work boots on wood floor by Stefan021 — Stefan021 — https://freesound.org/people/Stefan021/sounds/798870/ — CC0 1.0 | isolated steel-toe wood step, pitch -1.1st, low-cut; actor pool only |
| assets/audio/real/horror/bookcase.ogg | Freesound - Chair or Wood - Dragged on the floor by Vrymaa — Vrymaa — https://freesound.org/people/Vrymaa/sounds/802694/ — CC0 1.0 | strong wood drag, lowered hinge grind,2.4s fades |
| assets/audio/real/horror/dial.ogg | Freesound - Combination Lock Sounds by jzielke011 — jzielke011 — https://freesound.org/people/jzielke011/sounds/439641/ — CC0 1.0 | one isolated combination-lock tumbler click, ~120ms |
| assets/audio/real/horror/slow_door_0.ogg | Heavy Door Creaking_03.wav — rambler52 — https://freesound.org/people/rambler52/sounds/455320/ — CC0 1.0 | slowed real heavy-door creak, short room reflection |
| assets/audio/real/horror/slow_door_1.ogg | Heavy Door Creaking_02.wav — rambler52 — https://freesound.org/people/rambler52/sounds/455321/ — CC0 1.0 | slowed real heavy-door creak, short room reflection |
| assets/audio/real/horror/slow_door_2.ogg | Heavy Door Creaking_04.wav — rambler52 — https://freesound.org/people/rambler52/sounds/455319/ — CC0 1.0 | slowed real heavy-door creak, short room reflection |
| assets/audio/real/horror/slow_door_3.ogg | Heavy Door Creaking_03.wav — rambler52 — https://freesound.org/people/rambler52/sounds/455320/ — CC0 1.0 | slowed real heavy-door creak, short room reflection |
| assets/audio/real/horror/fear_metal_scrape.ogg | MetalScrape_1.wav — deerlord — https://freesound.org/people/deerlord/sounds/534850/ — CC0 1.0 | lowered recording; extended room echoes |
| assets/audio/real/horror/fear_metal_impact.ogg | impactMetal_heavy_000.ogg — Kenney — https://kenney.nl/assets/impact-sounds — CC0 1.0 | lowered recording; extended room echoes |
| assets/audio/real/horror/fear_wood_creak_a.ogg | fs_alt_wood_creak_single.ogg — Rudmer_Rotteveel — https://freesound.org/people/Rudmer_Rotteveel/sounds/506664/ — CC0 1.0 | close/darker real foley |
| assets/audio/real/horror/fear_breath_guest.ogg | fs_old_man_breathing.ogg — harleto — https://freesound.org/people/harleto/sounds/204469/ — CC0 1.0 | close/darker real foley |
| assets/audio/real/horror/deep_room_drone.ogg | Fridge hum 1 — FOSSarts — https://freesound.org/people/FOSSarts/sounds/740088/ — CC0 1.0 | real fridge resonance lowered one octave;64s overlap loop |
| assets/audio/real/horror/jungle_silence_loop.ogg | Freesound - night_forest_owl.WAV by thom_cookes — thom_cookes — https://freesound.org/people/thom_cookes/sounds/475376/ — CC0 1.0; recorded wind: Strong Wind Recorded with Soundfield Microphone Manchester 2 — keirofinch — https://freesound.org/people/keirofinch/sounds/376534/ — CC0 1.0 | 64s field forest/wind; two gradual near-silence windows; seamless overlap |
| assets/audio/real/horror/night_event_0.ogg | Freesound - night_forest_owl.WAV by thom_cookes — thom_cookes — https://freesound.org/people/thom_cookes/sounds/475376/ — CC0 1.0 | distant owl/wind/house event; scheduler applies low level |
| assets/audio/real/horror/night_event_1.ogg | Freesound - night_forest_owl.WAV by thom_cookes — thom_cookes — https://freesound.org/people/thom_cookes/sounds/475376/ — CC0 1.0 | distant owl/wind/house event; scheduler applies low level |
| assets/audio/real/horror/night_event_2.ogg | Freesound - night_forest_owl.WAV by thom_cookes — thom_cookes — https://freesound.org/people/thom_cookes/sounds/475376/ — CC0 1.0 | distant owl/wind/house event; scheduler applies low level |
| assets/audio/real/horror/night_event_3.ogg | Strong Wind Recorded with Soundfield Microphone Manchester 2 — keirofinch — https://freesound.org/people/keirofinch/sounds/376534/ — CC0 1.0 | distant owl/wind/house event; scheduler applies low level |
| assets/audio/real/horror/night_event_4.ogg | Strong Wind Recorded with Soundfield Microphone Manchester 2 — keirofinch — https://freesound.org/people/keirofinch/sounds/376534/ — CC0 1.0 | distant owl/wind/house event; scheduler applies low level |
| assets/audio/real/horror/night_event_5.ogg | fs_alt_wood_creak_single.ogg — Rudmer_Rotteveel — https://freesound.org/people/Rudmer_Rotteveel/sounds/506664/ — CC0 1.0 | distant owl/wind/house event; scheduler applies low level |
| assets/audio/real/horror/night_event_6.ogg | Heavy Door Creaking_02.wav — rambler52 — https://freesound.org/people/rambler52/sounds/455321/ — CC0 1.0 | distant owl/wind/house event; scheduler applies low level |
| assets/audio/real/horror/night_event_7.ogg | Wooden Chair Dragged Across Floor 3_2 — Joao_Janz — https://freesound.org/people/Joao_Janz/sounds/485141/ — CC0 1.0 | distant owl/wind/house event; scheduler applies low level |
| assets/audio/real/horror/car_start.ogg | Freesound - Car Engine Start.wav by tbsounddesigns — tbsounddesigns — https://freesound.org/people/tbsounddesigns/sounds/405322/ — CC0 1.0 | recorded petrol start, trim first4.2s |
| assets/audio/real/horror/car_stop.ogg | Freesound - Car Engine Start.wav by tbsounddesigns — tbsounddesigns — https://freesound.org/people/tbsounddesigns/sounds/405322/ — CC0 1.0 | recorded ignition shutdown |
| assets/audio/real/horror/car_idle_loop.ogg | Freesound - Car Engine Start.wav by tbsounddesigns — tbsounddesigns — https://freesound.org/people/tbsounddesigns/sounds/405322/ — CC0 1.0 | recorded petrol idle;12s seam overlap |
| assets/audio/real/horror/car_asphalt_loop.ogg | Freesound - Car Interior, Driving on Highway, Wet Pavement, with Slow Acceleration at Beginning and Abrupt Stop at End by bmacphail — bmacphail — https://freesound.org/people/bmacphail/sounds/795866/ — CC0 1.0 | recorded wet-pavement cabin road noise;20s seamless loop; speed not source-certified |
| assets/audio/real/horror/car_gear.ogg | Freesound - gear select.wav by greatsoundstube — greatsoundstube — https://freesound.org/people/greatsoundstube/sounds/629324/ — CC0 1.0 | real unloaded gear selector clunk |
| assets/audio/real/horror/item_metal_dry_0.ogg | impactMetal_heavy_001.ogg — Kenney — https://kenney.nl/assets/impact-sounds — CC0 1.0 | unchanged dry original; protect item cues from scare-tail alias |
| assets/audio/real/horror/item_metal_dry_1.ogg | impactMetal_heavy_002.ogg — Kenney — https://kenney.nl/assets/impact-sounds — CC0 1.0 | unchanged dry original; protect item cues from scare-tail alias |
| assets/audio/real/horror/item_metal_dry_2.ogg | impactMetal_heavy_003.ogg — Kenney — https://kenney.nl/assets/impact-sounds — CC0 1.0 | unchanged dry original; protect item cues from scare-tail alias |
| assets/audio/real/horror/metal_sting_0.ogg | MetalScrape_1.wav — deerlord — https://freesound.org/people/deerlord/sounds/534850/ — CC0 1.0 | real metal scrape/impact, compensated for scare pitch .42, baked echo tail |
| assets/audio/real/horror/metal_sting_1.ogg | MetalScrape_1.wav — deerlord — https://freesound.org/people/deerlord/sounds/534850/ — CC0 1.0 | real metal scrape/impact, compensated for scare pitch .42, baked echo tail |
| assets/audio/real/horror/metal_sting_2.ogg | MetalScrape_1.wav — deerlord — https://freesound.org/people/deerlord/sounds/534850/ — CC0 1.0 | real metal scrape/impact, compensated for scare pitch .42, baked echo tail |
| assets/audio/real/horror/metal_sting_3.ogg | MetalScrape_1.wav — deerlord — https://freesound.org/people/deerlord/sounds/534850/ — CC0 1.0 | real metal scrape/impact, compensated for scare pitch .42, baked echo tail |
| assets/audio/real/horror/metal_sting_4.ogg | MetalScrape_1.wav — deerlord — https://freesound.org/people/deerlord/sounds/534850/ — CC0 1.0 | real metal scrape/impact, compensated for scare pitch .42, baked echo tail |
| assets/audio/real/horror/car_door_open.ogg | Car Door open and close 3.wav — NachtmahrTV — https://freesound.org/people/NachtmahrTV/sounds/556690/ — CC0 1.0 | first recorded open action, trimmed |
| assets/audio/real/horror/car_door_close.ogg | Car Door open and close 3.wav — NachtmahrTV — https://freesound.org/people/NachtmahrTV/sounds/556690/ — CC0 1.0 | second recorded close action, trimmed |
| assets/audio/real/horror/car_gentle_rev.ogg | Freesound - Engine Rev by microman502 — microman502 — https://freesound.org/people/microman502/sounds/818293/ — CC0 1.0 | real2006 Mazda6 cabin rev;5s cut, no artificial pitch ramp |

## Directed voice performances —15 November2026

Generated speech, not field recordings and not CC0. Google Gemini API output under the applicable [Gemini API terms](https://ai.google.dev/gemini-api/terms). Seven stock voices, no voice cloning. ElevenLabs free-tier output was not generated for this pass. Raw masters, delivery directions and hashes are in the external staging folder and docs/voice_rewrite_manifest_2026-11-15.json.

| File | Engine / stock voice | Source / rights |
|---|---|---|
| assets/audio/voice_final/en/aarav_arrive_1.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_arrive_2.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_arrive_3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_blackout_wake.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_blood_trail.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_box_1_v3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_box_2_n2.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_box_3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_cellar_key_found.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_cellar_key_v3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_cellar_open.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_comforting.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_crash_react.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_cutters_found.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_dinner_line1.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_door_reply.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_escape_success.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_flashlight_found.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_front_door_chained.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_hallway_startle.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_hallway_startle_v3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_hungry.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_hungry_v3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_kitchen_window.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_light_switch_dead.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_police_reply.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_police_thanks.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_shotgun_found.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_station_after.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_station_fill.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_station_phone.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_station_reply.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_uncle_room_empty.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_wake_captive.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_wake_captive_v3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/aarav_window_silhouette.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_breathing.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_comeback.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_dontrun.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_hear.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_hear_2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_hide.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_house.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_hurt.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_in_here.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_know.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_laugh_1.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_laugh_2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_lost.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_night.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_see.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_there.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_where_1.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/barks/bark_where_2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/catch.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/ending_a.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/ending_b.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/ending_c.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/ending_d.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/knock_warning.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/landline_1.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/landline_2.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/landline_3.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/police_farhan_ask.ogg | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/police_farhan_farewell.ogg | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/police_farhan_greet.ogg | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/police_farhan_warn.ogg | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/radio_bulletin.ogg | gemini-2.5-flash-preview-tts / Rasalgethi | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms); radio also contains CC0 fs_tv_static.ogg and combination-wheel tick (credited source rows retained) |
| assets/audio/voice_final/en/shh.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/station_attendant_1.ogg | gemini-3.1-flash-tts-preview / Algenib | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/station_attendant_2.ogg | gemini-3.1-flash-tts-preview / Algenib | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/station_attendant_3.ogg | gemini-3.1-flash-tts-preview / Algenib | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/station_attendant_4.ogg | gemini-3.1-flash-tts-preview / Algenib | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/tv_news_bulletin.ogg | gemini-2.5-flash-preview-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/tv_news_bulletin_n2.ogg | gemini-2.5-flash-preview-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_abduct.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_bedtime.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_bedtime_n2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_catch_whisper.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_dinner_finish.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_dinner_line1.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_dinner_line2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_dinner_line3.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_dinner_ready.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_door_greeting.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_door_greeting_n2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_hallway_reply.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_hallway_reply_n2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_knock_response.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_tv_line1.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/uncle_tv_react.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/vocal_counting.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/vocal_hello_repeat.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/vocal_whisper_angry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/vocal_whisper_fear.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/vocal_whisper_joy.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/vocal_whisper_miss.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/vocal_whisper_sorry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_alone.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_cold.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_come.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_dawn.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_died.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_door_open.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_food.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_goodbye.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_grandma.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_guest_call.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_guest_laugh.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_guest_sigh.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_guest_warning.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_guest_whisper.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_help.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_hungry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_leave.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_love.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_never.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_please.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_promise.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_proud.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_remember.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_sleep.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_song.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_sorry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_stay.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_table.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_tea.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_thanks.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_thirsty.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_tired.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_wait.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_wait_long.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_watch.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_welcome.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_why.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en/voice_young.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_arrive_1.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_arrive_2.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_arrive_3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_blackout_wake.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_blood_trail.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_box_1_v3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_box_2_n2.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_box_3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_cellar_key_v3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_cellar_open.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_comforting.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_crash_react.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_cutters_found.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_dinner_line1.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_door_reply.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_escape_success.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_flashlight_found.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_front_door_chained.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_hallway_startle.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_hallway_startle_v3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_hungry.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_hungry_v3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_kitchen_window.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_light_switch_dead.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_police_reply.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_police_thanks.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_shotgun_found.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_station_after.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_station_fill.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_station_phone.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_station_reply.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_uncle_room_empty.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_wake_captive.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_wake_captive_v3.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/aarav_window_silhouette.ogg | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/catch.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/ending_a.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/ending_b.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/ending_c.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/ending_d.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/knock_warning.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/landline_1.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/landline_2.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/landline_3.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/police_farhan_ask.ogg | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/police_farhan_farewell.ogg | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/police_farhan_greet.ogg | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/police_farhan_warn.ogg | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/radio_bulletin.ogg | gemini-2.5-flash-preview-tts / Rasalgethi | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms); radio also contains CC0 fs_tv_static.ogg and combination-wheel tick (credited source rows retained) |
| assets/audio/voice_final/en_dg/shh.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/station_attendant_1.ogg | gemini-3.1-flash-tts-preview / Algenib | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/station_attendant_2.ogg | gemini-3.1-flash-tts-preview / Algenib | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/station_attendant_3.ogg | gemini-3.1-flash-tts-preview / Algenib | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/station_attendant_4.ogg | gemini-3.1-flash-tts-preview / Algenib | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/tv_news_bulletin.ogg | gemini-2.5-flash-preview-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/tv_news_bulletin_n2.ogg | gemini-2.5-flash-preview-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_abduct.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_bedtime.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_bedtime_n2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_catch_whisper.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_dinner_finish.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_dinner_line1.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_dinner_line2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_dinner_line3.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_dinner_ready.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_door_greeting.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_door_greeting_n2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_hallway_reply.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_hallway_reply_n2.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_knock_response.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_tv_line1.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/uncle_tv_react.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/vocal_counting.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/vocal_hello_repeat.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/vocal_whisper_angry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/vocal_whisper_fear.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/vocal_whisper_joy.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/vocal_whisper_miss.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/vocal_whisper_sorry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_alone.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_cold.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_come.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_dawn.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_died.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_door_open.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_food.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_goodbye.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_grandma.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_guest_call.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_guest_laugh.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_guest_sigh.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_guest_warning.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_guest_whisper.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_help.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_hungry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_leave.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_love.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_never.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_please.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_promise.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_proud.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_remember.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_sleep.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_song.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_sorry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_stay.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_table.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_tea.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_thanks.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_thirsty.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_tired.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_wait.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_wait_long.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_watch.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_welcome.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_why.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/en_dg/voice_young.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_arrive_1.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_dinner_line1.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_door_reply.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_front_door_chained.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_hallway_startle.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_hallway_startle_v3.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_police_reply.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_station_fill.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_station_reply.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_uncle_room_empty.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_wake_captive.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/aarav_wake_captive_v3.ogg | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/barks/bark_comeback.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/barks/bark_hear.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/barks/bark_hurt.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/barks/bark_where_1.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/barks/bark_where_2.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/catch.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/ending_a.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/ending_b.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/ending_c.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/ending_d.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/knock_warning.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/landline_1.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/landline_2.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/landline_3.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/police_farhan_warn.ogg | gemini-3.8-flash-lite-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/radio_bulletin.ogg | gemini-3.8-flash-lite-tts / Rasalgethi | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms); radio also contains CC0 fs_tv_static.ogg and combination-wheel tick (credited source rows retained) |
| assets/audio/voice_final/ur/shh.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/tv_news_bulletin.ogg | gemini-3.8-flash-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/tv_news_bulletin_n2.ogg | gemini-3.8-flash-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/uncle_bedtime.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/uncle_bedtime_n2.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/uncle_door_greeting.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/uncle_door_greeting_n2.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/uncle_hallway_reply.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/uncle_hallway_reply_n2.ogg | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/vocal_counting.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/vocal_hello_repeat.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/vocal_whisper_angry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/vocal_whisper_fear.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/vocal_whisper_joy.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/vocal_whisper_miss.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/vocal_whisper_sorry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_alone.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_cold.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_come.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_dawn.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_died.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_door_open.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_food.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_goodbye.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_grandma.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_guest_call.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_guest_laugh.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_guest_sigh.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_guest_warning.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_guest_whisper.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_help.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_hungry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_leave.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_love.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_never.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_please.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_promise.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_proud.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_remember.ogg | gemini-3.8-flash-tts / Alnilam | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_sleep.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_song.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_sorry.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_stay.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_table.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_tea.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_thanks.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_thirsty.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_tired.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_wait.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_wait_long.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_watch.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_welcome.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_why.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_final/ur/voice_young.ogg | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_blackout_wake.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_blackout_wake.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_cellar_key_found.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_cellar_key_found.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_comforting.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_comforting.wav | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_crash_react.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_crash_react.wav | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_cutters_found.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_cutters_found.wav | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_dinner_line1.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_dinner_line1.wav | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_door_reply.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_door_reply.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_escape_success.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_escape_success.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_flashlight_found.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_flashlight_found.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_front_door_chained.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_front_door_chained.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_hallway_startle.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_hallway_startle.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_hungry.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_hungry.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_kitchen_window.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_kitchen_window.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_light_switch_dead.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_light_switch_dead.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_police_reply.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_police_reply.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_police_thanks.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_police_thanks.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_uncle_room_empty.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_uncle_room_empty.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_window_silhouette.mp3 | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/aarav_window_silhouette.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/police_farhan_ask.mp3 | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/police_farhan_ask.wav | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/police_farhan_farewell.mp3 | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/police_farhan_farewell.wav | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/police_farhan_greet.mp3 | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/police_farhan_greet.wav | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/police_farhan_warn.mp3 | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/police_farhan_warn.wav | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/radio_bulletin.mp3 | gemini-2.5-flash-preview-tts / Rasalgethi | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms); radio also contains CC0 fs_tv_static.ogg and combination-wheel tick (credited source rows retained) |
| assets/audio/voice/radio_bulletin.wav | gemini-2.5-flash-preview-tts / Rasalgethi | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms); radio also contains CC0 fs_tv_static.ogg and combination-wheel tick (credited source rows retained) |
| assets/audio/voice/tv_news_bulletin.mp3 | gemini-2.5-flash-preview-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/tv_news_bulletin.wav | gemini-2.5-flash-preview-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_bedtime.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_bedtime.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_catch_whisper.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_catch_whisper.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_dinner_finish.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_dinner_finish.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_dinner_line1.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_dinner_line1.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_dinner_line2.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_dinner_line2.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_dinner_line3.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_dinner_line3.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_dinner_ready.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_dinner_ready.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_door_greeting.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_door_greeting.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_hallway_reply.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_hallway_reply.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_knock_response.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_knock_response.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_tv_line1.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_tv_line1.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_tv_react.mp3 | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice/uncle_tv_react.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_blackout_wake.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_blood_trail.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_box_1.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_box_1_v3.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_box_2.wav | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_box_2_n2.wav | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_box_3.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_cellar_key_found.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_cellar_key_v3.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_cellar_open.wav | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_crash_react.wav | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_cutters_found.wav | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_dinner_line1.wav | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_door_reply.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_escape_success.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_flashlight_found.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_front_door_chained.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_hallway_startle.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_hallway_startle_v3.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_hungry.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_hungry_v3.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_kitchen_window.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_light_switch_dead.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_police_reply.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_police_thanks.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_shotgun_found.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_uncle_room_empty.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_wake_captive.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_wake_captive_v3.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/aarav_window_silhouette.wav | gemini-3.8-flash-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/police_farhan_ask.wav | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/police_farhan_farewell.wav | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/police_farhan_greet.wav | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/police_farhan_warn.wav | gemini-2.5-flash-preview-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/radio_bulletin.wav | gemini-2.5-flash-preview-tts / Rasalgethi | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms); radio also contains CC0 fs_tv_static.ogg and combination-wheel tick (credited source rows retained) |
| assets/audio/voice_or/tv_news_bulletin.wav | gemini-2.5-flash-preview-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/tv_news_bulletin_n2.wav | gemini-2.5-flash-preview-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_abduct.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_bedtime.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_bedtime_n2.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_catch_whisper.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_dinner_finish.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_dinner_line1.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_dinner_line2.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_dinner_line3.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_dinner_ready.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_door_greeting.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_door_greeting_n2.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_hallway_reply.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_hallway_reply_n2.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_knock_response.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_tv_line1.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_or/uncle_tv_react.wav | gemini-3.8-flash-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/aarav_dinner_line1.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/aarav_door_reply.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/aarav_front_door_chained.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/aarav_hallway_startle.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/aarav_police_reply.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/aarav_uncle_room_empty.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/aarav_wake_captive.mp3 | gemini-3.8-flash-lite-tts / Achird | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/police_farhan_warn.mp3 | gemini-3.8-flash-lite-tts / Charon | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/radio_bulletin.mp3 | gemini-3.8-flash-lite-tts / Rasalgethi | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms); radio also contains CC0 fs_tv_static.ogg and combination-wheel tick (credited source rows retained) |
| assets/audio/voice_ur/tv_news_bulletin.mp3 | gemini-3.8-flash-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/tv_news_bulletin_n2.mp3 | gemini-3.8-flash-tts / Schedar | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/uncle_bedtime.mp3 | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/uncle_bedtime_n2.mp3 | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/uncle_door_greeting.mp3 | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/uncle_door_greeting_n2.mp3 | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/uncle_hallway_reply.mp3 | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |
| assets/audio/voice_ur/uncle_hallway_reply_n2.mp3 | gemini-3.8-flash-lite-tts / Orus | Google Gemini API output; see [terms](https://ai.google.dev/gemini-api/terms) |

## Opening visual repairs — 15 November 2026

Generated project artwork, not CC0 or field photography. Built-in OpenAI image_gen; source prompts and original-master paths in docs/VISUAL_QUALITY_PASS.md. Applicable output terms: https://openai.com/policies/row-terms-of-use/

| File | Author / source | Rights / processing |
|---|---|---|
| assets/story_art/tv_anchor_atlas.png | THE UNCLE production, OpenAI image_gen | Generated output under OpenAI terms; technical crop/downsample, original master retained outside project |
| assets/story_art/basmati_rice_tile.png | THE UNCLE production, OpenAI image_gen | Generated output under OpenAI terms; technical crop/downsample, original master retained outside project |
| assets/story_art/mutton_salan_tile.png | THE UNCLE production, OpenAI image_gen | Generated output under OpenAI terms; technical crop/downsample, original master retained outside project |

## Horror UI sounds - 15 November 2026
| assets/audio/ui_horror/*.ogg | built by tools/build/make_ui_sfx.py from the CC0 recordings already listed above (assets/audio/real: type_click, light_click, wood_impact, cloth_move, paper_move, metal_impact, metal_ring) | derived, CC0 | layered, pitched, filtered, small-room tail |

## Graphics quality, PBR & optimization pass — 15 November 2026

All new shaders, procedural tileable PBR surface maps, and lightmap probe resources added during this pass are original project assets released under CC0 1.0 / MIT (no third-party closed assets).

| File | Description / purpose | Licence / terms | Status |
|---|---|---|---|
| `assets/shaders/foliage_wind.gdshader` | Spatial wind-sway foliage shader with cutout alpha and PSX vertex snap/affine options | MIT / own code | VERIFIED |
| `assets/textures/pbr/asphalt_normal.png`, `assets/textures/pbr/asphalt_roughness.png` | Seamless procedural 512x512 asphalt normal and roughness maps (paired with rain wetness) | CC0 1.0 (own procedural output) | VERIFIED |
| `assets/textures/pbr/plaster_normal.png`, `assets/textures/pbr/plaster_roughness.png` | Seamless procedural 512x512 stucco/plaster normal and roughness maps | CC0 1.0 (own procedural output) | VERIFIED |
| `assets/textures/pbr/wood_normal.png`, `assets/textures/pbr/wood_roughness.png` | Seamless procedural 512x512 wood grain normal and roughness maps | CC0 1.0 (own procedural output) | VERIFIED |
| `assets/textures/pbr/tile_normal.png`, `assets/textures/pbr/tile_roughness.png` | Seamless procedural 512x512 interior tile/floor normal and roughness maps | CC0 1.0 (own procedural output) | VERIFIED |
| `assets/lightmaps/house_lightmap.lmbake`, `assets/lightmaps/captive_lightmap.lmbake` | Godot `LightmapGIData` interior lightmap resources for Chachu's house and the Captive house | CC0 1.0 (own generated resource) | VERIFIED |



## Recorded UI v2 — natural-rate foley, 15 November 2026

| File | Authors / original sources | Licence | Processing |
|---|---|---|---|
| `assets/audio/ui_horror/ui_cursor.ogg` | [cabled_mess](https://freesound.org/people/cabled_mess/sounds/360602/) | CC0 1.0 | Natural pitch/rate, trim, EQ, transient compression, gain, short reflections; mono44.1kHz Vorbisq6 |
| `assets/audio/ui_horror/ui_confirm.ogg` | [Breviceps](https://freesound.org/people/Breviceps/sounds/457037/); [Kenney](https://kenney.nl/assets/impact-sounds) | CC0 1.0 | Natural pitch/rate, trim, EQ, transient compression, gain, short reflections; mono44.1kHz Vorbisq6 |
| `assets/audio/ui_horror/ui_back.ogg` | [cabled_mess](https://freesound.org/people/cabled_mess/sounds/360602/); [zazz.sound.design](https://freesound.org/people/zazz.sound.design/sounds/435293/) | CC0 1.0 | Natural pitch/rate, trim, EQ, transient compression, gain, short reflections; mono44.1kHz Vorbisq6 |
| `assets/audio/ui_horror/ui_item.ogg` | [Breviceps](https://freesound.org/people/Breviceps/sounds/457037/); [waheegle](https://freesound.org/people/waheegle/sounds/738634/) | CC0 1.0 | Natural pitch/rate, trim, EQ, transient compression, gain, short reflections; mono44.1kHz Vorbisq6 |
| `assets/audio/ui_horror/ui_prompt.ogg` | [cabled_mess](https://freesound.org/people/cabled_mess/sounds/360602/) | CC0 1.0 | Natural pitch/rate, trim, EQ, transient compression, gain, short reflections; mono44.1kHz Vorbisq6 |
| `assets/audio/ui_horror/ui_menu_open.ogg` | [zazz.sound.design](https://freesound.org/people/zazz.sound.design/sounds/435293/); [Breviceps](https://freesound.org/people/Breviceps/sounds/457037/); [Kenney](https://kenney.nl/assets/impact-sounds) | CC0 1.0 | Natural pitch/rate, trim, EQ, transient compression, gain, short reflections; mono44.1kHz Vorbisq6 |
| `assets/audio/ui_horror/ui_menu_close.ogg` | [zazz.sound.design](https://freesound.org/people/zazz.sound.design/sounds/435293/); [Breviceps](https://freesound.org/people/Breviceps/sounds/457037/) | CC0 1.0 | Natural pitch/rate, trim, EQ, transient compression, gain, short reflections; mono44.1kHz Vorbisq6 |
| `assets/audio/ui_horror/ui_phone_open.ogg` | [zazz.sound.design](https://freesound.org/people/zazz.sound.design/sounds/435293/); [Breviceps](https://freesound.org/people/Breviceps/sounds/457037/) | CC0 1.0 | Natural pitch/rate, trim, EQ, transient compression, gain, short reflections; mono44.1kHz Vorbisq6 |
| `assets/audio/ui_horror/ui_phone_close.ogg` | [Breviceps](https://freesound.org/people/Breviceps/sounds/457037/); [zazz.sound.design](https://freesound.org/people/zazz.sound.design/sounds/435293/) | CC0 1.0 | Natural pitch/rate, trim, EQ, transient compression, gain, short reflections; mono44.1kHz Vorbisq6 |

## Bilal's motorbike - 15 November 2026
| assets/models/vehicles/motorcycle/motorcycle.glb | Motorcycle - Poly by Google | https://poly.pizza/m/dse64pqMKAR | CC BY 3.0 | unmodified glTF (107 KB), scaled 0.0157 in code; forest-road beat (intro_director.gd) |

## Item keys - 15 November 2026 (poly.pizza, CC0)
| assets/items/keys/key_car.glb | Key With Tag - iPoly3D | https://poly.pizza/m/K6h20LmA1U | CC0 | Your car keys |
| assets/items/keys/key_brass.glb | Key - iPoly3D | https://poly.pizza/m/dMJC526EeY | CC0 | brass padlock key |
| assets/items/keys/key_rusted.glb | Key - Quaternius | https://poly.pizza/m/y3bSVdIjTh | CC0 | rusted cellar key |
| assets/items/keys/key_iron.glb | Key - Quaternius | https://poly.pizza/m/h5nke04hRD | CC0 | iron side-door key |
| assets/items/keys/key_small.glb | Key - Quaternius | https://poly.pizza/m/MUl40QpEvv | CC0 | small key |

## Car Radio Start SFX replacement — 15 November 2026
| File | Authors / original sources | Licence | Processing |
|---|---|---|---|
| `assets/audio/ui/scratch_001.wav` | [Dr. Macak](https://freesound.org/people/Dr.%20Macak/sounds/484421/) (`AutoRadio-Tlacitko.WAV`); [miaglen](https://freesound.org/people/miaglen/sounds/512947/) (`Radio Switch On 2`); [Assetsmith](https://freesound.org/people/Assetsmith/sounds/875403/) (`Analog Radio Tuning Sweep`) | CC0 1.0 | Natural pitch/rate, trim, EQ (bandpass static 320–5200 Hz), transient compression, `-18.05` LUFS (400ms padded) / `-5.81` dBTP; mono 44.1 kHz PCM WAV (original backed up outside repo) |

## Non-Storm Real CC0 Foley, UI, Gore & Dark Drones (2026-11-15)

| Output Asset | Freesound Source(s) | Author(s) | License | URL(s) |
|---|---|---|---|---|
| `assets/audio/real/ui/phone_notif_ping.ogg` | `782969` Good Phone Notification Sound | qubodup | CC0 1.0 | https://freesound.org/people/qubodup/sounds/782969/ |
| `assets/audio/real/ui/phone_ping_alt.ogg` | `536748` Phone.ogg | egomassive | CC0 1.0 | https://freesound.org/people/egomassive/sounds/536748/ |
| `assets/audio/real/ui/phone_vibrate.ogg` | `688629` Cell Notification Vibrate, `384485` cell phone vibrate wood table_loopable.wav | CoryCoolguy, mobaudio | CC0 1.0 | https://freesound.org/people/CoryCoolguy/sounds/688629/, https://freesound.org/people/mobaudio/sounds/384485/ |
| `assets/audio/real/ui/hud_mech_click.ogg` | `615059` MECHClik_Plastic Button on off remote_SonicAgency.wav | afectos.de.sonido | CC0 1.0 | https://freesound.org/people/afectos.de.sonido/sounds/615059/ |
| `assets/audio/real/ui/hud_switch_flip.ogg` | `278204` Switch Flip #2 | IanStarGem | CC0 1.0 | https://freesound.org/people/IanStarGem/sounds/278204/ |
| `assets/audio/real/music/menu_horror_drone.ogg` | `33796` ambience03.wav | yewbic | CC0 1.0 | https://freesound.org/people/yewbic/sounds/33796/ |
| `assets/audio/real/music/tension_dark_drone.ogg` | `155139` Action music loop with dark ambient drones | burning-mir | CC0 1.0 | https://freesound.org/people/burning-mir/sounds/155139/ |
| `assets/audio/real/gore/knife_stab.ogg` | `179222` Knife Stab.wav | Mixedupmoviestuff | CC0 1.0 | https://freesound.org/people/Mixedupmoviestuff/sounds/179222/ |
| `assets/audio/real/gore/flesh_gush.ogg` | `563315` Gushing Flesh | magnuswaker | CC0 1.0 | https://freesound.org/people/magnuswaker/sounds/563315/ |
| `assets/audio/real/gore/bone_rip.ogg` | `385965` Long Wet Pepper Crunch with Rip.wav | minituffy | CC0 1.0 | https://freesound.org/people/minituffy/sounds/385965/ |
| `assets/audio/real/gore/meat_splosh.ogg` | `528834` Meaty Splosh | magnuswaker | CC0 1.0 | https://freesound.org/people/magnuswaker/sounds/528834/ |
| `assets/audio/real/gore/body_drag_dirt.ogg` | `380699` heavy duty canvas bag dragged across dirt.wav | vckhaze | CC0 1.0 | https://freesound.org/people/vckhaze/sounds/380699/ |
| `assets/audio/real/gore/metal_drag.ogg` | `453347` metal piece heavy drag on floor.flac | kyles | CC0 1.0 | https://freesound.org/people/kyles/sounds/453347/ |
| `assets/audio/real/ambience/district_dog_bark.ogg` | `828526` ANMLDog_Distant Dog Bark, Resediential Area, _JW Audio | JW_Audio | CC0 1.0 | https://freesound.org/people/JW_Audio/sounds/828526/ |
| `assets/audio/real/ambience/district_dogs_rural.ogg` | `581478` Dogs Barking in Distance_Rural.wav | rvandemark | CC0 1.0 | https://freesound.org/people/rvandemark/sounds/581478/ |
| `assets/audio/real/ambience/district_wind_tonal.ogg` | `397091` Soft Tonal Wind_01 | janbezouska | CC0 1.0 | https://freesound.org/people/janbezouska/sounds/397091/ |

## Storm audio (15 Nov 2026) - assets/audio/storm/ (Freesound, all CC0 1.0; processed by tools/build/make_storm_audio.py)

| File | Freesound | Author | Licence |
|---|---|---|---|
| rain_ext_heavy.ogg | [26220](https://freesound.org/people/Walter_Odington/sounds/26220/) | Walter_Odington | CC0 1.0 |
| rain_ext_night.ogg | [704395](https://freesound.org/people/jgxxx/sounds/704395/) | jgxxx | CC0 1.0 |
| rain_forest_heavy.ogg | [671409](https://freesound.org/people/Victormaa/sounds/671409/) | Victormaa | CC0 1.0 |
| rain_window_a.ogg | [648529](https://freesound.org/people/nicoproson/sounds/648529/) | nicoproson | CC0 1.0 |
| rain_window_b.ogg | [243781](https://freesound.org/people/bastipictures/sounds/243781/) | bastipictures | CC0 1.0 |
| rain_inside.ogg | [161705](https://freesound.org/people/allrealsound/sounds/161705/) | allrealsound | CC0 1.0 |
| rain_roof_tile.ogg | [56311](https://freesound.org/people/Q.K./sounds/56311/) | Q.K. | CC0 1.0 |
| rain_car.ogg | [432368](https://freesound.org/people/xauque/sounds/432368/) | xauque | CC0 1.0 |
| gutter_soft.ogg | [640652](https://freesound.org/people/barkenov/sounds/640652/) | barkenov | CC0 1.0 |
| storm_drain.ogg | [723698](https://freesound.org/people/HECKFRICKER/sounds/723698/) | HECKFRICKER | CC0 1.0 |
| gutter_drip.ogg | [180948](https://freesound.org/people/jc144940/sounds/180948/) | jc144940 | CC0 1.0 |
| thunder_close_a.ogg | [840628](https://freesound.org/people/loganzsound/sounds/840628/) | loganzsound | CC0 1.0 |
| thunder_close_b.ogg | [505113](https://freesound.org/people/Fission9/sounds/505113/) | Fission9 | CC0 1.0 |
| thunder_clap_c.ogg | [534023](https://freesound.org/people/Fission9/sounds/534023/) | Fission9 | CC0 1.0 |
| thunder_crack_d.ogg | [574412](https://freesound.org/people/TRP/sounds/574412/) | TRP | CC0 1.0 |
| thunder_far_a.ogg | [581124](https://freesound.org/people/Fission9/sounds/581124/) | Fission9 | CC0 1.0 |
| thunder_far_b.ogg | [581122](https://freesound.org/people/Fission9/sounds/581122/) | Fission9 | CC0 1.0 |
| thunder_roll_c.ogg | [778371](https://freesound.org/people/BlondPanda/sounds/778371/) | BlondPanda | CC0 1.0 |

## Phone + menu sounds (15 Nov 2026)
- assets/audio/phone/*.ogg: original, synthesized by tools/build/make_phone_sfx.py ("Samtong" parody handset; no real brand's sounds).
- assets/audio/ui_horror/menu_*.ogg: built from the game's own CC0 real recordings (assets/audio/real) by tools/build/make_ui_sfx.py.

## Real CC0 Music, Tension & Stinger Layers (2026-11-15)

| Track ID | Output | Freesound | Author | License | URL |
|---|---|---|---|---|---|
| `intro` | `assets/audio/real/music/intro_piano.ogg` | `859607` Sleepy Upright Piano Seamless Loop | blankie.rest | CC0 1.0 | https://freesound.org/people/blankie.rest/sounds/859607/ |
| `act1` | `assets/audio/real/music/act1_lonely.ogg` | `507741` Dark Strings Music 02 | Magmi.Soundtracks | CC0 1.0 | https://freesound.org/people/Magmi.Soundtracks/sounds/507741/ |
| `act2` | `assets/audio/real/music/act2_dread.ogg` | `387223` Orchestral Suspense Loop 1 | awrmacd | CC0 1.0 | https://freesound.org/people/awrmacd/sounds/387223/ |
| `act3` | `assets/audio/real/music/act3_chase.ogg` | `387221` Orchestral Suspense Loop 3 | awrmacd | CC0 1.0 | https://freesound.org/people/awrmacd/sounds/387221/ |
| `act4` | `assets/audio/real/music/act4_climax.ogg` | `387222` Orchestral Suspense Loop 2 | awrmacd | CC0 1.0 | https://freesound.org/people/awrmacd/sounds/387222/ |
| `ending_a` | `assets/audio/real/music/ending_a_sunrise.ogg` | `547381` Slow World Ambient (Stings & Piano & Ambient) | szegvari | CC0 1.0 | https://freesound.org/people/szegvari/sounds/547381/ |
| `ending_b` | `assets/audio/real/music/ending_b_sad.ogg` | `844461` Stems 3 (FINAL TRAP) | NotMeat2020 | CC0 1.0 | https://freesound.org/people/NotMeat2020/sounds/844461/ |
| `ending_c` | `assets/audio/real/music/ending_c_revelation.ogg` | `813038` Dark Piano Loop 131bpm | CVLTIV8R | CC0 1.0 | https://freesound.org/people/CVLTIV8R/sounds/813038/ |
| `ending_d` | `assets/audio/real/music/ending_d_bittersweet.ogg` | `844459` Stems 1 (FINAL TRAP) | NotMeat2020 | CC0 1.0 | https://freesound.org/people/NotMeat2020/sounds/844459/ |
| `calm_drone` | `assets/audio/real/music/calm_drone.ogg` | `700511` anharmonic flowing pad.wav | laffik | CC0 1.0 | https://freesound.org/people/laffik/sounds/700511/ |
| `tense_hum` | `assets/audio/real/music/tense_hum.ogg` | `448216` Dark Strings Music 01 | Magmi.Soundtracks | CC0 1.0 | https://freesound.org/people/Magmi.Soundtracks/sounds/448216/ |
| `panic_strings` | `assets/audio/real/music/panic_strings.ogg` | `642313` Raising heartbeats (Spicy version) | Victor_Natas | CC0 1.0 | https://freesound.org/people/Victor_Natas/sounds/642313/ |
| `stinger_music` | `assets/audio/real/music/stinger_music.ogg` | `271945` Stingers and Stabs 001.wav | OverlookHotelRecords | CC0 1.0 | https://freesound.org/people/OverlookHotelRecords/sounds/271945/ |
| `pulse_pad` | `assets/audio/real/music/dyn_pulse_pad.ogg` | `700512` anharmonic flowing pad 2.wav | laffik | CC0 1.0 | https://freesound.org/people/laffik/sounds/700512/ |
| `breath_drone` | `assets/audio/real/music/dyn_breath_drone.ogg` | `685680` Humming in F# Minor | xkeril | CC0 1.0 | https://freesound.org/people/xkeril/sounds/685680/ |
| `glass_choir` | `assets/audio/real/music/dyn_glass_choir.ogg` | `437475` Short eerie chorus | ThomEvans | CC0 1.0 | https://freesound.org/people/ThomEvans/sounds/437475/ |

## Roadside dressing (Poly Haven, CC0 1.0) - added 16 Nov 2026

| Asset | Path | Author | License | URL |
|---|---|---|---|---|
| modular_electricity_poles | `assets/props/roadside/modular_electricity_poles/` | James Ray Cock | CC0 1.0 | https://polyhaven.com/a/modular_electricity_poles |
| tree_stump_01 | `assets/props/roadside/tree_stump_01/` | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/tree_stump_01 |
| shrub_03 | `assets/props/roadside/shrub_03/` | Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/shrub_03 |
| shrub_04 | `assets/props/roadside/shrub_04/` | Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/shrub_04 |
| fern_02 | `assets/props/roadside/fern_02/` | Rob Tuytel, Rico Cilliers | CC0 1.0 | https://polyhaven.com/a/fern_02 |
| old_tyre | `assets/props/roadside/old_tyre/` | MP | CC0 1.0 | https://polyhaven.com/a/old_tyre |
| cardboard_box_01 | `assets/props/roadside/cardboard_box_01/` | Rahul Chaudhary | CC0 1.0 | https://polyhaven.com/a/cardboard_box_01 |
| can_rusted | `assets/props/roadside/can_rusted/` | Rahul Chaudhary | CC0 1.0 | https://polyhaven.com/a/can_rusted |
| bleach_bottle | `assets/props/roadside/bleach_bottle/` | James Ray Cock | CC0 1.0 | https://polyhaven.com/a/bleach_bottle |
| plastic_bottle_gallon | `assets/props/roadside/plastic_bottle_gallon/` | Rahul Chaudhary | CC0 1.0 | https://polyhaven.com/a/plastic_bottle_gallon |
| utility_box_01 | `assets/props/roadside/utility_box_01/` | James Ray Cock | CC0 1.0 | https://polyhaven.com/a/utility_box_01 |
| dead_tree_trunk | `assets/props/roadside/dead_tree_trunk/` | Rob Tuytel | CC0 1.0 | https://polyhaven.com/a/dead_tree_trunk |

## Sound effects (Freesound, CC0 1.0) - added 16 Nov 2026 (assets/audio/real/cc0/, list: docs/SFX_CC0_CREDITS.csv)

| File | Freesound | Author | License |
|---|---|---|---|
| `assets/audio/real/cc0/light_switch/light_switch_1.ogg` | [238290](https://freesound.org/people/LoafDV/sounds/238290/) Light Switch | LoafDV | Creative Commons 0 |
| `assets/audio/real/cc0/light_switch/light_switch_2.ogg` | [391699](https://freesound.org/people/JPolito/sounds/391699/) jp_lightswitch02.wav | JPolito | Creative Commons 0 |
| `assets/audio/real/cc0/light_switch/light_switch_3.ogg` | [868099](https://freesound.org/people/SiriusS19YT/sounds/868099/) Room Light Switch Click | SiriusS19YT | Creative Commons 0 |
| `assets/audio/real/cc0/radio_knob/radio_knob_1.ogg` | [477612](https://freesound.org/people/Joao_Janz/sounds/477612/) Digital Radio Rack Unit Knob Turn Snap 1_1 | Joao_Janz | Creative Commons 0 |
| `assets/audio/real/cc0/radio_knob/radio_knob_2.ogg` | [477611](https://freesound.org/people/Joao_Janz/sounds/477611/) Digital Radio Rack Unit Knob Turn Snap 1_2 | Joao_Janz | Creative Commons 0 |
| `assets/audio/real/cc0/microwave_door/microwave_door_1.ogg` | [56257](https://freesound.org/people/Q.K./sounds/56257/) Microwave_Close.wav | Q.K. | Creative Commons 0 |
| `assets/audio/real/cc0/microwave_door/microwave_door_2.ogg` | [264151](https://freesound.org/people/Reitanna/sounds/264151/) microwave door open1.wav | Reitanna | Creative Commons 0 |
| `assets/audio/real/cc0/tube_starter/tube_starter_1.ogg` | [482873](https://freesound.org/people/CantikFrantik/sounds/482873/) Ticking Fluoro.wav | CantikFrantik | Creative Commons 0 |
| `assets/audio/real/cc0/tube_starter/tube_starter_2.ogg` | [484157](https://freesound.org/people/TemperMode/sounds/484157/) fluorescent light flickering 1.wav | TemperMode | Creative Commons 0 |
| `assets/audio/real/cc0/drawer_open/drawer_open_1.ogg` | [486081](https://freesound.org/people/Nox_Sound/sounds/486081/) Foley_Furniture_Drawer_Wood_Open.wav | Nox_Sound | Creative Commons 0 |
| `assets/audio/real/cc0/drawer_open/drawer_open_2.ogg` | [189665](https://freesound.org/people/sangtao/sounds/189665/) Open Drawer | sangtao | Creative Commons 0 |
| `assets/audio/real/cc0/drawer_open/drawer_open_3.ogg` | [412549](https://freesound.org/people/hmilleo/sounds/412549/) old drawer.wav | hmilleo | Creative Commons 0 |
| `assets/audio/real/cc0/drawer_close/drawer_close_1.ogg` | [486082](https://freesound.org/people/Nox_Sound/sounds/486082/) Foley_Furniture_Drawer_Wood_Close.wav | Nox_Sound | Creative Commons 0 |
| `assets/audio/real/cc0/drawer_close/drawer_close_2.ogg` | [79387](https://freesound.org/people/j1987/sounds/79387/) drawer_close.wav | j1987 | Creative Commons 0 |
| `assets/audio/real/cc0/drawer_close/drawer_close_3.ogg` | [245925](https://freesound.org/people/sophiehall3535/sounds/245925/) wooden slide : drawer shutting2.wav | sophiehall3535 | Creative Commons 0 |
| `assets/audio/real/cc0/footstep_tile/footstep_tile_1.ogg` | [390762](https://freesound.org/people/d00121058/sounds/390762/) FX_007_footstep_tile_l.wav | d00121058 | Creative Commons 0 |
| `assets/audio/real/cc0/footstep_tile/footstep_tile_2.ogg` | [390761](https://freesound.org/people/d00121058/sounds/390761/) FX_008_footstep_tile_r.wav | d00121058 | Creative Commons 0 |
| `assets/audio/real/cc0/footstep_tile/footstep_tile_3.ogg` | [483935](https://freesound.org/people/Joao_Janz/sounds/483935/) Ceramic Floor Rubber Shoe Footstep 1_2 | Joao_Janz | Creative Commons 0 |
| `assets/audio/real/cc0/footstep_tile/footstep_tile_4.ogg` | [483936](https://freesound.org/people/Joao_Janz/sounds/483936/) Ceramic Floor Rubber Shoe Footstep 1_1 | Joao_Janz | Creative Commons 0 |
| `assets/audio/real/cc0/footstep_tile/footstep_tile_5.ogg` | [32635](https://freesound.org/people/carrigsound/sounds/32635/) Step 1.wav | carrigsound | Creative Commons 0 |
| `assets/audio/real/cc0/footstep_wet/footstep_wet_1.ogg` | [672200](https://freesound.org/people/RomanKolachnik/sounds/672200/) Footsteps_03.wav | RomanKolachnik | Creative Commons 0 |
| `assets/audio/real/cc0/footstep_wet/footstep_wet_2.ogg` | [672202](https://freesound.org/people/RomanKolachnik/sounds/672202/) Footsteps_01.wav | RomanKolachnik | Creative Commons 0 |
| `assets/audio/real/cc0/footstep_wet/footstep_wet_3.ogg` | [672204](https://freesound.org/people/RomanKolachnik/sounds/672204/) Footsteps_06.wav | RomanKolachnik | Creative Commons 0 |
| `assets/audio/real/cc0/footstep_wet/footstep_wet_4.ogg` | [672205](https://freesound.org/people/RomanKolachnik/sounds/672205/) Footsteps_05.wav | RomanKolachnik | Creative Commons 0 |
| `assets/audio/real/cc0/footstep_wet/footstep_wet_5.ogg` | [854621](https://freesound.org/people/renandosanjos/sounds/854621/) Fs_Wet_Soil_03 | renandosanjos | Creative Commons 0 |
| `assets/audio/real/cc0/landline_ring/landline_ring_1.ogg` | [332073](https://freesound.org/people/meisterleise/sounds/332073/) Telephone Ring (old German W48) | meisterleise | Creative Commons 0 |
| `assets/audio/real/cc0/low_battery/low_battery_1.ogg` | [582986](https://freesound.org/people/oysterqueen/sounds/582986/) Low-battery.mp3 | oysterqueen | Creative Commons 0 |
| `assets/audio/real/cc0/low_battery/low_battery_2.ogg` | [641416](https://freesound.org/people/magnuswaker/sounds/641416/) Soft Warning Buzzer | magnuswaker | Creative Commons 0 |
| `assets/audio/real/cc0/remote_button/remote_button_1.ogg` | [841491](https://freesound.org/people/hanasmusic/sounds/841491/) Remotecontrol_Button_1_Click | hanasmusic | Creative Commons 0 |
| `assets/audio/real/cc0/remote_button/remote_button_2.ogg` | [615059](https://freesound.org/people/afectos.de.sonido/sounds/615059/) MECHClik_Plastic Button on off remote_SonicAgency.wav | afectos.de.sonido | Creative Commons 0 |
| `assets/audio/real/cc0/pickup_paper/pickup_paper_1.ogg` | [551311](https://freesound.org/people/Firecat_the_potato_YT/sounds/551311/) Picking_Paper_Off_Ground3.wav | Firecat_the_potato_YT | Creative Commons 0 |
| `assets/audio/real/cc0/pickup_paper/pickup_paper_2.ogg` | [377086](https://freesound.org/people/cribbler/sounds/377086/) Picking up Paper.wav | cribbler | Creative Commons 0 |
| `assets/audio/real/cc0/pickup_paper/pickup_paper_3.ogg` | [509878](https://freesound.org/people/slamaxu/sounds/509878/) pickup_paper.wav | slamaxu | Creative Commons 0 |
| `assets/audio/real/cc0/pickup_keys/pickup_keys_1.ogg` | [440438](https://freesound.org/people/cribbler/sounds/440438/) Keys_pickup_6.wav | cribbler | Creative Commons 0 |
| `assets/audio/real/cc0/pickup_keys/pickup_keys_2.ogg` | [788310](https://freesound.org/people/RealSquink/sounds/788310/) Key Pickup | RealSquink | Creative Commons 0 |
| `assets/audio/real/cc0/pickup_keys/pickup_keys_3.ogg` | [248037](https://freesound.org/people/sophiehall3535/sounds/248037/) Pick Up Keys 1.wav | sophiehall3535 | Creative Commons 0 |
| `assets/audio/real/cc0/pickup_tool/pickup_tool_1.ogg` | [488037](https://freesound.org/people/BenDrain/sounds/488037/) Tools_Clank_03.wav | BenDrain | Creative Commons 0 |
| `assets/audio/real/cc0/pickup_tool/pickup_tool_2.ogg` | [835169](https://freesound.org/people/Mihacappy/sounds/835169/) pipewrenchdrop.wav | Mihacappy | Creative Commons 0 |
| `assets/audio/real/cc0/pickup_tool/pickup_tool_3.ogg` | [399011](https://freesound.org/people/Anthousai/sounds/399011/) wrench 02.wav | Anthousai | Creative Commons 0 |
| `assets/audio/real/cc0/flashlight_click/flashlight_click_1.ogg` | [410359](https://freesound.org/people/BenjaminNelan/sounds/410359/) Torch Click 1 | BenjaminNelan | Creative Commons 0 |
| `assets/audio/real/cc0/flashlight_click/flashlight_click_2.ogg` | [830459](https://freesound.org/people/shaunhillyard/sounds/830459/) Flashlight Click On | shaunhillyard | Creative Commons 0 |
| `assets/audio/real/cc0/flashlight_click/flashlight_click_3.ogg` | [770346](https://freesound.org/people/quetum/sounds/770346/) flashlightClick | quetum | Creative Commons 0 |
| `assets/audio/real/cc0/search_rummage/search_rummage_1.ogg` | [487846](https://freesound.org/people/BenDrain/sounds/487846/) Cardboard_Rummaging_02.wav | BenDrain | Creative Commons 0 |
| `assets/audio/real/cc0/search_rummage/search_rummage_2.ogg` | [416286](https://freesound.org/people/Fugeni/sounds/416286/) Rummaging through Pockets.wav | Fugeni | Creative Commons 0 |
| `assets/audio/real/cc0/search_rummage/search_rummage_3.ogg` | [495088](https://freesound.org/people/CallFlan/sounds/495088/) Screw_In_Bag-01.wav | CallFlan | Creative Commons 0 |

## Argon Playtest Asset Prep Batch (16 Nov 2026) — All CC0 1.0

| Local Folder / File | Upstream Source | Author / Origin | License | Notes |
|---|---|---|---|---|
| `assets/food/` (`bowl_salan.glb`, `roti_stack.glb`, `plate_dinner_set.glb`, `roti_*.jpg`, `salan_*.jpg`) | [Poly Haven wooden_bowl_01](https://polyhaven.com/a/wooden_bowl_01), [carved_wooden_plate](https://polyhaven.com/a/carved_wooden_plate), [ambientCG 3DBread011](https://ambientcg.com/view?id=3DBread011), [Ground087](https://ambientcg.com/view?id=Ground087) | Poly Haven / Lennart Demes / Argon derivative | CC0 1.0 | Decimated 1.2K tris bowl + 1K PBR curry & roasted tawa roti textures |
| `assets/props/boards/` (`plank_single.glb`, `boarded_door_barricade.glb`, `boarded_window_barricade.glb`, `Planks037A`) | [ambientCG Planks037A](https://ambientcg.com/view?id=Planks037A), [Metal063](https://ambientcg.com/view?id=Metal063) | Lennart Demes (ambientCG) / Argon assembly | CC0 1.0 | 3D beveled nailed planks (`Plank_Top`/`Plank_Mid`/`Plank_Bot`) replacing flat brown door cubes |
| `assets/props/padlocks_keys/` (`hammer.glb`, `padlock.glb`, `key_brass.glb`, `key_iron.glb`, `key_car.glb`, `key_house.glb`, `chain_segment.glb`, `chain_door_wrap.glb`) | [Poly Haven cross_pein_hammer](https://polyhaven.com/a/cross_pein_hammer), [brass_pot_01](https://polyhaven.com/a/brass_pot_01), [ambientCG Metal063](https://ambientcg.com/view?id=Metal063), [Metal049A](https://ambientcg.com/view?id=Metal049A) | Poly Haven / ambientCG / Argon assembly | CC0 1.0 | `padlock.glb` has separate `Shackle`; 4 distinct key silhouettes (92–360 tris) |
| `assets/props/diary/` (`diary_open.glb`, `diary_closed.glb`, `leather_diary_open.glb`, `loose_note_a4.glb`, `loose_note_yellow.glb`, `Leather030`, `Paper003`) | [Poly Haven binder_notebook](https://polyhaven.com/a/binder_notebook), [office_notepads](https://polyhaven.com/a/office_notepads), [ambientCG Leather030](https://ambientcg.com/view?id=Leather030), [Paper003](https://ambientcg.com/view?id=Paper003) | Poly Haven / ambientCG / Argon derivative | CC0 1.0 | Open/closed notebooks + flat 120-tri loose note sheets (`minY=0`) |
| `assets/ground/grass/`, `wet_concrete_garage/`, `mud/`, `asphalt/`, `petrol_station_concrete/` | [Grass001](https://ambientcg.com/view?id=Grass001), [Concrete034](https://ambientcg.com/view?id=Concrete034), [Ground054](https://ambientcg.com/view?id=Ground054), [Asphalt031](https://ambientcg.com/view?id=Asphalt031), [Concrete031](https://ambientcg.com/view?id=Concrete031) | Lennart Demes (ambientCG) | CC0 1.0 | Clean 1K-JPG PBR sets (`Color`, `NormalGL`, `Roughness`, `AmbientOcclusion`) |
| `assets/props/fridge_oven/` (`fridge_two_door.glb`, `oven_microwave.glb`) | [ambientCG Metal049A](https://ambientcg.com/view?id=Metal049A) | ambientCG / Argon assembly | CC0 1.0 | Separate hinged `DoorTop` & `DoorBottom` / microwave `Door` w/ matte interior & glass window |
| `assets/characters/player_body/` (`player_body_cc0.glb`) & `assets/animations/argon_cc0/` (`universal_animations_cc0.glb`) | [Quaternius Universal Animation Library (glTF)](https://github.com/J-Ponzo/gltf-universal-animation-library) | Quaternius / J-Ponzo | CC0 1.0 | 53-joint Godot `Rig` + 46 animations (`Idle_Loop`, `Walk_Loop`, `Sprint_Loop`, `Crouch_*`, `PickUp_Table`, `Death01`, etc.) |
| `assets/props/roadside/` additions (`covered_car.glb`, `broken_truck.glb`, `roadside_shack.glb`) | [Poly Haven covered_car](https://polyhaven.com/a/covered_car), [ambientCG Metal063](https://ambientcg.com/view?id=Metal063), [Planks037A](https://ambientcg.com/view?id=Planks037A), [CorrugatedSteel007A](https://ambientcg.com/view?id=CorrugatedSteel007A) | Poly Haven / ambientCG / Argon assembly | CC0 1.0 | Adds covered derelict sedan, broken-down pickup truck, and corrugated tin roadside dhaba shack |

## Real CC0 Footsteps (48 takes) & Six Small SFX (2026-11-16)

| Freesound ID | Name | Author | License | URL |
|---|---|---|---|---|
| `44618` | toolbox.aif | uiop | CC0 1.0 | https://freesound.org/people/uiop/sounds/44618/ |
| `249911` | footsteps in a water puddle | launemax | CC0 1.0 | https://freesound.org/people/launemax/sounds/249911/ |
| `377317` | steps_dry_grass2.wav | Mystikuum | CC0 1.0 | https://freesound.org/people/Mystikuum/sounds/377317/ |
| `445779` | Padlock .WAV | DDT197 | CC0 1.0 | https://freesound.org/people/DDT197/sounds/445779/ |
| `459964` | Footsteps on concrete | florianreichelt | CC0 1.0 | https://freesound.org/people/florianreichelt/sounds/459964/ |
| `509534` | FootstepsCarpet.wav | MindlessTrails | CC0 1.0 | https://freesound.org/people/MindlessTrails/sounds/509534/ |
| `516941` | walking with crutches on tile.wav | mariethompson | CC0 1.0 | https://freesound.org/people/mariethompson/sounds/516941/ |
| `521587` | Hiking Boot Footsteps on Grass | Fission9 | CC0 1.0 | https://freesound.org/people/Fission9/sounds/521587/ |
| `531566` | puddle footsteps.wav | patchytherat | CC0 1.0 | https://freesound.org/people/patchytherat/sounds/531566/ |
| `533044` | Footsteps_Boots_Wood_Mono.wav | Nox_Sound | CC0 1.0 | https://freesound.org/people/Nox_Sound/sounds/533044/ |
| `558969` | Fluorescent Lightbulb Break.wav | sandb1ns | CC0 1.0 | https://freesound.org/people/sandb1ns/sounds/558969/ |
| `575897` | 2. Wood staircase, old, creaking, footsteps.WAV | VMan533 | CC0 1.0 | https://freesound.org/people/VMan533/sounds/575897/ |
| `593948` | Cushion Impacts.wav | mincedbeats | CC0 1.0 | https://freesound.org/people/mincedbeats/sounds/593948/ |
| `625601` | Metal Box Impacts 6 - Singles - Loose Lid - Lots of Vibration.wav | alexanderdanner | CC0 1.0 | https://freesound.org/people/alexanderdanner/sounds/625601/ |
| `632480` | Turning the key in a steel padlock | ani_music | CC0 1.0 | https://freesound.org/people/ani_music/sounds/632480/ |
| `642877` | closet locked.ogg | Kneeling | CC0 1.0 | https://freesound.org/people/Kneeling/sounds/642877/ |
| `806850` | Wooden Drawer 12 | inner_most_garden | CC0 1.0 | https://freesound.org/people/inner_most_garden/sounds/806850/ |
| `834027` | Footsteps On Tile | IENBA | CC0 1.0 | https://freesound.org/people/IENBA/sounds/834027/ |
| `872227` | Soft Impact - Pillow Hit | KoimeMatsuchiya | CC0 1.0 | https://freesound.org/people/KoimeMatsuchiya/sounds/872227/ |

## Argon Playtest Art Jobs Batch (16 Nov 2026 — Part 2) — All CC0 1.0

| Local Folder / File | Upstream Source | Author / Origin | License | Notes |
|---|---|---|---|---|
| `assets/characters/aarav/Character_12_aarav_sleep.png` | `Character_12_aarav_baked.png` + [ambientCG Fabric081C](https://ambientcg.com/view?id=Fabric081C) | Project character base / Lennart Demes / Argon | CC0 1.0 | 512x512 RGBA cotton shalwar-kameez + bare feet variant matching `Character_12.fbx` UVs |
| `assets/characters/uncle/uncle_sleep.png` | `Uncle_Nadeem_baked.png` + [ambientCG Fabric081C](https://ambientcg.com/view?id=Fabric081C) | Project character base / Lennart Demes / Argon | CC0 1.0 | 512x512 RGBA cream kurta + charcoal shalwar + bare feet variant on `guest_idle.glb` UVs |
| `assets/characters/Uncle_Nadeem_monster_v2.png` | `Uncle_Nadeem.png` (project base) | Project character base / Argon | CC0 1.0 | 1024x1024 RGBA corpse-grey scare face (hollow black eyes, pinpoint glint, wide torn grin) |
| `assets/props/bedding/blanket_draped.glb` | [ambientCG Fabric081C](https://ambientcg.com/view?id=Fabric081C) | Lennart Demes / Argon | CC0 1.0 | 1,088 tris, 1.92 x 0.237 x 1.04 m single-bed folded Pakistani razai, underside pivot |
| `assets/textures/house/sofa_fabric/` (`Color.jpg`, `NormalGL.jpg`, `Roughness.jpg`) | [ambientCG Fabric081C](https://ambientcg.com/view?id=Fabric081C) | Lennart Demes (ambientCG) / Argon warm beige tune | CC0 1.0 | 1024x1024 tileable woven beige cotton/linen PBR for `Fabric_15` |
| `assets/textures/house/curtain_closed.png` | [ambientCG Fabric081C](https://ambientcg.com/view?id=Fabric081C) | Lennart Demes / Argon | CC0 1.0 | 1024x1024 pleated dusk-taupe cotton curtain for upstairs bedroom window backing |
| `assets/textures/house/roof/` (`Color.jpg`, `NormalGL.jpg`, `Roughness.jpg`, `clay_*.jpg`) | [ambientCG RoofingTiles002](https://ambientcg.com/view?id=RoofingTiles002), [RoofingTiles012A](https://ambientcg.com/view?id=RoofingTiles012A) | Lennart Demes (ambientCG) | CC0 1.0 | 1024x1024 tileable dark slate shingles + clay roof tiles replacing 256x254 `RooftilesSlate.jpg` |
| `assets/props/laundry/` (`bath_curtain_bunched.glb`, `washroom_clothes_pile.glb`) | [ambientCG Fabric081C](https://ambientcg.com/view?id=Fabric081C), [Fabric066](https://ambientcg.com/view?id=Fabric066) | Lennart Demes / Argon | CC0 1.0 | 1,496 tris bunched curtain + 240 tris folded damp clothes/towel mound (`minY=0`) |
| `assets/props/rail/stair_rail_section.glb` | [ambientCG Wood051](https://ambientcg.com/view?id=Wood051) | Lennart Demes / Argon | CC0 1.0 | 144 tris, 1.00 x 1.05 x 0.15 m dark stained walnut modular stair rail (`minY=0`) |

## Part 3 World Soundscape Additions (2026-11-16)

| File | Author | Source | Licence | Notes |
|---|---|---|---|---|
| `assets/audio/storm/wind_door_whistle_loop.ogg` | RavenWolfProds | [Drafty door cracks - whistling wind](https://freesound.org/people/RavenWolfProds/sounds/503677/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/storm/shutter_rattle_01.ogg` | caroblue | [Wood rattling.m4a](https://freesound.org/people/caroblue/sounds/648771/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/storm/shutter_rattle_02.ogg` | caroblue | [Wood rattling.m4a](https://freesound.org/people/caroblue/sounds/648771/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/storm/shutter_rattle_03.ogg` | caroblue | [Wood rattling.m4a](https://freesound.org/people/caroblue/sounds/648771/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/storm/branch_knock_01.ogg` | DrFahrts | [soft knocks on door](https://freesound.org/people/DrFahrts/sounds/635282/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/storm/branch_knock_02.ogg` | DrFahrts | [soft knocks on door](https://freesound.org/people/DrFahrts/sounds/635282/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/storm/branch_knock_03.ogg` | DrFahrts | [soft knocks on door](https://freesound.org/people/DrFahrts/sounds/635282/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/house/tone_kitchen.ogg` | moviebuffgavin | [Laundry Room Ambience](https://freesound.org/people/moviebuffgavin/sounds/411914/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/house/tone_bathroom.ogg` | moviebuffgavin | [Laundry Room Ambience](https://freesound.org/people/moviebuffgavin/sounds/411914/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/house/tone_cellar.ogg` | moviebuffgavin | [Laundry Room Ambience](https://freesound.org/people/moviebuffgavin/sounds/411914/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/house/pipe_groan_01.ogg` | Nox_Sound | [Ambiance_Water_Pipe_Short_Loop_Stereo.wav](https://freesound.org/people/Nox_Sound/sounds/648946/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/house/pipe_groan_02.ogg` | Nox_Sound | [Ambiance_Water_Pipe_Short_Loop_Stereo.wav](https://freesound.org/people/Nox_Sound/sounds/648946/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/house/pipe_groan_03.ogg` | Nox_Sound | [Ambiance_Water_Pipe_Short_Loop_Stereo.wav](https://freesound.org/people/Nox_Sound/sounds/648946/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/house/wood_settle_01.ogg` | Department64 | [tree_creak_06.wav](https://freesound.org/people/Department64/sounds/95264/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/house/wood_settle_02.ogg` | Department64 | [tree_creak_06.wav](https://freesound.org/people/Department64/sounds/95264/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/house/wood_settle_03.ogg` | Department64 | [tree_creak_06.wav](https://freesound.org/people/Department64/sounds/95264/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/cellar/cellar_damp_loop.ogg` | Nox_Sound | [Ambiance_Atmosphere_Cave_Loop_Stereo.ogg](https://freesound.org/people/Nox_Sound/sounds/553080/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/cellar/cellar_resonance_loop.ogg` | Nox_Sound | [Ambiance_Atmosphere_Cave_Loop_Stereo.ogg](https://freesound.org/people/Nox_Sound/sounds/553080/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/cellar/cellar_drip_01.ogg` | mentos987 | [cave dripping water](https://freesound.org/people/mentos987/sounds/818888/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/cellar/cellar_drip_02.ogg` | mentos987 | [cave dripping water](https://freesound.org/people/mentos987/sounds/818888/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/cellar/cellar_drip_03.ogg` | mentos987 | [cave dripping water](https://freesound.org/people/mentos987/sounds/818888/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/cellar/cellar_drip_04.ogg` | mentos987 | [cave dripping water](https://freesound.org/people/mentos987/sounds/818888/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/captive/captive_creak_bed_loop.ogg` | Department64 | [tree_creak_06.wav](https://freesound.org/people/Department64/sounds/95264/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/captive/crow_distant_01.ogg` | qubodup | [Crow Call](https://freesound.org/people/qubodup/sounds/813114/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/captive/crow_distant_02.ogg` | ugloshlayf | [Crows in a park.WAV](https://freesound.org/people/ugloshlayf/sounds/567169/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/captive/crow_distant_03.ogg` | ugloshlayf | [Crows in a park.WAV](https://freesound.org/people/ugloshlayf/sounds/567169/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/captive/gate_chain_rattle_01.ogg` | metrostock99 | [CHAIN & LOCK ON FENCE SOUND.wav](https://freesound.org/people/metrostock99/sounds/345070/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/captive/gate_chain_rattle_02.ogg` | metrostock99 | [CHAIN & LOCK ON FENCE SOUND.wav](https://freesound.org/people/metrostock99/sounds/345070/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/captive/gate_chain_rattle_03.ogg` | Pr3tzelz | [chains shaking.mp3](https://freesound.org/people/Pr3tzelz/sounds/508386/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/forest/forest_twigs_01.ogg` | kyles | [branch breaking forest twig snap crunch.wav](https://freesound.org/people/kyles/sounds/452570/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/forest/forest_twigs_02.ogg` | Department64 | [tree_creak_06.wav](https://freesound.org/people/Department64/sounds/95264/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/forest/forest_twigs_03.ogg` | Department64 | [tree_creak_06.wav](https://freesound.org/people/Department64/sounds/95264/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/forest/owl_distant_01.ogg` | Vrymaa | [Bird - Tawny owl, female](https://freesound.org/people/Vrymaa/sounds/735744/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/forest/owl_distant_02.ogg` | thegoosington | [HOOT.wav](https://freesound.org/people/thegoosington/sounds/454842/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/station/station_canopy_hum_loop.ogg` | chungus43A | [60Hz electrical mains hum](https://freesound.org/people/chungus43A/sounds/733737/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/station/station_tube_buzz_loop.ogg` | harrisonlace | [ELECBuzz_Neon Fluorescent Light Hum with Pops and Crackles](https://freesound.org/people/harrisonlace/sounds/871465/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/station/station_pump_hum_loop.ogg` | kentspublicdomain | [Electric machine engine large air-conditioner hum noise](https://freesound.org/people/kentspublicdomain/sounds/324665/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/station/station_traffic_pass_01.ogg` | TRP | [car pass gravel road far blyth 21 6 12.flac](https://freesound.org/people/TRP/sounds/577505/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/station/station_traffic_pass_02.ogg` | TRP | [car pass gravel road far blyth 21 6 12.flac](https://freesound.org/people/TRP/sounds/577505/) | CC0 1.0 | Part 3 world soundscape |
| `assets/audio/ambience/station/station_door_bell.ogg` | Qvantor | [Shop Door Chime](https://freesound.org/people/Qvantor/sounds/879804/) | CC0 1.0 | Part 3 world soundscape |

## Part 4 Footsteps & Body Foley (2026-11-16)

| File | Author | Source | Licence | Notes |
|---|---|---|---|---|
| `assets/audio/footsteps/wood_upstairs/step_01.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/step_02.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/step_03.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/step_04.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/step_05.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/step_06.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/crouch_01.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/run_01.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/crouch_02.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/run_02.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/crouch_03.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wood_upstairs/run_03.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/step_01.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/step_02.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/step_03.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/step_04.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/step_05.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/step_06.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/crouch_01.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/run_01.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/crouch_02.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/run_02.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/crouch_03.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/cellar_stone/run_03.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/step_01.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/step_02.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/step_03.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/step_04.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/step_05.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/step_06.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/crouch_01.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/run_01.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/crouch_02.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/run_02.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/crouch_03.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/gravel/run_03.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/step_01.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/step_02.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/step_03.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/step_04.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/step_05.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/step_06.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/crouch_01.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/run_01.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/crouch_02.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/run_02.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/crouch_03.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/mud/run_03.ogg` | saha213131 | [mudsteps](https://freesound.org/people/saha213131/sounds/730197/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/step_01.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/step_02.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/step_03.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/step_04.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/step_05.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/step_06.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/crouch_01.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/run_01.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/crouch_02.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/run_02.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/crouch_03.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/wet_tile/run_03.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Tile_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/555868/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/landing/land_01.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Rock_Jump_Sequence_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/558477/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/landing/land_02.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Rock_Jump_Sequence_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/558477/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/landing/land_03.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Rock_Jump_Sequence_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/558477/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/landing/land_04.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Rock_Jump_Sequence_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/558477/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/stairs/stair_01.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/stairs/stair_02.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/stairs/stair_03.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/stairs/stair_04.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/stairs/stair_05.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/stairs/stair_06.ogg` | videofueralle | [old wooden staircase walking.wav](https://freesound.org/people/videofueralle/sounds/455398/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/wood/step_01.ogg` | tlcolbe | [Male dress shoes_heavy walk_grows distant.wav](https://freesound.org/people/tlcolbe/sounds/406675/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/wood/step_02.ogg` | tlcolbe | [Male dress shoes_heavy walk_grows distant.wav](https://freesound.org/people/tlcolbe/sounds/406675/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/wood/step_03.ogg` | tlcolbe | [Male dress shoes_heavy walk_grows distant.wav](https://freesound.org/people/tlcolbe/sounds/406675/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/wood/step_04.ogg` | tlcolbe | [Male dress shoes_heavy walk_grows distant.wav](https://freesound.org/people/tlcolbe/sounds/406675/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/wood/step_05.ogg` | tlcolbe | [Male dress shoes_heavy walk_grows distant.wav](https://freesound.org/people/tlcolbe/sounds/406675/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/wood/step_06.ogg` | tlcolbe | [Male dress shoes_heavy walk_grows distant.wav](https://freesound.org/people/tlcolbe/sounds/406675/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/tile/step_01.ogg` | monte32 | [WoodType_1_Footstep_MensDressShoe_.wav](https://freesound.org/people/monte32/sounds/405115/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/tile/step_02.ogg` | monte32 | [WoodType_1_Footstep_MensDressShoe_.wav](https://freesound.org/people/monte32/sounds/405115/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/tile/step_03.ogg` | monte32 | [WoodType_1_Footstep_MensDressShoe_.wav](https://freesound.org/people/monte32/sounds/405115/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/tile/step_04.ogg` | monte32 | [WoodType_1_Footstep_MensDressShoe_.wav](https://freesound.org/people/monte32/sounds/405115/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/tile/step_05.ogg` | monte32 | [WoodType_1_Footstep_MensDressShoe_.wav](https://freesound.org/people/monte32/sounds/405115/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/tile/step_06.ogg` | monte32 | [WoodType_1_Footstep_MensDressShoe_.wav](https://freesound.org/people/monte32/sounds/405115/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/stone/step_01.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/stone/step_02.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/stone/step_03.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/stone/step_04.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/stone/step_05.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/stone/step_06.ogg` | HenKonen | [Footsteps stone floor](https://freesound.org/people/HenKonen/sounds/757207/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/gravel/step_01.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/gravel/step_02.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/gravel/step_03.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/gravel/step_04.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/gravel/step_05.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/footsteps/chacha/gravel/step_06.ogg` | C-V | [walking_in_gravel.wav](https://freesound.org/people/C-V/sounds/509253/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_scared_01.ogg` | Nox_Sound | [Male_Breath_Scared_Frozen_Loop_Stereo.wav](https://freesound.org/people/Nox_Sound/sounds/554906/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_scared_02.ogg` | Nox_Sound | [Male_Breath_Scared_Frozen_Loop_Stereo.wav](https://freesound.org/people/Nox_Sound/sounds/554906/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_scared_03.ogg` | Nox_Sound | [Male_Breath_Scared_Frozen_Loop_Stereo.wav](https://freesound.org/people/Nox_Sound/sounds/554906/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_exhausted_01.ogg` | jcdeegs123 | [Heavy Breathing](https://freesound.org/people/jcdeegs123/sounds/757113/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_exhausted_02.ogg` | jcdeegs123 | [Heavy Breathing](https://freesound.org/people/jcdeegs123/sounds/757113/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_exhausted_03.ogg` | jcdeegs123 | [Heavy Breathing](https://freesound.org/people/jcdeegs123/sounds/757113/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_calm_01.ogg` | casiba842 | [Scared Male Heavy Breathing](https://freesound.org/people/casiba842/sounds/554307/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_calm_02.ogg` | casiba842 | [Scared Male Heavy Breathing](https://freesound.org/people/casiba842/sounds/554307/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_calm_03.ogg` | casiba842 | [Scared Male Heavy Breathing](https://freesound.org/people/casiba842/sounds/554307/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_hold.ogg` | Nox_Sound | [Male_Breath_Scared_Frozen_Loop_Stereo.wav](https://freesound.org/people/Nox_Sound/sounds/554906/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/breath_release.ogg` | jcdeegs123 | [Heavy Breathing](https://freesound.org/people/jcdeegs123/sounds/757113/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/cloth_crouch_01.ogg` | brandondelehoy | [Jacket/Cloth Rustle 3](https://freesound.org/people/brandondelehoy/sounds/494789/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/cloth_crouch_02.ogg` | Mediasaur | [Fabric_Foley_1](https://freesound.org/people/Mediasaur/sounds/789038/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/hand_on_door_01.ogg` | DrFahrts | [soft knocks on door](https://freesound.org/people/DrFahrts/sounds/635282/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/hand_on_door_02.ogg` | DrFahrts | [soft knocks on door](https://freesound.org/people/DrFahrts/sounds/635282/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/stumble_01.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Rock_Jump_Sequence_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/558477/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/body/stumble_02.ogg` | Nox_Sound | [Footsteps_Mountain_Boots_Rock_Jump_Sequence_Mono.wav](https://freesound.org/people/Nox_Sound/sounds/558477/) | CC0 1.0 | Part 4 footsteps & body |
| `assets/audio/real/scares/scare_a_01.ogg` | Freesound #671375 (FX Cinematic Impact.wav) by Johnnie_Holiday [CC0] + Freesound #735799 (goofy instrument string screech 1) by leochavolla [CC0] + Freesound #735800 (goofy instrument string screech 2) by leochavolla [CC0] (layered w/ sub-drop) |
| `assets/audio/real/scares/scare_a_01_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/scare_a_01.ogg |
| `assets/audio/real/scares/scare_a_02.ogg` | Freesound #671375 (FX Cinematic Impact.wav) by Johnnie_Holiday [CC0] + Freesound #735799 (goofy instrument string screech 1) by leochavolla [CC0] + Freesound #735800 (goofy instrument string screech 2) by leochavolla [CC0] (layered w/ sub-drop) |
| `assets/audio/real/scares/scare_a_02_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/scare_a_02.ogg |
| `assets/audio/real/scares/scare_a_03.ogg` | Freesound #671375 (FX Cinematic Impact.wav) by Johnnie_Holiday [CC0] + Freesound #735799 (goofy instrument string screech 1) by leochavolla [CC0] + Freesound #735800 (goofy instrument string screech 2) by leochavolla [CC0] (layered w/ sub-drop) |
| `assets/audio/real/scares/scare_a_03_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/scare_a_03.ogg |
| `assets/audio/real/scares/scare_b_01.ogg` | Freesound #671375 (FX Cinematic Impact.wav) by Johnnie_Holiday [CC0] + Freesound #869757 (Dark Suspense Accent) by mikiko850 [CC0] + Freesound #320345 (Dino Hiss Dragon Roar) by 999999990 [CC0] + Freesound #555425 (Zombie Pain 6.wav) by tonsil5 [CC0] (heavy slam + sub-drop) |
| `assets/audio/real/scares/scare_b_01_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/scare_b_01.ogg |
| `assets/audio/real/scares/scare_b_02.ogg` | Freesound #671375 (FX Cinematic Impact.wav) by Johnnie_Holiday [CC0] + Freesound #869757 (Dark Suspense Accent) by mikiko850 [CC0] + Freesound #320345 (Dino Hiss Dragon Roar) by 999999990 [CC0] + Freesound #555425 (Zombie Pain 6.wav) by tonsil5 [CC0] (heavy slam + sub-drop) |
| `assets/audio/real/scares/scare_b_02_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/scare_b_02.ogg |
| `assets/audio/real/scares/scare_b_03.ogg` | Freesound #671375 (FX Cinematic Impact.wav) by Johnnie_Holiday [CC0] + Freesound #869757 (Dark Suspense Accent) by mikiko850 [CC0] + Freesound #320345 (Dino Hiss Dragon Roar) by 999999990 [CC0] + Freesound #555425 (Zombie Pain 6.wav) by tonsil5 [CC0] (heavy slam + sub-drop) |
| `assets/audio/real/scares/scare_b_03_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/scare_b_03.ogg |
| `assets/audio/real/scares/scare_c_01.ogg` | Freesound #735800 (goofy instrument string screech 2) by leochavolla [CC0] (layered w/ CC0 glass_break + metal_impact + sub) |
| `assets/audio/real/scares/scare_c_01_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/scare_c_01.ogg |
| `assets/audio/real/scares/scare_c_02.ogg` | Freesound #735800 (goofy instrument string screech 2) by leochavolla [CC0] (layered w/ CC0 glass_break + metal_impact + sub) |
| `assets/audio/real/scares/scare_c_02_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/scare_c_02.ogg |
| `assets/audio/real/scares/scare_c_03.ogg` | Freesound #735800 (goofy instrument string screech 2) by leochavolla [CC0] (layered w/ CC0 glass_break + metal_impact + sub) |
| `assets/audio/real/scares/scare_c_03_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/scare_c_03.ogg |
| `assets/audio/real/scares/cellar_blow_01.ogg` | Cellar breaker/pipe blow built from CC0 #871465 + #648946 + fear_metal_impact + sub |
| `assets/audio/real/scares/cellar_blow_01_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/cellar_blow_01.ogg |
| `assets/audio/real/scares/cellar_blow_02.ogg` | Cellar breaker/pipe blow built from CC0 #871465 + #648946 + fear_metal_impact + sub |
| `assets/audio/real/scares/cellar_blow_02_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/cellar_blow_02.ogg |
| `assets/audio/real/scares/cellar_blow_03.ogg` | Cellar breaker/pipe blow built from CC0 #871465 + #648946 + fear_metal_impact + sub |
| `assets/audio/real/scares/cellar_blow_03_soft.ogg` | Gentle-scares soft variant of assets/audio/real/scares/cellar_blow_03.ogg |
| `assets/audio/real/monster/monster_idle_breath_01.ogg` | Freesound #555425 (Zombie Pain 6.wav) by tonsil5 [CC0] (formant-shifted idle rasp) |
| `assets/audio/real/monster/monster_idle_breath_02.ogg` | Freesound #554906 (Male_Breath_Scared_Frozen_Loop_Stereo.wav) by Nox_Sound [CC0] (pitched cold idle rasp) |
| `assets/audio/real/monster/monster_click_breath_01.ogg` | Freesound #800277 (Insect Animal Growl Chitter) by SecureSubset [CC0] (wet throat click + cold breath) |
| `assets/audio/real/monster/monster_click_breath_02.ogg` | Freesound #800277 (Insect Animal Growl Chitter) by SecureSubset [CC0] (wet throat click + cold breath) |
| `assets/audio/real/monster/monster_search_growl_01.ogg` | Freesound #555425 (Zombie Pain 6.wav) by tonsil5 [CC0] (pitched -5st search growl) |
| `assets/audio/real/monster/monster_search_growl_02.ogg` | Freesound #320345 (Dino Hiss Dragon Roar) by 999999990 [CC0] + Freesound #555425 (Zombie Pain 6.wav) by tonsil5 [CC0] (pitched chest mutter) |
| `assets/audio/real/monster/monster_spot_01.ogg` | Freesound #320345 (Dino Hiss Dragon Roar) by 999999990 [CC0] + Freesound #725181 (Cat hissing) by egovind [CC0] (predatory spot snarl) |
| `assets/audio/real/monster/monster_spot_02.ogg` | Freesound #555425 (Zombie Pain 6.wav) by tonsil5 [CC0] + Freesound #320345 (Dino Hiss Dragon Roar) by 999999990 [CC0] (spot lunge bark) |
| `assets/audio/real/monster/monster_chase_scream_01.ogg` | Freesound #320345 (Dino Hiss Dragon Roar) by 999999990 [CC0] + Freesound #555425 (Zombie Pain 6.wav) by tonsil5 [CC0] (chase scream) |
| `assets/audio/real/monster/monster_chase_scream_02.ogg` | Freesound #320345 (Dino Hiss Dragon Roar) by 999999990 [CC0] + Freesound #735799 (goofy instrument string screech 1) by leochavolla [CC0] (chase shriek) |
| `assets/audio/real/monster/monster_lose_hiss_01.ogg` | Freesound #725181 (Cat hissing) by egovind [CC0] + Freesound #800277 (Insect Animal Growl Chitter) by SecureSubset [CC0] (pitched frustrated hiss) |
| `assets/audio/real/monster/monster_catch_shift_01.ogg` | Processed Orus uncle voice (uncle_catch_whisper.ogg) pitch/formant-fractured + CC0 #320345 growl |
| `assets/audio/real/horror/car_start_escape.ogg` | Freesound #579213 (1970 VW Bug Engine Cranking 2.wav) by bowlingballout [CC0] + Freesound #579212 (1970 VW Bug Engine Cranking.wav) by bowlingballout [CC0] + Freesound #333320 (Auto Interior: Start, Shift & Accelerate) by producerdan [CC0] (timed grind 0.0s, grind 1.4s, catch 2.5s) |
| `assets/audio/real/horror/car_gravel_loop.ogg` | Freesound #718299 (atmo inside car on gravel road in marsabit) by Marschal [CC0] (10s seamless inside-cabin wet dirt/gravel loop) |
| `assets/audio/real/horror/car_rev_away.ogg` | Freesound #333320 (Auto Interior: Start, Shift & Accelerate) by producerdan [CC0] + Freesound #718299 (atmo inside car on gravel road in marsabit) by Marschal [CC0] (0->40 km/h inside cabin acceleration over gravel) |
| `assets/audio/real/horror/wiper_swish.ogg` | Freesound #180946 (windshield wipers.aiff) by jc144940 [CC0] + Freesound #833923 (Moderate Rain on the Car Windscreen Front Glass while Windscreen Wipers Moving) by bassimat [CC0] (interior windscreen wiper swish) |
| `assets/audio/music/adaptive/stem_drone.ogg` | Original Python modal synthesis (Part 7 adaptive calm drone, 90 BPM / 32s) |
| `assets/audio/music/adaptive/stem_pulse.ogg` | Original Python modal synthesis (Part 7 adaptive rising pulse, 90 BPM / 32s) |
| `assets/audio/music/adaptive/stem_strings.ogg` | Original Python modal synthesis (Part 7 adaptive dread strings, 90 BPM / 32s) |
| `assets/audio/music/adaptive/stem_percussion.ogg` | Original Python modal synthesis (Part 7 adaptive chase percussion, 90 BPM / 32s) |
| `assets/audio/music/motif_uncle_warm.ogg` | Original Python composition: Uncle 5-note motif (warm harmonium/piano) |
| `assets/audio/music/motif_uncle_broken.ogg` | Original Python composition: Uncle 5-note motif (detuned house evening mood) |
| `assets/audio/music/motif_uncle_ending.ogg` | Original Python composition: Uncle 5-note motif (broken ending mood) |
| `assets/audio/music/endings/ending_a.ogg` | Original Python composition: Ending A Gate theme (64s, fades to silence) |
| `assets/audio/music/endings/ending_b.ogg` | Original Python composition: Ending B Side Door theme (68s, fades to silence) |
| `assets/audio/music/endings/ending_c.ogg` | Original Python composition: Ending C Car theme (72s, fades to silence) |
| `assets/audio/music/endings/ending_d.ogg` | Original Python composition: Ending D Police theme (72s, fades to silence) |
| `assets/audio/music/endings/ending_e.ogg` | Original Python composition: Ending E Caught theme (64s, fades to silence) |
| `assets/audio/voice_final/ur/aarav_uncle_room_empty_whisper.ogg` | STFT breath-whisper variant of Noor Gemini TTS take |
| `assets/audio/voice_final/en/aarav_blood_trail_whisper.ogg` | STFT breath-whisper variant of Noor Gemini TTS take |
| `assets/audio/voice_final/ur/aarav_blood_trail_whisper.ogg` | STFT breath-whisper variant of Noor Gemini TTS take |
| `assets/audio/voice_final/en/esc_the_screen_went_black_hide_just_hide_whisper.ogg` | STFT breath-whisper variant of Noor Gemini TTS take |
| `assets/audio/voice_final/ur/esc_the_screen_went_black_hide_just_hide_whisper.ogg` | STFT breath-whisper variant of Noor Gemini TTS take |
| `assets/audio/voice_final/ur/aarav_cellar_key_v3.ogg` | Gemini TTS (Achird) |
| `assets/audio/voice_final/ur/aarav_hungry_v3.ogg` | Gemini TTS (Achird) |
| `assets/audio/voice_final/en/aarav_wake_captive_v3_whisper.ogg` | Gemini TTS (Achird) |
| `assets/audio/voice_final/ur/aarav_wake_captive_v3_whisper.ogg` | Gemini TTS (Achird) |
| `assets/audio/voice_final/en/aarav_box_1_v3_whisper.ogg` | Gemini TTS (Achird) |
| `assets/audio/voice_final/ur/aarav_box_1_v3_whisper.ogg` | Gemini TTS (Achird) |
| `assets/audio/voice_final/en/aarav_uncle_room_empty_whisper.ogg` | Gemini TTS (Achird) |
| `assets/audio/voice_final/en/esc_old_clothes_mothballs_not_his_size_not.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_empty_hangers_rattling.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_moth_eaten_blankets.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_old_papers_all_wet.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_old_newspapers_and_rags.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_broken_crockery_wrapped_in_paper.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_rusted_tins_empty.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_dirty_laundry_damp.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_clothes_pegs_and_string.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_a_grey_wet_sock_nothing_else.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_empty_it_smells_of_mildew.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_lint_nothing.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_cleaning_bottles_all_empty.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_old_batteries_leaking.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_chipped_plates.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_candle_stubs_and_matches_all_used.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_bent_nails_nothing_useful.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_old_receipts.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/en/esc_nothing_but_dust.ogg` | Deepgram Aura-2 (aura-2-orion-en) container line |
| `assets/audio/voice_final/ur/esc_a_blackened_tray_nothing_else.ogg` | Gemini 3.1 TTS (Achird) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_old_clothes_mothballs_not_his_size_not.ogg` | Gemini 3.1 TTS (Achird) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_empty_hangers_rattling.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_moth_eaten_blankets.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_old_papers_all_wet.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_old_newspapers_and_rags.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_broken_crockery_wrapped_in_paper.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_rusted_tins_empty.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_dirty_laundry_damp.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_clothes_pegs_and_string.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_a_grey_wet_sock_nothing_else.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_empty_it_smells_of_mildew.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_lint_nothing.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_cleaning_bottles_all_empty.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_old_batteries_leaking.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_chipped_plates.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_candle_stubs_and_matches_all_used.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_bent_nails_nothing_useful.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_old_receipts.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/voice_final/ur/esc_nothing_but_dust.ogg` | Gemini TTS (Achird, gemini-3.8-flash-lite-tts) Pakistani Urdu container line |
| `assets/audio/ui/text_tick_01..04.wav` | Own synthesis (tools/build/make_text_ticks.py, 17 Nov): the key-ticks of dialogue typing out when the voices are off. No outside source; CC0 |
| `assets/audio/voice_final/{en,ur}/noor_meal_eat, noor_meal_refuse, noor_after_meal_effect, noor_freezer_discovery, noor_gate_escape .ogg` | ElevenLabs `eleven_v4` (Hydrogen, 17 Nov), mastered -16 LUFS. In the game by the developer's decision (17 Nov). Commercial use follows the ElevenLabs plan they were made under: confirm a paid-plan account before a store release |

## Added 2026-11-19 (captive-house decals)

| Asset | Where | Source | Licence |
|---|---|---|---|
| Drag smear, bloody handprint, damp grime decals | `assets/textures/decals/drag_smear.png`, `handprint.png`, `grime.png` (512×512 RGBA) | Own procedural synthesis; generated by `tools/build/make_decals.py` | CC0 1.0 |
