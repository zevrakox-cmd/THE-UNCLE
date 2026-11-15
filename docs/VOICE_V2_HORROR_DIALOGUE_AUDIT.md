# THE UNCLE — Horror Audio & Dialogue Audit (v2)

**Status:** Authoring & mix-headroom pass only. No production voices or live subtitles published; no gameplay scenes, bus layout, or visual scripts altered.

---

## 1. Benchmark Principles (Horror Audio & Dialogue Research)

Drawn from GDC/post-mortem analysis of *P.T.*, *Alien: Isolation*, *Silent Hill 2*, and *Resident Evil 7*, plus the workspace's `soundtrack` and `sound-fx` design rules:

1. **Silence is the primary instrument, not dead air.**
   - Continuous ambient loops or continuous horror music cause ear fatigue within minutes. *Alien: Isolation* and *P.T.* strip beds away before major reveals so the player's own breathing, floorboards, and spatial cues carry the dread.
   - Use `Audio.silence_window()` (`scripts/systems/audio_manager.gd`) before key reveals, and keep `story_soundscape.gd`'s 12-second post-chase `_relief` silence intact.
2. **Stop the protagonist from narrating every puzzle step ("less is more").**
   - When the protagonist announces every key, breaker, wheel nut, and flashlight pickup aloud, the player stops feeling isolated and starts feeling hand-held.
   - **Rule for THE UNCLE:** Routine object/puzzle checks become **silent HUD text + tactile physical foley** (latch rattle, metal click, wood scrape). Reserve Noor's spoken voice strictly for human conversation, genuine shock (blood trail, Bilal's ID, his own photo, chained door), and whispered survival.
3. **Human grounded terror > generic ghost whispers.**
   - Chachu Nadeem is scariest as a believable, controlling relative in an ordinary Pakistani home—not a haunted-house ghost whispering generic phrases (`"I died waiting"`, `"Do you remember the song?"`).
4. **Controlled dynamics & headroom (never fatiguing).**
   - Hard `0 dB` jumpscare stings hitting the limiter (`-0.3 dBFS` in the 2026-11-11 tour) numb players instead of scaring them. Lowering rain/outdoor beds creates space for micro-acoustics (distant footsteps, breathing, refrigerator hum, wall clock ticks) and lets stingers hit cleanly with weight rather than clipping.
5. **Real-time diegetic dialogue choices.**
   - Per `docs/prompts/CODEX_DIALOGUE_CHOICES.md`, the best dialogue system for this game is **non-pausing real-time choices** (`DialogueChoice.ask` with `Silence` / `(nod)` as a real option, `0.8–1.6 s` inter-line pauses, and `2–3 s` stare delays before Chachu deflects uncomfortable questions) while the room tone and clock keep ticking.

---

## 2. Dialogue Cut & Keep Audit

Based on the refreshed `docs/voice_v2_inventory.json` (`132` authored rows, `127` subtitle call sites, `48` unmatched script literals) and `docs/DIALOGUE_REWRITE.csv` (`128` rows):

### A. CUT COMPLETELY — Generic Ghost / Haunted-House Clichés (45 lines)
Rows `83`–`129` of `docs/DIALOGUE_REWRITE.csv` (`shh`, `voice_welcome` through `voice_wait_long`, `vocal_whisper_sorry` through `vocal_counting`) are generic haunted-house ghost whispers (`"I died waiting."`, `"Dadi's here. She says hello."`, `"Do you remember the song?"`, `"Dawn is coming. We're safe."`, `"Goodbye. For now. For always."`, `"One. Two. Three."`).
- **Action:** Retire from the v2 spoken script unless a specific verified runtime trigger (`random_events.gd` / `captive_chapter.gd`) genuinely requires one; replace generic voice whispers with non-verbal spatial breath (`fear_breath_guest.ogg`) or house creaks (`night_event_*.ogg`, `slow_door_*.ogg`).

### B. CONVERT TO SILENT HUD TEXT + FOLEY — Over-Chatty Puzzle Narration (~24 lines)
Keep the subtitle/prompt or tactile sound effect, **remove spoken voice** so Noor feels alone and tense instead of talking to himself on every interaction:

| Source / Stem | Line | Why Cut Voice / Keep Text + Foley |
|---|---|---|
| `aarav_flashlight_found` | `"Got it. Okay... okay."` | Replace with pickup click (`item_sfx`) + brief exhale; no chatter. |
| `aarav_light_switch_dead` | `"Nothing. Must be the whole colony."` | Dead switch click (`fs_light_switch`) + silent caption only. |
| `aarav_cellar_key_v3` | `"A brass key. Says Cellar on the tag."` | Metallic key clink + silent inspection caption. |
| `aarav_cutters_found` | `"Bolt cutters. Heavy ones..."` | Heavy metal foley + silent HUD text. |
| `aarav_shotgun_found` | `"His shotgun. Two shells..."` | Shotgun rack/shell foley + silent HUD text. |
| `escape_house.gd:611,625` | `"I can't carry any more."` | UI feedback sound only; never voiced. |
| `escape_house.gd:846,851` | `"The wheel nuts were loose..."`, `"The battery clamp was off..."` | Wrench/clamp foley + silent progress caption. |
| `escape_house.gd:977,1011,1074,1436,1448,1452` | Padlock/boarded-stairs descriptions | Silent inspection text + wood/metal foley. |
| `escape_house.gd:1761,1768,1777` | `"The cover is screwed shut..."`, `"The breaker is up..."` | Screwdriver/breaker snap foley + silent text. |
| `story_quest_director.gd:2449,2559,3017,3171` | Torch/slippers/brass-lock/colony-gate reminders | Silent observation text (let the player read the clue). |
| `story_quest_director.gd:2829,2833` | `"Holding breath inside the closet..."`, `"Stepping out..."` | Pure stage directions; replace with subtle `breath_player` foley only. |
| `aarav_comforting` | `"That's comforting."` | Sarcastic banter breaks horror tone; cut or replace with quiet breath. |

