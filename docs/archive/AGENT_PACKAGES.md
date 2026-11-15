# Agent work packages (2026-11-12)

Paste ONE package per agent. Each package runs its tasks in order without further steering.
Shared rules for every package (include them; they are repeated inside each package):
- Project: G:\Games For Playstore\the-uncle — THE UNCLE, a 30–40 min PS1-style psychological horror game (Chilla's
  Art style), Godot 4.7.2, Android first, paid, no ads. Developer: ABDUL MUEED LASHARY (Lashary Studio).
- Story: data/story.md (v3 "Family stays"; names: Arham, Chacha Nadeem, Dadi, 12 Briar Lane, Gulshan Enclave, Pakistan).
- Roles: docs/AGENT_ROLES.md. Never git commit/push/reset. Never edit files outside your package's list.
- Finish every task by appending 3–6 lines to the end of docs/NEXT_CHAT_HANDOFF.md: what you made, where, what is open.

---

## PACKAGE Q — Qoder (gameplay engineer; may run Godot, one process at a time)
```
Shared rules above apply (copy from docs/AGENT_PACKAGES.md). Before any engine run: `tasklist | findstr Godot`; wait if
one is running. Engine: C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe. Full-night check:
python tools/run_godot_check.py route res://debug_tools/c1_harness.tscn --timeout 1500 --args full
Do NOT edit 3D/visual files: assets/shaders/*, scripts/fx/psx_materials.gd, scripts/ui/psx_effects.gd,
scripts/systems/lighting_pass.gd, scripts/systems/perf_tuner.gd, scripts/world/*, scripts/characters/*,
scenes/environment/house.tscn.
Do these in order, running the full-night check after tasks 1, 3 and 6:
1. NOTES: place the 8 notes from data/notes.json as readable objects (their "where"/"stage"), using the existing note
   reader (scripts/lore/, game_manager). Apply fixes from docs/NOTES_REVIEW.md if that file exists.
2. CREDITS screen from the main menu: developer name + the exact credit lines at the end of docs/LICENSE_AUDIT.md.
3. CODE REVIEW FIXES: fix every high/medium item in docs/CODE_REVIEW_2.md that is in a file you may edit; list the rest.
4. ENDING B check: 3 catches in the captive house -> FAMILY STAYS epilogue -> end screen -> menu (harness mode).
5. CONTINUE check per story stage (save, quit, Continue): fix story_checkpoint.gd restores that land wrong.
6. ANDROID: if export templates exist, build a debug APK to build/the-uncle-debug.apk; else write what is missing.
7. UI fixes from docs/UI_PHONE_REVIEW.md that concern scripts/ui/pause_menu.gd, settings_menu.gd, mobile_controls.gd.
```

## PACKAGE L1 — Luna, chat 1 (writer + art direction, can see images; read-only except its own new files)
```
Shared rules above apply (copy from docs/AGENT_PACKAGES.md). Do NOT run anything. You may only CREATE these files:
docs/SET_DRESSING_PLAN.md, docs/UI_PHONE_REVIEW.md, docs/ROOM_STORY_DETAILS.md.
1. SET_DRESSING_PLAN.md: list supplied props under G:\Games For Playstore\TheUncle_Assets that fit a Pakistani
   middle-class home (exact paths), mark what is missing; for each room (porch, front yard, drawing/living room,
   dining, kitchen, stairs, upstairs hall, guest bedroom, Chacha's room, garden, cellar) using the screenshots in
   evidence/shots/ (look_*_psx.png, cellar_*.png): what reads as a generic American house, 3–6 props to add/swap
   (asset path + position), one story clue, what to remove. End with the top 15 changes ranked (effort S/M/L).
2. UI_PHONE_REVIEW.md: review evidence/shots/pause_*.png and menu_*.png for a 6-inch phone: readability, touch size
   (min 48 dp), overlap/clipping, how Urdu (longer, right-to-left) would fit. File, problem, severity, fix; top 5.
3. ROOM_STORY_DETAILS.md: for each room, 3 small details that change over the night (evening / after the police /
   after the blackout), each tied to a beat in data/story.md, each with an asset path or "needs sourcing".
```

