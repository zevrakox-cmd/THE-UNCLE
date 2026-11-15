# THE UNCLE — sound audit, sound identity and implementation plan

Date: **14 November 2026** (Asia/Karachi). **Baseline written before production audio/code changes.**
This document distinguishes verified source facts, the user's listening report, design decisions, and unverified listening judgments.
The complete machine-readable baseline is `docs/sound_audit_baseline_2026-11-14.json`.
The initial path-only count was 89 present / 27 missing SFX paths; the ledger was subsequently expanded from the exact pre-edit
source backup to include nonverbal vocal IDs and ending foley stored under voice directories. The user explicitly approved
wordless humming as SFX. All counts below use this expanded semantic scope, not the initial directory-only filter.

## 1. What this game is

The current authority is `data/story.md` **v3, “Family stays”**, corroborated by `README.md` and `StoryQuestDirector.StoryStage`.
Older v2 material (Uncle Ravi, survival-night structure, four endings and incidental supernatural effects) is retired story material,
although compatibility systems and their sound IDs still exist. Do not build the new sound identity around those obsolete beats.

THE UNCLE is a first-person PSX psychological horror game, Android first and PC, Godot 4.7.2 GL Compatibility, English and Urdu.
Arham visits his father's younger brother, Chacha Nadeem, at **12 Briar Lane, Gulshan Enclave**, for one night. Hospitality gradually
becomes confinement: petrol station/drive, porch and dinner, TV bulletin, food preparation and police visit, sleep and blackout,
the rain-soaked garden, the cellar and its box of victims' belongings, abduction, then escape from the abandoned family house.
The captive-house pursuit is the authored chase. There are two current endings. This pass changes no narrative, catch thresholds,
objectives, character dialogue, musical compositions, bus layout or gameplay rules.

The emotional arc is **ordinary and intimate → slightly wrong → isolated → discovered → hunted → bitter aftermath**.
Premium sound here means believable materials, clear perspective, precise timing, variation, and disciplined silence. Loudness,
constant drones and extra jump scares cannot substitute for those things. PSX visuals do not require crude or synthetic audio.

## 2. Evidence and limits

- The user reports the generated effects sound synthetic and cheap. Source inspection confirms sine/noise synthesis and empty
  AudioStreamGenerator placeholders; this is a verified implementation issue, not an invented listening review.
- Baseline: **101 present synthesized SFX resource paths**, **34 absent literal SFX paths**, plus dynamic templates.
  The per-path ledger below includes every discovered legacy SFX path, rather than only commonly used ones.
- **65 producer functions** construct AudioStreamWAV or AudioStreamGenerator in the inspected scripts (including music,
  voices, shared writers and protected scripts). Their individual ledger is below; a producer count is not a count of unique sounds.
- Existing `docs/AUDIO_REBUILD.md` explicitly says its earlier DSP rebuild was measured but not listened to. Its old measurements
  and the 12 November audio-tour numbers are historical evidence, not measurements of this replacement pass.
- No listening test of every shipped take or Android output has yet been established in this pass. Assets called “good” below
  have a useful verified source or architecture; that does not assert that every take has already passed subjective audition.
- Search metadata is preliminary. A candidate is not approved merely because its filename matches: verify licence, description,
  actual recording provenance, event content, edit, loudness and loop boundaries before integration.

## 3. What is good and should be preserved

1. The v3 story's scare budget, silence windows, slow domestic opening and restrained ending are a strong sound structure.
2. Recorded Freesound CC0 kitchen foley, real old-man breathing, dogs, clock, rain, lock, stick swing and body impact already exist.
3. Kenney CC0 material impacts and surface footsteps are explicitly reusable in this task. Keep surface distinction and take rotation.
4. `ambience_beds.gd` already crossfades outside/inside/cellar perspectives and ducks under dialogue. Improve its source material,
   preserving the existing area transitions instead of starting a second always-on ambient stack.
5. Actor footsteps already use travelled distance, five takes and no immediate repeat. Preserve synchronization and small pitch variation.
6. Appliances and TV have positional sources; use real mesh locations and existing action timing.
7. The existing bus and mix infrastructure is useful. The bus resource is protected; no duplicate compressors, EQ stacks or music layers.

## 4. What is bad, missing, or uncertain

