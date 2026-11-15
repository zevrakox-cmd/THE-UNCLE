# Voice and horror audio handoff — 15 November 2026

## Game and audit

THE UNCLE is a Pakistani first-person PSX horror game for PC and Android. Noor-ul-Arafat Lashary Baloch (everyday name Noor, age 22) visits Chachu Nadeem in Gulshan Enclave. Ordinary family warmth becomes a threat, followed by captivity and escape. Audio should establish a believable petrol station, night road and lived-in house; leave space around dialogue and reveals; and make the Guest's weight, distance and movement readable. Fear should come from contrast, physical detail and silence as well as stingers.

The exhaustive original SFX audit, plan, source/usage table and remaining listening checklist are in [REAL_SFX_REPLACEMENT_2026-11-14.md](REAL_SFX_REPLACEMENT_2026-11-14.md). This follow-up found light socked footsteps where heavy boots were requested, shared scare/item samples, weak synthesized voice-ID fallbacks, a flat illustrated TV presenter, and car/forest sources needing better provenance and variation. Existing licensed door recordings, material-aware footsteps, positional player pools, subtitle routing and independent language settings were useful and retained.

## Plan followed

1. Inventory the main 55 lines and 18 barks, then trace dynamic voice IDs and ambient whispers. Preserve internal stems and story facts.
2. Back up English, Urdu and raw fallback takes outside the project before replacement; record hashes. Rewrite situational dialogue with an individual delivery direction and matching Urdu.
3. Use one fixed voice per role, stage outside the game, align/trim takes, then publish through voice_pacing. Process actual device speech separately.
4. Enhance recordings for heavy actor footsteps, slow doors, long metal tails, bookcase/wheel actions, car and night ambience. Keep short dry item sounds distinct.
5. Verify packaged aliases, language caches, import, compilation and station flow. Follow with in-game listening and Android review.

## Delivered audio and identity

- **204 directed masters**: 128 English and 76 Urdu corrections/new legacy takes. **335 runtime Vorbis files** plus **142 raw fallback files** replaced; older English voice-set slots resolve to the same current performances. Both English and Urdu TV bulletins now use verified new Schedar takes.
- Noor uses Achird; Chachu Nadeem uses Orus; Farhan uses Charon; the attendant uses Algenib; FM newsreader uses Rasalgethi; TV anchor uses Schedar; unknown landline caller uses Alnilam. Gemini was used; ElevenLabs' available free subscription was unsuitable for commercial output. No cloning. Individual model/source/hash details are in the voice manifest.
- Radio/TV use 150–6000 Hz speaker shaping; landline calls use 300–3400 Hz. Radio adds a faint credited recorded static bed and physical tuning click. In-person Farhan and Noor's own phone-side remarks remain direct speech.
- Full identity: **Noor-ul-Arafat Lashary Baloch / نور العرفات لاشاری بلوچ**. Everyday **Noor / نور**; family address **Chachu / چاچو**. Text presentation migrates old saved names, while `aarav_*` stems and the `chacha` thread ID stay compatible. See [CHARACTER_IDENTITY.md](CHARACTER_IDENTITY.md).
- The 55 older cue IDs now have packaged EN/UR speech: 48 legacy dialogue/ending IDs plus seven ambient whispers/counting/hello cues. These had no packaged spoken takes at the checked paths. Five unused character-formant IDs have no gameplay callers; no new story lines were invented for them.
- Old/new listening page: `evidence/voice_rewrite/index.html` (204 sections, 350 players). Older missing cues are explicitly marked; the page does not invent an old recording. Automated ASR alignment is not pronunciation or acting approval.
- Original assets remain outside the project in `TheUncle_Assets/voice_backup_en_2026-11-15`, `voice_backup_ur_2026-11-15`, and `voice_backup_raw_2026-11-15`. New clean masters and session diagnostics remain in `TheUncle_Assets/voice_rewrite_20261115`.

## Enhanced recordings and use