## PACKAGE L2 — Luna, chat 2 (writer; read-only except its own new files)
```
Shared rules above apply (copy from docs/AGENT_PACKAGES.md). Do NOT run anything. You may only CREATE:
docs/VOICE_DIRECTION.md, docs/HINTS_AND_SUBTITLES.md, docs/ACHIEVEMENT_IDEAS.md.
1. VOICE_DIRECTION.md: for every spoken line in scripts/systems/story_quest_director.gd and captive_chapter.gd
   (search _say / _play_voice_line), a direction note for the voice actor in English and Urdu (emotion, pace,
   volume, what the character hides). Group by scene.
2. HINTS_AND_SUBTITLES.md: every place a first-time player could get stuck (use docs/PLAYTEST_CHECKLIST.md), and a
   diegetic hint for it (an inner-monologue line under 70 characters, English + Urdu), plus when it should appear
   (e.g. after 60 s without progress).
3. ACHIEVEMENT_IDEAS.md: 12 Google Play achievements that fit a 30–40 min story game without breaking the mood
   (e.g. "Ate everything Chacha served"), name + condition + Urdu name.
```

## PACKAGE G1 — Gemini, chat 1 (video/real-world research; read-only except its own new files)
```
Shared rules above apply (copy from docs/AGENT_PACKAGES.md). Do NOT edit existing files or run anything. Only CREATE:
docs/CODE_REVIEW_2.md, docs/PAKISTANI_HOME_REFERENCE.md.
1. CODE_REVIEW_2.md (skip if it already exists): review `git diff -- scripts/` for bugs (null refs, double-connected
   signals, tweens stopping while paused, timers firing after scene change, soft-locks, Android crashes):
   file:line, problem, fix, severity.
2. PAKISTANI_HOME_REFERENCE.md: real-world photos/videos (house tours, vlogs, real-estate) of Pakistani middle-class
   homes at night: per room, typical furniture, wall items, light fixtures (tube lights, energy savers), colours,
   floors, details (UPS batteries, water cooler, gas heater, prayer mat, calendar, family photos, shoe rack); source
   URLs + timestamps; end with the 20 objects that most read as "Pakistani home" at a glance.
```

## PACKAGE G2 — Gemini / Antigravity, chat 2 (marketing + audio research; read-only except its own new files)
```
Shared rules above apply (copy from docs/AGENT_PACKAGES.md). Do NOT edit existing files or run anything. Only CREATE:
docs/STORE_SCREENSHOTS_PLAN.md, docs/AUDIO_REFERENCE.md, docs/RELEASE_CHECKLIST.md.
1. STORE_SCREENSHOTS_PLAN.md (skip if it exists): 8 Play Store screenshots (scene, moment, angle, caption en+ur max
   6 words) + a 1024x500 feature-graphic idea.
2. AUDIO_REFERENCE.md: from gameplay videos of Chilla's Art games and real night recordings of Pakistani
   neighbourhoods (azaan far away, generator hum, dogs, motorbikes, rain on tin roofs): what plays in quiet moments,
   rough loudness, timing; video URLs + timestamps; list 10 sounds THE UNCLE should add, each with a CC0 source link.
3. RELEASE_CHECKLIST.md: everything needed for a paid Google Play release in 2026: developer account, content rating
   (violence/blood/fear), privacy policy for a game with no data collection, target API level, app bundle signing,
   store listing assets sizes, pricing in PKR/USD, closed testing requirements; each item with the official link.
```

## PACKAGE O — OpenCode (free model; read-only except its own new files)
```
Shared rules above apply (copy from docs/AGENT_PACKAGES.md). Do NOT edit existing files or run anything. Only CREATE:
docs/NOTES_REVIEW.md, docs/TEXT_CONSISTENCY.md.
1. NOTES_REVIEW.md: check data/notes.json against data/story.md: contradictions, over-explaining, wrong names,
   unnatural Urdu, notes over 60 words; corrected version per note (en + ur).
2. TEXT_CONSISTENCY.md: scan scripts/**/*.gd and data/i18n_ur.json for player-facing English strings without an Urdu
   entry, old names (Aarav, Shanti, Ravi, ALL-INDIA), and objectives over 90 characters; list file:line and the fix.
```

