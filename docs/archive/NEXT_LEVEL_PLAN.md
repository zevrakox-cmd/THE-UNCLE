# THE UNCLE — master plan (2026-11-13)
> Newest plan: see `docs/AAA_PLAN.md` (storm, sound rules, Resident Evil 7 reference, workflow). This file is the earlier master plan.

Goal: 2-3 hours of real horror, stress and challenge on a mid/low Android phone (POCO C75 class). A story act
(~30-40 min) + a long Granny-style escape (60-120 min) that changes every game. Smooth, believable, never "cheap".
No APK until the user says the game is finished. Nothing is committed without asking.

Reference targets (feel and workflow only; nothing copied): **Resident Evil** remakes (baked lighting, item screen,
inspect/combine, calm vs danger), **Granny / Evil Nun** (escape loop, items moved every game, strikes), **Fears to
Fathom** (ordinary-life realism: a real car, real house, slow dread), **Chilla's Art** (PSX, quiet cuts, one hard scare
per act).

Legend: [x] done + checked (screenshot / automated run) · [~] done, needs the phone · [ ] open. Work goes top to bottom
inside each priority band; every work session ends with Phase 12 (bug hunt).

---------------------------------------------------------------------------------------------------------------------
## PRIORITY A — what the player sees in the first 10 minutes

### Phase 0 — Phone report fixes + the new opening (petrol station) — 2026-11-13
Phone report (user, review APK of 03:01): settings would not scroll, the game ran windowed on Android, crash after
Start (radio news audible, loading screen still up, no car seen, then the app closed).
- [x] Android always full screen (immersive); window mode / resolution / vsync hidden on phones.
- [x] Settings on a phone: full-screen panel, one swipeable row of tabs, rows pass drags to the scroller (taps still
      work), 12 px deadzone.
- [x] Load stalls cut: the static batcher merges geometry in 10 ms slices (same result: grouping is decided in one
      frame), the shader warm-up compiles 8 materials per batch instead of hundreds in one frame.
- [x] Case-sensitivity sweep (Android paths are case-sensitive): 0 mismatches project-wide (the new petrol-station
      pack had one - fixed by renaming textures/).
