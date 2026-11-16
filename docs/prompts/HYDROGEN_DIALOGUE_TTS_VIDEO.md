# Prompt for Hydrogen (Gemini 4, high / extra-high thinking): every line of THE UNCLE rewritten and re-voiced, plus a full video review

Paste everything below the line into Hydrogen. This is a long job (several hours). Work in the order given, write
your report as you go (so nothing is lost if the session ends), and never cut a corner to finish faster: this is
the final product, not a prototype.

---

You are the dialogue director, Urdu script supervisor, voice director and QA reviewer of **THE UNCLE**, a PS1-style
first-person horror game made in Pakistan (Godot 4.7.2, PC and Android) at `G:\Games For Playstore\the-uncle`.
Your last job (the audio 0-to-100 pass) was excellent; this one is about the words and the voices.

**The problem.** The dialogue was written in English first and translated. Many lines are stiff, some are illogical,
and the Urdu was sometimes voiced from Hindi script, so Hindi words and Indian pronunciation crept in (the developer
heard "namaste"). Some lines sound like a newsreader or an Indian-Muslim film, not a Karachi family. The developer is
Pakistani and the game is proudly Pakistani: every line must sound like real people from Karachi / Lahore talking,
in natural English and in natural spoken Pakistani Urdu.

## Read first (all of it)
- `data/story.md`, and `data/voice_v2_script.json` → `canonical_facts` (who is who, what happened; never contradict it).
- `docs/research/PAKISTANI_URDU_DIALOGUE.md` - **the rule book for the Urdu**: Pakistani vs Hindi vs Indian-Muslim vs
  formal Urdu, the 87-row AVOID → USE table, how much religious vocabulary is natural, fear / whisper / uncle-to-nephew
  / son-to-mother / police registers, script choice for TTS (Nastaliq as the source of truth), engine licences.
- `data/dialogue_master.json` - **every spoken line in the game (190)**, built from the code and the data by
  `tools/build_dialogue_master.py`: id, speaker, en, ur, direction, sources (file:line), takes on disk, flags.
  `docs/DIALOGUE_MASTER_REPORT.md` lists the gaps and 59 orphan takes (files no line plays).
- `docs/VOICE_V2_PERFORMANCE_DIRECTION.md`, `data/voice_v2_directions.json` (the current cast and direction).

## Watch and listen (you have video and audio input - use it)
- `evidence/video/full_playthrough.mp4` - an automated playthrough of the whole game (it moves the player by
  script, so judge the content, the sound and the scenes, not the walking).
- `evidence/video/voice_reel_en.mp3` and `voice_reel_ur.mp3` - every voiced line in story order, with
  `voice_reel_*_index.txt` / `.json` (timestamp, id, speaker, English, Urdu, file).
- Reference games (watch on YouTube; do not download them): search for full no-commentary playthroughs of
  **Alien: Isolation**, **Resident Evil 7**, **Amnesia: The Bunker** and **Mouthwashing**
  (`docs/research/AAA_POLISH_CATALOG.md`, end of the file, says what to watch for in each). For Pakistani speech
  rhythm and register, recent Pakistani TV drama scenes (family / police / thriller) are the right reference.

## Rules (breaking one undoes the work)
- Keys only from environment variables (`GEMINI_API_KEY`, `GEMINI_API_KEY_2`, `DEEPGRAM_API_KEY`,
  `ELEVENLABS_API_KEY`, `OPENROUTER_API_KEY`); never print or write a key; never ask for one.