| Finding | Evidence / impact | Required treatment |
|---|---|---|
| Synthetic footsteps, wood, water, heart, stingers, Guest breath/weep and ambient beds | PCM generators and legacy resource paths in the ledgers | Replace the source with real field/foley recordings; retain caller timing and spatial behavior. |
| Read-only package writes and expensive first-use generation | Audio._ensure_audio_files and lazy generators call DirAccess/ResourceSaver inside res:// | Every disk generator must be editor-only; exported/Android startup uses packaged assets and never generates missing fallbacks. |
| Missing lazy-generated resources | Every absent literal path listed below | Supply a packaged recorded alias; do not rely on a writable package or first encounter synthesis. |
| Empty stream-generator placeholders | Interactable producer rows marked empty | Replace silent placeholder streams with real action-specific clips and proper loop/stop lifecycle. |
| AI-generated “recorded” doors and wind | Liminal pack page explicitly says AI-generated; existing comments/licence ledger call these recorded | Do not use these as the new recordings. Replace active uses, retain originals, and add a dated correction to the licence ledger. |
| Legacy scripts bypass Audio registries | Cinematics, tube light, traps and sleep sequence load .tres directly | A whitelist resource redirect must also cover direct loads without editing protected scripts. Prove this in a loader test. |
| Runtime in-memory synthesis outside AudioManager | Producer ledger: gun, flashlight, jumpscares, cutscenes, effects and interactables | Replace allowed functions with recorded streams. Document protected producers that cannot be changed in this task. |
| Short repeated loops / monotonous repetition | Old 2–6 second synthesized weather and repetitive one-shot IDs | Use longer recorded ambience, crossfaded seams, discrete take pools and small pitch variation; never change intelligible speech pitch. |
| Harsh or oversized stingers | User report; historical limiter-ceiling measurement | Normalize source peaks with headroom, use physical impact/metal/air events, preserve authored silence and accessibility intensity. |
| Loop/non-loop flags can leak through shared resources | Callers duplicate or mutate loop flags with mixed stream types | Return independent alias resources and distinguish loop edits from one-shot edits. |
| Possible score-policy mismatch | story_soundscape currently layers stems outside the captive-house chase; older brief limits score | Document as a music-policy issue. Musical policy/content is outside this task, so do not silently rewrite it. |
| Pakistani-neighbourhood specificity incomplete | Existing audio design marks generator/UPS, motorbike and azaan unconfirmed | Generator/motorbike are optional grounded detail only after verification. No invented azaan or extra vocal/music content in this SFX pass. |
| Subjective quality not yet proven | No complete new listening tour exists | Keep the final report explicit about what was measured, smoke-tested, and still needs headphone/speaker/Android audition. |

Current Liminal source: https://liminal-space-dev.itch.io/free-horror-sfx-sounds (checked 14 November 2026; AI-generated disclosure,
CC0 sidebar plus custom pack redistribution wording). New replacements will not use this pack.

## 5. Sound direction by beat

| Beat | Required sound | Perspective, restraint and quality rule |
|---|---|---|
| Petrol station / fuel | Real transformer/fridge motor, pump-like motor, liquid flow, nozzle/latch; distant outdoor bed | Mechanical sources stay at their props. No added music. Existing protected interaction timing is retained. |
| Drive / arrival | Cabin engine, door seal/latch/slam, exterior engine and road | Keep cabin/exterior distinction. Vehicle implementation is protected; reuse usable recordings without editing vehicle scripts. |
| Porch / front door | Fingertip knuckles, latch, weighty wood hinge and subdued closing thud | A human-sized door, not a dungeon gate. Three deliberate police knocks remain distinct from a random impact. |
| Dinner | Small ceramic/cutlery contacts, chair scrape, cloth | Intimate and sparse; no chewing loop, no unrelated kitchen clang, no intrusion into Chacha's pauses. |
| TV / clock | Recorded CRT noise and mechanical clock tick | Localize to set/clock, soften through walls, never mask the bulletin. |
| Kitchen | Fridge door/compressor, microwave button/run/ping, container and dish handling, water | Each sound corresponds to an actual action. Stop loops when the device turns off. |
| Sleep / blackout | Bedding cloth, small switch/relay, loss of electrical beds | The removal of sound is the event. Preserve near-silence on waking. |
| Upstairs / garden | Dry timber steps/creaks inside; rain, wind, distant dogs outside | Quiet stretches and direction carry threat. No child screams/wolves/doll laughs added to authored scenes. |
| Cellar / box | Stone/wood steps, lock/chain, box, paper/photo, sparse drip; stick air and bodily impact | Extremely quiet room, precise close foley. Preserve silence at the photograph and the hard cut after the blow. |
| Captive house | Stalker footfalls, real strained breath, handle rattle, distant settlement, real gate/lock/winch | Threat has a real location. The player's own breath is close and restrained; never give false enemy-location cues. |
| Shotgun / dry fire | Real recorded blast and mechanical empty trigger | One physical report per shot with safe headroom; preserve ammunition, stagger and animation timing. |
| Scare cue | Short physical impact / scrape / glass / breath recording selected for the beat | No meme stings, oscillating bleeps, permanently looping hits or expanded scare budget. |
| Ending / UI | Real small typewriter/switch/confirmation foley where already used | Leave composed music and spoken lines unchanged. Final text must have room to land. |

