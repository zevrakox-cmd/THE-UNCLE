# THE UNCLE — audio direction and sound map

Drafted 12 November 2026. This extends the recorded beds, footsteps, doors, kitchen sounds, house-alive events and mix
already in the project. Calm exploration stays free of continuous music: the neighbourhood and house carry the score.
Story and localization reference: `data/story.md` v3 and `data/i18n_ur.json`.

## Current audio foundation

- Mix targets live in `data/audio_mix.json`; query them through `scripts/audio/audio_mix.gd`. Keep all levels in dB.
- The project bus layout is owned elsewhere and must stay untouched. Use Ambient, Music, SFX, Voice and ReverbSend as
  already configured. Do not add another master compressor or EQ chain.
- `scripts/audio/ambience_beds.gd` crossfades outdoor/roofed/cellar beds and rain. `scripts/audio/actor_footsteps.gd`
  handles the Uncle, officer and Guest. `scripts/systems/horror_ambience.gd` schedules sparse post-blackout events.
- Existing recorded CC0 beds and foley are in `assets/audio/ambience/`, `assets/audio/foley/` and
  `assets/audio/sfx/`. Their source entries are in `docs/SOUND_SOURCES.md` and `docs/ASSET_LICENSES.md`.
- Music themes already exist through `Audio.play_music()` and `assets/audio/music/`; Ending A/B already call the
  public API. No menu call to `Audio.play_music("menu")` was found in the current scripts, so the menu theme needs a
  small hook from the menu owner. Do not layer a continuous calm-play score over the beds.
- `Audio.silence_window()` before a reveal is part of the scare timing. Never fill that gap with a drone or random
  ambience event.

## Sound map for the night

Targets below refer to the game's current bus-relative values in `data/audio_mix.json`, not a promise of calibrated
RMS at every device. The audio tour should confirm real output after implementation.

| Place / beat | Beds and target | Positional sources | One-shots | Music and silence |
|---|---|---|---|---|
| Forest road, car interior — intro drive | Engine cabin loop about -19 dB on Ambient; radio noise low under speech. | Cabin engine bed follows the camera; radio/dashboard voice centered ahead. | Car door and engine stop at arrival. | Restrained radio only; no score beneath the bulletin. |
| Forest road, outside — intro drive | Night wind, crickets, distant traffic, about -32 dBFS RMS total. | Exterior engine follows the moving car with inverse-distance falloff; distant traffic is sparse and recedes. | Sparse road tire/wet-gravel sounds where already synced to motion. | No continuous music. |
| Porch / arrival — Chacha welcomes Arham | Outside beds fade toward inside when the player crosses the threshold. | Parked wagon idle at its actual position; exterior car loop fades with distance. | Gate, car door, front door latch and hinge aligned to animation. | No score; preserve warmth with quiet room tone. |
| Drawing room — dinner and TV | Inside bed near -40 dBFS RMS; clock tick very low. | TV static/news at the set; clock at the wall; fridge barely audible through the kitchen wall. | Remote click and cutlery/plates at dinner; paper rustle only if a note is read. | No score. Silence immediately before the missing-person bulletin and Chacha's response. |
| Dining table — meal for two | Same interior bed; keep low frequencies from the kitchen hum out of the dialogue range. | Voices remain on Voice, close and centered. | Separate quiet plate, spoon and cup sounds on confirmed interactions; do not invent extra eating loops. | No score; allow the pause after “I always cook for two.” |
| Kitchen — leftovers after 11:30 | Low interior bed; fridge compressor about -24 dB and microwave lower than speech. | Fridge and microwave localized at their meshes. | Fridge door, microwave buttons, run and ping only on their matching actions. | No score. End the microwave tail before the police knock. |
| Front door / police visit | Exterior colony bed behind the door, muffled indoors. | Knock at the front door; officer voice outside/near threshold; radio far away. | Three deliberate knocks, latch/deadbolt and door close synced to animation. | No score; short silence before “Is he with you right now?” |
| Stairs and upstairs hall — Chacha's startle | Indoor bed; stairs should creak only while feet cross the wooden stair mesh. | Clock from the hall, not a global clock loop. | Step creaks on actual stair steps; a single house-settle sound after the startle. | No score. Clear a 1–2 second silence before Chacha appears. |
| Guest bedroom — sleep, then blackout | Interior bed fades away as the power dies; near-silence until Arham reaches for the torch. | Distant colony generator/UPS should be outside, not inside the bedroom. | Bed movement and switch click only at the corresponding actions; blackout relay click at the power loss. | No music; preserve the quiet wake-up beat. |
| Window / garden — silhouette and blood trail | Rain roof outside, rain-on-glass inside; cellar remains isolated. Outside target around -32 RMS. | Rain/window near the window; distant dogs, generator and motorbike sparsely placed across Gulshan Enclave. | Fence silhouette reveal uses a silence window; look-back figure gets one earned reveal sound only. | No music. Do not use repeating dog volleys or recognizable short loops. |
| Cellar stairwell and brick room — box and blow | Cellar about -52 dBFS RMS; mostly low wind/room tone and the existing slow drips. | Drips at the damp corner; footsteps/creaks above are muffled by the ceiling. | Key, padlock, box lid, paper/photo handling; stick swing is synced, then hard cut to silence. | No score before the box reveal or the blow. The existing silence is the cue. |
| Captive house — wake and chase | Abandoned interior tone around -40 RMS; exterior wind/rain fades at the boarded openings. | Stalker breath/footsteps follow the Guest position; winch and gate chain stay at the gate. | Bolt cutters, key, chain pull and winch only on successful interaction; catch sound belongs to the grab. | Low tension drone only while the stalker is actively pursuing; rise with proximity, fall quickly after line-of-sight break. No looping scare stings. |
| Ending A — escape | Dawn/road ambience replaces the night bed, then falls under the epilogue. | No unnecessary positional sources. | Gate opens, footsteps recede; no added hit. | Existing Ending A theme only, restrained under the text. |
| Ending B — Family stays | Quiet early-morning colony ambience, almost still. | A distant bird/colony source only if already available and licensed. | Plate placed on table can be a single intimate foley cue. | Existing Ending B theme only; let the last sentence land in silence. |

