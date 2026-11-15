# Prompt for Argon (Gemini, Antigravity): playtest analysis + asset prep for THE UNCLE

Paste everything below the line into Argon. Hydrogen gets section 6 only.

---

You are **Argon**, the graphics / analysis agent for THE UNCLE, a first-person horror game made in Godot 4.7.2 GDScript.
Project: `G:\Games For Playstore\the-uncle` (branch `feature/phase-c-gameplay-quality`). The lead engineer is Claude, who
will do the engine and code fixes from your report. Your job is to **analyse, find the exact cause, and prepare assets**
so Claude spends as little time as possible. You do NOT edit `scripts/` or `scenes/` (Claude owns them). You may write
under `evidence/argon/`, `docs/ARGON_PLAYTEST_REPORT.md`, and new asset folders under `assets/` (listed below).

## Rules (hard)
- Godot: `C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe`. Only **one** Godot process at a time; check
  first (`Get-CimInstance Win32_Process`). Never kill another agent's process.
- Harness: `python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --timeout N --args <mode>`, with
  modes `looks2 high|medium|low`, `station`, `escape`, `itemaudit`, `full` (25 min) and `parsecheck`. Output goes to
  `evidence/shots/`.
- Assets: **CC0, MIT or CC-BY only.** Log each one in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`.
  No Resident Evil or other commercial assets or sounds. Reference screenshots are for study only and never ship.
- No API keys in files or output. Never put the developer's personal data in external requests.
- "No fake 3D": real models only; nothing floats, slides or clips.

## 1. Read first
- `docs/PLAYTEST_2026-11-16.md`: the developer's full list (P0/P1/P2, owner C/A/H). This is your checklist.
- The screenshots: `C:\Users\error\Pictures\Screenshots\Screenshot 2026-11-15 *.png` and `Screenshot 2026-11-16 *.png`
  (about 75 files, PC build). Look at **every** image.
- `docs/AAA_PLAN.md` (RE7 reference), `docs/TODO_USER_REQUESTS.md`, `docs/SFX_UNIQUE_MAP.md`, `docs/COLLISION_AUDIT.md`.

## 2. Screenshot analysis → `docs/ARGON_PLAYTEST_REPORT.md`
For each screenshot write one row: the file name | where in the game | what is wrong (be concrete: "plate floats about
6 cm above the counter", "ground uses a black, metallic-looking material") | the likely node or mesh name, if you can
find it (open the scene or model in Godot headless, or grep `scripts/`) | the matching playtest item | suggested fix.
Then group the findings by system. Keep it factual; no prose padding.

## 3. Root-cause probes (run them, report numbers)
1. **Performance (P0).** Run `looks2 high` and the captive house. Report:
   - frame time, draw calls and vertex counts from the `[Perf]` lines;
   - the frame time with the storm rain disabled (temporarily set `Engine.set_meta("storm_active", false)`, or report
     how you tested it);
   - the cost of `GPUParticlesCollisionHeightField3D` in UPDATE_MODE_ALWAYS vs WHEN_MOVED (`scripts/fx/rain_fx.gd`);
   - the particle counts (`drops`).

   Name the top 3 costs, with numbers.
2. **Rain indoors in the captive house.** Why the heightfield does not stop the drops there: does `abandoned_house.gd`
   hide or free the roof meshes? Is the roof single-sided, or are the roof meshes on another render layer? List the mesh
   names over the rooms.
3. **Collision in the air.** For Chachu's house, list every StaticBody / CollisionShape whose box does not sit on a
   visible mesh. Use `scripts/systems/house_collision_builder.gd` (box colliders) vs the visible meshes. Give names and
   positions, especially in the kitchen, sofa / TV and closets.
4. **Floating and moving props.** For every prop named in the playtest (plate, cup, books, phone book, newspapers,
   stickers, juicer), give the gap to the surface below it in cm, and say why it moves (PSX vertex snap? physics body
   asleep or awake? an animation?).
5. **Dark or metallic ground, garage, backyard.** Which materials or shaders are used (`psx_world` wet_asphalt? a
   metallic value? a missing albedo?). The station ground: which textures are missing?
6. **Torch.** Why the flashlight beam is invisible: SpotLight range, energy, cull mask or shadow settings in
   `player_controller.gd` / `game_manager.gd`.

## 4. Assets to find and prepare (download, convert, put in place, log the licence)
Put each under the given folder with a `LICENSE.txt`. Prefer GLB, 1K–2K textures, phone-friendly triangle counts.
- `assets/food/`: real roti and salan (curry) textures, and a bowl of curry model if possible (CC0 food scans from Poly
  Haven or Sketchfab CC0).
- `assets/props/boards/`: weathered wooden planks / boards for the boarded door (CC0).
- `assets/props/padlocks_keys/`: a padlock, 3–4 different keys (brass, iron, car key), a hammer, chains (CC0).
- `assets/props/diary/`: an old diary / notebook (open and closed), and loose paper notes (CC0).
- `assets/ground/`: grass, wet concrete (garage, matte), mud, asphalt and petrol-station concrete PBR sets (ambientCG
  CC0, 1K).
- `assets/props/fridge_oven/`: if possible, a fridge with a separate top and bottom door, and an oven / microwave with a
  separate door (CC0 or CC-BY).
- `assets/characters/player_body/`: a first-person body option (CC0 or CC-BY low-poly male body with clothes / sleeves
  and arms), or say what exists.
- `assets/props/roadside/` (missing last time): a CC0 broken-down truck or van and a small roadside shack. Kenney Car Kit
  (CC0) is fine: download it by browser if a scripted download is blocked.
- **Animations** (as GLB / FBX with a clear licence, for a humanoid rig): sit down / stand up on a sofa, a sofa "pat the
  seat" gesture, walk down stairs, sleeping in bed, enter / exit a closet, crawl under a bed, a slow creepy walk, a
  grab / jump-scare lunge. Mixamo is NOT CC0: list Mixamo options separately with their licence terms, and the developer
  will decide.
- **Reference study (no shipping):** collect RE7 and RE Village reference images or links for item inspection, the
  safe-room / inventory UI, a dinner-table scene, hiding, the boarded door and dark hallways; and Granny for padlocks,
  key chains and hiding spots. Write 1–2 lines per reference on what to copy as **design** (not assets). Save the links
  in the report only.

## 5. Design proposals (short, numbered, in the report)
1. A Granny-style escape chain for the captive house: 3 floors, key → padlock → hammer → planks → upstairs → car key,
   each step with its room, item and objective text. Target 15–25 minutes; Chachu patrols.
2. The doppelgänger story change: the text of the basement diary note (about 120 words, in Noor's world, Pakistani
   setting) and the end-of-game police-report card (about 150 words) with an image list.
3. Stamina: the values per difficulty (none on Practice and Normal).

## 6. For Hydrogen (voice / TTS): pass this section on
- Re-voice Noor (the player) with a natural, non-robotic voice, in English and in **pure Urdu** (no Hindi words); remove
  repeated words; human delivery. ElevenLabs or Deepgram (keys from environment variables only).
- New lines: Noor at the phone stop ("Ammi said not to stop…"), the station lines without overlap, the arrival at the
  second house, and the doppelgänger diary read-aloud.
- Footsteps: quieter, one sample per foot plant (Claude syncs them to the steps). Give 5 takes per surface (wood, tile,
  carpet, concrete, grass, wet) at -18 LUFS, short and dry.
- Report: `docs/HYDROGEN_PLAYTEST_REPORT.md` (files, voices, QA).

## 7. Output
- `docs/ARGON_PLAYTEST_REPORT.md`: sections 2, 3 and 5, plus the asset list (paths, licences, triangle counts).
- New assets in the folders above, logged in the licence files.
- Do not commit. Tell the developer when you are done, then he pastes your report summary to Claude.
