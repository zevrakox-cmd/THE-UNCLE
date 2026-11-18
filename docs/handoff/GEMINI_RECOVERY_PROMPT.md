# GEMINI RECOVERY — THE UNCLE ELEVENLABS VOICE PRODUCTION

The previous agent run terminated with an execution error. Do not assume that it completed or that it failed before doing any work. First inspect the staging directory and existing generation records to determine exactly what, if anything, was completed.

## Source of truth

Use the attached `The_Uncle_Bilingual_Dialogue_Rewrite_2026-11-17.zip` as the approved dialogue package. Read `docs/GEMINI_ELEVENLABS_TTS_HANDOFF.md` inside it and follow its character, language, licensing, file-safety, and audio requirements. The attached package is the source of truth; do not repeat the dialogue rewrite or research/model comparison.

The game has exactly two selectable languages:
- English (`en`) is the default.
- Pakistani Urdu (`ur`) is the optional language.

Generate the approved English text as English and the independently authored Urdu text as Pakistani Urdu. Never translate between them during generation. Do not generate Hindi, Devanagari, or Roman Urdu.

Use ElevenLabs Eleven v4 as specified in the handoff. Do not perform another model bake-off.

## Recovery safety — mandatory

1. Inspect `G:\Games For Playstore\_the_uncle_voice_staging_2026-11-17` before making API calls.
2. Check whether any audio files, manifests, logs, or reports already exist there. Validate any existing outputs and preserve them.
3. Resume only missing or invalid manifest entries. Never regenerate an already valid file merely because the previous agent run crashed.
4. Do not touch or overwrite files inside the `the-uncle` Git repository. Do not edit production scripts, scenes, settings, or existing voice assets.
5. Do not run `git reset`, `git clean`, restore, or destructive cleanup commands.
6. Never print, log, expose, or copy API keys. Read credentials only from `C:\Users\error\Desktop\APIS.txt` if accessible.
7. Verify the active account/workspace, remaining quota, and commercial-use entitlement before generating final game assets. If the entitlement is not commercial, stop before production generation. Do not buy credits or upgrade plans.
8. Do not use the Epidemic API.

## Execute in small resumable batches

The manifest contains 88 approved generation rows (88 English + 88 Urdu planned files). Do not attempt all 176 API generations in one uninterrupted agent execution.

- First validate the ZIP, manifest schema, voice IDs, output folder, API access, quota, and commercial entitlement without spending credits.
- Then generate one batch of no more than 8 dialogue rows (up to 16 audio files) per execution.
- After each individual asset, save its status, output path, voice ID, language, duration, technical metadata, API usage, and SHA-256 in a resumable progress manifest.
- Use bounded retries (maximum 2 retries per failed asset); do not retry transient failures indefinitely.
- If the agent execution is interrupted, the next run must inspect the progress manifest and audio files, verify completed files, and resume from the first missing/invalid asset.
- Do not mark a batch complete until each generated file has been checked for non-empty valid audio, correct language, and successful decode.
- After each batch, report completed rows/files, failed rows, credits actually spent, credits remaining, and the exact next resume point. Then stop. Do not start another batch automatically.

## Do not generate excluded or unverified entries

Follow `data/audio_generation_manifest.json` exactly. Generate only `generation_entries`. Do not generate cut, HUD-only, text-only, or `VERIFY_RUNTIME_TRIGGER_BEFORE_TTS` entries. Do not generate the six holdback sofa lines or five pending story-work lines unless their active runtime triggers have been verified and separately approved according to the handoff.

## Voice consistency

Use the preferred voice IDs in the handoff if available and authorized. Lock one consistent voice identity per character per language. Do not pick random voices for individual lines. Apply the line's `performance_direction` as generation guidance, never as spoken text. Avoid artificial pitch/time shifting, robotic processing, invented gasps, or generic horror acting.

## Immediate task for this run

Perform the non-spending validation first. If all prerequisites pass, generate **only the first 8 eligible manifest rows**, then checkpoint and stop. If any prerequisite fails, do not spend credits; report the exact blocker and evidence.

Return concise, factual results. Distinguish verified facts from assumptions. Never claim audio was generated, tested, licensed, or saved unless you verified it.
