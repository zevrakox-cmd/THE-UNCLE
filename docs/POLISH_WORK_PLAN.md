# THE UNCLE - polish work plan (16 Nov 2026, approved by the developer)

Source: `docs/research/AAA_POLISH_CATALOG.md` (124 items, Haiku 5.5 research: GitHub, godotshaders, Godot docs,
GDC talks, polished horror games). This plan maps every **P1** item to what the game already has, what is left, and
who does it. P2 / P3 items are taken after the P1 list is clear. The standard: a finished commercial game, never a
prototype (`docs/research/AAA_POLISH_CATALOG.md` §0 for the renderer rules: Forward+ on PC, Compatibility on phones).

Owners: **C** Claude (engine, shaders, systems), **H** Hydrogen (voice, dialogue, sound, video review),
**A** Argon (art: textures, signs, posters), **D** the developer (native-speaker review, playtests).

## Done (in the game now)
| Item | What we have |
|---|---|
| A1 / A2 fades | Every hand-over through a black overlay with eased fades; the intro and the house are one scene (no loads) |
| B2 vehicle get-in / out | Station, escape car (glide into the seat, seated drive, no roof clipping), house arrival (out through the door opening, step out of the door's swing, door shuts, no cut) - 16 Nov |
| B4 hiding camera | Step into closets, under-bed lying view, crouch dip in and out, louvre / slot peek view, held breath narrows it |
| B6 stairs | Seated stairs walk and step bob |
| C1-C5 PSX look | The PSX stack (dither, colour depth, vertex snap, low-res target) per quality tier; strong only on Low |
| C11 fog | Depth fog per area; dry-storm captive chapter |
| D3 flicker | Noise-driven lamp flicker, tube light, lightning through the windows (+ the figure in the flash) |
| D11 light budget | Phone light budget, shadowed lights capped |
| E1 / E2 glass, wet | Window rain glass, car rain glass (drips fixed 16 Nov), puddle ripples |
| E6 alpha scissor | Forest leaves / twigs cut out both sides |
| G1 / G2 notes, inspection | Diegetic notes and book pages, item inspection |
| I1-I3 scare timing | Silence → burst → hold → cut; silences before the police knock, the window figure, the ending |
| I8 ducking | Voice-bus sidechain ducking of music and ambience (Hydrogen, 16 Nov) |
| I9 monster audio | His steps louder and quicker as the menace gauge rises; adaptive score stems |
| J1 MultiMesh chunking | Forest trees in 28 m chunks with visibility ranges (16 Nov) |
| J7 shader warm-up | Off-screen warm-up of every material (160 on PC, incl. MultiMesh) |
| K5 subtitles | Size options, speaker labels, Urdu Nastaliq |
| Identity | Launch splash, menu badge, end-credits title sequence + roll, flag at the petrol station, dash flag (16 Nov) |
| B11 trauma shake | `scripts/fx/camera_shake.gd`: one shake (trauma² × noise, lens offsets + roll only) replaces the three that fought; scares, thunder, the catch (17 Nov) |
| D1 torch pattern | Generated projector cookie: hot core, reflector ring, lens dust (Forward+ / Mobile; phones keep the cone) |
| F1 beam dust | World-space motes in the torch beam; 56 PC / 26 phone, off on Low |
| H2 head tracking | `scripts/characters/head_look.gd`: his head and neck turn to you while he sees you (65° / 30° limits, eased) |
| K4 photosensitivity | "Reduce flashing": one soft swell per strike at 45 %, never two strikes within a second |
| Voices choice | Off by default (17 Nov, developer): characters are silent and their words type out (`scripts/ui/typewriter.gd`: per-speaker pace and key-tick, pauses on "..." and commas, Urdu after shaping). English / Urdu voice acting chosen on the first-run screen, the new-game card and Settings > Language. Off mutes only the Voice bus; every line keeps its take's length, so scene pacing is identical. Dialogue text is always on when voices are off |
| K8 controller | `scripts/systems/gamepad.gd`: every action on a pad, right-stick look through the mouse-look path (player, peek, car), prompt badge shows A / ✕ (or the rebound key), rumble on prompts and every camera shake (17 Nov) |
| H9 anticipation | Before his lunge: the floor groans, he gathers for 0.38 s (30 % speed, the grab can't land), then springs at 120 % (17 Nov) |
| G3 prompt fades | A prompt that returns while the last one fades out fades back in (it used to vanish when looking from one door to the next) (17 Nov) |

## Next - P1 items to do (in this order)
| # | Item | Owner | The work |
|---|---|---|---|
| 1 | (done 17 Nov) B11 trauma shake | C | - |
| 2 | (done 17 Nov) D1 torch pattern | C | - |
| 3 | (done 17 Nov, torch) F1 dust - window shafts still to add | C | Motes in the window light shafts of the house |
| 4 | (done 17 Nov) H2 head tracking | C | - |
| 5 | (done 17 Nov) K4 flash-rate limit | C | - |
| 6 | J5 occluders | C | Occluder boxes for the house walls and the captive house (Forward+), measured before/after |
| 7 | (done 17 Nov) K8 controller | C | Lean has no pad button yet (Q/E keyboard only) |
| 8 | (done 17 Nov, G3) G4 HUD rule | C | The objective HUD rule (no HUD over cinematics) still to audit |
| 9 | (done 17 Nov) H9 anticipation | C | - |
| 9b | F1 window shafts | C | Motes in the window light shafts of the house |
| 9c | "Ground goes black" | C | The developer saw ground / background turn fully black for a moment; not reproduced on the arrival test - capture it |
| 9d | Hand-over hitch | C | Spread the station's free and the first draw of arms + torch over frames |
| 10 | E3 decals | C + A | Grime and blood decals in the captive house (drag marks to the cellar, handprints) - Argon makes the textures |
| 11 | Dialogue + TTS | H + D | `docs/prompts/HYDROGEN_DIALOGUE_TTS_VIDEO.md` - every line rewritten (natural English, Pakistani Urdu), re-voiced, native-speaker review |
| 12 | Video review | H | Timestamped review of the full playthrough against the reference games; Claude fixes what it finds |
| 13 | Hydrogen's remaining hooks | C | Monster vocal set, new footstep surfaces + body foley, station loops, intro wipers, whisper takes while hiding |

## Open bugs from the developer's reports and the 17 Nov screenshot review
| # | Bug | Status |
|---|---|---|
| B1 | Dash flag: too big, flat, mirrored from the seat, in the middle of the windscreen | Fixed 17 Nov (desk size, chrome stand + base, off-centre, faces the driver, cloth shading, double-sided) - capture to confirm |
| B2 | Pickup card showed an empty panel in its first frames | Fixed 17 Nov (the card eases in over the item's first frames; `inspect` capture shows the item) |
| B3 | Ending epilogue: small grey caption on black (prototype look) | Fixed 17 Nov (IM Fell, grain, vignette, blood rule, typed lines) |
| B4 | Stutter in test runs (110-140 ms every second) | Found 17 Nov: the debug performance monitor (tree walk + reopening a 30 MB log each second); fixed. The monitor is off in release builds - the developer's own stutter is still to measure on an idle PC |
| B5 | Ground / background suddenly fully black | **Closed 18 Nov (boot cause)**: the start-of-game black was the intro's own opaque `_black_overlay` held through the title card; it now reveals in 0.9 s (`intro_director._start_arrival`) and `loading_screen._clear_intro_black` clears any opaque intro overlay before the loader leaves. `arrival` watch: lum 0.0232 -> 0.0779 in 0.6 s, no `BLACKOUT`/`lum=0.0000`, `[BRIGHTCHECK] min=0.250` after the hand-over. Mid-gameplay stays measured-clean (17 Nov note); recapture if the developer sees it again |
| B6 | Scene-change hitch (station → house) | **Reduced 18 Nov**: the station's one-frame teardown (1,031 nodes) is spread over ~22 frames, 48 leaves/frame, with `process_mode` disabled first (`intro_launcher._free_in_chunks`), and the house warm-up now runs during the opening drive. `ho_before` -> `ho_after3`: the 140 ms teardown frame becomes a 100 ms frame inside the spread; worst frames stay 140-148 ms from the dev rig's own saturated baseline. Developer's stutter still to measure on an idle PC |
| B7 | Upstairs hall washed flat white | Fixed 17 Nov: warm hall lamps with falloff, the bedroom tube softer and greener (`hallshots` capture). The "banding" was the contact-sheet resize |
| B8 | Light count RED (14 of 47 shadowed/visible) on the ground floor | **Measured 18 Nov**: stricter than requested already - after the perf tuner no room lamp casts shadows at any of the three census spots; the only shadowed light is `Sunlight` (14.3 m at the driveway, out of range in dining/upstairs). Small house props (99, largest side <0.6 m) are now baked shadowless: draws 745 -> 694 at the driveway, 533 -> 523 upstairs, shadow-casting surfaces 887 -> 841. Occluder work (J5) still open separately |
| B9 | Cellar shoes read as black blobs from the stairs | Fixed 17 Nov (polished clear-coat leather, rim, lighter sole) - capture to confirm |
| B10 | After the upstairs scare Chachu walked through the walls to his bed and lay down tipped over | Fixed 17 Nov: grid A* round the furniture and walls (`_grid_path`), his door opens and shuts, the real sleeping pose (`startle` capture) |
| B11 | Getting out of the car at the house: camera through the roof (3rd report), then into the cypress | Fixed 17 Nov: the eye clears the car's measured flank before it rises; the step-aside spot avoids bushes and props (`arrival` capture) |
| B12 | Chachu's lunge spring made him catch players already clear (full run 21) | Fixed 17 Nov: the wind-up keeps the 0.38 s gather, no speed-up after |
| B13 | Kitchen door escape slid the body sideways | Fixed 17 Nov: the view turns to the garden first |
| B14 | Chachu shoved Noor down the hall into his room and shut the door (his capsule was re-enabled every frame) | Fixed 17 Nov: `walk_through` meta; his door shuts only with Noor away (full run 25 passed) |
| B15 | Hands snapping back when a held pose ends | Fixed 17 Nov: `scripts/characters/pose_fade.gd` records his final pose and blends it into the next clip over 0.4 s (measured: a 40 cm one-frame hand snap became a smooth 16-frame move) |
| B16 | Intro car flag seen from behind | Fixed 17 Nov: turned to face the driver, passenger side of the dash (`arrival` capture) |
| B17 | Some seeds made a captive-house item unreachable (screwdriver buried inside a later-created empty crate; placement rays blind to the unflushed physics space) | Fixed 18 Nov: proxy-box segment tests in `_reachable`, search containers created before `_place_items`, own-container exclusion. 40-seed sweep: 520 items, 0 unreachable |
| B18 | Captive yard floor had thin collider-less seams (west/east margins, side-door seam, planter U) - a capsule could drop through | Fixed 18 Nov: 7 invisible seam patches in `_build_forest()`; floorscan 110 VOID samples -> 0 (pool keeps its own deep collider) |
| B19 | Interact prompt / pill / objective / crosshair stayed over cinematics (cinema camera aimed at a proxy kept `set_prompt` alive) | Fixed 18 Nov: `set_prompt("")` on `cine_lock` at the player, cine terms in the director's HUD edge detector, `_layout_hud` and crosshair hide. Full run logged 5 `[CINE-HUD]` confirmations (objective=true each, prompt=true once); 51 screenshots reviewed clean |
| B22 | Ground / background fully black for ~5 s at game boot (startup exposure ramp, lum 0.0000-0.0098) | **Fixed 18 Nov**: two causes - the loader's fade uncovered the intro's opaque overlay, and `atmosphere` ramped from the colony exposure (1.30) to the road's (1.75). `intro_director._start_arrival` reveals in 0.9 s, `loading_screen._clear_intro_black` clears the overlay, and the first processed frame snaps to the zone's settled exposure. `t1_arr`: 0.0232 -> 0.0779 in 0.6 s, porch 0.250 after the hand-over |
| B23 | Full run crashed at the New Game hand-over: the menu preview's async static-batch coroutine resumed with its freed root (`_commit_batches`, previously freed argument 1) | Fixed 18 Nov: `static_geometry_batcher.build()` validates the root at entry, after each await and before commit, and aborts invisible work |

## Verify (believed done, not yet measured)
B7 head bob by distance, C14 one merged post pass, D7 baked light on static geometry, F7 CPU particles on Android,
H1 AnimationTree blending, J2 mesh LOD on import, J3 visibility ranges on props, K1-K3 / K9 options.

## Rules for this phase
- Each change: a targeted capture (screenshots / a harness mode); one full playthrough check per batch before a commit.
- Everything ships at final quality in the game's own style (`scripts/ui/chilla_ui.gd` type and palette).
