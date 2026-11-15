# Task for Codex / GPT-6.1 Sol (extra-high thinking): a local, realistic TTS for the game's voices

Project: THE UNCLE (Godot horror game) at `G:\Games For Playstore\the-uncle`. Reply in English.
Hardware: Windows 11, AMD Radeon RX 560 (4 GB VRAM, no CUDA), ordinary desktop CPU. Python 3.14 is installed
(`C:\Python314\python.exe`); you may create a venv under `G:\Games For Playstore\tts_local\` (outside the project).

## Goal
A local TTS that sounds natural (not robotic), runs on this PC without a cloud quota, and plugs into the existing voice
pipeline. Today the game uses Deepgram (English) and Gemini (Urdu) through `tools/deepgram_tts.py`,
`tools/gemini_revoice.py` and `tools/build/voice_pacing.py` (read them first: CAST per character, MOODS, stems from
`docs/VOICE_LINES_FINAL.csv`, Urdu text in `data/i18n_ur.json` "dialogue", output folders under
`G:\Games For Playstore\TheUncle_Assets\voice_*`, final files in `assets/audio/voice_final/<lang>/`).

## Steps
1. Research and pick (with a short written comparison) what really runs well on an RX 560 / CPU in 2026:
   English: Kokoro-82M (kokoro-onnx, CPU or DirectML), plus any newer small model that beats it; Urdu: the realistic
   options (e.g. facebook/mms-tts-urd, XTTS-v2 via Hindi with Urdu->Devanagari transliteration, any newer multilingual
   small model that supports Urdu). Licences must allow a commercial game (note each).
2. Install the best English option and the best Urdu option in the venv (no system-wide installs; no admin).
3. Write `tools/local_tts.py`: same interface style as `tools/gemini_revoice.py` (`--lang en|ur`, `--stems a,b,c`,
   `--compare`), a CAST mapping each speaker (Uncle Nadeem: old, slow, warm-but-wrong; Arham: young, tired, uneasy;
   Sub-Inspector Farhan Ali; Attendant: old night-shift worker; TV anchor; radio newsreader) to the model's voices,
   speed / pitch per character, output to `TheUncle_Assets/voice_local_<lang>/<stem>.wav` (24 kHz mono).
4. `--compare`: render these 6 stems in both languages: uncle_door_greeting, uncle_hallway_reply, aarav_hungry,
   station_attendant_2, aarav_arrive_1, police_farhan_greet - into `evidence/tts_compare/local/` next to the existing
   Deepgram / Gemini takes so the developer can listen side by side. Report the generation speed (seconds of audio
   per second of compute).
5. Do NOT replace any file in `assets/audio/voice_final/`; the developer decides after listening.
- Do NOT edit any game script or scene; only `tools/local_tts.py` (new), optionally a `tools/local_tts_README.md`, and
  rows in `docs/ASSET_LICENSES.md` for the model licences. Never print or store API keys. Do NOT commit.

## Deliver
Which models you installed and why, exact commands to regenerate, speed numbers, the comparison file list, and your
honest verdict per language versus Deepgram (English) and Gemini (Urdu).
