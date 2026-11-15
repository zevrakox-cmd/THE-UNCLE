# THE UNCLE — recorded SFX implementation and handoff

Baseline and sourcing: 14 November 2026. Implementation and final checks: 15 November 2026 (Asia/Karachi). Follows `docs/SOUND_AUDIT_AND_PLAN_2026-11-14.md`, written before implementation and expanded from exact pre-edit backups after the user approved wordless humming as SFX. Dated artifact filenames retain the baseline date.

## Result and boundaries

- **105 processed recording files**, **170 compatibility aliases**, **135 audited literal SFX resources**, **zero unmapped audited SFX paths**.
- New compressed audio: **4,419,655 bytes (4.21 MiB)**. All 44.1 kHz mono Vorbis q5. This is the new audio payload, not a measured final APK-size difference; old .tres files were required to remain.
- **19 loop edits**: measured integrated loudness -22.04 to -19.73 LUFS, centred around -20. The roof/outdoor rain's dynamics constrain its exact value.
- **86 one-shots**: decoded sample peaks -3.89 to -2.25 dBFS, around -3; Vorbis transient overshoot is measured after encoding, not assumed from PCM input.
- All new recordings are individually credited in `docs/ASSET_LICENSES.md`. A compact source-notice file is packaged at `assets/licenses/recorded_sfx_CC0.txt`; no Sonniss/non-CC0 source was needed.
- Old resources are retained. Protected cinematic, vehicle, phone, scene and project/export/bus source files were not edited by this work. Composed music and spoken dialogue were not replaced. No commit.

## Implementation

1. `scripts/audio/recorded_sfx.gd` lazily loads a finite, mutex-protected recording cache, returns independent stream instances/loop flags, exposes actual source metadata, and selects five real footstep takes without immediate repeats.
2. `scripts/audio/recorded_sfx_loader.gd` redirects only explicit legacy paths. This includes direct loads in protected cinematics, the prior AI door/wind assets, and missing packaged SFX aliases. It reads export `.remap` files and project remap pairs so converted binary `.res` paths are recognized before loader selection. A real binary-resource/remap fixture verifies this behavior without writing to the game package. Unrelated resources use Godot's normal loader. API contract: [Godot ResourceFormatLoader](https://docs.godotengine.org/en/stable/classes/class_resourceformatloader.html); remap-before-loader selection: [Godot resource loader source](https://github.com/godotengine/godot/blob/4.4/core/io/resource_loader.cpp).
3. AudioManager registers that loader before scene playback. Its boot/lazy generators and writers require **both** `OS.has_feature("editor")` and `Engine.is_editor_hint()`. Normal game runs from the editor executable also skip generation and package-directory creation. Exported/Android builds cannot enter those authoring paths.
4. Allowed live PCM constructors and empty generator placeholders now play recordings: footsteps/materials, Guest nonverbal cues, flashlight/recovery breath, gunshot/dry fire, jumpscares, story feedback, typewriter/phone ring, weather, water, kitchen actions, tutorial/UI, cutscene breath/wind/clock and landline crackle.
5. Sink and stove loops have dedicated positional players with explicit stop/free lifecycle. Dinner uses actual plate/spoon foley, chairs scrape, latches turn and shutting doors thud. Existing interaction/scare timing and noise/gameplay events remain.
6. PhoneUI's protected typed WAV field is given an empty compatibility sentinel **before** its ready/playback path. This skips its old waveform generator; its audio player's stream is replaced with the actual vibration recording before play. Imported notification audio and haptics retain their existing behavior. The actual PhoneUI path is exercised by the integration check.
7. Fixed an existing stinger fallback bug: a supplied stream was discarded in favour of the default. Explicit recordings now survive. Source-normalized scare playback has additional headroom; accessibility reduction and authored silence gates remain.
8. Known nonverbal vocal IDs prefer the curated CC0 catalog before old custom voice-folder overrides. Spoken override IDs retain their existing behavior. This avoids accidentally retaining an older breathing/cough/sigh source behind the replacement.
9. The primary outdoor wind and rain beds use real field recordings. The existing area crossfades and dialogue duck remain; the normalized rain has a -6 dB source trim to preserve its background balance. Chair scrape playback also has explicit headroom.

## Exhaustive old sound → recording → source/licence → usage table

Legacy identifiers, folders and caller references are kept explicit. These include compatibility-only effects; replacing their assets does not enable new random scares in the v3 story.

