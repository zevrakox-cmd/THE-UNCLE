# THE UNCLE - developer's requests, one list (kept up to date by Claude) - 15 Nov 2026

Status: [x] done (seen in a screenshot/run) · [~] done in code, not yet seen · [ ] to do · (owner if not Claude)

## Opening, car, road
- [x] Petrol station lights visible from the car (perf tuner no longer fades / shortens outdoor lights)
- [~] Car faster: cruise ~50 km/h, hold W/Up to ~70, S/Down slows, eases off in bends; phones cruise ~58 km/h
- [~] Longer forest road (+~750 m before the old start; the station moves with it)
- [~] Bilal's motorbike on its side, headlight on, with his box and buzzing phone (Poly by Google, CC-BY)
- [~] Dashboard clock only when Noor glances at it (it floated on screen during the drive)
- [~] No camera jump when leaving the car
- [~] Station: visible fluorescent tubes under the canopy, one dying (flicker + buzz); forest right up behind the shop (clearing 42 -> 24 m); wide solid floor so nothing falls off
- [~] Station scare: while filling / walking to the shop, the moment Noor looks at the tree line a close strike shows Chachu standing there for the flash; the next flash shows only trees (placement confirmed in the log; not seen on screen yet)
- [ ] Car texture issues (developer's sentence was cut off - ask)
- [x] Colony edge: checked from the street east / west / south - tree lines and roofs fade into the fog, no black sheet (looks2 high)

## Chachu's house (Briar Lane)
- [~] Telephone and other small props no longer "slide" (PS1 vertex snap off for props < 0.9 m)
- [~] Wall clock raised above head height
- [~] Dinner: real plate for Chachu, bites between lines, curry fits inside the bowl
- [~] Tea-tray cups no longer inside each other
- [x] Fridge opens any time, items to examine
- [~] TV glow lights the room (black strip above the TV) - exact viewpoint from the screenshot not reproduced
- [x] Neighbour windows opaque + reflective (Chachu's house keeps clear glass)
- [~] Street lamps lit, one flickering
- [x] Police car arrives, Farhan gets out and walks to the door
- [~] Police car drives away after Farhan gets back in
- [x] Blackout gate figure: intended (real Chachu model, ground-snapped, cold street light); the unused capsule silhouette code was removed
- [~] Chachu near his room: the hallway-figure scare now always vanishes with the torch stutter + a sting (no plain blink-out)
- [~] Cellar key on the side table: real key model + glint, sitting on the table top
- [~] Leftovers: the fridge opens and the bowl is seen on the shelf before it is taken
- [~] Kitchen latch: visible latch rattles each try, snaps on the 3rd, window swings out, Noor climbs over the sill and drops outside
- [ ] Lighting + moonlight improvement (Antigravity's brief - Claude stays out of those files meanwhile)

## Player hands / torch
- [~] Torch sat too far back in the fist (grip point was the lens end) - grip moved to the rear barrel
- [~] Torch moved in a loop while the hand stayed still (double sway) - now moves only with the hand
- [~] Arms follow the step clock and speed: small sway walking, the torch arm pumps when sprinting (no fixed loop)

## Night / cellar / captive house
- [x] Hallway scare: Chachu right in front, face zoom
- [~] Bedroom-door scare + fallback when walking into the bedroom (Codex + Claude)
- [x] Bulb burst: soft smoke; tube light on the wall
- [x] Garden cellar: no grass over the stairwell
- [~] Cellar attack: Chachu comes down to the doorway
- [~] Cellar padlock falls and stays (Codex)
- [~] Flashlight held lens-forward
- [~] Sleep sequence remade; no phone while asleep
- [~] Fireflies softer, fewer, only forest road / captive yard
- [~] Clouds drift slower

## Captive-house escape (new logic, 15 Nov evening)
- [~] Gate / side door only get Noor OUTSIDE (no instant ending)
- [~] Noor's own car waits on the forest track outside the gate; needs "Your car keys" (hidden in the house)
- [~] Outside, Chachu comes out fast (x1.75); running off on foot = caught = next night; locked car without keys
- [~] With the keys: in, start, he comes round the wall too late, the car pulls away = the ending
- [~] Side door: brick jambs + lintel with real depth and a step (was a door glued on a flat wall)
- [~] Police ending: Farhan's patrol car pulls up outside the gate, "Get in!", Noor rides away, Chachu at the bars too late

## Characters & animation
- [x] Chachu and attendant rig check, front + side at idle: shoulders normal, hands not flipped (looks2 rig shots)
- [~] Attendant: all 12 retargeted clips loaded; he reaches for the till (pick_up) before talking. Chachu already uses the full uncle_* set
- [ ] Chachu improvements (face / clothes)

## Others' work in flight
- Codex: voices (Deepgram English, Gemini Urdu) via Antigravity; then dialogue choices (`docs/prompts/CODEX_DIALOGUE_CHOICES.md`)
- Antigravity (Orchestrator Argon): graphics / performance (`docs/prompts/ANTIGRAVITY_GRAPHICS_PERF.md`)
- Antigravity (Gemini — Audio & Dialogue V2, **STRICT ZERO STORM OVERLAP WITH CLAUDE**):
  - [x] Car radio start SFX replaced (`assets/audio/ui/scratch_001.wav` mechanical switch detent + AM static squelch from 3 CC0 Freesound recordings; manifest `docs/RADIO_SFX_MANIFEST.json`, review `evidence/voice_v2/radio_sfx/index.html`)
  - [x] Consolidated V2 script built & Devanagari `hi_spoken` / `chacha_barks.json["hi"]` populated across all 75 active lines & 22 barks (`data/voice_v2_script.json`: Bilal=17 lore fix, 48 ghost-cliché cuts, 10 silent HUD tags, 4 stress tiers)
  - [x] 16 non-storm CC0 Freesound SFX & dark drones built & wired (`docs/NONSTORM_REAL_SFX_MANIFEST.json`, `recorded_sfx.gd`, `phone_ui.gd`, `item_sfx.gd`, `audio_manager.gd`, `chacha_voice.gd`, `captive_chapter.gd`, `gun_system.gd`, `story_quest_director.gd`) — **zero rain/thunder/lightning/weather files touched so Claude's storm SFX work never conflicts**
  - [x] ALL 16 procedural `.tres` music/tension/stinger/dynamic layers replaced with verified CC0 Freesound `.ogg` tracks (`docs/MUSIC_REAL_MANIFEST.json`, `tools/build_music_real.py`, `.ogg` loop flags wired in `audio_manager.gd` & `recorded_sfx.gd`, playlist `evidence/voice_v2/samples/PLAY_MUSIC_REAL_CC0.m3u`)
  - [x] Full 158-clip locked hybrid Voice V2 batch rendered & QA-verified (`158/158 PASS` in `docs/VOICE_V2_PRODUCTION_REPORT.json` via `tools/render_voice_v2_hybrid.py`: Deepgram Flux locked per-character casts for Uncle Nadeem + Barks/Memory, Noor, Farhan, Attendant, Radio/TV + Gemini 3.1 `Enceladus` for Unknown Caller; `voice_pending` cleared on `cc_memory_*`; playable `.m3u` playlists in `evidence/voice_v2/samples/prod_v2/`)
  - [x] AAA Horror Audio Reference Plan updated (`docs/AAA_HORROR_AUDIO_REFERENCE_PLAN.md`) & automated 7-suite rules test passing (`tools/voice_v2_rules_test.py`)
  - [ ] Human listening check on playable `.m3u` playlists (`PLAY_MUSIC_REAL_CC0.m3u`, `PLAY_UR_HI_VOICE_V2_FINAL.m3u`, `PLAY_EN_VOICE_V2_FINAL.m3u`)
  - [ ] Scoped git commit deferred until multi-agent checkout is isolated from Claude's in-flight edits

## Verification still owed
Full play-through on every batch; real-phone test; manual play of all four endings - see `docs/UNVERIFIED.md`.

## 15 Nov, night batch (developer: "no testing, do all the work, then commit")
- [~] Books / props "moving": PS1 vertex snap + screen wobble now only on the Low preset (Medium+ hold still)
- [~] Kitchen table plates / cups hanging: every plate, cup, bowl, tray and the food settle onto the visible table / counter top
- [~] Storm the whole game (storm.gd): rain everywhere (road, station, Briar Lane, captive house), ripples, puddles (PC),
      wet glossy roads, storm clouds, lightning that lights the sky and the rooms through windows, near / far thunder,
      muffled inside / in the car / in the cellar, window rattle; blackout = the storm's peak. 18 CC0 Freesound recordings
- [x] Visible lightning bolt (seen) · rain on the windshield (seen) · [~] gutter water found by a kerb scan (placed, too subtle to judge at night)
- [~] Rain-aware dialogue: radio flood warning, Noor 'roads into rivers', Farhan 'drip on your doorstep' - re-voiced EN + Hindi slot (QA pass), Urdu captions; not heard in game yet
- [~] No reused sounds: menu set (menu_*), inventory set (ui_*), phone set (unlock / lock / key tap), notification tone +
      double buzz, prompt tick removed, objective pencil cue. Full audit: Hydrogen (docs/SFX_UNIQUE_MAP.md)
- [~] Phone like a real handset: "SAMTONG" (parody) on the bezel, "Zang 4G" network, "Messages - now" banner header,
      vibrates twice like a real phone (and the real device vibrates twice on Android)
- [~] Main menu: its own sounds (the old finger-tap feel, heavier), rain + lightning + thunder over the house, credit line
- [~] Stairs: the camera glides over each tread up and down; steps found at an angle
- [~] Interaction: aiming at the table beside a key / cup still picks it up (doors still need the crosshair)
- [~] HUD: quieter objective (dims to 50%), pencil cue + pulse on a new objective
- [ ] Collision audit of every area (Argon brief, task 8)
- [~] Station figure (see above) · [ ] colony edge still to check
- [~] Audio stutter / duplicates: legacy weather.gd silenced under the storm, thunder and random-event sounds preloaded, per-frame tree search removed, captive crickets lowered in the rain (map: docs/SFX_UNIQUE_MAP.md)
- [x] Decided by the developer: the "Urdu" voice slot stays spoken Hindi; captions stay in Urdu
- [~] Phone audio load: silent music layers and silent storm beds are now paused (no Vorbis decode at -80 dB)
- [x] Rain no longer falls inside the house or the car (PC: GPU particles + camera heightfield + a car collider; phones: CPU columns with up-ray cover test + rain-only roof shells) - seen in looks2 high + medium/compat
- [x] Realistic rain look: thin motion-blurred streaks (rain_drop.gdshader) + far rain curtain (rain_curtain.gdshader); no more white bars - seen
- [x] Car glass: refracting water drops on PC (rain_glass_pc.gdshader), cheap alpha drops on phones, drips run down / up the windscreen at speed - seen (PC)
- [x] Wipers: two real blades, the glass clears behind them and refills - seen (PC)
- [~] Reflections: probes + SSR only on PC Ultra; phones and lower tiers use wet gloss only
- [~] No pixelation above Low: native resolution + smooth texture filtering on Medium+ (PS1 look stays on Low)
- [~] Draw distance per tier (view_scale): fog end, tree/prop culls fade (FADE_SELF) beyond the fog; captive trees were cut at 38 m
- [~] Storm sky: closed dark deck, fast low scud layer, no stars, horizon melts into the fog; clouds 2.75x faster
- [~] Headlights dipped onto the road, longer reach; Compatibility exposure up
- [ ] Phone (Compatibility) drive still too dark; low ground fog + fog cards; road-edge markings (Phase A lighting pass)
- [x] Captive pool holds dark rainwater with rain rings (rain_pond.gdshader), placed from the raycast floor
- [x] Roadside dressing on the forest road: CC0 power poles + sagging lines, ferns / shrubs / stumps / dead trunks in the tree lines, litter on the verges (seen)
- [x] Pixelated textures on Medium+ fixed at the source: the PS1 world shader now samples smooth on Medium and up (psx_smooth); blocky only on Low (seen)
- [ ] No CC0 broken-down truck or roadside shack found (Poly Haven / Kenney blocked); Kenney Car Kit could be downloaded by hand
- [~] Sound pass: 45 CC0 recordings as random-take groups; flashlight / switch / radio / microwave / remote / drawer / search / keys / tools / paper each have their own sound; tile + wet-storm footsteps; low-battery chirp; landline bell (docs/SFX_UNIQUE_MAP.md) - not listened to in game yet
- [~] UI fonts: Inter is the project theme font (no engine-default font left); ending titles use IM Fell like the menu
- [x] Item inspection: already in the inventory (3D view, drag to rotate)
- [~] Collision audit written (docs/COLLISION_AUDIT.md): 7 harness snags, all recover; porch lip and captive stairwell to check by hand
- [ ] **Playtest 16 Nov: about 80 issues - see docs/PLAYTEST_2026-11-16.md (P0: 0-2 FPS from rain, rain inside the captive house, invisible walls in the colony). Argon prompt: docs/prompts/ARGON_PLAYTEST_ANALYSIS.md**
- Plan for everyone: docs/AAA_PLAN.md (reference game Resident Evil 7, weak points, workflow, goal)