## PACKAGE A — Luna (free chat, high thinking): AUDIO DIRECTOR — music, ambience, positional sound, SFX
```
ROLE: You are the audio director and audio programmer of THE UNCLE, a 30–40 minute PS1-style psychological horror game
(Chilla's Art style), Godot 4.7.2 GL Compatibility, Android first, PAID, no ads. Developer: ABDUL MUEED LASHARY.
Folder: G:\Games For Playstore\the-uncle. You own the game's sound from now on: design it, source or generate it,
implement it, and measure it.

READ FIRST: README.md, docs/AGENT_ROLES.md, docs/ROADMAP.md (milestone M3 "It sounds finished"), data/story.md
(story v3; Pakistan; names Arham, Chacha Nadeem, Gulshan Enclave), the "Audio" sections near the end of
docs/NEXT_CHAT_HANDOFF.md (what was broken and fixed), docs/SOUND_SOURCES.md, docs/AUDIO_REFERENCE.md (if present),
docs/reference/stigmatized_property/FOR_THE_UNCLE.md (audio rules of the reference).

WHAT EXISTS (do not rebuild it, extend it):
- Buses (NEVER edit default_bus_layout.tres): Master (limiter), Ambient, Music, SFX, Voice, ReverbSend.
- The mix chain was fixed on 2026-11-11: no stacked compressors, no band-pass on Master, low-shelf gain is LINEAR.
  Do not re-add compressors/EQs to buses.
- data/audio_mix.json + scripts/audio/audio_mix.gd: every level in dB, read with AudioMix.db("key", default).
- scripts/audio/ambience_beds.gd: recorded beds that crossfade by area (outside / inside = roof above / cellar = y<-1)
  and rain. scripts/audio/actor_footsteps.gd: positional footsteps on Uncle/officer/stalker by distance walked.
- Player footsteps: player_controller.gd (_footstep_stream, surface by raycast). Doors: interactables/house_door.gd.
  Kitchen: systems/kitchen_appliances.gd. House-alive one-shots after the blackout: systems/horror_ambience.gd.
  Stings: fx/jumpscare_fx.gd (recorded layers). Synth ambience is OFF (audio_manager USE_SYNTH_AMBIENCE=false).
- Recorded assets: assets/audio/ambience/ (crickets, wind, rain, fs_* loops), assets/audio/foley/ (fs_* one-shots),
  assets/audio/sfx/{footsteps,impacts,doors}/. All CC0, levelled to -3 dBFS peak, licences in docs/ASSET_LICENSES.md.
- HOOK FOR YOU: if scripts/audio/audio_director.gd exists, story_quest_director.gd adds it as a child named
  "AudioDirector" and calls setup(director) (director has .player, .current_stage, .uncle_actor, .cellar_world).
  Put your whole system behind this file and new files in scripts/audio/.

FILES YOU MAY EDIT/CREATE: scripts/audio/* (new and existing), data/audio_mix.json, assets/audio/** (new files),
scripts/systems/horror_ambience.gd, scripts/systems/kitchen_appliances.gd (sound lines only),
scripts/interactables/house_door.gd (_play_door_audio only), scripts/cinematics/intro_director.gd (audio lines only),
docs/ASSET_LICENSES.md (append), docs/AUDIO_DESIGN.md (new), tools/* audio tools (new).
DO NOT EDIT: default_bus_layout.tres, scripts/systems/audio_manager.gd internals (call its public functions only),
scripts/systems/story_quest_director.gd (ask Claude via the handoff file if you need a new hook),
any visual/3D file, data/story.md. Never git commit. Keys only from environment variables, never in files.

LICENSING (hard rule, the game is sold): every sound and music file must allow commercial use without payment per
sale. OK: CC0 (Freesound CC0 via the developer's account/API key in env, OpenGameArt CC0, Kenney, FreePD/public
domain), ElevenLabs sound effects ONLY if the account is a paid plan (check; free tier = not allowed), your own
synthesis only as a last resort and never as a "fake" replacement for a real recording. NOT OK: Suno/Udio free tier,
CC-BY-NC, YouTube rips, anything "royalty-free" without a written licence. Record every file in
docs/ASSET_LICENSES.md (source URL, author, licence, date checked).

DESIGN RULES (Chilla's Art, see FOR_THE_UNCLE.md): calm play has NO continuous music: the beds are the soundtrack.
Music only at: main menu, the intro drive (radio), the two endings, and a low tension drone in the captive-house
chase. Silence is an instrument: keep Audio.silence_window() before reveals. One earned scare per act.
Every level goes in data/audio_mix.json.

TASKS (in order; measure after 3 and 6):
1. docs/AUDIO_DESIGN.md: the sound map of the whole night: per place (car interior/exterior on the forest road,
   porch, each room, upstairs, garden, cellar, captive house inside/outside) and per story stage: beds, positional
   sources, one-shots, music; target levels; what is missing.
2. POSITIONAL SOURCES (AudioStreamPlayer3D with real attenuation: unit_size, max_distance, attenuation model, and
   optionally an AudioEffect-free distance low-pass via attenuation_filter_cutoff_hz): the parked wagon's engine when
   the car is running in the intro/arrival (fs_alt_engine_idle_outside.ogg; inside the car fs_car_idle_interior.ogg)
   that fades as you walk away; the living-room TV (news / static) only near the TV; the fridge hum (exists); the
   clock (exists); rain on the tin/glass by window; a generator or UPS hum next door; distant azaan / motorbike /
   dogs far away outside (sparse, never on a loop you can recognise). Room tone per room (very low).
3. MUSIC: main menu theme, ending A theme, ending B theme, a captive-house tension drone that rises with the stalker's
   distance (state from scripts/enemy/guest_ai.gd: read only). Source CC0/commercial-OK music or generate it with a
   commercial-OK service; loop points clean; Music bus.
4. SFX GAPS: every interaction must have a synced recorded sound: stairs creaks on the real stairs, deadbolt, torch
   click, bed/sleep, eating at dinner (cutlery, plate), TV remote click, window latch, cellar drips, gate chain and
   winch in the captive house, items picked up, notes read (paper). List gaps first, then fill them.
5. VARIATION: no sound repeats the same take twice in a row (pick from 3–5 takes, small pitch range 0.95–1.05).
6. MEASURE: run the audio tour and measure, e.g.
   Godot --path . --windowed --position -12000,-12000 --resolution 640x360 --write-movie evidence/shots/audio_tour.avi
   --fixed-fps 30 res://debug_tools/c1_harness.tscn -- audiocheck qa-background > evidence/shots/audio_tour.log
   python tools/measure_audio.py evidence/shots/audio_tour.avi evidence/shots/audio_tour.log 30
   Targets: outside beds about -32 dBFS RMS, inside about -40, cellar about -52, footsteps about -20 loudest-100ms,
   doors near the player about -16, sting peak at the limiter, dialogue clearly above everything. Only ONE Godot
   process at a time (check `tasklist | findstr Godot` first; Qoder and Claude also use the engine).
7. Report at the end of docs/NEXT_CHAT_HANDOFF.md: files added/changed, every new sound with its licence, measured
   levels, and anything that needs a hook in story_quest_director.gd from Claude.
```