| Old synthesized sound / previous source | New recording file | Source / licence | Where it is used |
|---|---|---|---|
| `assets/audio/sfx/footsteps/footstep_wood_000.ogg`; `assets/audio/footstep.tres`; `assets/audio/footstep_wood.tres`; `assets/audio/amb_footstep_own.tres`; `assets/audio/footstep_thud.tres` | `assets/audio/real/footsteps/step_wood_0.ogg` | [SpliceSound](https://freesound.org/people/SpliceSound/sounds/148792/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd; scripts/systems/scare_scheduler.gd; scripts/systems/story_quest_director.gd |
| `assets/audio/sfx/footsteps/footstep_wood_001.ogg`; `assets/audio/footstep_b.tres`; `assets/audio/guest_thump.tres` | `assets/audio/real/footsteps/step_wood_1.ogg` | [SpliceSound](https://freesound.org/people/SpliceSound/sounds/148792/) — CC0 1.0 | scripts/ai/guest_vocalizer.gd; scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd; scripts/systems/story_quest_director.gd |
| `assets/audio/sfx/footsteps/footstep_wood_002.ogg` | `assets/audio/real/footsteps/step_wood_2.ogg` | [SpliceSound](https://freesound.org/people/SpliceSound/sounds/148792/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_wood_003.ogg` | `assets/audio/real/footsteps/step_wood_3.ogg` | [SpliceSound](https://freesound.org/people/SpliceSound/sounds/148792/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_wood_004.ogg` | `assets/audio/real/footsteps/step_wood_4.ogg` | [SpliceSound](https://freesound.org/people/SpliceSound/sounds/148792/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_carpet_000.ogg`; `assets/audio/footstep_carpet.tres` | `assets/audio/real/footsteps/step_carpet_0.ogg` | [daboy291](https://freesound.org/people/daboy291/sounds/138065/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_carpet_001.ogg` | `assets/audio/real/footsteps/step_carpet_1.ogg` | [daboy291](https://freesound.org/people/daboy291/sounds/138065/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_carpet_002.ogg` | `assets/audio/real/footsteps/step_carpet_2.ogg` | [daboy291](https://freesound.org/people/daboy291/sounds/138065/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_carpet_003.ogg` | `assets/audio/real/footsteps/step_carpet_3.ogg` | [daboy291](https://freesound.org/people/daboy291/sounds/138065/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_carpet_004.ogg` | `assets/audio/real/footsteps/step_carpet_4.ogg` | [daboy291](https://freesound.org/people/daboy291/sounds/138065/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_concrete_000.ogg`; `assets/audio/footstep_tile.tres` | `assets/audio/real/footsteps/step_concrete_0.ogg` | [sturmankin](https://freesound.org/people/sturmankin/sounds/272248/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_concrete_001.ogg` | `assets/audio/real/footsteps/step_concrete_1.ogg` | [sturmankin](https://freesound.org/people/sturmankin/sounds/272248/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_concrete_002.ogg` | `assets/audio/real/footsteps/step_concrete_2.ogg` | [sturmankin](https://freesound.org/people/sturmankin/sounds/272248/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_concrete_003.ogg` | `assets/audio/real/footsteps/step_concrete_3.ogg` | [sturmankin](https://freesound.org/people/sturmankin/sounds/272248/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_concrete_004.ogg` | `assets/audio/real/footsteps/step_concrete_4.ogg` | [sturmankin](https://freesound.org/people/sturmankin/sounds/272248/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_grass_000.ogg` | `assets/audio/real/footsteps/step_grass_0.ogg` | [Nox_Sound](https://freesound.org/people/Nox_Sound/sounds/556042/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_grass_001.ogg` | `assets/audio/real/footsteps/step_grass_1.ogg` | [Nox_Sound](https://freesound.org/people/Nox_Sound/sounds/556042/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_grass_002.ogg` | `assets/audio/real/footsteps/step_grass_2.ogg` | [Nox_Sound](https://freesound.org/people/Nox_Sound/sounds/556042/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_grass_003.ogg` | `assets/audio/real/footsteps/step_grass_3.ogg` | [Nox_Sound](https://freesound.org/people/Nox_Sound/sounds/556042/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/footsteps/footstep_grass_004.ogg` | `assets/audio/real/footsteps/step_grass_4.ogg` | [Nox_Sound](https://freesound.org/people/Nox_Sound/sounds/556042/) — CC0 1.0 | scripts/audio/actor_footsteps.gd; scripts/player/player_controller.gd; scripts/systems/audio_manager.gd |
| `assets/audio/frame_fall.tres`; `assets/audio/book_fall.tres`; StoryQuestDirector downstairs crash | `assets/audio/real/foley/wood_impact.ogg` | [Kenney](https://kenney.nl/assets/impact-sounds) — CC0 1.0 | StoryQuestDirector downstairs crash; scripts/ambient/random_events.gd |
| `assets/audio/bird_thud.tres` | `assets/audio/real/foley/body_impact.ogg` | [insanity54](https://freesound.org/people/insanity54/sounds/276600/) — CC0 1.0 | scripts/ambient/random_events.gd |
| `assets/audio/sfx/metal_clank.tres`; `assets/audio/stinger_b.tres`; `assets/audio/stinger.tres`; JumpscareVariants fallback and JumpScareFX fallback; recorded main layers retained | `assets/audio/real/impacts/metal_impact.ogg` | [Kenney](https://kenney.nl/assets/impact-sounds) — CC0 1.0 | JumpscareVariants fallback and JumpScareFX fallback; recorded main layers retained; scripts/systems/audio_manager.gd; scripts/systems/jumpscare_variants.gd; scripts/systems/story_quest_director.gd |
| `assets/audio/sfx/metal_ring.tres`; `assets/audio/chandelier_ring.tres` | `assets/audio/real/impacts/metal_ring.ogg` | [waheegle](https://freesound.org/people/waheegle/sounds/738634/) — CC0 1.0 | scripts/ambient/random_events.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/glass_clink.tres` | `assets/audio/real/impacts/glass_clink.ogg` | [sokworks](https://freesound.org/people/sokworks/sounds/868467/) — CC0 1.0 | scripts/fx/tube_light_fx.gd; scripts/systems/audio_manager.gd; scripts/systems/captive_traps.gd; scripts/systems/kitchen_appliances.gd; scripts/systems/story_quest_director.gd |
| `assets/audio/sfx/glass_ring.tres` | `assets/audio/real/impacts/glass_ring.ogg` | [Joshua_van_Zyl](https://freesound.org/people/Joshua_van_Zyl/sounds/763639/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/sfx/glass_break.tres`; `assets/audio/stinger_c.tres`; `assets/audio/stinger_glass_shatter.tres` | `assets/audio/real/impacts/glass_break.ogg` | [ElevatorFan2020](https://freesound.org/people/ElevatorFan2020/sounds/848285/) — CC0 1.0 | scripts/fx/tube_light_fx.gd; scripts/systems/audio_manager.gd; scripts/systems/captive_traps.gd; scripts/systems/jumpscare_variants.gd |
| `assets/audio/stinger_bone_crack.tres` | `assets/audio/real/impacts/bone_crack.ogg` | [kleanthism](https://freesound.org/people/kleanthism/sounds/145363/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/sfx/metal_scrape.tres`; `assets/audio/stinger_metal_scrape.tres`; `assets/audio/stinger_a.tres` | `assets/audio/real/impacts/metal_scrape.ogg` | [deerlord](https://freesound.org/people/deerlord/sounds/534850/) — CC0 1.0 | scripts/systems/audio_manager.gd; scripts/systems/jumpscare_variants.gd |
| `assets/audio/creak.tres`; `assets/audio/sfx/wood_floor.tres`; `assets/audio/amb_wood_creak.tres`; `assets/audio/house_settle.tres` | `assets/audio/real/doors/wood_creak_a.ogg` | [Rudmer_Rotteveel](https://freesound.org/people/Rudmer_Rotteveel/sounds/506664/) — CC0 1.0 | scripts/ambient/random_events.gd; scripts/systems/audio_manager.gd; scripts/systems/captive_traps.gd |
| `assets/audio/sfx/wood_door.tres`; `assets/audio/door_creak_open.tres`; `assets/audio/sfx/doors/door_creak_01.ogg`; `assets/audio/sfx/doors/door_creak_04.ogg`; `assets/audio/sfx/doors/door_creak_07.ogg`; `assets/audio/sfx/doors/door_creak_10.ogg` | `assets/audio/real/doors/door_creak_0.ogg` | [rambler52](https://freesound.org/people/rambler52/sounds/455320/) — CC0 1.0 | scripts/ambient/random_events.gd; scripts/interactables/house_door.gd; scripts/systems/audio_manager.gd; scripts/systems/horror_ambience.gd; scripts/systems/story_quest_director.gd |
| `assets/audio/amb_furniture_settle.tres`; `assets/audio/sfx/doors/door_creak_02.ogg`; `assets/audio/sfx/doors/door_creak_05.ogg`; `assets/audio/sfx/doors/door_creak_08.ogg`; `assets/audio/sfx/doors/door_creak_11.ogg` | `assets/audio/real/doors/door_creak_1.ogg` | [rambler52](https://freesound.org/people/rambler52/sounds/455321/) — CC0 1.0 | scripts/interactables/house_door.gd; scripts/systems/audio_manager.gd; scripts/systems/horror_ambience.gd |
| `assets/audio/sfx/doors/door_creak_03.ogg`; `assets/audio/sfx/doors/door_creak_06.ogg`; `assets/audio/sfx/doors/door_creak_09.ogg`; `assets/audio/sfx/doors/door_creak_12.ogg` | `assets/audio/real/doors/door_creak_2.ogg` | [rambler52](https://freesound.org/people/rambler52/sounds/455319/) — CC0 1.0 | scripts/interactables/house_door.gd; scripts/systems/horror_ambience.gd |
| `assets/audio/door_slam.tres`; `assets/audio/door_draft.tres`; GuestNavigation door break and StoryQuestDirector door shut | `assets/audio/real/doors/door_slam.ogg` | [kyles](https://freesound.org/people/kyles/sounds/637482/) — CC0 1.0 | GuestNavigation door break and StoryQuestDirector door shut; scripts/ambient/random_events.gd |
| `assets/audio/guest_door_jiggle.tres` | `assets/audio/real/doors/handle_rattle.ogg` | [_stubb](https://freesound.org/people/_stubb/sounds/406229/) — CC0 1.0 | scripts/ai/guest_vocalizer.gd |
| StoryQuestDirector police/firm knocks; existing three-knock timing retained | `assets/audio/real/doors/door_knock.ogg` | [Ligidium](https://freesound.org/people/Ligidium/sounds/193863/) — CC0 1.0 | StoryQuestDirector police/firm knocks; existing three-knock timing retained |
| Recorded cue available in catalog | `assets/audio/real/doors/doorbell.ogg` | [fabiopx](https://freesound.org/people/fabiopx/sounds/640766/) — CC0 1.0 | Compatibility catalog / material registry |
| `assets/audio/click.tres`; runtime flashlight, remote/TV/microwave buttons, light switch, radio and UI click | `assets/audio/real/ui/light_click.ogg` | [Breviceps](https://freesound.org/people/Breviceps/sounds/457037/) — CC0 1.0 | runtime flashlight, remote/TV/microwave buttons, light switch, radio and UI click; scripts/fx/tube_light_fx.gd; scripts/systems/kitchen_appliances.gd; scripts/systems/story_details.gd |
| `assets/audio/ending/type_click.tres`; `assets/audio/voice/ending_c_typeclick.tres`; runtime menu back and ending typewriter | `assets/audio/real/ui/type_click.ogg` | [cabled_mess](https://freesound.org/people/cabled_mess/sounds/360602/) — CC0 1.0 | runtime menu back and ending typewriter; scripts/systems/audio_manager.gd; scripts/systems/ending_sequences.gd |
| `assets/audio/stinger_phone_ring_loud.tres`; `assets/audio/ending/ring.tres`; `assets/audio/voice/ending_c_ring.tres` | `assets/audio/real/ui/phone_ring.ogg` | [oldbunny](https://freesound.org/people/oldbunny/sounds/431669/) — CC0 1.0 | scripts/systems/audio_manager.gd; scripts/systems/ending_sequences.gd |
| `assets/audio/stinger_tape_rewind.tres` | `assets/audio/real/ui/tape_rewind.ogg` | [kyles](https://freesound.org/people/kyles/sounds/452901/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/sfx/fabric_cloth.tres`; `assets/audio/spider_web.tres` | `assets/audio/real/foley/cloth_move.ogg` | [zazz.sound.design](https://freesound.org/people/zazz.sound.design/sounds/435293/) — CC0 1.0 | scripts/ambient/random_events.gd; scripts/fx/sleep_sequence.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/fabric_blanket.tres` | `assets/audio/real/foley/blanket_move.ogg` | [zazz.sound.design](https://freesound.org/people/zazz.sound.design/sounds/435289/) — CC0 1.0 | scripts/fx/sleep_sequence.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/fabric_paper.tres` | `assets/audio/real/foley/paper_move.ogg` | [StarTowerStudio](https://freesound.org/people/StarTowerStudio/sounds/426815/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/amb_rat_scratch.tres` | `assets/audio/real/foley/wood_scratch.ogg` | [Joao_Janz](https://freesound.org/people/Joao_Janz/sounds/477709/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/pipe_rattle.tres`; `assets/audio/amb_gear_turn.tres` | `assets/audio/real/foley/pipe_rattle.ogg` | [newagesoup](https://freesound.org/people/newagesoup/sounds/369134/) — CC0 1.0 | scripts/ambient/random_events.gd; scripts/systems/audio_manager.gd |
| `assets/audio/amb_pipes_rattle.tres` | `assets/audio/real/foley/pipe_rattle_loop.ogg` | [soundandmelodies](https://freesound.org/people/soundandmelodies/sounds/776188/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/radiator_hiss.tres` | `assets/audio/real/foley/radiator_hiss.ogg` | [flood-mix](https://freesound.org/people/flood-mix/sounds/413475/) — CC0 1.0 | scripts/ambient/random_events.gd |
| `assets/audio/drip.tres`; `assets/audio/sfx/water_drip.tres`; `assets/audio/stinger_drip_2.tres`; `assets/audio/amb_pipes_drip.tres` | `assets/audio/real/water/drip.ogg` | [xkeril](https://freesound.org/people/xkeril/sounds/609772/) — CC0 1.0 | scripts/ambient/captive_ambience.gd; scripts/ambient/water_drip.gd; scripts/systems/audio_manager.gd |
| `assets/audio/sfx/water_splash.tres` | `assets/audio/real/water/water_splash.ogg` | [qubodup](https://freesound.org/people/qubodup/sounds/867460/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/sfx/water_pour.tres` | `assets/audio/real/water/water_run.ogg` | [OwlStorm](https://freesound.org/people/OwlStorm/sounds/212177/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| Sink._play_water_loop; localized player stops and frees at end of wash | `assets/audio/real/water/water_loop.ogg` | [OwlStorm](https://freesound.org/people/OwlStorm/sounds/212177/) — CC0 1.0 | Sink._play_water_loop; localized player stops and frees at end of wash |
| `assets/audio/amb_water_stream.tres` | `assets/audio/real/water/stream_loop.ogg` | [kyles](https://freesound.org/people/kyles/sounds/454333/) — CC0 1.0 | scripts/cinematics/station_opening.gd; scripts/systems/audio_manager.gd |
| Recorded cue available in catalog | `assets/audio/real/water/flush.ogg` | [giddster](https://freesound.org/people/giddster/sounds/437346/) — CC0 1.0 | Compatibility catalog / material registry |
| Stove._play_cooking; localized player stops and frees when switched off | `assets/audio/real/appliances/gas_burner_loop.ogg` | [happy_boozer](https://freesound.org/people/happy_boozer/sounds/411532/) — CC0 1.0 | Stove._play_cooking; localized player stops and frees when switched off |
| `assets/audio/tv_flicker.tres`; `assets/audio/stinger_static_burst.tres` | `assets/audio/real/appliances/ignition.ogg` | [leosalom](https://freesound.org/people/leosalom/sounds/234882/) — CC0 1.0 | scripts/ambient/random_events.gd; scripts/fx/tube_light_fx.gd; scripts/systems/audio_manager.gd |
| `assets/audio/amb_fridge_drone.tres`; `assets/audio/amb_electric_hum.tres` | `assets/audio/real/appliances/fridge_loop.ogg` | [FOSSarts](https://freesound.org/people/FOSSarts/sounds/740088/) — CC0 1.0 | scripts/cinematics/station_opening.gd; scripts/fx/tube_light_fx.gd; scripts/systems/audio_manager.gd |
| `assets/audio/fridge_hum.tres` | `assets/audio/real/appliances/fridge_hum.ogg` | [FOSSarts](https://freesound.org/people/FOSSarts/sounds/740088/) — CC0 1.0 | scripts/ambient/random_events.gd |
| `assets/audio/amb_fan_hum.tres` | `assets/audio/real/appliances/fan_loop.ogg` | [greatsoundstube](https://freesound.org/people/greatsoundstube/sounds/630553/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/tv_static.tres` | `assets/audio/real/appliances/tv_static_loop.ogg` | [MieckevanHoek](https://freesound.org/people/MieckevanHoek/sounds/765159/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/radio_static.tres`; StoryQuestDirector TV power and LandlineCinematic crackle | `assets/audio/real/appliances/tv_static_burst.ogg` | [MieckevanHoek](https://freesound.org/people/MieckevanHoek/sounds/765159/) — CC0 1.0 | StoryQuestDirector TV power and LandlineCinematic crackle; scripts/ambient/random_events.gd |
| `assets/audio/amb_clock_parlor.tres`; `assets/audio/amb_clock_hall.tres`; `assets/audio/amb_clock_kitchen.tres`; `assets/audio/amb_clock_grandma.tres` | `assets/audio/real/appliances/clock_loop.ogg` | [modusmogulus](https://freesound.org/people/modusmogulus/sounds/790486/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/clock_tick_louder.tres`; Cutscenes._play_clock_tick | `assets/audio/real/appliances/clock_tick.ogg` | [modusmogulus](https://freesound.org/people/modusmogulus/sounds/790486/) — CC0 1.0 | Cutscenes._play_clock_tick; scripts/ambient/random_events.gd |
| `assets/audio/clock_chime.tres`; `assets/audio/stinger_clock_chime.tres` | `assets/audio/real/appliances/clock_chime.ogg` | [3bagbrew](https://freesound.org/people/3bagbrew/sounds/73351/) — CC0 1.0 | scripts/ambient/random_events.gd; scripts/systems/audio_manager.gd |
| `assets/audio/amb_rain_roof.tres`; `assets/audio/weather_rain_heavy.tres`; `assets/audio/ambience/rain_night.ogg`; AmbienceBeds primary outside rain; -6 dB source compensation preserves the existing quiet bed balance | `assets/audio/real/ambience/rain_outside_loop.ogg` | [FOSSarts](https://freesound.org/people/FOSSarts/sounds/789161/) — CC0 1.0 | AmbienceBeds primary outside rain; -6 dB source compensation preserves the existing quiet bed balance; scripts/ambient/weather.gd; scripts/systems/audio_manager.gd |
| `assets/audio/amb_rain_window.tres`; `assets/audio/weather_rain_light.tres` | `assets/audio/real/ambience/rain_window_loop.ogg` | [AderuMoro](https://freesound.org/people/AderuMoro/sounds/845591/) — CC0 1.0 | scripts/ambient/weather.gd; scripts/systems/audio_manager.gd |
| `assets/audio/wind.tres`; `assets/audio/weather_snow.tres`; `assets/audio/weather_fog.tres`; `assets/audio/amb_wind_trees.tres`; `assets/audio/ambience/wind_outside_a.mp3` | `assets/audio/real/ambience/wind_soft_loop.ogg` | [keirofinch](https://freesound.org/people/keirofinch/sounds/376534/) — CC0 1.0 | scripts/ambient/captive_ambience.gd; scripts/ambient/weather.gd; scripts/audio/ambience_beds.gd; scripts/systems/audio_manager.gd |
| `assets/audio/amb_wind_chimney.tres`; `assets/audio/weather_wind_storm.tres`; `assets/audio/ambience/wind_outside_b.mp3` | `assets/audio/real/ambience/wind_gust_loop.ogg` | [keirofinch](https://freesound.org/people/keirofinch/sounds/376534/) — CC0 1.0 | scripts/ambient/captive_ambience.gd; scripts/ambient/weather.gd; scripts/audio/ambience_beds.gd; scripts/systems/audio_manager.gd |
| `assets/audio/stinger_wind_gust_strong.tres`; `assets/audio/wind_voice.tres` | `assets/audio/real/ambience/wind_gust.ogg` | [keirofinch](https://freesound.org/people/keirofinch/sounds/376534/) — CC0 1.0 | scripts/ambient/random_events.gd; scripts/systems/audio_manager.gd |
| `assets/audio/ambient.tres`; AudioManager proximity-dread ambience builder | `assets/audio/real/ambience/room_tone_loop.ogg` | [IENBA](https://freesound.org/people/IENBA/sounds/761024/) — CC0 1.0 | AudioManager proximity-dread ambience builder; scripts/systems/audio_manager.gd |
| `assets/audio/weather_leaves.tres` | `assets/audio/real/ambience/leaves_loop.ogg` | [silencyo](https://freesound.org/people/silencyo/sounds/81793/) — CC0 1.0 | scripts/ambient/weather.gd |
| `assets/audio/leaf_tickle.tres` | `assets/audio/real/ambience/leaf_move.ogg` | [falcospizaetus](https://freesound.org/people/falcospizaetus/sounds/489932/) — CC0 1.0 | scripts/ambient/random_events.gd |
| `assets/audio/amb_wind_chimes.tres` | `assets/audio/real/ambience/wind_chimes_loop.ogg` | [giddster](https://freesound.org/people/giddster/sounds/437336/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/chandelier_sway.tres` | `assets/audio/real/ambience/wind_chime.ogg` | [Anthousai](https://freesound.org/people/Anthousai/sounds/398494/) — CC0 1.0 | scripts/ambient/random_events.gd |
| `assets/audio/weather_thunder.tres`; StoryQuestDirector lightning and weather thunder | `assets/audio/real/ambience/thunder.ogg` | [Fission9](https://freesound.org/people/Fission9/sounds/505113/) — CC0 1.0 | StoryQuestDirector lightning and weather thunder; scripts/ambient/weather.gd |
| `assets/audio/amb_dog_bark.tres`; `assets/audio/amb_dog_bark_far.tres` | `assets/audio/real/ambience/dog_distant.ogg` | [IENBA](https://freesound.org/people/IENBA/sounds/820267/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/amb_car_street.tres`; `assets/audio/amb_car_pass.tres` | `assets/audio/real/ambience/car_pass.ogg` | [Vsalmi](https://freesound.org/people/Vsalmi/sounds/715378/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/amb_voices_distant.tres` | `assets/audio/real/ambience/neighbours_loop.ogg` | [SpliceSound](https://freesound.org/people/SpliceSound/sounds/338114/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/cat_meow.tres`; `assets/audio/cat_meow_upstairs.tres` | `assets/audio/real/animals/cat_meow.ogg` | [Lukey1028](https://freesound.org/people/Lukey1028/sounds/732520/) — CC0 1.0 | scripts/ambient/random_events.gd |
| `assets/audio/cat_meow2.tres` | `assets/audio/real/animals/cat_meow_b.ogg` | [tuberatanka](https://freesound.org/people/tuberatanka/sounds/110010/) — CC0 1.0 | scripts/ambient/random_events.gd |
| `assets/audio/stinger_wolf_howl.tres` | `assets/audio/real/animals/wolf_howl.ogg` | [betchkal](https://freesound.org/people/betchkal/sounds/500646/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/stinger_rooster_crow.tres` | `assets/audio/real/animals/rooster.ogg` | [BenjaminNelan](https://freesound.org/people/BenjaminNelan/sounds/435507/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/guest_breath.tres`; `assets/audio/stinger_ghost_breath.tres`; `assets/audio/vocal/whispered_shh.tres`; `assets/audio/vocal/breathing.tres`; cutscene flashlight-off and ScareScheduler breath-behind SFX | `assets/audio/real/body/breath_guest.ogg` | [harleto](https://freesound.org/people/harleto/sounds/204469/) — CC0 1.0 | cutscene flashlight-off and ScareScheduler breath-behind SFX; scripts/ai/guest_vocalizer.gd; scripts/systems/audio_manager.gd |
| `assets/audio/amb_breath_own.tres` | `assets/audio/real/body/breath_player_loop.ogg` | [exe2be](https://freesound.org/people/exe2be/sounds/512741/) — CC0 1.0 | scripts/fx/sleep_sequence.gd; scripts/systems/audio_manager.gd |
| PlayerController recovery breath and cutscene hiding breath | `assets/audio/real/body/breath_player.ogg` | [exe2be](https://freesound.org/people/exe2be/sounds/512741/) — CC0 1.0 | PlayerController recovery breath and cutscene hiding breath |
| `assets/audio/heartbeat.tres`; `assets/audio/heart_rest.tres`; `assets/audio/heart_anxious.tres`; `assets/audio/heart_frantic.tres`; `assets/audio/stinger_heart_stop.tres` | `assets/audio/real/body/heart_beat.ogg` | [kathol](https://freesound.org/people/kathol/sounds/43621/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/amb_heartbeat_own.tres` | `assets/audio/real/body/heart_loop.ogg` | [kathol](https://freesound.org/people/kathol/sounds/43621/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/guest_weep.tres`; `assets/audio/vocal/weep.tres` | `assets/audio/real/body/weep.ogg` | [SnowFightStudios](https://freesound.org/people/SnowFightStudios/sounds/643669/) — CC0 1.0 | scripts/ai/guest_vocalizer.gd; scripts/systems/audio_manager.gd |
| `assets/audio/stinger_deep_groan.tres`; `assets/audio/vocal/growl.tres` | `assets/audio/real/body/groan.ogg` | [dvdiso](https://freesound.org/people/dvdiso/sounds/786286/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/guest_recognize.tres`; `assets/audio/vocal/gasp.tres` | `assets/audio/real/body/gasp.ogg` | [jawbutch](https://freesound.org/people/jawbutch/sounds/344407/) — CC0 1.0 | scripts/ai/guest_vocalizer.gd; scripts/systems/audio_manager.gd |
| `assets/audio/vocal/sigh.tres`; `assets/audio/vocal/sigh_long.tres` | `assets/audio/real/body/sigh.ogg` | [Drkvixn91](https://freesound.org/people/Drkvixn91/sounds/318081/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/vocal/cough.tres` | `assets/audio/real/body/cough.ogg` | [aldenroth2](https://freesound.org/people/aldenroth2/sounds/272029/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/vocal/laugh.tres` | `assets/audio/real/body/laugh.ogg` | [deleted_user_2104797](https://freesound.org/people/deleted_user_2104797/sounds/166140/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/child_laugh.tres`; `assets/audio/stinger_doll_laugh.tres` | `assets/audio/real/body/child_laugh.ogg` | [Teumova](https://freesound.org/people/Teumova/sounds/439666/) — CC0 1.0 | scripts/ambient/random_events.gd; scripts/systems/audio_manager.gd |
| `assets/audio/stinger_child_scream.tres` | `assets/audio/real/body/child_scream.ogg` | [onehugeeye](https://freesound.org/people/onehugeeye/sounds/511320/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/lullaby.tres` | `assets/audio/real/body/human_hum_loop.ogg` | [mahakush](https://freesound.org/people/mahakush/sounds/368817/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/vocal/long_low_hum.tres`; `assets/audio/vocal/stutter_hum.tres`; `assets/audio/vocal/hum_walk.tres`; `assets/audio/vocal/different_song.tres`; `assets/audio/vocal/hum.tres`; `assets/audio/vocal/sing.tres` | `assets/audio/real/body/human_hum.ogg` | [mahakush](https://freesound.org/people/mahakush/sounds/368817/) — CC0 1.0 | scripts/systems/audio_manager.gd |
| `assets/audio/vocal/tap.tres`; `assets/audio/vocal/tapping.tres`; runtime tutorial hint and menu hover; Guest finger-tapping IDs | `assets/audio/real/body/finger_tap.ogg` | [Kenney](https://kenney.nl/assets/impact-sounds) — CC0 1.0 | runtime tutorial hint and menu hover; Guest finger-tapping IDs; scripts/systems/audio_manager.gd |
| GunSystem._make_shot(true), preserving shots/ammunition/animation | `assets/audio/real/weapons/shotgun.ogg` | [ONgiaunbg](https://freesound.org/people/ONgiaunbg/sounds/687399/) — CC0 1.0 | GunSystem._make_shot(true), preserving shots/ammunition/animation |
| GunSystem._make_shot(false) | `assets/audio/real/weapons/dry_fire.ogg` | [serøutōnin--deprivəd](https://freesound.org/people/ser%C3%B8ut%C5%8Dnin--depriv%C9%99d/sounds/725402/) — CC0 1.0 | GunSystem._make_shot(false) |
| `assets/audio/sfx/wood_furniture.tres`; StoryQuestDirector._play_chair_slide_sfx | `assets/audio/real/foley/chair_scrape.ogg` | [Joao_Janz](https://freesound.org/people/Joao_Janz/sounds/485141/) — CC0 1.0 | StoryQuestDirector._play_chair_slide_sfx; scripts/systems/audio_manager.gd; scripts/systems/story_quest_director.gd |
| StoryQuestDirector dinner cutlery and DiningTable._play_clink | `assets/audio/real/foley/plate_clink.ogg` | [bilal.techie](https://freesound.org/people/bilal.techie/sounds/799630/) — CC0 1.0 | StoryQuestDirector dinner cutlery and DiningTable._play_clink |
| protected PhoneUI._buzz: AudioManager's insertion bridge skips synthesis and substitutes the recording | `assets/audio/real/ui/phone_vibrate.ogg` | [SpliceSound](https://freesound.org/people/SpliceSound/sounds/369839/) — CC0 1.0 | protected PhoneUI._buzz: AudioManager's insertion bridge skips synthesis and substitutes the recording |
| StoryQuestDirector latch and deadbolt actions | `assets/audio/real/doors/lock_turn.ogg` | [colinpoh](https://freesound.org/people/colinpoh/sounds/146348/) — CC0 1.0 | StoryQuestDirector latch and deadbolt actions |
| StoryQuestDirector oven/microwave completion cue | `assets/audio/real/appliances/oven_ping.ogg` | [LewisEmmott5](https://freesound.org/people/LewisEmmott5/sounds/732667/) — CC0 1.0 | StoryQuestDirector oven/microwave completion cue |

## Changed game code

- `scripts/ai/guest_navigation.gd`
- `scripts/ai/guest_vocalizer.gd`
- `scripts/ambient/random_events.gd`
- `scripts/ambient/water_drip.gd`
- `scripts/ambient/weather.gd`
- `scripts/audio/ambience_beds.gd`
- `scripts/audio/recorded_sfx.gd`
- `scripts/audio/recorded_sfx_loader.gd`
- `scripts/fx/jumpscare_fx.gd`
- `scripts/interactables/bathtub.gd`
- `scripts/interactables/dining_table.gd`
- `scripts/interactables/doorbell.gd`
- `scripts/interactables/faucet.gd`
- `scripts/interactables/light_switch.gd`
- `scripts/interactables/radio.gd`
- `scripts/interactables/sink.gd`
- `scripts/interactables/stove.gd`
- `scripts/interactables/toilet.gd`
- `scripts/player/gun_system.gd`
- `scripts/player/player_controller.gd`
- `scripts/systems/audio_manager.gd`
- `scripts/systems/ending_sequences.gd`
- `scripts/systems/jumpscare_variants.gd`
- `scripts/systems/scare_scheduler.gd`
- `scripts/systems/story_details.gd`
- `scripts/systems/story_quest_director.gd`
- `scripts/ui/chilla_ui.gd`
- `scripts/ui/tutorial_overlay.gd`
- `scripts/visual/cutscenes.gd`
- `scripts/visual/dream_sequences.gd`
- `scripts/visual/landline_cinematic.gd`

Authoring/audit tools: `tools/audit_soundscape.py`, `tools/build_recorded_sfx.py`, `tools/integrate_recorded_sfx.py`, `tools/report_recorded_sfx.py`. The integration script edits named functions; it is a migration aid, not a game startup step. Do not rerun a migration over later owner changes without reviewing its diff. Sources and exact source backups: `G:/Games For Playstore/_task_backups/real_sfx_20261114/`.

## Verification

- Project-aware compile/resource test: **PASS**, exit 0, runtime errors 0, timeout False; `evidence/shots/recorded_sfx.result.json`.
  Shutdown diagnostics (reported separately by the test wrapper): WARNING: 12 ObjectDB instances were leaked at exit (run with `--verbose` for details).; ERROR: 6 resources still in use at exit (run with --verbose for details).
- Required porch smoke: **PASS**, exit 0, runtime errors 0, timeout False; `evidence/shots/sfx.result.json`.
  The harness also logged 3 stuck walking waypoints, then reached the front-door threshold. Performance/draw warnings are present. Its runtime-error PASS does not establish flawless navigation, Android performance or full-game completion; those are outside this SFX pass.

- Import: permitted headless --import, exit 0; `evidence/recorded_sfx_import.log`. It also reported an existing non-audio house texture case warning; no protected texture/scene repair was attempted.
- The project-aware test proves every alias's source metadata (not just stream class), cached/uncached loads, binary export remaps, independent loop flags, no immediate step repeat, explicit stinger preservation, curated nonverbal precedence, actual protected PhoneUI playback and compilation of all changed game scripts.
- The targeted test's verbose shutdown diagnostics identify the six retained resources as existing music WAV streams (pulse_pad, breath_drone, glass_choir, calm_drone, tense_hum, panic_strings); these are outside the SFX source replacement. See `evidence/recorded_sfx_verbose_console.txt`. The porch smoke is reported independently above.
- A standalone --check-only of the autoload script could not resolve the project autoload identifier Tension. Compilation was therefore verified inside the initialized project; no unrelated autoload declaration was changed to mask that standalone-context limitation.
- One Godot instance at a time: task list checked before every import/check/smoke launch. The requested smoke uses the existing save/preferences-restoring wrapper.
- Reproducible commands: `python tools/run_godot_check.py recorded_sfx res://debug_tools/recorded_sfx_check.tscn --headless --timeout 120` and `python tools/run_godot_check.py sfx res://debug_tools/c1_harness.tscn --timeout 400 --args porch`. Check the Godot process list before either command.
- Preservation checks compare the 138 legacy audio resources/protected source and configuration files in `evidence/real_sfx_pre_smoke_hashes.json`; none changed during the checks. Protected scripts also match their task-start source backup. Pre-existing workspace modifications belong to their original owners and were not reverted. New audio hashes, channel/rate, unique footstep takes and credential absence were checked separately.

## Not replaced / remaining review

- **No targeted SFX path remains unmapped.** Retired generators remain as editor-only compatibility/authoring code in several scripts; keeping them is not a runtime synthetic fallback.
- Spoken voice families (`hello_repeat`, counting, muttered/whispered dialogue, character/TTS lines), musical scores, ending chords and musical dream beds remain outside scope. Their file-generation fallbacks are guarded where encountered; their content/rights were not reworked.
- Additional generator/UPS, motorcycle and azaan hooks are design gaps documented in the audit, not synthesized SFX substitutions. This pass did not add unsolicited scene sounds, new dialogue/religious performance, new scares or a second ambient stack.
- **Subjective listening/Android device acceptance remains unverified.** Numerical normalization, import, alias coverage and a desktop smoke test do not prove every take's dramatic fit, speaker intelligibility or absence of an audible loop seam. A proper headphones/speaker/Android tour remains the acceptance step before describing the sound as impressive or release-ready.

## Listening tour / exact review targets

1. Station: pump/motor/flow and fridge remain localized; phone vibration is brief, actual recorded, and does not mask a notification.
2. Porch/police: each knock is physical; door hinge, latch and shut are different; no prolonged creak after a completed door close.
3. Dinner/kitchen: chair scrape and plate/spoon foley are intimate; appliance/water loops stop cleanly and leave dialogue readable.
4. Blackout/garden/cellar: compare outside/inside/cellar perspectives, respect silence around reveals, avoid new bird/voice/music intrusions.
5. Captive chase: five material takes, stop-on-stop footsteps, believable breath position, no identical immediate sample, gate/chain clarity.
6. Scares/gun: impact has contrast without limiter-dependent loudness; test reduced scare intensity and small speakers.
7. Check every loop over at least three repetitions, in headphones and on Android, and every row's complete tail. Reject an unsuitable take rather than disguising it with more DSP.

Per-file measurements, durations, source descriptions and hashes: `docs/real_sfx_manifest_2026-11-14.json`.