## Five English voice samples for developer review

The Gemini TTS tool stages previews under `evidence/gemini_tts_samples/en/` and never replaces the game takes
in its default mode. Each sample covers one requested voice identity. Listen for exact wording, accent, pacing,
pronunciation of Pakistani names, and whether the delivery fits the game's restrained tone.

| File to listen to | Character / voice direction | English line |
|---|---|---|
| `uncle_door_greeting_n2.wav` | Chacha Nadeem — older, warm, unhurried, unsettlingly calm | “Arham. You came. You look so much like your father. Come in, come in. Leave the bag by the door.” |
| `aarav_door_reply.wav` | Arham — tired young man, natural and slightly wary | “Sorry I'm late, Chacha. Every street here looks the same in the dark. Even your house was hard to find.” |
| `police_farhan_greet.wav` | Sub-Inspector Farhan Ali — measured, professional | “Good evening. Sub-Inspector Farhan Ali, Colony Patrol. Sorry for the hour.” |
| `tv_news_bulletin_n2.wav` | TV anchor — neutral, crisp broadcast diction | “City Police advise residents of Gulshan Enclave to lock all doors after dark. Two residents have been missing since Tuesday. A third report was filed this evening. Anyone with information is asked to come forward.” |
| `radio_bulletin.wav` | Radio newsreader — formal evening bulletin | “Police continue searching for two residents who went missing near Gulshan Enclave earlier this week. Residents are advised to avoid isolated roads after dark.” |

### Urdu quality check (three lines only)

Before generating the full Urdu set, listen to these staged checks under
`evidence/gemini_tts_samples/ur/`. Urdu support is currently marked Preview by Google's published language
list, so pronunciation and language consistency need a native-speaker review.

| File to listen to | Character | Urdu source text |
|---|---|---|
| `uncle_door_greeting_n2.wav` | چچا ندیم | ارحم! آ گئے تم۔ ماشاءاللہ، بالکل اپنے ابو پر گئے ہو۔ آؤ آؤ، اندر آؤ۔ بیگ دروازے کے پاس رکھ دو۔ |
| `aarav_door_reply.wav` | ارحم | معاف کیجیے گا چچا، دیر ہو گئی۔ اندھیرے میں ساری گلیاں ایک جیسی لگتی ہیں۔ آپ کا گھر ڈھونڈنے میں بھی مشکل ہوئی۔ |
| `tv_news_bulletin_n2.wav` | نیوز اینکر | سٹی پولیس نے گلشن انکلیو کے رہائشیوں کو ہدایت کی ہے کہ رات کے بعد تمام دروازے بند رکھیں۔ منگل سے دو افراد لاپتا ہیں، اور آج شام تیسری رپورٹ بھی درج کروائی گئی ہے۔ جس کے پاس کوئی معلومات ہوں وہ فوراً پولیس سے رابطہ کرے۔ |

**Generation status:** `GEMINI_API_KEY` is available to the restarted command process. Four English previews were
generated: `police_farhan_greet.wav`, `tv_news_bulletin_n2.wav`, `radio_bulletin.wav`, and
`uncle_door_greeting_n2.wav` under `evidence/gemini_tts_samples/en/`. The Arham English sample
`aarav_door_reply.wav` is still missing: Gemini returned an empty audio response, then HTTP 429 quota errors on retry.
The three requested Urdu checks were generated under `evidence/gemini_tts_samples/ur/` for Chacha, Arham, and the
TV anchor; this is a small pronunciation check, not a full Urdu set or native-speaker approval. Previews stay outside
the game assets. The tool stops on 401/403/429, requires `--approved` before writing production voices, and makes a
backup before replacing an existing take. No production voice file was touched. Retry the missing English preview
when API quota is available; review all five English lines and the three Urdu checks before any production run.

