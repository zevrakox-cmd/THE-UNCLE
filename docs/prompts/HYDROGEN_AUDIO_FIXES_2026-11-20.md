# Prompt for Hydrogen: audio fixes from the 20 Nov test (THE UNCLE)

The project is at `G:\Games For Playstore\the-uncle` (Godot 4.7). A tester played the Android build. The audio quality was praised, but timing, pacing and consistency were not.

Rules:
- Edit only the audio files and `data/audio_mix.json` / `data/audio_generation_manifest.json`.
- Do not touch scripts. If a script change is needed, write it down for Claude instead.
- One Godot process at a time: check `tasklist | findstr /i godot_v` first.
- No commits. Report what you changed and how you checked it by listening.

## 1. TV news scene: the voice changes mid-conversation
While watching the news with Chachu, some lines suddenly sound like a different TTS voice.

**Scene lines:** `uncle_sofa_pat`, `uncle_tv_line1`, `tv_news_bulletin_n2`, `uncle_tv_react`, `uncle_bedtime_n2`, `aarav_sofa_q_alone`, `aarav_sofa_q_dadi`, `aarav_sofa_q_missing`, `uncle_sofa_a_alone`, `uncle_sofa_a_dadi`, `uncle_sofa_a_missing` (see `story_quest_director.gd` around `_sofa_conversation`).

**What to check:** every one of them exists in `assets/audio/voice_final/en`, `en_dg` and `ur`. Listen to each set and find the lines generated with a different voice model, speed or loudness from the rest of that character's lines.

**Fix:** regenerate or replace them so that, within each set, Chachu always has one voice and Noor always has one voice. Match the loudness (-16 LUFS dialogue).

## 2. Cellar sequence: pacing and repeated words
Going down to the cellar, the lines and SFX feel badly timed, and some words repeat ("Shh... sleep now, beta" can play twice; Chachu's chase barks repeat too often).

**Lines:** `story_quest_director.gd` `_cellar_trap` (belongings lines), `captive_chapter.gd` lines 149 and 279 (`uncle_abduct`), and `scripts/ai/chacha_voice.gd` (barks, 7-13 s cooldown, only the last line excluded).

**Fix:** list for Claude which bark stems should never repeat within 60 s, and any lines whose audio has leading or trailing silence. Trim that silence to under 0.15 s.

## 3. Intro has too few SFX
The opening drive and petrol station feel thin. Propose and provide 6-10 more CC0 / original SFX (car interior creaks, indicator, wipers on dry glass, distant dog, generator hum at the pump, a passing truck). Put them in `assets/audio/sfx/intro/` with a short list of where each should play, for Claude to wire in.

## 4. Footsteps and breathing (already reduced by Claude, check by ear)
Claude lowered the footsteps by 4 dB (walk -21, sprint -16, crouch -27 in `data/audio_mix.json`) and made calm breathing silent.

**Check:** listen in the house and the captive house. If the footsteps still sound "weird" (tester's word), check the footstep sample set for clicks, or for samples that differ in tone, and replace the outliers.