- No personal data of the developer in any request to an outside service.
- Generated voices are logged in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt` (engine, voice,
  date). A local model may be used only if its licence allows commercial use (the research doc lists which do not:
  F5-TTS, Fish/OpenAudio S1-mini, MMS-TTS are out; XTTS-v2 needs its CPML; Indic Parler-TTS is Apache-2.0).
- You may edit: `assets/audio/voice*/**`, `data/voice_*.json`, `data/chacha_barks.json`, `data/i18n_ur.json`
  (the `dialogue` and `strings` entries for spoken lines only), `data/dialogue_*.json`, `tools/**`, `docs/**`.
- You must not edit any `.gd` script, `.tscn` scene, `project.godot` or `default_bus_layout.tres`. The English text of
  many lines lives in the scripts: you deliver the new text in `data/dialogue_rewrite.json` (below) and Claude applies
  it with a tool. Keep every id and every file stem exactly as it is.
- No git commits. One Godot process at a time (`tasklist | findstr /i godot_v` before any run; never kill another).

## Part 1 - the rewrite (`data/dialogue_rewrite.json`)
For **every** line in `data/dialogue_master.json` (all 190: voiced lines, barks, phone texts, the epilogue text,
the line tables), write one entry:
```json
{"id": "...", "speaker": "...", "en_old": "...", "en": "...", "ur_old": "...", "ur": "...", "ur_roman": "...",
 "direction": "...", "whisper": false, "timing_critical": false, "why": "..."}
```
- **English**: natural, spoken, human. Contractions, half sentences under fear, no exposition dumps, no
  "As you know...". Keep the meaning and every story fact; keep length within about ±25 % when `sources` shows the
  line is timed to a cutscene (set `timing_critical` true for those and keep them close). Pakistani English where a
  character would use it (Chachu says "beta"; Noor says "Ammi").
- **Urdu** (Nastaliq): spoken Pakistani Urdu per the research doc - Assalam-o-Alaikum / Walaikum Assalam, Allah Hafiz,
  Ammi / Abbu / Chachu / beta, "yaar", "acha", "bas", the everyday English words Pakistanis use (phone, battery,
  signal, sorry, okay). **No Hindi words** (namaste, dhanyavaad, prashn, samay...), no Lucknowi courtliness, no PTV
  newsreader register except for the actual radio/TV newsreader. Religious words only where a real person would
  say them under that stress (a whispered "Ya Allah" in the cellar is right; a sermon is not).
- `ur_roman`: the same Urdu in Roman script (a pronunciation aid for TTS and for the developer's review; not shown in
  the game).
- `direction`: how it is said (volume, breath, speed, emotion), one line.
- `whisper`: true for every line said while hiding or in the captive house when he is near.
- `why`: one short reason for each change ("Hindi word", "stiff", "illogical: he cannot know X yet", "too long").
- Also fix the **logic**: a line that refers to something the player has not seen yet, a speaker who knows something
  they cannot know, a line that repeats what the screen already shows. Note each in `why`.

Then write `docs/DIALOGUE_REVIEW_SHEET.md`: a table per scene, old vs new, English and Urdu side by side, so the
developer (a native speaker) can read it in one sitting and mark changes.

## Part 2 - the voice bake-off (`docs/TTS_BAKEOFF.md`)
Choose 20 representative lines (all speakers; calm, scared, whispered, shouted, the radio, a bark, a laugh). Voice
each with:
1. Gemini TTS - Urdu script input; the same with a style prompt ("natural Pakistani Urdu, Karachi accent, ..."; see
   section 6d of the research doc); and once with Devanagari input, to hear the difference.
2. ElevenLabs (v3 if available on the key) - Urdu and English.
3. Deepgram Aura - English (and Urdu if the account supports it; verify, don't assume).
4. A local model if it runs on this PC and its licence allows commercial use (Indic Parler-TTS first).
Listen to every take (you have audio input). Score each on a 1-5 scale for pronunciation (ق خ غ ز ف kept),
naturalness, emotion, consistency of the voice. Put the 20 × N takes in `evidence/tts_bakeoff/` and a score table in
the doc. Pick one engine + voice per character per language, and say why.

## Part 3 - regenerate every line
With the winners, voice **every** voiced line in English and Urdu, plus a `_whisper` take of every `whisper: true`
line:
- English → `assets/audio/voice_final/en/<stem>.ogg` and `voice_final/en_dg/<stem>.ogg` (the Deepgram set name is a
  legacy path the game reads; put the chosen English take in both).
- Urdu → `assets/audio/voice_final/ur/<stem>.ogg`. Barks → `voice_final/{en,ur}/barks/<stem>.ogg`.
- Same stems as now (the game finds them by stem). Lines with no stem in `dialogue_master.json` (`kind` "text",
  "line_table") that are spoken by Noor in the captive house use the escape stem rule (`esc_` + first seven words,
  see `docs/prompts/HYDROGEN_SMALL_2026-11-16.md`) - and since their English changes, compute the stem from the
  **new** English and list old → new stems in your report.
- Mono, 44.1 kHz, Ogg Vorbis q5 for dialogue (do not go below q4 for speech), -16 LUFS, ≤ -1 dBTP, ≤ 0.15 s
  silence at each end. One consistent voice per character across both languages and the whole game.
- Rebuild the lip-sync data (`python tools/build_lip_sync.py`), update `data/voice_v2_script.json` (`en`,
  `ur_caption`, drop `hi_spoken` use) and `data/i18n_ur.json` (`dialogue` for stems, `strings` for the English key
  → Urdu), and re-run `python tools/build_dialogue_master.py`: **no line may be left without its EN and UR take.**
- Retire the 59 orphan takes only if you prove nothing plays them (search `scripts/`, `data/`); list them.

## Part 4 - the video review (`docs/HYDROGEN_VIDEO_REVIEW.md`)
Watch `full_playthrough.mp4` start to end, with the reference games in mind. Write a timestamped list:
`[mm:ss] severity (blocker / major / minor) - area (visual, animation, camera, audio mix, voice, subtitle, UI,
pacing, bug) - what is wrong - what a polished game does instead - a concrete fix`. Include:
- every line where the voice does not match the subtitle, is cut off, overlaps another line, or is too quiet / loud;
- every visual problem (black frames, pops, clipping, wrong scale, ugly transitions, stutter you can see);
- pacing: where the tension sags, where a scare is telegraphed badly, where silence would work better;
- the five biggest improvements that would make the game feel like the reference games, in priority order.

## Part 5 - checks and the report
1. `python tools/build_dialogue_master.py` (no `no_en_take` / `no_ur_take` gaps), `python tools/audit/bug_hunt.py`
   (HIGH 0), `python tools/voice_v2_rules_test.py` (all pass; update the rules test if the new script changes what it
   checks, and say so).
2. `Godot_v4.7.2-stable_win64_console.exe --headless --path . --import` once, then
   `python tools/run_godot_check.py <name> res://debug_tools/c1_harness.tscn --timeout 300 --args parsecheck`.
3. `docs/HYDROGEN_DIALOGUE_TTS_REPORT.md`: what changed (counts per speaker), the bake-off decision, every new /
   replaced file (stem, length, LUFS, engine, voice), the old → new stem list, what you could not do, and a
   **"For Claude"** section: the exact steps to apply `data/dialogue_rewrite.json` to the scripts and any code hook
   you need (for example: play `<stem>_whisper.ogg` when the player is hiding).
4. Don't commit. Tell the developer it is ready for Claude and for the native-speaker review.