- [x] THE CRASH, FOUND AND FIXED (2026-11-14, reproduced on the MuMu emulator: SIGSEGV in libgodot_android.so on the
      GL thread, 6-15 s after "Enter House", right after the occluder was built). Occlusion culling is now off on
      Android (project setting .mobile=false + occluder_builder skips mobile). Retest: 2 minutes alive, opening plays.
      The audit's other fixes stay: a Mali-G52 phone started on High
      (2048 shadow atlas, soft shadows, MSAA) -> now Medium; ~12 shadow-casting lights in view in the first seconds
      (omni shadows = 6 passes each in Compatibility) -> on phones omni / sun shadows are off from the first frame (only
      spot shadows: the torch) and apply_lights can no longer switch budgeted shadows back on; a second PSX post pass in
      the intro removed; the car camera's far plane 4000 -> 260 m; the animated night sky no longer re-renders its
      reflection cubemap every frame; 347 3D textures were stored uncompressed (VRAM compressed + mipmaps now); file
      logging on (user://logs). Still: confirm with a logcat from the phone.
- [x] Arham's car: "Retro Car With Interior" (Bricchi Games, CC BY 4.0, credited) - full cabin, right-hand drive,
      doors / wheels / steering pivots, emissive lamps. First-person cabin camera by default (C = chase view), lean into
      corners, free look; engine loop pitched with speed (cabin + exterior layers).
- [x] The opening at the petrol station (CC0 "Gas station" by Elbolilloduro), 8:20 PM, before the forest road
      (scripts/cinematics/station_opening.gd, scripts/ui/phone_ui.gd; harness mode "station"):
  1. Wake into control beside the car under the canopy (tank cap open, the pump's hum, moths at the lights). Objective:
     "Fill the tank" - hold at the nozzle, fuel sound, the litre counter.
  2. The phone buzzes. PHONE (P / phone button on touch) with three apps:
     Messages - Ammi ("Your Chacha called. He sounded happy for the first time since Chachi... be kind to him, he has
     nobody left"), Chacha Nadeem ("Your room is ready, just like when you were small. Don't stop after the jungle. I
     will wait at the window."), a news alert ("Gulshan Enclave: third resident missing").
     Map - live navigation: the route from the station to 14 Briar Lane, the car's arrow, distance left; it keeps
     working during the drive.
     Notes - Arham's own note: why he is going (father's brother, ten years, Dadi's house, the family that "stays").
  3. Pay inside: the attendant behind the counter (voiced EN + UR): he knows the name Nadeem - "He fills up every
     Thursday. Two cold drinks, always. For the family, he says." A MISSING poster on the door (the two residents), a
     newspaper on the counter (readable note), the logbook line "N. Nadeem - 40 L - paid in advance".
  4. Back to the car, the driver's door opens, sit, the door shuts, key turn, engine catches; the car pulls out onto the
     forest road and the existing drive (radio bulletin, colony, driveway) continues with no cut.
  Technical: the station sits at the route's start with a clearing in the jungle; trimesh collision; the player on
  foot with the normal HUD / touch controls; the intro holds at the pump until "Get in"; saves start after the drive.
- [x] Opening rework (user: "not just opening our eyes at the pump - a start like Chilla's Art"): a black card typed
      bottom-left ("13 November. 8:14 PM / The forest road to Gulshan Enclave."), the road fades in under it, first
      person in the car on the dark forest road, Arham's voiced thoughts (Abu's funeral, the call, the fuel light), the
      station's lights through the trees, the turn in, the stop at pump 1, engine off, the view rises out of the seat.
      Tap / Esc during the drive in = arrive now.
- [x] User report fixes: interaction boxes now turn with the station (they were world-aligned: the pump's box reached
      back over the player, the crosshair ray started inside it -> no prompt, the real-input test got stuck); a solid
      floor under the whole lot + the road-side wall 0.4 m short of the asphalt (walking onto the road dropped the
      player); the shop TV shows a live CCTV picture of the forecourt (was a flat green placeholder); the phone icon
      hidden until Arham is on foot; the station never fails if the phone script is broken.
- [x] Phone upgrade (replies with typing dots, pan/zoom map with labels, animated icon) - done by GPT-6.1 from
      docs/prompts/GPT_PHONE_UPGRADE.md, wired into the station (Ammi / Chacha answer back).
- [x] Urdu text + voices for every new line (8 station lines: Deepgram EN in both English sets, Gemini UR; phone +
      station UI strings merged into data/i18n_ur.json). All 18 Chacha barks in both languages. Credits list Bricchi
      Games (CC BY) and the petrol-station pack.

### Overnight 2026-11-14 (no test rounds; one compile check after every change, one full play-through at the end)
- Android crash fixed (occlusion culling); hunter memory; phone story beats; fuse-box power; story rooms; fear
  breathing; hand reach; note Urdu now shown (notes.json title_ur / text_ur feed I18N); 12 Briar Lane everywhere.
- 2026-11-15: fuse box + workshop now placed in the cellar (it runs out under the yard: no footprint test there; all
  walkable cells, not the wall-shy "roomy" ones); family wall without the chair blocking it.
- Codex / GPT-6.1 tasks waiting: docs/prompts/CODEX_REAL_SFX.md, docs/prompts/CODEX_LOCAL_TTS.md.

### Phase 1 — Opening: one continuous scene (no fades, no cards, no switch)
- [x] The intro already plays inside the house scene (no scene load). What felt like a transition: the fade to black,
      the "BRIAR LANE" card and the camera cut to the player. -> replace with a seamless hand-off.
- [x] Get out of the car for real: engine off, the door opens, the camera glides from the chase view down to the player's
      eyes beside the car, the door shuts, control is handed over on the same frame (no fade, no "BRIAR LANE" card;
      a small caption "Briar Lane, Gulshan Enclave - 8:45 PM" instead).
- [x] (done 2026-11-13: Bricchi Games retro car with cabin, first person) (was BLOCKED on a car model: the only free CC0 car with a cabin is the Red SUV the user rejected; needs a paid
      royalty-free car with interior, the user's call) First-person drive option (default on phones): cabin camera with a dashboard - lit speedometer needle following
      the speed, warning lights, headlight beams, rain on the windscreen, wipers; third-person chase as the alternative.
- [x] A car with a real interior + exterior (Retro Car With Interior, CC BY). Old note: Supplied: `19_Red Suv - PSX Car` (suv.glb + suvinterior.glb). If it is not
      good enough: CC0 / free-for-commercial low-poly car with cabin (Quaternius / Kenney / Poly Pizza CC0), logged.
- [ ] Big-game tricks for the drive: camera sway with the suspension, slight head-turn on corners, engine audio pitch
      with speed, tyre sound changing on the colony road, headlight-lit fog, a street light flickering.
- [x] The turn into the driveway follows the road (no lawn crossing). [x] Chacha in the lit upstairs window.
- [ ] Darker street on the approach (neighbours' lights off), a house-number plate, dogs barking far away.

### Phase 2 — Animation quality (nothing snaps, nothing floats)
- [~] Officer / Chacha hands snapping: the acting layer switched its speech-gesture and relaxed-arm offsets on and off in
      one frame (-10 deg upper arm, -34 deg forearm). All of them now ease in / out (~0.4 s). Check in play.
- [x] Chacha: on the TV evening he waits standing by the sofa ("Sit."), the player gets "Sit on the Sofa", and only then
      he lowers himself beside you; at bedtime he gets up before the cut. (Nudges "Arham. Sit with me." if you wait.)
- [x] Sleep: lie-down in two movements (swing the legs up, fall back onto the pillow with a settle), eye height eased
      (no constant-speed slide), wake-up listens first then pushes up on the elbows; the overhead sleeper breathes in the
      chest (HunterBreath in sleeper mode), arms down at his sides (measured from the rig), head turned on the pillow.
- [x] Catch jump scare rebuilt: silence, the camera snaps to him as he lunges to arm's length, face lit from below,
      narrow FOV, sting + red flash + jolt + blood, short hold on the face, hard cut to black with his whisper.
- [x] Grab arm motion during the lunge (TwoBoneIK3D, see Phase 8).
- [ ] Arms / pose fixes: if the rig's arms cannot be fixed, take the older model's mesh and re-texture it (keeps the
      correct body language).
- [ ] Animation source: CC0 humanoid libraries (Quaternius Universal Animation Library, CC0) retargeted in Godot, plus
      hand-made clips (sit, stand, lie down, search, grab, reach). Mixamo only with the user's account.

### Phase 3 — Light and look (Resident Evil approach: baked, not real-time)
- [~] Baked lighting, done the phone way: baked per-vertex occlusion (scripts/systems/baked_light.gd). The harness
      mode "bakelight" subdivides both houses to ~1 m (house 48k -> 107k vertices, captive 80k -> 136k; 4 MB) and bakes 24 rays per vertex against the visual geometry, saved
      to assets/baked/{house,captive}_light.res; at runtime the meshes are swapped in and the vertex colour darkens
      the albedo (corners, under furniture, doorways). It bakes occlusion, not lamps, so the blackout stays right.
      Off on the Low preset (light meshes for weak phones). PHONE CHECK: FPS on High in both houses.
      RE-BAKE after changing either house: python tools/run_godot_check.py bakelight res://debug_tools/c1_harness.tscn --args bakelight
      Old LightmapGI notes below. Findings 2026-11-13: Godot 4.7 has NO script API for baking; only the editor's
      "Bake Lightmaps" button, which needs the Forward+ renderer. A dev plugin (addons/lm_bake, disabled) can open a
      scene and press that button from the command line - it ran, but the bake returned empty with no message (a
      dialog the automation cannot see). Two real blockers for this game: (1) most of the house is assembled / merged
      at runtime (set dressing, static batcher), lightmaps only cover meshes saved in the scene with UV2; (2) the story
      changes the lights (blackout, switches, flicker) - a bake with lamps on would glow in the blackout.
      Recommended path: bake ONLY Nadeem's house interior in the editor by hand (UV2 on House.fbx import), two light
      states (evening / blackout) swapped at the power cut, everything else stays real-time; measure memory on the
      POCO first. Estimated 1-2 focused days. Until then: tuned real-time lights + fades (done).
- [ ] Baked reflection probes for glossy floors / glass; light probes so Chacha and the officer pick up the baked light.
- [~] The exploding tube: now mounted flush on the sloped ceiling (aligned to the ceiling's normal); burst adds a screen
      flash + camera jolt, a smoke puff and falling embers on top of the sparks and glass shards. Needs a look in play.
- [~] Far-object lines (PSX snap fades 6-14 m, mip bias), light pop (fade 24 + 12 m), flat ground never snaps, grass
      stays, occluders from Nadeem's house only, no grey backdrop box, depth fog into the horizon.
- [~] PSX strength by preset; phones start on High / Ultra.
- [~] Shader warm-up done (scripts/fx/shader_warmup.gd: every material once under every light kind in an off-screen
      SubViewport, after the house batch, the captive build and the escape props). Open: shadow acne on Mali, dark car body.

### Phase 4 — Player feel
- [x] No torch at the start; torch held for real (hand turns with it); hot-centre beam + soft spill.
- [x] Hand reach for every take / search / read (meta "hand_reach" - prompts are translated). Torch raise / lower
      existed. Flinch on scares: JumpScareFX.sting -> player.flinch() (arms jerk up / back, torch jolts).
- [ ] Shotgun view-model on 20:9 and with the torch; fire / reload feel; shell count.
- [x] Breathing follows fear (scripts/player/fear_breath.gd): his chase / nearness / sprinting / low stamina; hold
      your breath hiding with him close, one shaky exhale when he goes.

---------------------------------------------------------------------------------------------------------------------
## PRIORITY B — the long game

### Phase 5 — Captive house: space
- [x] Stair ramps: upper floor and basement walkable and joined (81 spots, 52 searchable).
- [x] Real iron gate (Halloween pack) between brick pillars, chain links + padlock, a bulb; real brick wall; boarded side
      door with a bulb; dead forest outside with clear lanes in front of both exits.
- [x] A real player body walks both ramps (up to y 3.38, down to y -3.77).
- [x] Upper-floor rooms the flood fill did not reach: a 0.3 m pass over the upper storey adds what the 0.6 m grid
      missed (+201 cells, ~27 m2 that never got items or patrol points).
- [x] Wall-side boxes never block a doorway: each footprint (+ player radius) is tested against the walkable graph
      from the spawn; a box that cuts anything off is skipped (first test seed: one would have cut off 27 cells).
- [x] Story rooms (scripts/systems/captive_story_rooms.gd): upstairs "family" wall - three MISSING posters, Polaroids
      labelled FAMILY and an empty last pin marked ARHAM (readable note), a chair facing them, boxed belongings;
      basement workshop - table with real tools, a bucket, a stain. Placed on walls the flood fill reaches.

### Phase 6 — Captive house: challenge and length
- [x] Items move every game (45 % on surfaces with a glint, the rest in containers, most empty); world items 1.5x.
- [x] Nights: 5 catches on Normal (6 Easy, 4 Hard, 3 Nightmare), "NIGHT 2 OF 5"; each catch he re-hides the last item.
- [x] Barriers: grille over the cellar stairs (rusted key), planks on the stairs up (crowbar / hammer).
- [x] Third exit: Arham's own car parked in the yard (he was brought here in it), facing a boarded wooden gate in the
      brick wall. Needs the car key, the tyre iron (wheel nuts loose) and the wrench (battery clamp - the same wrench the
      patio gate's winch needs). Starting it is loud: he comes running; it rams the gate -> ending. Spot found at load.
- [x] Power: the gate winch is electric and he pulled the main breaker in the basement fuse box (CC0 fuse box model
      from the petrol-station pack). Screwdriver opens the cover, throwing the breaker is LOUD (the house flickers, he
      hears it). Gate = chain + padlock + winch + power. Chacha's list note hints at it. (No generator: no model.)
- [ ] Traps and noise: creaking boards, a bucket over a door, glass on the floor; faster reaction on Hard.
- [x] He learns (scripts/ai/hunter_memory.gd): counts time near each exit and in each hiding place; every night his
      patrol is redrawn (new route + guard stops at your favourite exit and hiding place), the remembered hiding place
      is searched first and found 92% of the time, and the night card says what he noticed. Saved with the chapter.
- [x] Notes telling what happened to the missing people: 7 captive-house notes (3 old + 4 new, EN/UR) scattered on random
      free surfaces on every floor each game; the new ones carry hints (gate key moves, crouch on glass, the car).

### Phase 7 — Story act and scares
- [x] Overhead steps, stairs watcher, hall figure, window figure.
- [x] 3 AM set pieces through the phone (scripts/systems/phone_story.gd): an unknown number warns "Don't eat anything
      he cooks" in the hungry kitchen; at the blackout no signal, 9% battery - and still "Beta, are you awake?";
      while you check his room a phone rings behind his door ("Answer it, beta.") and stops dead when you reach it;
      in the captive house he has taken your phone.

### Phase 8 — Chacha
- [ ] Model: eyes, hands, night clothes, blood on the shirt in the captive house.
- [x] No foot sliding: his walk / chase clips play at the speed he really moves (measured natural clip speeds: walk
      1.27 m/s, chase 2.94 m/s; playback 0.55-1.75x, eased). Never walks or runs in place: standing / lurking when he
      stops (patrol, search, chase).
- [x] Head alive (LookAtModifier3D on the head bone, smoothed, limited): eyes on you in a chase, slow left-right sweeps
      while searching, glances on patrol, and a look your way when you are close and unseen.
- [x] Searching animation at hiding places: at each spot he pulls it open (retargeted open_door) or stoops for a low
      one (pick_up); stagger plays a real flinch (hit). Grab: both arms reach for your face with TwoBoneIK3D
      (scripts/ai/hunter_body.gd; note: the IK must stay `active`, influence 0 = off - toggling active never
      re-initialises the chain in 4.7). Idle: HunterBreath modifier (heavy breathing + forward hunch while still,
      panting after a chase) and a floor check now and then at waypoints.
- [x] His voice while hunting (Granny / Resident Evil style): data/chacha_barks.json, scripts/ai/chacha_voice.gd -
      calling for you while he searches, "I can see you!" when he spots you, whispers + a laugh when you hide near him,
      a cry when shot, "Another night together, beta." after a catch; 3D from his head, muffled through walls, cooldowns.
      Gemini TTS, English + Urdu (generation is rate-limited; rerun tools/gemini_revoice.py --barks to finish, then
      tools/build/import_barks.py).

### Phase 9 — Sound
- [x] Resident Evil-style item / menu / lock cues.
- [~] Captive house ambience (scripts/ambient/captive_ambience.gd): crickets in the forest corners, wind full outside /
      low indoors, a clock on the ground floor, a basement drip, an upstairs hum. Open: room reverb.
- [ ] Physics sounds: knocked props, doors, his footsteps by floor type, the player's heartbeat when he is near.

### Phase 10 — Voices
- [~] Re-voice every line with Gemini TTS and real acting direction (tools/gemini_revoice.py: per-character direction +
      per-line mood: fear, whisper, breathless...). Old takes kept in TheUncle_Assets/voice_backup_<lang>/ (revert).
      New takes in TheUncle_Assets/voice_gemini_<lang>/; then voice_pacing.py rebuilds voice_final. The free tier
      allows only a few requests a minute / a daily cap: the run resumes where it stopped.
- [x] Deepgram Aura-2 English set (49 lines; developer's key): cast by measurement - Chacha = Draco (lowest, slowest,
      most pauses), Arham = Orion, officer = Neptune, anchor = Orpheus, radio = Odysseus. Paced + loudness-matched
      (-18.2 LUFS, same as the originals) into assets/audio/voice_final/en_dg/. Deepgram has no Urdu and no style
      prompts, so Urdu and Chacha's barks stay on Gemini.
- [x] Urdu re-voiced with Gemini (38/38 lines, in voice_final/ur). The script now rotates every Gemini key it finds
      (GEMINI_API_KEY, GEMINI_API_KEY_2.., including the registry value) and then the models 2.5 Flash -> 3.1 Flash ->
      2.5 Pro. The 3.8 TTS models are excluded: they read long prompts aloud and pad lines with 10-20 s of sighs.
      Every take is pause-tightened; a duration audit flags stretched takes for regeneration.
- [x] In-game switch for the phone check: Settings > Language > English voices: Original / Deepgram (falls back per line).
- [ ] Listen on the phone; keep the better set (or mix per character). Human actors remain the gold standard.

---------------------------------------------------------------------------------------------------------------------
## Horror and terror: how we take it to the next level
Principle from the references: fear = anticipation x uncertainty x consequence. The player must (1) hear him before
seeing him, (2) never be sure where he is, (3) lose something real when caught.
1. **He is always somewhere**: his footsteps by floor type through the floors, doors he opens, his voice muffled through
   walls (done: barks). Add: footsteps above / below you on other storeys, a door slamming somewhere when he gets angry.
2. **He hunts by sound** (Granny): every action has a noise radius (searching, boards, gates). [x] Floor traps placed
   anew every game (scripts/systems/captive_traps.gd): 6 broken-glass patches (crunch; crouch to cross quietly), 4
   buckets (kick = clang, falls over), 10 invisible loose boards (creak unless crouching); all send noise to him.
3a. [x] Escalation per night: each catch he patrols faster (+12 %), hears farther (+15 %), chases a little faster
   (capped just under the player's sprint); the last night more so.
3. **Escalation per night**: night 1 slow and quiet; each catch he gets faster, checks hiding spots, locks a route,
   puts a bear trap / bell somewhere; last night he is relentless and sings while he walks.
4. **Safe vs unsafe**: one room where he never enters (the lit bathroom?) to breathe, like Resident Evil save rooms.
5. **Earned scares, not random**: build -> silence -> burst -> cut (done for the catch). Add 3-4 scripted "presence"
   beats in the captive house: he is sitting in a chair you pass twice; the TV turns on by itself; a photo of you on the
   wall that was not there; his breathing behind a door you are about to open.
6. **Story in the house**: the missing people's belongings, notes, a voice recording; the player understands what
   happened by searching, which also keeps them searching longer (play time) under threat.
7. **Sound mix**: near-silence floor, his sounds loudest; heartbeat rises with proximity; music only for the chase.
8. **Body**: camera breathing faster near him, torch flicker when he is close, the hand trembling holding the key.

## My recommendations for the next steps (order)
1. Phone check now (Phase 1-4 fixes, PSX preset, grass, lines, torch, intro) - tells us what really runs on the POCO.
2. Finish the Gemini re-voice + barks (automatic, quota-limited), listen on the phone, keep the best takes.
3. Escalation per night + traps + footsteps through floors (Horror 1-3): biggest fear-per-hour gain, all code.
4. Third exit (the car) + story rooms + notes in the captive house: more play time with purpose.
5. Chacha's model / animation pass (CC0 animation library), then the baked-lighting proof for one floor.
6. Closed test with 12 testers (Play requirement) early, so feedback comes while we polish.

## Every session
### Phase 11 — Verification
- [ ] Full automated route + escape harness + intro capture; screenshots at 20:9; phone pass (fps, heat, logcat, touch).

### Phase 12 — Bug hunt (look for "low-quality" moments)
- [ ] Walk both houses with the torch: floating / sunk props, holes, z-fighting, wrong textures, light through walls,
      stuck spots, prompts that do nothing, props you walk through, animation pops, sounds that cut, text overflow.

### Phase 13 — Release prep (only when the user says)
- [ ] Keystore, package name, store texts / graphics, licences (Horror Item Pack on itch, supplied packs), closed test.
