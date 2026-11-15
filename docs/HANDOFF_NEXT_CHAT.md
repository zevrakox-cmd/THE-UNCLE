# THE UNCLE: handoff for the next Claude chat (written 15 Nov 2026, night)

## Paste this as the first message of the new chat

> You are taking over THE UNCLE (Godot 4.7.2 horror game) as the only lead engineer. Read
> `docs/HANDOFF_NEXT_CHAT.md` fully, then `docs/TODO_USER_REQUESTS.md` and `docs/AAA_PLAN.md`. Don't read
> `docs/archive/`. Then make a short plan and start on "Priority 1".
>
> - Use Haiku 5.5 subagents for small mechanical jobs (searching, audits, batch edits, asset downloads). Keep design,
>   engine work and final checks yourself. Work like an architect: plan, split the work, then verify it.
> - Reply in English. Be efficient: my usage is limited.

---

## 1. The project in 30 lines

- **What it is.** THE UNCLE is a first-person horror game in Godot 4.7.2 GDScript with a PS1 look on Low only. It is a
  paid Android game and also ships on PC.
- **Where.** `G:\Games For Playstore\the-uncle`, branch `feature/phase-c-gameplay-quality`. Never push; commit only when
  the developer says so.
- **Developer.** ABDUL MUEED LASHARY (Mueed). Credit him. He writes in Hindi/Urdu/English and always gets replies in
  English. He decides fast, wants you to decide design yourself, and tests manually himself.
- **Story.**
  - Noor-ul-Arafat Lashary Baloch ("Noor") drives through a monsoon night: forest road, a petrol station, then his uncle
    "Chachu Nadeem"'s house in Briar Lane.
  - Dinner, then Sub-Inspector Farhan Ali's visit, then a blackout.
  - The night includes a cellar, then captivity in a house in the forest (Granny-style escape with an RE-style
    inventory).
  - Endings:
    - **car:** Noor's own car with his keys;
    - **police:** Farhan's patrol car at the gate;
    - **door:** side door, then the car;
    - **caught:** the next night.
- **Renderers.** PC uses Forward+; phones use GL Compatibility. Quality tiers are 0 Low, 1 Medium, 2 High, 3 Ultra
  (`scripts/systems/graphics_settings.gd`).
- **Godot.** `C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe`. Run **only one Godot process at a time**.
  Check command lines first (PowerShell `Get-CimInstance Win32_Process`). Never kill another agent's run.
- **Import after adding assets:** `--headless --path . --import`. It may segfault once; rerun it.
- **Harness:** `python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --timeout N [--method gl_compatibility] --args <mode>`
  - Modes: `parsecheck`, `full` (~25 min; must end `[C1-RESULT] failures=0 actual_ending=true`), `station`, `c3`,
    `escape`, `secretcheck`, `itemaudit`, `housemap`, `looks2 low|medium|high|ultra`.
  - Output goes to `evidence/shots/<name>.console.txt`.
  - Quick compile check of one script: `--headless --path . --check-only --script res://path.gd`.
- **ffmpeg:** `C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe`

## 2. Hard rules (never break)

- No credentials in files or output. Keys come only from environment variables: `GEMINI_API_KEY(_2)`,
  `DEEPGRAM_API_KEY`, `ELEVENLABS_API_KEY`, `OPENROUTER_API_KEY`. The Freesound key is in git-ignored `.freesound_key`.
  Never print keys and never ask for them.
- Never put the developer's personal data or email in external requests.
- Leave `default_bus_layout.tres` untouched.
- Assets must be CC0 or MIT (CC-BY with credit). Log each in `docs/ASSET_LICENSES.md` and
  `assets/licenses/GAME_CREDITS.txt`. Downloads are approved for game assets.
- No fake 3D: use the supplied or downloaded real models. Nothing may float, slide or clip.
- Don't recreate copyrighted games, and don't copy Resident Evil assets or sounds. Make original sounds that have the feel.
- **Every action has its own sound** (the developer is strict about this): menu, inventory, phone, doors, notifications,
  pickups. Don't reuse sounds across actions.
- Use real brands only as parodies: "SAMTONG" phone, "Zang 4G" network.
- No APK until the developer asks.

## 3. Who does what (from now on)

- **Claude (you)** owns everything: engine, 3D, gameplay, audio integration, UI, docs and commits.
- **Antigravity (Gemini).**
  - Argon: graphics, `docs/prompts/ARGON_STORM_VISUALS_NEXT.md`.
  - Hydrogen: voice/TTS/audio, `docs/prompts/HYDROGEN_STORM_AUDIO_VOICE.md`. It uses Deepgram (EN) or ElevenLabs (the
    local TTS model was bad).
  - It may still be finishing. Its final report goes in section 8 below (the developer pastes it). After that,
    Antigravity no longer works on the project: only you do.
- **Codex** is no longer used.

## 4. State at handoff