## 6. Implementation plan (written before execution)

1. **Freeze the baseline:** inventory every legacy path, producer and existing library file; retain exact backups of touched source.
2. **Source deliberately:** prefer existing fit-for-purpose CC0 assets. Fill gaps with individually verified Freesound CC0 recordings;
   reject synthesized/AI-labelled candidates and unclear additional restrictions. Do not print or copy the API key.
3. **Build a compact recorded library:** `assets/audio/real/<category>/`, mono positional sources, 44.1 kHz Vorbis q5. Trim silence
   without cutting attacks/tails. One-shots target about -3 dBFS peak; sustained loops target about -20 LUFS. Use overlapping recorded
   end/start material for seamless loop edits. Measure the encoded result and keep sources/processing history in a manifest.
4. **Redirect safely:** introduce a whitelist AudioStream loader/catalog registered by AudioManager. Explicit legacy paths, including
   direct cinematic loads, resolve to recordings. Keep old .tres files byte-for-byte. Preserve public APIs and independent loop flags.
5. **Remove live SFX synthesis:** replace allowed in-memory constructors and silent placeholder generators; make all residual file
   generation editor-only. Retain music, dialogue, buses, narrative and protected files. Never turn dormant legacy effects into new scares.
6. **Integrate quality:** real doors/wind replace AI-generated active sources; retain current area crossfades, bus routing, action timing,
   per-material footsteps, no-repeat sampling and existing silence windows. Check that changing source loudness does not add clipping.
7. **Verify:** check no Godot_v4.7.2 process before each engine run; import, parse changed scripts, prove every alias resolves to an OGG
   recording with correct loop flags, and run the requested porch smoke test. Distinguish source-level checks from listening quality.
8. **Deliver:** per-file author/source/licence rows in ASSET_LICENSES; exhaustive old → new → source/licence → usage table, changed code,
   import/parse/smoke evidence, APK-size increase and explicit remaining protected/out-of-scope/audition gaps.

Acceptance: no synthesized SFX returned by a replaced ID, no package writes/generation in exported paths, no SCRIPT ERROR in the
required smoke test, old files preserved, all new files individually logged, no protected-file edits and no commit. A claim of
“impressive” also needs real listening on headphones, a small speaker and Android; a passing parser alone cannot establish that.

## 7. Exhaustive legacy SFX path ledger (baseline)

Music and dialogue are excluded from the replacement ledger; nonverbal vocal families are separately identified in the producer
ledger and remain subject to the original scope. Lullaby is listed because the task names that legacy cue explicitly.

