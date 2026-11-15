# Task for Codex / GPT-6.1 Sol (extra-high thinking): natural English dialogue + voices, speaker FX, horror SFX pass

Project: THE UNCLE, Godot 4.7.2 GDScript PS1-style Pakistani horror game at `G:\Games For Playstore\the-uncle`
(branch `feature/phase-c-gameplay-quality`). Reply in English. Do NOT commit. One Godot process at a time (check no
`Godot_v4.7.2*` process runs before you start one). Never print or write API keys; read them only from environment
variables (`ELEVENLABS_API_KEY`, `GEMINI_API_KEY`, `GEMINI_API_KEY_2`, `DEEPGRAM_API_KEY`; Freesound key in the
git-ignored `.freesound_key`). Never send the developer's name or email to any service.
Story in one line: Noor (22, Karachi) drives at night to his Chachu (uncle) Nadeem's house in Gulshan Enclave after his
father's funeral; people have gone missing; Chachu is the one taking them; Noor is trapped and must escape. Read
`docs/VOICE_LINES_FINAL.csv` and `docs/NEXT_LEVEL_PLAN.md` first.

The developer's complaint, verbatim intent: the English dialogue and the radio / TV / phone voices sound "old robotic";
he wants natural, situational, realistic talk, and every sound effect better and scarier.

## Part A - rewrite the English dialogue (natural, situational)
1. Collect every English voiced line: `docs/VOICE_LINES_FINAL.csv` (stem, speaker, english), the Chachu barks
   (`scripts/ai/chacha_voice.gd` and `assets/audio/voice_final/en/barks/`), the station lines (`station_*`,
   `aarav_station_*`, `aarav_arrive_*`), the radio/TV bulletins.
2. Rewrite them as real people talk in that exact moment: contractions, broken sentences under fear, Pakistani-English
   rhythm ("Chachu", "beta", "yaar" where natural - never a caricature), whispers when hiding, breathless when running,
   Chachu warm-then-wrong, Farhan a tired professional cop, the attendant a sleepy night-shift man, the radio a real
   FM newsreader (with a station ident), the TV a real anchor. Keep every story FACT, name, number and stem unchanged;
   keep each line within about +-25 % of its current length (subtitles and pacing depend on it).
3. Output `docs/DIALOGUE_REWRITE.csv` (stem, speaker, old_english, new_english, delivery_direction) and apply:
   - the `english` column of `docs/VOICE_LINES_FINAL.csv`;
   - the matching subtitle text. Find where each line's subtitle text lives (search the stem and the old text in
     `scripts/**/*.gd`, `data/*.json`). You MAY change ONLY those string literals - no logic, no numbers, no other code.
   - Subtitle English strings are also Urdu lookup keys in `data/i18n_ur.json` ("strings"; "dialogue" is by stem): for
     every changed English string add the new key with the Urdu (re-translate when the meaning shifted; keep the file's
     format: load, add, dump `ensure_ascii=False, indent=1`; never reorder or delete).

