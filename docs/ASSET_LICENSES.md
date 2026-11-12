# THE UNCLE — Asset Source & Licensing Record

Developer / credit: **ABDUL MUEED LASHARY (Mueed)** — Lashary Studio.
Last updated: 2026-11-11. VERIFIED means the identified publisher's terms were checked, not blanket clearance of all third-party dependencies. SUPPLIED means provenance/terms remain unresolved. GENERATED assets can retain source-asset restrictions.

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
| `assets/audio/ambience/fs_alt_rain_roof_window.ogg` | Soft rain on roof window | Metadex | https://freesound.org/people/Metadex/sounds/235827/ | CC0 1.0 | 196.0 |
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