| Legacy sound/resource | Baseline state | Where defined / loaded |
|---|---|---|
| `assets/audio/amb_breath_own.tres` | synthesized resource present; recorded replacement missing | `scripts/fx/sleep_sequence.gd:187`; `scripts/fx/sleep_sequence.gd:215`; `scripts/systems/audio_manager.gd:107` |
| `assets/audio/amb_car_pass.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:116` |
| `assets/audio/amb_car_street.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:90` |
| `assets/audio/amb_clock_grandma.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:113` |
| `assets/audio/amb_clock_hall.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:85` |
| `assets/audio/amb_clock_kitchen.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:86` |
| `assets/audio/amb_clock_parlor.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:84` |
| `assets/audio/amb_dog_bark.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:89` |
| `assets/audio/amb_dog_bark_far.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:115` |
| `assets/audio/amb_electric_hum.tres` | synthesized resource present; recorded replacement missing | `scripts/cinematics/station_opening.gd:170`; `scripts/cinematics/station_opening.gd:531`; `scripts/fx/tube_light_fx.gd:13`; `scripts/systems/audio_manager.gd:101` |
| `assets/audio/amb_fan_hum.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:111` |
| `assets/audio/amb_footstep_own.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:109` |
| `assets/audio/amb_fridge_drone.tres` | synthesized resource present; recorded replacement missing | `scripts/cinematics/station_opening.gd:171`; `scripts/systems/audio_manager.gd:112` |
| `assets/audio/amb_furniture_settle.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:92` |
| `assets/audio/amb_gear_turn.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:100` |
| `assets/audio/amb_heartbeat_own.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:108` |
| `assets/audio/amb_pipes_drip.tres` | synthesized resource present; recorded replacement missing | `scripts/ambient/captive_ambience.gd:11`; `scripts/systems/audio_manager.gd:91` |
| `assets/audio/amb_pipes_rattle.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:99` |
| `assets/audio/amb_rain_roof.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:82` |
| `assets/audio/amb_rain_window.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:103` |
| `assets/audio/amb_rat_scratch.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:87` |
| `assets/audio/amb_voices_distant.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:117` |
| `assets/audio/amb_water_stream.tres` | synthesized resource present; recorded replacement missing | `scripts/cinematics/station_opening.gd:532`; `scripts/systems/audio_manager.gd:105` |
| `assets/audio/amb_wind_chimes.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:93` |
| `assets/audio/amb_wind_chimney.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:83` |
| `assets/audio/amb_wind_trees.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:104` |
| `assets/audio/amb_wood_creak.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:88` |
| `assets/audio/ambient.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:22` |
| `assets/audio/bird_thud.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:60` |
| `assets/audio/book_fall.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:69` |
| `assets/audio/cat_meow.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:57` |
| `assets/audio/cat_meow2.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:64` |
| `assets/audio/cat_meow_upstairs.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:74` |
| `assets/audio/chandelier_ring.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:78` |
| `assets/audio/chandelier_sway.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:68` |
| `assets/audio/child_laugh.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:63` |
| `assets/audio/click.tres` | synthesized resource present; recorded replacement missing | `scripts/fx/tube_light_fx.gd:12`; `scripts/systems/kitchen_appliances.gd:255`; `scripts/systems/story_details.gd:107` |
| `assets/audio/clock_chime.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:72` |
| `assets/audio/clock_tick_louder.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:79` |
| `assets/audio/creak.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:26`; `scripts/systems/captive_traps.gd:16` |
| `assets/audio/door_creak_open.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:75` |
| `assets/audio/door_draft.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:67` |
| `assets/audio/door_slam.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:62` |
| `assets/audio/drip.tres` | synthesized resource present; recorded replacement missing | `scripts/ambient/water_drip.gd:12` |
| `assets/audio/ending/ring.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/audio_manager.gd:553` |
| `assets/audio/ending/type_click.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/audio_manager.gd:554` |
| `assets/audio/footstep.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:16` |
| `assets/audio/footstep_b.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:17` |
| `assets/audio/footstep_carpet.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:7066` |
| `assets/audio/footstep_thud.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/scare_scheduler.gd:1159` |
| `assets/audio/footstep_tile.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:7067` |
| `assets/audio/footstep_wood.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:7065`; `scripts/systems/story_quest_director.gd:4378` |
| `assets/audio/frame_fall.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:58` |
| `assets/audio/fridge_hum.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:76` |
| `assets/audio/guest_breath.tres` | synthesized resource present; recorded replacement missing | `scripts/ai/guest_vocalizer.gd:25` |
| `assets/audio/guest_door_jiggle.tres` | synthesized resource present; recorded replacement missing | `scripts/ai/guest_vocalizer.gd:28` |
| `assets/audio/guest_recognize.tres` | synthesized resource present; recorded replacement missing | `scripts/ai/guest_vocalizer.gd:29` |
| `assets/audio/guest_thump.tres` | synthesized resource present; recorded replacement missing | `scripts/ai/guest_vocalizer.gd:26`; `scripts/systems/story_quest_director.gd:3520`; `scripts/systems/story_quest_director.gd:3521` |
| `assets/audio/guest_weep.tres` | synthesized resource present; recorded replacement missing | `scripts/ai/guest_vocalizer.gd:27` |
| `assets/audio/heart_anxious.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:7105` |
| `assets/audio/heart_frantic.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:7106` |
| `assets/audio/heart_rest.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:7104` |
| `assets/audio/heartbeat.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:25` |
| `assets/audio/house_settle.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:73` |
| `assets/audio/leaf_tickle.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:65` |
| `assets/audio/lullaby.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:15` |
| `assets/audio/pipe_rattle.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:77` |
| `assets/audio/radiator_hiss.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:59` |
| `assets/audio/radio_static.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:61` |
| `assets/audio/sfx/fabric_blanket.tres` | synthesized resource present; recorded replacement missing | `scripts/fx/sleep_sequence.gd:140`; `scripts/fx/sleep_sequence.gd:172`; `scripts/fx/sleep_sequence.gd:280`; `scripts/systems/audio_manager.gd:38` |
| `assets/audio/sfx/fabric_cloth.tres` | synthesized resource present; recorded replacement missing | `scripts/fx/sleep_sequence.gd:157`; `scripts/fx/sleep_sequence.gd:183`; `scripts/systems/audio_manager.gd:36` |
| `assets/audio/sfx/fabric_paper.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:37` |
| `assets/audio/sfx/glass_break.tres` | synthesized resource present; recorded replacement missing | `scripts/fx/tube_light_fx.gd:10`; `scripts/systems/audio_manager.gd:34`; `scripts/systems/captive_traps.gd:12` |
| `assets/audio/sfx/glass_clink.tres` | synthesized resource present; recorded replacement missing | `scripts/fx/tube_light_fx.gd:407`; `scripts/systems/audio_manager.gd:33`; `scripts/systems/captive_traps.gd:13`; `scripts/systems/kitchen_appliances.gd:273`; `scripts/systems/story_quest_director.gd:3626`; `scripts/systems/story_quest_director.gd:3627` |
| `assets/audio/sfx/glass_ring.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:35` |
| `assets/audio/sfx/metal_clank.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:39`; `scripts/systems/story_quest_director.gd:3630`; `scripts/systems/story_quest_director.gd:3631` |
| `assets/audio/sfx/metal_ring.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:40` |
| `assets/audio/sfx/metal_scrape.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:41` |
| `assets/audio/sfx/water_drip.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:42` |
| `assets/audio/sfx/water_pour.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:44` |
| `assets/audio/sfx/water_splash.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:43` |
| `assets/audio/sfx/wood_door.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:31`; `scripts/systems/story_quest_director.gd:3612`; `scripts/systems/story_quest_director.gd:3613` |
| `assets/audio/sfx/wood_floor.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:30` |
| `assets/audio/sfx/wood_furniture.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:32`; `scripts/systems/story_quest_director.gd:3619`; `scripts/systems/story_quest_director.gd:3620` |
| `assets/audio/spider_web.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:71` |
| `assets/audio/stinger.tres` | synthesized resource present; recorded replacement missing | Packaged compatibility asset; no literal caller found |
| `assets/audio/stinger_a.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:18`; `scripts/systems/audio_manager.gd:19`; `scripts/systems/jumpscare_variants.gd:44` |
| `assets/audio/stinger_b.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:20`; `scripts/systems/jumpscare_variants.gd:45` |
| `assets/audio/stinger_bone_crack.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:186` |
| `assets/audio/stinger_c.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:21`; `scripts/systems/jumpscare_variants.gd:46` |
| `assets/audio/stinger_child_scream.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:193` |
| `assets/audio/stinger_clock_chime.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:188` |
| `assets/audio/stinger_deep_groan.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:194` |
| `assets/audio/stinger_doll_laugh.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:182` |
| `assets/audio/stinger_drip_2.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:184` |
| `assets/audio/stinger_ghost_breath.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:180` |
| `assets/audio/stinger_glass_shatter.tres` | synthesized resource present; recorded replacement missing | `scripts/fx/tube_light_fx.gd:9`; `scripts/systems/audio_manager.gd:192` |
| `assets/audio/stinger_heart_stop.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:189` |
| `assets/audio/stinger_metal_scrape.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:181` |
| `assets/audio/stinger_phone_ring_loud.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:191` |
| `assets/audio/stinger_rooster_crow.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/audio_manager.gd:198` |
| `assets/audio/stinger_static_burst.tres` | synthesized resource present; recorded replacement missing | `scripts/fx/tube_light_fx.gd:11`; `scripts/systems/audio_manager.gd:185` |
| `assets/audio/stinger_tape_rewind.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:190` |
| `assets/audio/stinger_wind_gust_strong.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:187` |
| `assets/audio/stinger_wolf_howl.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:183` |
| `assets/audio/tv_flicker.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:70` |
| `assets/audio/tv_static.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:24` |
| `assets/audio/vocal/breathing.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:562` |
| `assets/audio/vocal/cough.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:590` |
| `assets/audio/vocal/different_song.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:568` |
| `assets/audio/vocal/gasp.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:589` |
| `assets/audio/vocal/growl.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/audio_manager.gd:588` |
| `assets/audio/vocal/hum.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/audio_manager.gd:584` |
| `assets/audio/vocal/hum_walk.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:564` |
| `assets/audio/vocal/laugh.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/audio_manager.gd:592` |
| `assets/audio/vocal/long_low_hum.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:559` |
| `assets/audio/vocal/sigh.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:565` |
| `assets/audio/vocal/sigh_long.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:591` |
| `assets/audio/vocal/sing.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/audio_manager.gd:585` |
| `assets/audio/vocal/stutter_hum.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:560` |
| `assets/audio/vocal/tap.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:593` |
| `assets/audio/vocal/tapping.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:563` |
| `assets/audio/vocal/weep.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/audio_manager.gd:586` |
| `assets/audio/vocal/whispered_shh.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:561` |
| `assets/audio/voice/ending_c_ring.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/ending_sequences.gd:25` |
| `assets/audio/voice/ending_c_typeclick.tres` | file absent; generated lazily / missing packaged asset | `scripts/systems/ending_sequences.gd:26` |
| `assets/audio/weather_fog.tres` | synthesized resource present; recorded replacement missing | `scripts/ambient/weather.gd:32` |
| `assets/audio/weather_leaves.tres` | synthesized resource present; recorded replacement missing | `scripts/ambient/weather.gd:34` |
| `assets/audio/weather_rain_heavy.tres` | synthesized resource present; recorded replacement missing | `scripts/ambient/weather.gd:29` |
| `assets/audio/weather_rain_light.tres` | synthesized resource present; recorded replacement missing | `scripts/ambient/weather.gd:28` |
| `assets/audio/weather_snow.tres` | synthesized resource present; recorded replacement missing | `scripts/ambient/weather.gd:31` |
| `assets/audio/weather_thunder.tres` | synthesized resource present; recorded replacement missing | `scripts/ambient/weather.gd:33` |
| `assets/audio/weather_wind_storm.tres` | synthesized resource present; recorded replacement missing | `scripts/ambient/weather.gd:30` |
| `assets/audio/wind.tres` | synthesized resource present; recorded replacement missing | `scripts/systems/audio_manager.gd:23` |
| `assets/audio/wind_voice.tres` | file absent; generated lazily / missing packaged asset | `scripts/ambient/random_events.gd:66` |