### C. TIGHTEN & KEEP VOICED — Essential Horror & Human Beats
1. **Intro Drive, Radio & Petrol Station (`aarav_arrive_1..3`, `radio_bulletin`, `station_attendant_1..4`, `aarav_station_*`):**
   - Grounded realism, subtle foreshadowing (prepaid fuel, two cold drinks, missing residents).
2. **Porch & Dinner (`v2_porch_noor_knock`, `uncle_knock_response`, `uncle_door_greeting_n2`, `aarav_door_reply`, `uncle_dinner_ready`, `uncle_dinner_line1..3`, `aarav_dinner_line1`, `v2_dinner_noor_compliment`, `uncle_dinner_finish`, `v2_dinner_noor_thanks`):**
   - Already staged in `docs/VOICE_V2_SCRIPT_STAGE.md`; removes `"Come in, come in"` repetition and sets up `DialogueChoice.ask` pauses.
3. **TV, Police & Night Shift (`tv_news_bulletin_n2`, `uncle_tv_*`, `police_farhan_*`, `aarav_police_*`, `aarav_hallway_startle_v3`, `uncle_hallway_reply_n2`, `uncle_bedtime_n2`, `aarav_hungry_v3`):**
   - Keep restrained; add `Audio.silence_window()` before the TV missing-person reveal and Farhan's `"Is he with you right now?"` warning.
4. **Cellar & Dread Reveals (`aarav_front_door_chained`, `aarav_window_silhouette`, `aarav_uncle_room_empty`, `aarav_cellar_open`, `aarav_blood_trail`, `aarav_box_1_v3` [Bilal **seventeen**], `aarav_box_2_n2`, `aarav_box_3`, `uncle_abduct`):**
   - High-impact emotional reveals. Keep short, swallowed, breathless—never melodramatic.
5. **Captive House & Chase (`aarav_wake_captive_v3`, `aarav_kitchen_window`, `uncle_catch_whisper`, `aarav_escape_success`, plus a trimmed set of `chacha_barks.json`):**
   - **Trim Bark Spam (`scripts/ai/chacha_voice.gd`):** Raise patrol interval from `24–48 s` to `45–75 s`, remove per-play random `pitch_scale` (`0.96..1.02` -> `1.0` so Chachu's voice identity stays rock-solid), and lean harder on 3D footsteps (`actor_footsteps.gd`) + `fear_breath_guest.ogg` when hunting nearby.

---

## 3. Mix & Horror Sound System Changes Applied / Recommended

### Applied Now (`data/audio_mix.json`)
To achieve *"little low and adjusted volumes"* with room for creeping tension and clean dialogue:
- **Outside beds:** `crickets` `-10 -> -15 dB`, `wind` `-12 -> -17 dB`, `rain` `-4 -> -11 dB` (rain no longer masks distant footsteps or cues).
- **Inside beds:** `crickets` `-26 -> -31 dB`, `wind` `-22 -> -27 dB`, `rain` `-24 -> -28 dB`, `rain_in` `-14 -> -20 dB`.
- **Cellar beds:** `wind` `-34 -> -36 dB`, `rain` `-30 -> -34 dB`.
- **Dialogue ducking:** `beds.duck_during_dialogue` deepened `-6 -> -9 dB` for clean voice legibility.
- **Horror beds & events:** `forest` `-25 -> -28 dB`, `forest_inside` `-46 -> -48 dB`, `drone` `-28 -> -31 dB`, `event` `-23 -> -24 dB`; `house_alive.dog` `-16 -> -18 dB`, `house_alive.bang` `-10 -> -12 dB`, `house_alive.step` `-12 -> -11 dB`, `house_alive.creak` `-15 -> -14 dB`.
- **Jumpscare stingers (`scripts/fx/jumpscare_fx.gd`):** `sting.punch` `0 -> -5 dB`, `sting.metal` `-5 -> -8 dB`, `sting.wood` `-3 -> -6 dB` (pulls stings off the `-0.3 dBFS` limiter ceiling so they retain sub-impact without harsh digital clipping).

### Next Audio & Gore-Sound Upgrades (After Voice Casting Lock)
1. **Pair `GoreFX` reveals with visceral recorded audio:**
   - Cellar blood/drag trail & freezer reveal (`story_quest_director.gd:2792–2802`, `5077`): pair with low freezer-compressor hum, muffled slow water drips (`drip.ogg`), wet cloth/drag scrape, and a 2.5 s `silence_window` before Noor spots his own photo (`aarav_box_3`).
   - Catch / shotgun impact (`captive_chapter.gd:266`, `gun_system.gd:230`): pair `GoreFX.burst` / `screen_splatter` with `bone_crack.ogg`, `body_impact.ogg`, and low-passed heartbeat recovery (`heart_loop.ogg` / `breath_player_loop.ogg`)—no loud screaming sting loop.
2. **Disable random speech pitch jitter in runtime:**
   - Remove `_get_voice_pitch_jitter` (`audio_manager.gd:7554`) and `pitch_scale = randf_range(0.96, 1.02)` (`chacha_voice.gd:131`) when wiring v2 voices, so actor timbre remains consistent across takes.
3. **Wire `DialogueChoice.ask` (`docs/prompts/CODEX_DIALOGUE_CHOICES.md`)** once the v2 voice cast is approved and batched.
