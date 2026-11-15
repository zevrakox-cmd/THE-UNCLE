# Task for Codex / GPT-6.1 Sol (extra-high thinking): RE-VOICE EVERYTHING (v2) + a real UI sound set

Project: THE UNCLE (`G:\Games For Playstore\the-uncle`). Reply in English. Do NOT commit. One Godot process at a time.
Keys only from environment variables, never printed. Never send the developer's name/email anywhere.

## Why v2
The developer listened to the v1 voices (Gemini, docs/VOICE_HORROR_WORK_REPORT.md) and rejects ALL of them: "glitchy,
stuttering, untimed, the voices are weird - Noor and the others." Regenerate EVERY voiced line, English and Urdu: the
dialogue (`docs/VOICE_LINES_FINAL.csv` + `docs/DIALOGUE_REWRITE.csv`), the barks (`assets/audio/voice_final/*/barks/`),
station / arrival / phone / radio / TV lines, and every caption-only line added since (search `show_subtitle`,
`_set_subtitle`, `_say(` for lines with no voice file - give them stems and voice them too).

## 1. Pick the engine by MEASUREMENT, not taste
Audition 6 representative lines (calm Noor, scared whisper Noor, Chachu warm, Chachu menacing, Farhan, radio) on:
(a) Gemini 2.5 **Pro** TTS (not Flash, not 3.x) with SHORT style instructions and a fixed voice per role;
(b) Deepgram Aura-2 (`DEEPGRAM_API_KEY`, check commercial terms);
(c) the best local model that runs on this PC (AMD RX 560: DirectML / CPU) - Kokoro, plus Chatterbox (MIT,
emotion/exaggeration control) or another permissively licensed expressive model if it runs;
(d) ElevenLabs only if the account's plan allows commercial use.
Score each take automatically (section 2) and by the listening notes; choose per language (Urdu may need a different
engine than English). Record the choice and licence in `docs/voice_manifest.csv`.

## 2. Hard quality gates for EVERY take (reject + regenerate, best of up to 4 takes)
- ASR round-trip (Deepgram STT / Whisper local): word error rate vs the script <= 5 %; no repeated word or syllable
  that is not in the script (stutter detector: repeated n-grams in the transcript, or two near-identical 80-200 ms
  segments in a row by cross-correlation); nothing extra spoken (no prompt read aloud, no "okay", no breath words).
- Timing: speaking rate within 2.0-3.6 words/s (whispers 1.8-3.0); leading/trailing silence trimmed to 80/150 ms; no
  internal silence > 900 ms unless the script has "...".
- NO time-stretching, NO pitch-shifting, NO atempo, NO "tighten" passes - those caused the glitches. Only trim,
  fade (10 ms), loudness: dialogue -18 LUFS integrated, true peak -2 dBTP; whispers -22 LUFS.
- No clipping, no DC, no clicks at cuts (zero-crossing cuts), 44.1 kHz mono OGG q6.
- Consistent voice: the same speaker id / seed / reference per character for every line; check speaker similarity
  (an embedding model if available) and regenerate outliers.
- Device lines (radio / TV / phone) get the speaker FX AFTER passing the gates (band-limit, light saturation).

## 3. Timing in the game ("untimed")
For every voiced line, make the subtitle duration = audio length + 0.35 s, read from the file at runtime if a helper
exists (`scripts/systems/i18n.gd` voice paths; `story_quest_director.gd` subtitle calls) - otherwise update the
hard-coded durations (numbers only). A line must never be cut by the next one: where two lines follow each other in
code, the next waits for the previous voice to finish (the existing voice player's `finished`). Lip-sync envelopes
(`data/voice_envelopes.json`) regenerated from the new files.

## 4. UI sound set (the developer: "very bad")
Replace the files in `assets/audio/ui_horror/` (same names, so no code changes): ui_menu_open, ui_menu_close,
ui_cursor, ui_item, ui_confirm, ui_back, ui_phone_open, ui_phone_close, ui_prompt. Feel: modern survival-horror menus
(heavy, soft, analogue, a little reverb; a typewriter/case/latch character for the bag; a phone that sounds like a
real phone being taken out and unlocked) - original sounds, never ripped from a commercial game. Source from
royalty-free libraries that allow commercial use without attribution (Sonniss GameAudioGDC bundles, Kenney CC0,
Freesound CC0) or CC-BY with credit; design/layer them (60-400 ms for clicks, up to 900 ms for open/close), -16 to
-20 LUFS short-term. Log sources in `docs/ASSET_LICENSES.md` and `assets/licenses/GAME_CREDITS.txt`.

## 5. Deliver
`evidence/voice_v2/index.html`: every line, old vs new, with its QA numbers (WER, rate, LUFS, takes tried). Back up
the v1 files to `G:\Games For Playstore\TheUncle_Assets\voice_backup_v1_2026-11-15\` first.
Files you may edit: `assets/audio/**`, `data/*.json`, `docs/**`, `tools/**`, `scripts/systems/i18n.gd`, and in other
scripts ONLY subtitle durations / stems / waits for the voice to finish.
Checks: parsecheck, station, secretcheck (`tools/run_godot_check.py`) with no SCRIPT ERROR. Report.