## 8. Exhaustive runtime producer ledger (baseline)

| Script/function | Scope | Finding / action |
|---|---|---|
| `scripts/ai/guest_navigation.gd:603` — `_gen_break_door_stream` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ai/guest_vocalizer.gd:269` — `_save_wav` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:368` — `_ensure_cat_meow` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:436` — `_ensure_frame_fall` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:544` — `_ensure_radiator_hiss` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:629` — `_ensure_bird_thud` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:701` — `_ensure_radio_static` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:770` — `_ensure_door_slam` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:824` — `_ensure_child_laugh` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:964` — `_ensure_cat_meow2` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1016` — `_ensure_leaf_tickle` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1088` — `_ensure_wind_voice` | music / vocal review (scope must be distinguished) | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1151` — `_ensure_door_draft` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1225` — `_ensure_chandelier_sway` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1304` — `_ensure_book_fall` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1357` — `_ensure_tv_flicker` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1436` — `_ensure_spider_web` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1501` — `_ensure_clock_chime` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1554` — `_ensure_house_settle` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1614` — `_ensure_cat_meow_upstairs` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1688` — `_ensure_door_creak_open` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1750` — `_ensure_fridge_hum` | music / vocal review (scope must be distinguished) | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1815` — `_ensure_pipe_rattle` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1869` — `_ensure_chandelier_ring` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/random_events.gd:1926` — `_ensure_clock_tick_louder` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/water_drip.gd:44` — `_ensure_drip_wav` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ambient/weather.gd:568` — `_build_loop_wav` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/fx/jumpscare_fx.gd:26` — `_make_sting` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/interactables/bathtub.gd:29` — `_play_drip` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/interactables/dining_table.gd:54` — `_play_clink` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/interactables/doorbell.gd:29` — `_play_ding_dong` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/interactables/faucet.gd:15` — `interact` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/interactables/light_switch.gd:41` — `_make_click_stream` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/interactables/radio.gd:43` — `interact` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/interactables/sink.gd:30` — `_stop_water` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/interactables/sink.gd:42` — `_play_water_loop` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/interactables/stove.gd:83` — `_play_cooking` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/interactables/toilet.gd:24` — `_play_flush` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/player/gun_system.gd:283` — `_make_shot` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/player/player_controller.gd:900` — `_play_flashlight_click_sfx` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/player/player_controller.gd:1652` — `_play_heavy_breath` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/audio_manager.gd:1430` — `_get_voice_stream` | music / vocal review (scope must be distinguished) | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/audio_manager.gd:2380` — `_save_wav` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/audio_manager.gd:4780` — `_build_dread_drone_stream` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/audio_manager.gd:7638` — `_generate_voice_clip` | music / vocal review (scope must be distinguished) | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/ending_sequences.gd:1005` — `_ensure_chord` | music / vocal review (scope must be distinguished) | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/ending_sequences.gd:1037` — `_ensure_whisper` | music / vocal review (scope must be distinguished) | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/ending_sequences.gd:1067` — `_ensure_phone_ring` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/ending_sequences.gd:1104` — `_ensure_typewriter_click` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/jumpscare_variants.gd:293` — `_play_procedural_stinger` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/systems/scare_scheduler.gd:1195` — `_ensure_footstep_thud` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/scare_scheduler.gd:1448` — `_ensure_whisper_behind_stream` | music / vocal review (scope must be distinguished) | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/story_details.gd:430` — `_ensure_click_wav` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/systems/story_quest_director.gd:3636` — `_play_audio_tone` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ui/chilla_ui.gd:22` — `_ui_stream` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ui/phone_ui.gd:1440` — `_make_buzz` | PROTECTED — no edit | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/ui/tutorial_overlay.gd:328` — `_build_audio` | SFX/runtime producer | Empty generator in this function; real playback required |
| `scripts/visual/cutscenes.gd:254` — `_run_first_flashlight_off` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/visual/cutscenes.gd:325` — `_run_first_hide` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/visual/cutscenes.gd:388` — `_run_first_ending_card` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/visual/cutscenes.gd:467` — `_play_clock_tick` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/visual/cutscenes.gd:512` — `_run_first_outside_glance` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/visual/dream_sequences.gd:506` — `_ensure_dream_voice` | music / vocal review (scope must be distinguished) | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/visual/dream_sequences.gd:545` — `_ensure_dream_bed` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |
| `scripts/visual/landline_cinematic.gd:116` — `_play_crackle` | SFX/runtime producer | PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue |

