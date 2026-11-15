# THE UNCLE — AAA Horror Audio & Stress-Phased Dialogue Reference Plan

**Prepared by:** Antigravity (Gemini)  
**Scope:** Dialogue acting architecture, local vs cloud TTS benchmarks, real CC0 SFX replacement pipeline, and strict multi-agent ownership rules (Hydrogen Audio + Argon Perf/QA brief alignment).

---

## 1. AAA Horror Audio Benchmarks & Applied Design Rules

### 1.1 *P.T.* (Kojima Productions) — Claustrophobic Domestic Realism & Silence Windows
- **Acoustic truth:** A corridor horror game feels scariest when the house sounds *physically inhabited yet subtly wrong* — mechanical clicks (`hud_mech_click.ogg`), floorboards, ticking appliances, and distant rural dogs (`district_dog_bark.ogg`, `district_dogs_rural.ogg`) create realism so threats break expectations.
- **Engineered silence before impacts:** `AudioManager.silence_window()` drops `Ambient` and `Music` buses before major reveals while keeping `Voice` and `SFX` untouched.
- **Zero tonal UI beeps:** Generic gamey UI chimes destroy domestic tension. All opening radio/UI/phone fallback chimes are replaced with recorded physical switches (`scratch_001.wav` radio detent + AM static squelch, `phone_notif_ping.ogg`, `hud_mech_click.ogg`, `hud_switch_flip.ogg`).

### 1.2 *Alien: Isolation* (Creative Assembly) — Stress-Phased Vocal Telemetry & Systemic Tension
- **Time/pressure-reactive protagonist dialogue:** Instead of static line delivery regardless of danger, protagonist **Noor (18–19 vocal target)** shifts dynamically across 4 acoustic/emotional stress tiers in `data/voice_v2_script.json`:
  - **Tier 0 (Arrival / Tired Polite):** fatigued, conversational, steady cadence.
  - **Tier 1 (Unease / Investigation):** tighter pacing, guarded curiosity.
  - **Tier 2 (Discovery / Shaken):** heightened arousal, micro-pauses, disfluency under shock (e.g., `"Bilal, seventeen..."`).
  - **Tier 3 (Hiding / Terrified Whisper):** `-22 LUFS` whispered close-mic proximity while hiding near Chachu Nadeem.
- **Locked raw character identity:** Base identity (`age`, `deep`, `authoritative`, `husky` for Chachu; `age`, `pitch`, `soft` for Noor) stays constant across all tiers; zero random runtime pitch-shifting (`VOICE_PITCH_JITTER_RANGE = 0.0`, `chacha_voice.gd` `pitch_scale = 1.0`).

### 1.3 *Silent Hill 2* (Konami) — Industrial Drones & Psychological Restrained Threat
- **No Halloween monster clichés:** Removed 48 ghost-story cliché lines (`CUT_GHOST_CLICHE` in `data/voice_v2_script.json`) and separated 10 silent HUD puzzle prompts (`HUD_SILENT_ONLY`) so spoken dialogue stays grounded.
- **Dark drone scoring (`menu_horror_drone.ogg`, `tension_dark_drone.ogg`):** Replaced procedural C-major synth `menu_theme.tres` with a verified CC0 seamless dark ambient loop (`menu_horror_drone.ogg`, 28.00s, -21.1 LUFS) loaded natively on both desktop and Android builds.

### 1.4 *Resident Evil 7: Biohazard* (Capcom) — Unhinged Patriarchal Weight & Visceral Gore Foley
- **Chachu Nadeem (40s–50s adult):** Never uses monster pitch-down filters, artificial growls, or sobbing/crying distortion. Authority comes from restrained warmth at the front door escalating to heavy, slow, immovable control during captivity/confrontation (`CHACHU_RAW_HI` / `CHACHU_RAW_EN`).
- **Visceral physical gore impacts:** Live gore events (`CaptiveChapter` crowbar ambush capture, `StoryQuestDirector` Chachu catch ambush, `GunSystem` shotgun hit) trigger real recorded flesh/bone/stab CC0 foley (`gore_flesh_gush.ogg`, `gore_bone_rip.ogg`, `gore_knife_stab.ogg`).

---

## 2. Voice Pipeline Benchmark (Updated Live Verification)