**Done and verified in earlier runs:**
- full play-through `failures=0 actual_ending=true` (before tonight's batch);
- `itemaudit` (all 12 escape items reachable);
- escape car ending, secret room, station, c3.

**Done tonight but NOT tested (the developer asked for no testing):**
- **Storm everywhere.**
  - Files: `scripts/world/storm.gd` and `scripts/fx/rain_fx.gd`, created in `house_model_setup.gd`; `menu_storm.gd` for
    the main menu.
  - Flags (Engine meta): `storm_active`, `storm_intensity`, `storm_in_car`.
  - Audio: 18 CC0 Freesound files in `assets/audio/storm/`.
- **Props stay still:** the PS1 vertex snap and screen wobble apply only on Low.
- **Tableware settle:** `dinner_serving.gd settle_tableware`, and `set_dressing.gd` for the tray and cups.
- **Sounds:**
  - phone: `assets/audio/phone/*`, built by `tools/build/make_phone_sfx.py`;
  - main menu: `ui_horror/menu_*`, built by `tools/build/make_ui_sfx.py`;
  - the prompt tick is removed;
  - objectives get a pencil cue.
- **Phone:** SAMTONG bezel, Zang 4G network, "Messages • now" banner, double vibration.
- **Player:** stairs camera glide; interaction probe fix; arm sway that follows the run; doubled breathing fixed
  (`player_controller.gd`).
- **Police ending:** the patrol car pulls up at the gate and drives Noor away (`escape_house.gd _police_pickup`).
- Urdu strings added.

## 5. Priority 1: problems the developer reported last (fix first)

1. **Audio stutters and duplicates** ("breaths duplicate", "stuck"). Several agents layered audio systems:
   - `scripts/systems/audio_manager.gd` (huge; it also rewrites streams through a node_added hook);
   - `scripts/audio/recorded_sfx.gd` and its loader (they remap many `.tres` paths to real recordings);
   - `ambience_beds.gd`, `storm.gd`, `fear_breath.gd`, `night_audio.gd`, `horror_ambience`, and `weather.gd` (an old
     system with its own rain and lightning, which may run alongside `storm.gd`);
   - `random_events.gd`.

   Steps:
   - Find every place that starts a loop or breath, and make sure each sound has ONE owner.
   - Disable the legacy `weather.gd` rain and lightning when `storm_active` is set.
   - Check for players created every frame or never freed, and decode stalls (large `.ogg` files loaded synchronously
     mid-play: preload them).
   - Write the map to `docs/SFX_UNIQUE_MAP.md`.
   - Note: the breath double was fixed tonight (FearBreath vs the stamina breath); check whether others remain.
2. **Verify tonight's batch.**
   - `parsecheck`, then one `full` run.
   - Look at `looks2` screenshots for the rain, puddles and lightning.
   - Listen-check that the storm beds switch between outside, inside, the car and the cellar.
3. Everything open in `docs/TODO_USER_REQUESTS.md` (`[ ]` rows), then the weak points in `docs/AAA_PLAN.md`.

## 6. Key files (read only what the task needs)

| Area | Files |
|---|---|
| Story flow | `scripts/systems/story_quest_director.gd` (sqd, big) |
| Intro | `scripts/cinematics/intro_director.gd` (drive), `station_opening.gd` |
| Captive escape | `scripts/systems/captive_chapter.gd`, `escape_house.gd`, `escape_items.gd`, `secret_room.gd`, `captive_doors.gd` |
| AI | `scripts/enemy/guest_ai.gd`, `scripts/ai/hunter_director.gd` |
| Player | `scripts/player/player_controller.gd` |
| Look | `scripts/systems/atmosphere.gd`, `graphics_settings.gd`, `scripts/fx/psx_materials.gd`, `assets/shaders/night_sky_real.gdshader` |
| UI | `scenes/ui/main_menu.gd`, `scripts/ui/chilla_ui.gd`, `phone_ui.gd`, `inventory_menu.gd`, `scripts/systems/game_manager.gd` |
| Sounds | `scripts/systems/item_sfx.gd` (cue table), `tools/build/make_*_sfx.py`, `tools/build/make_storm_audio.py` |
| Test | `debug_tools/c1_harness.gd` |

## 7. Docs that still matter

Read only these:
- `TODO_USER_REQUESTS.md` (master list; keep it updated);
- `AAA_PLAN.md`;
- `ASSET_LICENSES.md`;
- `UNVERIFIED.md`;
- `CHARACTER_IDENTITY.md`;
- `ESCAPE_SYSTEM.md`;
- `docs/reference/stigmatized_property` (the pacing reference; use sparingly).

Old handoffs and plans were moved to `docs/archive/`. Ignore them.

## 8. Antigravity's final report

(The developer pastes Antigravity's handoff and report here, or into the new chat. Merge its open items into
`TODO_USER_REQUESTS.md` before starting.)