## 9. Existing library, every file (baseline)

These are reusable candidates, not a blanket subjective approval. Every newly processed output gets its own licence entry.

| Existing file | Bytes | Finding |
|---|---|---|
| `assets/audio/ambience/crickets_night.ogg` | 294369 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/fs_alt_clock_tick_short.ogg` | 88912 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/fs_alt_engine_idle_outside.ogg` | 131709 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/fs_alt_tv_static_loop.ogg` | 62755 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/fs_car_idle_interior.ogg` | 318474 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/fs_clock_tick_loop.ogg` | 100882 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/fs_dogs_distant.ogg` | 187428 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/fs_fridge_hum.ogg` | 506366 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/fs_old_man_breathing.ogg` | 216926 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/fs_rain_window_interior.ogg` | 3092415 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/fs_tv_static.ogg` | 181937 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/rain_night.ogg` | 2752869 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ambience/wind_outside_a.mp3` | 881893 | AI-generated pack: reject as a real recording |
| `assets/audio/ambience/wind_outside_b.mp3` | 881893 | AI-generated pack: reject as a real recording |
| `assets/audio/foley/fs_alt_body_hits.ogg` | 165498 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_alt_fridge_door.ogg` | 120683 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_alt_light_switch_modern.ogg` | 12702 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_alt_padlock_chain_sequence.ogg` | 507985 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_alt_padlock_clang.ogg` | 10153 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_alt_stick_swing.ogg` | 18133 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_alt_wood_creak_single.ogg` | 24362 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_body_hit.ogg` | 12933 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_car_door.ogg` | 121075 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_fridge_door.ogg` | 48171 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_light_switch.ogg` | 20007 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_microwave_door.ogg` | 154990 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_microwave_ping.ogg` | 7764 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_microwave_run.ogg` | 222232 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_padlock_drop.ogg` | 19955 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_padlock_unlock.ogg` | 102685 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_stairs_creak_climb.ogg` | 481955 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/foley/fs_stick_swing.ogg` | 14832 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/doors/door_creak_01.ogg` | 43541 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_02.ogg` | 60246 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_03.ogg` | 99280 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_04.ogg` | 47860 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_05.ogg` | 28107 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_06.ogg` | 23117 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_07.ogg` | 27845 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_08.ogg` | 98866 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_09.ogg` | 138608 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_10.ogg` | 116803 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_11.ogg` | 23963 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/doors/door_creak_12.ogg` | 23771 | AI-generated pack: reject as a real recording |
| `assets/audio/sfx/footsteps/footstep_carpet_000.ogg` | 6353 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_carpet_001.ogg` | 6411 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_carpet_002.ogg` | 6411 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_carpet_003.ogg` | 6301 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_carpet_004.ogg` | 6301 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_concrete_000.ogg` | 5808 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_concrete_001.ogg` | 6308 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_concrete_002.ogg` | 6255 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_concrete_003.ogg` | 5805 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_concrete_004.ogg` | 5912 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_grass_000.ogg` | 8290 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_grass_001.ogg` | 8313 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_grass_002.ogg` | 8278 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_grass_003.ogg` | 8129 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_grass_004.ogg` | 7800 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_wood_000.ogg` | 5949 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_wood_001.ogg` | 5929 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_wood_002.ogg` | 5895 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_wood_003.ogg` | 6207 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/footsteps/footstep_wood_004.ogg` | 5799 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactGeneric_light_000.ogg` | 5827 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactGeneric_light_001.ogg` | 5636 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactGeneric_light_002.ogg` | 5795 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactGeneric_light_003.ogg` | 5792 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactGeneric_light_004.ogg` | 5747 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactGlass_heavy_000.ogg` | 7403 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactGlass_heavy_001.ogg` | 8946 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactGlass_heavy_002.ogg` | 7661 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactGlass_heavy_003.ogg` | 6956 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactGlass_heavy_004.ogg` | 8300 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactMetal_heavy_000.ogg` | 6110 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactMetal_heavy_001.ogg` | 7279 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactMetal_heavy_002.ogg` | 5634 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactMetal_heavy_003.ogg` | 6209 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactMetal_heavy_004.ogg` | 5788 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactMetal_medium_000.ogg` | 7117 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactMetal_medium_001.ogg` | 6151 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactMetal_medium_002.ogg` | 5857 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactMetal_medium_003.ogg` | 6964 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactMetal_medium_004.ogg` | 5744 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactPlank_medium_000.ogg` | 12016 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactPlank_medium_001.ogg` | 12082 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactPlank_medium_002.ogg` | 12313 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactPlank_medium_003.ogg` | 12138 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactPlank_medium_004.ogg` | 12084 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactPunch_heavy_000.ogg` | 11617 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactPunch_heavy_001.ogg` | 10861 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactPunch_heavy_002.ogg` | 9025 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactPunch_heavy_003.ogg` | 10029 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactPunch_heavy_004.ogg` | 10452 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactSoft_heavy_000.ogg` | 6570 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactSoft_heavy_001.ogg` | 6689 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactSoft_heavy_002.ogg` | 6749 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactSoft_heavy_003.ogg` | 6665 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactSoft_heavy_004.ogg` | 6478 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_heavy_000.ogg` | 6233 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_heavy_001.ogg` | 6239 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_heavy_002.ogg` | 6146 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_heavy_003.ogg` | 6181 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_heavy_004.ogg` | 6253 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_light_000.ogg` | 6343 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_light_001.ogg` | 6373 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_light_002.ogg` | 6366 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_light_003.ogg` | 6381 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_light_004.ogg` | 6395 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_medium_000.ogg` | 6575 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_medium_001.ogg` | 6555 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_medium_002.ogg` | 6607 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_medium_003.ogg` | 6598 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/sfx/impacts/impactWood_medium_004.ogg` | 6481 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/back_001.wav` | 6094 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/back_002.wav` | 8142 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/click_001.wav` | 10190 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/click_002.wav` | 1102 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/click_003.wav` | 1742 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/close_001.wav` | 13134 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/confirmation_001.wav` | 26062 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/confirmation_002.wav` | 49614 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/glitch_001.wav` | 4430 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/open_001.wav` | 13134 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/scratch_001.wav` | 14286 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/switch_001.wav` | 109390 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/switch_002.wav` | 109390 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/tick_001.wav` | 4046 | existing licensed library / recording: retain or reuse after edit/measurement |
| `assets/audio/ui/tick_002.wav` | 2126 | existing licensed library / recording: retain or reuse after edit/measurement |

## 10. Execution record

Audit and plan complete before production implementation. Replacement and validation results will be recorded in `docs/REAL_SFX_REPLACEMENT_2026-11-14.md`.