| Track | Engine | Speaker / Mode | Automated QA Status |
|---|---|---|---|
| **Hindi Spoken (with Urdu-script captions)** | **Local ZONOS3-Mini GPU (`127.0.0.1:1927`)** | `Arjun hi M 1` (`CHACHU_RAW_HI`, `NOOR_RAW_HI`) | **10/10 PASS** (`0.000` WER via Deepgram Nova-3, calibrated Devanagari byte rate `12.2–17.2`, `-22` whisper / `-18` speech LUFS, `<= -2.3 dBTP`) |
| **English (British Chachu / American Noor)** | **Local ZONOS3-Mini GPU (`127.0.0.1:1927`)** | `Rupert en British M 1` (Chachu), `Wyatt en American M 1` (Noor) | **PASS** (`0.000` WER, `2.35–3.37` WPS, locked raw identities across Tier 0/2/3) |

- Audition review artifacts (awaiting human listening approval before full batch publish):
  - `evidence/voice_v2/zonos3_stress_compare.html`
  - `evidence/voice_v2/radio_sfx/index.html`
  - `evidence/voice_v2/nonstorm_real_sfx_compare.html`

---

## 3. Real CC0 Internet Audio Assets Only Policy

1. **Zero code-synthesized audio:** No sine/noise `audio_forge` tonal chimes for new/replaced UI, radio, menu, or gore SFX.
2. **Verified CC0 1.0 Freesound provenance:** Every source file stays backed up with SHA-256 checksums, author, license URL (`creativecommons.org/publicdomain/zero/1.0/`), and output metrics in:
   - `docs/RADIO_SFX_MANIFEST.json` (`assets/audio/ui/scratch_001.wav`)
   - `docs/NONSTORM_REAL_SFX_MANIFEST.json` (16 assets in `assets/audio/real/`)
   - `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`
3. **Natural speed & pitch (`1.0`):** No offline `atempo` stretching or pitch-warp filters; true peaks strictly `<= -2.0 dBTP`, zero clipped samples.

---

## 4. Multi-Agent Boundary & Non-Overlap Guarantee (Gemini vs Claude vs Argon)

- **Claude exclusively owns:**
  - All **rain, thunder, lightning, and storm SFX/ambience everywhere** (`rain_*`, `thunder*`, `weather.gd`, outdoor/indoor rain beds).
  - Stair collision polish, lighting passes, scene `.tscn` edits, `project.godot`, and `default_bus_layout.tres`.
  - Any rain/thunder Freesound downloads captured earlier (`536903`, `581124`, `778371`, `161705`) remain **external only** in `TheUncle_Assets/.../sources_real_sfx/` and are **never copied into the repository**.
- **Antigravity (Gemini / Hydrogen Audio) owns:**
  - `data/voice_v2_script.json` & `tools/build_voice_v2_script.py` (Bilal=17 lore fix, 48 ghost-cliché cuts, 10 silent HUD tags, 4 stress tiers).
  - `assets/audio/ui/scratch_001.wav` & `tools/build_radio_sfx.py` (car radio mechanical switch detent + AM tuning squelch).
  - `assets/audio/real/{ui,music,gore,ambience}` non-storm cues (`build_nonstorm_real_sfx.py`) + wiring in `recorded_sfx.gd`, `audio_manager.gd`, `chacha_voice.gd`, `phone_ui.gd`, `item_sfx.gd`, `captive_chapter.gd`, `story_quest_director.gd`, `gun_system.gd`.
  - Automated audio/lore/non-overlap rules verification suite (`tools/voice_v2_rules_test.py`) + headless `parsecheck`.
- **Argon Perf/Harness Alignment:** ZONOS3-Mini GPU server (`127.0.0.1:1927`) is explicitly shut down cleanly (`POST /__task_shutdown`) before launching Godot `c1_harness.tscn` checks so WebGPU never competes with Godot on the RX 570 4 GB GPU.

---

## 5. Git Commit Hygiene Note

- Because Claude is concurrently editing weather, rain/thunder, visuals, and stair collisions in this shared dirty checkout, Antigravity **withholds `git commit`** on shared working trees until scope sign-off so zero in-flight Claude edits get bundled or reverted unintentionally.