## Part B - re-voice the English (natural voices, same stems)
1. Back up the current `assets/audio/voice_final/en/` (and `en_dg/`) to
   `G:\Games For Playstore\TheUncle_Assets\voice_backup_en_2026-11-15\` (outside the project) before touching them.
2. Generate the new lines with the most natural engine you can reach, in this order of preference: ElevenLabs
   (`ELEVENLABS_API_KEY`, model with emotion / v3 style tags), else Gemini TTS (`tools/gemini_revoice.py` style
   prompting), else the best local model from `tools/local_tts_README.md`. One consistent voice per character
   (Noor: young South-Asian man, 20s; Nadeem: man in his late 40s, soft, fatherly, slightly too calm; Farhan: man,
   40s, firm; Attendant: older man, sleepy; radio/TV: broadcast voices). Use the delivery_direction from Part A.
3. Post-process with the existing pipeline (`tools/build/voice_pacing.py --new=stems`) so loudness, trims and file
   names match what the game loads (`assets/audio/voice_final/en/<stem>.ogg`, barks in `en/barks/`). Re-time any
   subtitle duration that is hard-coded next to a changed line only if the new take is longer (string/number of that
   one call only).
4. Listen-check list: `evidence/voice_rewrite/index.html` with old vs new for every stem.

## Part C - speaker sound (radio, TV, phone, landline)
Lines heard through a device must sound like a device: band-limit (about 300-3400 Hz phone, 150-6000 Hz radio/TV),
light saturation, tiny room; the radio gets a faint static/hum bed and a short tuning tick at the start. Bake it into
those voice files (ffmpeg at `C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe`).
Find which stems play through a device (radio bulletin, TV bulletin, phone/landline calls, Farhan on the phone if any).

## Part D - horror SFX pass
`assets/audio/real/**` holds the 105+ real recordings you sourced earlier (`scripts/audio/recorded_sfx.gd` +
`recorded_sfx_loader.gd` map the legacy paths). Make every sound that carries fear better:
1. Audit what plays at the scary moments: catch / jumpscare stings (`scripts/fx/jumpscare_fx.gd`), Chachu's footsteps
   and breathing (`scripts/audio/actor_footsteps.gd`, `scripts/enemy/guest_ai.gd` audio calls), door creaks
   (`scripts/interactables/house_door.gd` - now also used for the captive house's 13 new doors), heartbeat/fear
   breath, ambience drones and room tones (`scripts/audio/ambience_beds.gd`, `scripts/ambient/captive_ambience.gd`),
   item/lock sounds (`scripts/systems/item_sfx.gd`).
2. Replace weak ones with better REAL recordings (CC0 preferred, CC-BY with credit): heavier wooden-floor footsteps
   for Chachu, long slow door creaks (3-4 takes), deep sub drones, distant house settles, close breathing, metal
   stingers with long reverb tails. Process for horror (pitch down a few semitones where it helps, baked reverb tails,
   no clipping, peaks about -3 dBFS, OGG Vorbis q5, mono for 3D sounds).
3. New sounds the new features need, added to `scripts/systems/item_sfx.gd` as ids: `bookcase` (a heavy wooden case
   grinding open on a hinge, ~2.4 s) and `dial` (one click of a combination-lock number wheel). Then, in
   `scripts/systems/secret_room.gd`, change ONLY these sound-id strings: in `_pull_book()` the second
   `ItemSfx.play(get_tree(), "unlock")` -> `"bookcase"`; in `_turn()` `"cursor"` -> `"dial"`. Nothing else in that file.
3b. The car and the night outside (the developer asked for these by name):
   - Car engine: real recordings of a small old petrol sedan - idle loop, a gentle rev, engine start / stop, door
     open / close, gear clunk, tyres on asphalt at ~40 km/h (loop). Find where the intro drive and the station load
     them (`scripts/cinematics/intro_director.gd` `ENGINE_LOOP`, `data/audio_mix.json` "car", and
     `scripts/systems/escape_house.gd` car start) and replace the files at the same paths (no code change needed
     unless a path is hard-coded; then change only that string).
   - "Jungle silence": a layered night-forest bed - sparse crickets, a far owl / nightjar now and then, wind in tall
     trees, and moments where everything goes quiet. Long seamless loops (60 s+), plus 6-10 one-shots for the random
     scheduler in `scripts/audio/ambience_beds.gd` / `scripts/ambient/captive_ambience.gd`.
4. Log every new file in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`, and in the SFX manifest.
5. Do NOT touch `default_bus_layout.tres`. Keep the overall mix: use `data/audio_mix.json` for levels.

## Files you may edit
`docs/**`, `data/i18n_ur.json`, `data/audio_mix.json`, `data/*.json` (dialogue text only), `assets/audio/**`,
`assets/licenses/GAME_CREDITS.txt`, `tools/**`, `scripts/systems/item_sfx.gd`, `scripts/audio/*.gd`,
`scripts/ai/chacha_voice.gd` (bark text/stems only), the two sound-id strings in `scripts/systems/secret_room.gd`,
and dialogue string literals (only the text) in any `scripts/**/*.gd`. Nothing else.

## Checks
`"C:/Users/error/godot_bin/Godot_v4.7.2-stable_win64_console.exe" --headless --path . --import`, then
`python tools/run_godot_check.py parsecheck res://debug_tools/c1_harness.tscn --timeout 200 --args parsecheck` and
`python tools/run_godot_check.py station res://debug_tools/c1_harness.tscn --timeout 700 --args station`
- no `SCRIPT ERROR`. Report: what you changed, which engine voiced what, anything you could not do.