## Known SFX gaps to check in the audio tour

- Verified positional engine pair: `assets/audio/ambience/fs_alt_engine_idle_outside.ogg` outside and
  `fs_car_idle_interior.ogg` inside. The intro currently has its own moving car engine; avoid playing both at once.
- Living-room TV static now uses a 3D player attached to the TV mesh position during `TV_EVENING`; kitchen fridge and
  wall-clock sources were already positional, so no duplicate players were added for them.
- Generator/UPS hum, azaan, and motorbikes are not confirmed in the supplied recorded asset list. Source CC0 recordings
  only after audition and licence verification; do not substitute synth tones for recognizable real-world recordings.
- Note/page turn, stair step creaks, sleeping/bed movement, dinner cutlery, torch click, gate chain and winch timing
  need an interaction-by-interaction pass. Reuse the recorded CC0 foley already in the project where it fits.
- Every repeated one-shot should rotate through at least three suitable takes and avoid selecting the previous take;
  keep pitch changes small (0.95–1.05) and do not vary speech.

## Audio-tour measurement

Final tour after the no-repeat and pitch-range updates (12 November 2026 local machine time):
`evidence/shots/audio_tour_package_a_final_20261112.avi` with log
`evidence/shots/audio_tour_package_a_final_20261112.log`. `tools/measure_audio.py` reported:

| Segment | RMS | Loudest 100 ms | Peak | Target / reading |
|---|---:|---:|---:|---|
| Outside beds | -32.1 dBFS | -28.4 dBFS | -15.7 dBFS | Meets about -32 RMS |
| Inside beds | -38.6 dBFS | -30.5 dBFS | -18.1 dBFS | 1.4 dB above about -40 RMS |
| Cellar beds | -51.3 dBFS | -40.6 dBFS | -28.8 dBFS | Close to about -52 RMS |
| Footsteps | -32.2 dBFS | -21.0 dBFS | -6.8 dBFS | Loudest 100 ms is close to -20 |
| Sting | -20.8 dBFS | -5.4 dBFS | -0.3 dBFS | Limiter ceiling reached |
| Door open / close | -47.5 / -42.6 dBFS | -45.8 / -39.7 dBFS | -33.6 / -28.2 dBFS | Harness door was 10.4 m away; near-player level remains unmeasured |
| Rain outside | -32.5 dBFS | -24.0 dBFS | -14.3 dBFS | Outdoor bed level is in range |

The measurement confirms the ambience beds and footsteps after task 6; the sting still reaches the limiter ceiling,
and the distant harness door reading cannot confirm its near-player level. The tour log also shows pre-existing
`light_artist.gd::_on_light_freed` signal argument errors and shutdown resource-leak warnings; those are outside the
audio package's editable files. No parser errors from the new audio scripts were reported in the tour.

## TTS implementation and commercial-use record

`tools/gemini_tts.py` calls the Gemini API TTS model `gemini-2.5-flash-preview-tts` using only `GEMINI_API_KEY` from
the environment. It writes 24 kHz mono WAV, reads story lines through `extract_lines()` from
`tools/openrouter_tts.py`, supports Urdu text from `data/i18n_ur.json`, and keeps the five English samples and three
Urdu checks in ignored `evidence/gemini_tts_samples/` so review takes do not ship in the game. Existing outputs are skipped unless `--replace-existing` is explicitly set;
replacement first copies the existing file to `evidence/gemini_tts_backup/`.

Google states that it does not claim ownership over generated content, while user responsibility and applicable API
terms still apply. The Gemini API TTS model is Preview; verify project/account billing and the age-related service
terms against the game's intended audience before shipping generated voice. Sources checked 12 November 2026:
[Gemini TTS guide](https://ai.google.dev/gemini-api/docs/generate-content/speech-generation),
[Gemini API terms](https://ai.google.dev/gemini-api/terms), and
[Google Cloud Gemini-TTS language list](https://docs.cloud.google.com/text-to-speech/docs/gemini-tts#available_languages).

## Review findings / hooks for the engine owner

- The menu theme asset exists but the current scoped scripts do not start it; add `Audio.play_music("menu", …)` when
  the menu opens and stop/fade it as the intro begins.
- `story_soundscape.gd` currently layers a breath drone from the blackout and pulse/choir layers during cellar stages
  as well as the captive chase. The audio brief allows tension music only in the captive-house chase; the soundscape
  policy is outside this package's files and needs an engine-owner hook/review before M3 is called complete.
- The hook in `story_quest_director.gd` already loads `scripts/audio/audio_director.gd`; no new story-director hook
  was needed for the living-room positional TV static.
