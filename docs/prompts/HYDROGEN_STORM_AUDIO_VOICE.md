# Antigravity task: **Gemini Hydrogen** (voice / TTS / audio). Rain-aware dialogue, re-voicing, sound audit

Reply in English. Read `docs/AAA_PLAN.md` first.

Rules:
- one Godot process at a time;
- no commits;
- don't touch `default_bus_layout.tres`;
- API keys only from environment variables (`GEMINI_API_KEY`, `GEMINI_API_KEY_2`, `DEEPGRAM_API_KEY`, `ELEVENLABS_API_KEY`),
  never written to files or printed;
- CC0/MIT sounds only (CC-BY with credit), logged in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`.

The previous voice handoffs (`docs/GEMINI_THE_UNCLE_VOICE_HANDOFF_2026-11-15.md`,
`docs/GEMINI_URDU_TTS_HANDOFF_2026-11-15.md`) still apply: Deepgram for English, Gemini for Urdu, and natural,
situational, never robotic delivery.

## Context: it now rains the whole game (the monsoon storm, `scripts/world/storm.gd`)

- **Arrival** (the drive and the petrol station): it is raining, with thunder in the distance.
- **Chachu's house**: rain on the windows all evening, and thunder that rattles the panes.
- **The blackout**: the storm's peak, with a strike right overhead.
- **The captive house**: rain all night.

The old script assumes the rain *starts* at the blackout. Every line that clashes with constant rain must change.

## Tasks

1. **Dialogue pass** (`scripts/systems/dialogue_database.gd`, `scripts/systems/story_quest_director.gd`, the
   `data/i18n_ur.json` keys, the intro radio bulletin in `scripts/cinematics/intro_director.gd`).
   - Rewrite rain-related lines and add a few natural rain moments:
     - the radio warns of heavy monsoon rain and urban flooding;
     - the station attendant says the road floods past the bridge;
     - Chachu at the door: "Come in, come in, you're soaked";
     - Farhan: roads are under water, the station lost power;
     - Noor, after a crack of thunder: "That was close."
   - Keep each character's voice (see `docs/CHARACTER_IDENTITY.md`). Remove or reword any "it started raining" line.
   - Update the English and Urdu text together (`ensure_ascii=False`, `indent=1`).
2. **Re-voice** every changed or new line, English and Urdu, at the same file names in `assets/audio/voice/`.
   - Each line must be performed for its situation: whispered in the dark, raised over the rain outside, breathless in
     a chase.
   - Keep the takes short and clean (no long silences). Loudness: −16 LUFS for dialogue.
3. **No-reuse sound audit** (the developer's rule: every action has its own sound).
   - List every sound cue: `scripts/systems/item_sfx.gd`, `scripts/audio/recorded_sfx.gd`, `scripts/ui/chilla_ui.gd`
     (`menu_*`), `scripts/ui/phone_ui.gd` (`assets/audio/phone/*`), door sounds in `scripts/interactables/house_door.gd`,
     and footsteps.
   - Find any file played by two different actions and give each action its own sound. Download CC0 sounds from
     Freesound (OpenGameArt and Kenney are also fine) or build them with `tools/build/make_ui_sfx.py` /
     `tools/build/make_phone_sfx.py`.
   - Common actions need 3 or more variants: footsteps per surface, door creaks, drawer, cupboard, pickup by material,
     and thunder.
   - Write the table to `docs/SFX_UNIQUE_MAP.md`.
4. **Storm mix**:
   - balance the storm beds in `storm.gd` `MIX` against the voices: dialogue must sit clearly on top, so add a small
     duck during lines like `ambience_beds.gd duck()`;
   - thunder must never land on top of a key line; give `story_quest_director.gd` a "hold thunder" flag while important
     lines play;
   - add 2 more close-thunder and 2 more far-thunder CC0 takes.
5. **Phone sounds**: the "Samtong" handset (`tools/build/make_phone_sfx.py`). Add:
   - a distinct ring for a call versus a message;
   - a low-battery chirp;
   - a camera-shutter sound if the phone camera is used.
   - Keep everything original (parody brand, no real brand's sounds).

## Done when

- No line contradicts the constant rain.
- Every changed line is voiced in both languages.
- `docs/SFX_UNIQUE_MAP.md` shows no shared sound between different actions.
- `full` ends `[C1-RESULT] failures=0 actual_ending=true`.