Every path below is under `assets/audio/real/horror/`. All are recording derivatives, mono 44.1 kHz Vorbis q5; file-level source, processing, decoded peaks and hashes are in [horror_sfx_manifest_2026-11-15.json](horror_sfx_manifest_2026-11-15.json). Each is credited in ASSET_LICENSES.md and GAME_CREDITS.txt. Three unique door recordings yield four variants; these are not four separate performances.

| Old cue / issue | New recording file | Source / licence | Use |
|---|---|---|---|
| ActorFootsteps wood pool → Chachu / Guest | `assets/audio/real/horror/actor_boot_0.ogg` | [Stefan021](https://freesound.org/people/Stefan021/sounds/798870/) — CC0 1.0 | ActorFootsteps (both story houses) |
| ActorFootsteps wood pool → Chachu / Guest | `assets/audio/real/horror/actor_boot_1.ogg` | [Stefan021](https://freesound.org/people/Stefan021/sounds/798870/) — CC0 1.0 | ActorFootsteps (both story houses) |
| ActorFootsteps wood pool → Chachu / Guest | `assets/audio/real/horror/actor_boot_2.ogg` | [Stefan021](https://freesound.org/people/Stefan021/sounds/798870/) — CC0 1.0 | ActorFootsteps (both story houses) |
| ActorFootsteps wood pool → Chachu / Guest | `assets/audio/real/horror/actor_boot_3.ogg` | [Stefan021](https://freesound.org/people/Stefan021/sounds/798870/) — CC0 1.0 | ActorFootsteps (both story houses) |
| ActorFootsteps wood pool → Chachu / Guest | `assets/audio/real/horror/actor_boot_4.ogg` | [Stefan021](https://freesound.org/people/Stefan021/sounds/798870/) — CC0 1.0 | ActorFootsteps (both story houses) |
| SecretRoom unlock cue | `assets/audio/real/horror/bookcase.ogg` | [Vrymaa](https://freesound.org/people/Vrymaa/sounds/802694/) — CC0 1.0 | SecretRoom._pull_book (grinding bookcase) |
| SecretRoom cursor cue | `assets/audio/real/horror/dial.ogg` | [jzielke011](https://freesound.org/people/jzielke011/sounds/439641/) — CC0 1.0 | SecretRoom._turn (one wheel click); radio tuning texture |
| Door-creak aliases / wood_door.tres | `assets/audio/real/horror/slow_door_0.ogg` | [rambler52](https://freesound.org/people/rambler52/sounds/455320/) — CC0 1.0 | HouseDoor, including the captive house doors |
| Door-creak aliases / wood_door.tres | `assets/audio/real/horror/slow_door_1.ogg` | [rambler52](https://freesound.org/people/rambler52/sounds/455321/) — CC0 1.0 | HouseDoor, including the captive house doors |
| Door-creak aliases / wood_door.tres | `assets/audio/real/horror/slow_door_2.ogg` | [rambler52](https://freesound.org/people/rambler52/sounds/455319/) — CC0 1.0 | HouseDoor, including the captive house doors |
| Door-creak aliases / wood_door.tres | `assets/audio/real/horror/slow_door_3.ogg` | [rambler52](https://freesound.org/people/rambler52/sounds/455320/) — CC0 1.0 | HouseDoor, including the captive house doors |
| Metal / wood / Guest breath aliases | `assets/audio/real/horror/fear_metal_scrape.ogg` | [deerlord](https://freesound.org/people/deerlord/sounds/534850/) — CC0 1.0 | AudioManager fear and ambient callers |
| Metal / wood / Guest breath aliases | `assets/audio/real/horror/fear_metal_impact.ogg` | [Kenney](https://kenney.nl/assets/impact-sounds) — CC0 1.0 | AudioManager fear and ambient callers |
| Metal / wood / Guest breath aliases | `assets/audio/real/horror/fear_wood_creak_a.ogg` | [Rudmer_Rotteveel](https://freesound.org/people/Rudmer_Rotteveel/sounds/506664/) — CC0 1.0 | AudioManager fear and ambient callers |
| Metal / wood / Guest breath aliases | `assets/audio/real/horror/fear_breath_guest.ogg` | [harleto](https://freesound.org/people/harleto/sounds/204469/) — CC0 1.0 | AudioManager fear and ambient callers |
| Ambient room/forest layer | `assets/audio/real/horror/deep_room_drone.ogg` | [FOSSarts](https://freesound.org/people/FOSSarts/sounds/740088/) — CC0 1.0 | NightAudio; roof-aware bed levels and insect hush |
| Ambient room/forest layer | `assets/audio/real/horror/jungle_silence_loop.ogg` | [thom_cookes](https://freesound.org/people/thom_cookes/sounds/475376/) — CC0 1.0 | NightAudio; roof-aware bed levels and insect hush |
| New recorded night event | `assets/audio/real/horror/night_event_0.ogg` | [thom_cookes](https://freesound.org/people/thom_cookes/sounds/475376/) — CC0 1.0 | NightAudio random outdoor/indoor scheduler |
| New recorded night event | `assets/audio/real/horror/night_event_1.ogg` | [thom_cookes](https://freesound.org/people/thom_cookes/sounds/475376/) — CC0 1.0 | NightAudio random outdoor/indoor scheduler |
| New recorded night event | `assets/audio/real/horror/night_event_2.ogg` | [thom_cookes](https://freesound.org/people/thom_cookes/sounds/475376/) — CC0 1.0 | NightAudio random outdoor/indoor scheduler |
| New recorded night event | `assets/audio/real/horror/night_event_3.ogg` | [keirofinch](https://freesound.org/people/keirofinch/sounds/376534/) — CC0 1.0 | NightAudio random outdoor/indoor scheduler |
| New recorded night event | `assets/audio/real/horror/night_event_4.ogg` | [keirofinch](https://freesound.org/people/keirofinch/sounds/376534/) — CC0 1.0 | NightAudio random outdoor/indoor scheduler |
| New recorded night event | `assets/audio/real/horror/night_event_5.ogg` | [Rudmer_Rotteveel](https://freesound.org/people/Rudmer_Rotteveel/sounds/506664/) — CC0 1.0 | NightAudio random outdoor/indoor scheduler |
| New recorded night event | `assets/audio/real/horror/night_event_6.ogg` | [rambler52](https://freesound.org/people/rambler52/sounds/455321/) — CC0 1.0 | NightAudio random outdoor/indoor scheduler |
| New recorded night event | `assets/audio/real/horror/night_event_7.ogg` | [Joao_Janz](https://freesound.org/people/Joao_Janz/sounds/485141/) — CC0 1.0 | NightAudio random outdoor/indoor scheduler |
| Prior escape engine-start asset | `assets/audio/real/horror/car_start.ogg` | [tbsounddesigns](https://freesound.org/people/tbsounddesigns/sounds/405322/) — CC0 1.0 | EscapeHouse car start |
| Additional requested car recording | `assets/audio/real/horror/car_stop.ogg` | [tbsounddesigns](https://freesound.org/people/tbsounddesigns/sounds/405322/) — CC0 1.0 | Asset ready; no new event logic added for this cue |
| Intro ENGINE_LOOP (GGBot loop) | `assets/audio/real/horror/car_idle_loop.ogg` | [tbsounddesigns](https://freesound.org/people/tbsounddesigns/sounds/405322/) — CC0 1.0 | IntroDirector drive |
| Additional requested car recording | `assets/audio/real/horror/car_asphalt_loop.ogg` | [bmacphail](https://freesound.org/people/bmacphail/sounds/795866/) — CC0 1.0 | Asset ready; no new event logic added for this cue |
| Additional requested car recording | `assets/audio/real/horror/car_gear.ogg` | [greatsoundstube](https://freesound.org/people/greatsoundstube/sounds/629324/) — CC0 1.0 | Asset ready; no new event logic added for this cue |
| ItemSfx heavy-metal cues (separated) | `assets/audio/real/horror/item_metal_dry_0.ogg` | [Kenney](https://kenney.nl/assets/impact-sounds) — CC0 1.0 | ItemSfx pickups / locks |
| ItemSfx heavy-metal cues (separated) | `assets/audio/real/horror/item_metal_dry_1.ogg` | [Kenney](https://kenney.nl/assets/impact-sounds) — CC0 1.0 | ItemSfx pickups / locks |
| ItemSfx heavy-metal cues (separated) | `assets/audio/real/horror/item_metal_dry_2.ogg` | [Kenney](https://kenney.nl/assets/impact-sounds) — CC0 1.0 | ItemSfx pickups / locks |
| Shared heavy-metal scare layer | `assets/audio/real/horror/metal_sting_0.ogg` | [deerlord](https://freesound.org/people/deerlord/sounds/534850/) — CC0 1.0 | JumpScareFX; dry item copies retained separately |
| Shared heavy-metal scare layer | `assets/audio/real/horror/metal_sting_1.ogg` | [deerlord](https://freesound.org/people/deerlord/sounds/534850/) — CC0 1.0 | JumpScareFX; dry item copies retained separately |
| Shared heavy-metal scare layer | `assets/audio/real/horror/metal_sting_2.ogg` | [deerlord](https://freesound.org/people/deerlord/sounds/534850/) — CC0 1.0 | JumpScareFX; dry item copies retained separately |
| Shared heavy-metal scare layer | `assets/audio/real/horror/metal_sting_3.ogg` | [deerlord](https://freesound.org/people/deerlord/sounds/534850/) — CC0 1.0 | JumpScareFX; dry item copies retained separately |
| Shared heavy-metal scare layer | `assets/audio/real/horror/metal_sting_4.ogg` | [deerlord](https://freesound.org/people/deerlord/sounds/534850/) — CC0 1.0 | JumpScareFX; dry item copies retained separately |
| Intro door click | `assets/audio/real/horror/car_door_open.ogg` | [NachtmahrTV](https://freesound.org/people/NachtmahrTV/sounds/556690/) — CC0 1.0 | IntroDirector opening car door |
| Additional requested car recording | `assets/audio/real/horror/car_door_close.ogg` | [NachtmahrTV](https://freesound.org/people/NachtmahrTV/sounds/556690/) — CC0 1.0 | Asset ready; no new event logic added for this cue |
| Additional requested car recording | `assets/audio/real/horror/car_gentle_rev.ogg` | [microman502](https://freesound.org/people/microman502/sounds/818293/) — CC0 1.0 | Asset ready; no new event logic added for this cue |

The police-ending siren is also installed at `assets/audio/real/ambience/police_siren.ogg`: chimerical, Freesound 385867, CC0, 16 seconds with one-second fades. Its separate licence and manifest rows are retained.

## Code changes

- `scripts/audio/actor_footsteps.gd`: dedicated weighted wood-boot variation pool for actors.
- `scripts/audio/recorded_sfx.gd` / `recorded_sfx_loader.gd`: recording mappings and compatibility loading; the loader separately routes packaged dialogue without labelling generated speech as CC0 recordings.
- `scripts/audio/packaged_dialogue.gd` / `voice_language_cache.gd`: lazy bilingual older voice IDs and both resource/AudioManager cache invalidation when voice language changes.
- `scripts/audio/night_audio.gd`, `audio_director.gd`, `ambience_beds.gd`: long recorded beds, sparse positional events, roof-aware balance, and quiet windows including existing insect layers. Levels are in `data/audio_mix.json`.
- `scripts/systems/item_sfx.gd`: bookcase and dial cues; dry metal item variants. `secret_room.gd`: the two requested sound-ID substitutions.
- `intro_director.gd` / `escape_house.gd`: explicit car recording path substitutions. Intro radio's subtitle/handoff duration extended for the longer bilingual bulletin.
- Dialogue text literals, data dictionaries, locale values and CSV: natural speech, canonical names and matching Urdu. `i18n.gd`: presentation compatibility for old names, with internal paths/speaker IDs retained.
- `tools/`: reproducible generation, alignment, publication, review, manifests and audit/check tooling. No changes to the bus layout; its SHA256 still matches the task-start backup. No commit.
- `data/voice_envelopes.json`: re-baked 563 decodable voice files at 50 Hz, so the face samples the new recording's pauses and length. `docs/voice_manifest.csv` now describes the current cast rather than the retired neural takes.

## Limits and listening review

- Recorded car start/idle/stop are a Saturn Vue, gentle rev is a Mazda 6, and road roll is a Prius on wet asphalt. These are licensed real recordings, but are not a certified exact sedan/40 km/h match. Several extra car cues are ready assets without newly authored event hooks.
- The forest field source was recorded in Australia. It provides sparse insects/wind/owl texture; it is not represented as a Pakistani location recording. Check the owl character against the game's setting during listening review.
- Generated dialogue is Gemini output under its API terms, not CC0 or human field recording. Composed music is outside this pass; wordless humming remains the recorded SFX replacement approved by the user.
- Automated alignment, peak/format/hash checks and successful scene tests do not establish subjective acting, pronunciation, loop suitability or Android speaker quality. Use the listening page plus an in-game headphone/phone check. Known unrelated texture-case and shutdown-resource diagnostics are reported separately in evidence.
- Eight unused VHS audio files remain empty placeholders. Their database entries are written cinematic vignettes (one explicitly silent), and `play_tape_audio` has no callers in the checked scripts. Stage directions were not fabricated into recorded dialogue. Two older `tape1_audio` / `tape2_audio` demo takes also have no game-script callers and remain outside the replaced playable cast. Seven other empty ending/Guest Ogg aliases now redirect to the packaged performances. See FINAL_AUDIO_CUE_MAP.md.
- The confirmed names also replace the older Ravi display copy with Nadeem. English lookup aliases are retained; only translations whose English source names Ravi receive the corresponding Urdu name change. The Urdu word for narrator is preserved. Some older archival chronology/cultural passages still need story-owner review; no new game calendar was invented.

## Reproducible validation

Check the process list before each engine invocation; never run a second Godot instance. Headless import is in `evidence/voice_horror_import.log`. Test results are in `evidence/voice_horror_checks/`:

- voice_cache: **PASS**, exit 0, runtime errors 0, timed out False.
- parsecheck: **PASS**, exit 0, runtime errors 0, timed out False.
- station: **FAIL**, exit 0, runtime errors 1, timed out False.
- station_gl: **PASS**, exit 0, runtime errors 0, timed out False.
- sfx: **PASS**, exit 0, runtime errors 0, timed out False.

Commands: `python tools/run_godot_check.py voice_cache res://tools/check_packaged_dialogue.gd --headless --timeout 120 --evidence-dir evidence/voice_horror_checks`; `python tools/run_godot_check.py parsecheck res://debug_tools/c1_harness.tscn --timeout 200 --evidence-dir evidence/voice_horror_checks --args parsecheck`; `python tools/run_godot_check.py station res://debug_tools/c1_harness.tscn --timeout 700 --evidence-dir evidence/voice_horror_checks --args station`; `python tools/run_godot_check.py sfx res://debug_tools/c1_harness.tscn --timeout 400 --evidence-dir evidence/voice_horror_checks --args porch`.

## Subsequent visual work requested by the user

The subsequent visual work is tracked in [VISUAL_QUALITY_PASS.md](VISUAL_QUALITY_PASS.md): physical torch grip/illumination, Chachu's shoulder and dinner-hand pose, visible served food, and the new TV presenter. Forward+ station has no SCRIPT ERROR but its renderer logs a light-culling teardown error; the wrapper correctly fails that run. Compatibility station and the porch run pass. The renderer diagnostic is retained, not suppressed.