## PACKAGE C1 — Antigravity / Gemini (image generation, GEMINI_API_KEY in env): THE CELLAR TABLE ITEMS (images)
```
Project G:\Games For Playstore\the-uncle (THE UNCLE, PS1-style horror set in Pakistan; story data/story.md: the cellar
box holds the belongings of the missing residents and, under them, a photo of Arham from his mother's album).
Create ONLY new files under assets/textures/props/cellar/ plus a README.md there; append licences to
docs/ASSET_LICENSES.md ("generated with Gemini API, <model>, <date>"). Do not edit anything else, do not run Godot.
1. Find our characters' real look first: the player/Arham body and the Uncle textures under assets/characters/ and
   scripts/characters/player_body.gd (which texture the player uses). The photos MUST match these characters
   (face shape, hair, skin tone, clothes); no real person's likeness.
2. Generate, then downscale to PS1 density (nearest filter, max 256 px, slight print grain):
   a) photo_arham.png: a 10x15 cm family-album print of Arham at about 20, at home, slightly faded, white border,
      a small handwritten Urdu date on the back is NOT needed (front only).
   b) id_card_boy.png: a Pakistani school ID card for a 14-year-old boy (fictional school in Gulshan Enclave, fictional
      name, photo, Urdu + English text, every word spelled correctly; no real school or government logo).
   c) bus_pass.png: a fictional city bus pass (Gulshan Enclave route), woman's name, worn.
   d) box_label.png: a cardboard flap with a marker scrawl in Urdu "گھر والے" (family).
   Check every word of text in the images; regenerate if any letter is wrong.
3. README.md: for each file, the prompt used, model, size, and what it shows.
```

