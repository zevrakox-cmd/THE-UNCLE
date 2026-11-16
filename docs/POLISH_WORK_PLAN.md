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

## Next - P1 items to do (in this order)
| # | Item | Owner | The work |
|---|---|---|---|
| 1 | (done 17 Nov) B11 trauma shake | C | - |
| 2 | (done 17 Nov) D1 torch pattern | C | - |
| 3 | (done 17 Nov, torch) F1 dust - window shafts still to add | C | Motes in the window light shafts of the house |
| 4 | (done 17 Nov) H2 head tracking | C | - |
| 5 | (done 17 Nov) K4 flash-rate limit | C | - |
| 6 | J5 occluders | C | Occluder boxes for the house walls and the captive house (Forward+), measured before/after |
| 7 | K8 controller | C | Controller mapping for every action, glyphs in prompts, vibration on scares (Android VIBRATE permission) |
| 8 | G3 / G4 HUD and prompts | C | Audit every prompt: fade in by distance, eased, never pops; the objective HUD rule (no HUD over cinematics) |
| 9 | H9 anticipation | C | A short wind-up before his lunge and grab (the player can read it) |
| 10 | E3 decals | C + A | Grime and blood decals in the captive house (drag marks to the cellar, handprints) - Argon makes the textures |
| 11 | Dialogue + TTS | H + D | `docs/prompts/HYDROGEN_DIALOGUE_TTS_VIDEO.md` - every line rewritten (natural English, Pakistani Urdu), re-voiced, native-speaker review |
| 12 | Video review | H | Timestamped review of the full playthrough against the reference games; Claude fixes what it finds |
| 13 | Hydrogen's remaining hooks | C | Monster vocal set, new footstep surfaces + body foley, station loops, intro wipers, whisper takes while hiding |

## Verify (believed done, not yet measured)
B7 head bob by distance, C14 one merged post pass, D7 baked light on static geometry, F7 CPU particles on Android,
H1 AnimationTree blending, J2 mesh LOD on import, J3 visibility ranges on props, K1-K3 / K9 options.

## Rules for this phase
- Each change: a targeted capture (screenshots / a harness mode); one full playthrough check per batch before a commit.
- Everything ships at final quality in the game's own style (`scripts/ui/chilla_ui.gd` type and palette).