## PACKAGE C2 — Qoder (gameplay, may run Godot): THE CELLAR TABLE REVEAL (after C1's images exist)
```
Project G:\Games For Playstore\the-uncle. Same rules as PACKAGE Q (no commits, one Godot at a time, report in
docs/NEXT_CHAT_HANDOFF.md). You MAY edit for this task: scripts/systems/story_quest_director.gd (only _cellar_trap and
_enable_cellar_belongings) and scripts/world/cellar_world.gd (only _dress_room). Story beat: data/story.md section 3, act 4.
Goal: replace "press E on a box" with a real reveal on the workbench (cellar room, bench top y about -1.5, centre
(5.0, -1.5, -25.7), room floor y -2.4).
1. In cellar_world._dress_room: an OPEN cardboard box (supplied props box.glb / box2.glb from
   assets/interior/props; flaps open = add 2 thin flap planes using box_label.png on one) at one end of the bench, and
   the belongings laid out flat on the bench top beside it, real small objects, each with its texture from
   assets/textures/props/cellar/: a pair of school shoes (supplied shoe model if any under
   G:\Games For Playstore\TheUncle_Assets; otherwise the closest supplied model, never a plain box), the ID card
   (thin quad, id_card_boy.png), a steel bangle (TorusMesh, metal material), the bus pass (thin quad), and the photo
   of Arham (thin quad, photo_arham.png) partly under the others. All sitting exactly on the bench surface (raycast
   down, 2 mm offset), random small rotations, no floating.
2. Interaction "Look at the things" on the bench. On press: player frozen, camera (player.cine_follow or a Camera3D
   tween) does a slow close-up pan in 3 stops synced to the existing three lines in _cellar_trap
   (aarav_box_1_v3 shoes + ID, aarav_box_2_n2 bangle + bus pass, aarav_box_3 the photo, holding on the photo
   1.5 s), then the existing silence window, bulb flicker, creak and the captive blow exactly as now.
3. Verify with screenshots (add a harness mode in debug_tools/c1_harness.gd: open the cellar, shoot each of the 3
   camera stops and the bench from the room) and run the full-night route check.
```

## PACKAGE D1 — Antigravity (image generation): HOUSE WALL & PAPER IMAGES for set dressing
```
Project G:\Games For Playstore\the-uncle (THE UNCLE, PS1 horror, Pakistan; story data/story.md; room plan
docs/SET_DRESSING_PLAN.md; references docs/PAKISTANI_HOME_REFERENCE.md). Same method and rules as PACKAGE C1:
match our characters (assets/characters/, face_player.png for Arham; Uncle textures for Chacha), no real people,
check every word (Urdu especially), PS1 size (max 256 px, nearest), TRANSPARENT background around flat objects,
save to assets/textures/props/house/ + README.md, licences appended to docs/ASSET_LICENSES.md. Do not edit anything else.
Make: family_dadi.png (framed portrait of an old Pakistani grandmother, 1990s print), family_chacha_young.png (young
Chacha Nadeem, 1980s), family_parents.png (Arham's parents' wedding photo, faded), family_group.png (family on a roof
terrace, Arham as a boy), ayat_ul_kursi.png (framed calligraphy, gold on black velvet), calendar_urdu.png (Urdu
commercial wall calendar, month two years before the story, a red-circled date), flyer_missing.png (missing-person
flyer, Urdu + English, the 14-year-old boy from id_card_boy.png, police helpline fictional), colony_plaque.png
("Gulshan Enclave — Block C" bilingual stone/metal plaque), house_number_12.png (Urdu/English "12" plate).
```

## PACKAGE D2 — Qoder or Gemini (sourcing only, no engine): CC0 3D MODELS for a Pakistani home
```
Project G:\Games For Playstore\the-uncle. Find CC0 (or CC-BY with exact credit line) low-poly / PSX-style 3D models
(GLB/GLTF/FBX/OBJ, under 3k triangles, with textures) for: plastic water cooler with push tap, sheet-metal gas room
heater + red rubber hose, charpai (woven string bed), rehal (Quran stand), folded prayer mat, LPG gas cylinder,
two-burner table-top gas hob, steel dish rack, steel water tumbler/jug, ceiling fan (curved blades), fluorescent tube
light fitting, UPS box + battery, plastic chair (white monobloc), wooden almari/wardrobe. Sources: Poly Pizza (CC0
filter), Kenney, OpenGameArt CC0, Sketchfab (CC0 filter only), Quaternius. For each: page URL, licence quoted, author,
triangle count, download into its own folder under G:\Games For Playstore\TheUncle_Assets\Sourced_CC0\<name>\ (NOT into
the project), and list them in docs/MODEL_SOURCES.md. Skip anything without a clear licence. Do not edit the project.
```
