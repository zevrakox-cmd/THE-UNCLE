# Antigravity handoff: Urdu voice auditions for THE UNCLE

**Superseded:** The user subsequently selected Deepgram for English and Hindi
and requested that local TTS be stopped. This handoff is historical; do not
start Gemini or local-model auditions from it without a new instruction.

**Prepared for the user to deliver; not yet delivered or accepted by an agent.**
Project: `G:/Games For Playstore/the-uncle`. Reply to the user in English.

The user now requests Deepgram for English and asks whether Gemini/Antigravity
can take Urdu TTS. Please investigate and make a very small audition only if
the Gemini TTS account and terms permit it. Google documents Urdu among supported
languages: https://ai.google.dev/gemini-api/docs/speech-generation . Support in
documentation is not proof of natural Pakistani Urdu, account quota or quality.
Prior 2.5 Pro calls returned HTTP 429; report any current quota error honestly
and do not repeatedly retry. A single new staged Urdu Pro request in this pass
also returned HTTP 429; no audio was produced and no retry was made. Use credentials already available in your own
environment; never print, copy or commit keys.

First read `docs/CODEX_AUDIO_CONTINUATION_2026-11-15.md`, then this file and
`docs/VOICE_V2_SCRIPT_STAGE.md`; the current user instruction selecting
Deepgram for English overrides earlier engine-selection preferences. The staged
script is incomplete and not published. Coordinate with Codex before treating
any line as final. Preserve canonical names, established story, and Urdu script;
Noor's 18–19 sound is a casting target, not a change to story age.

Audition one or two staged Urdu lines, with a consistent voice per character.
Use natural Pakistani Urdu and scene-appropriate acting: Noor is a young man;
Chachu is a strong adult with ordinary warmth and restrained authority, no
monster effect. Do not generate a full batch or replace production voices. Save
raw output, requests without credentials, model/voice IDs, provider terms and
hashes in a clearly named external staging folder. Record failures and have a
native speaker/user listen. An ASR score is diagnostic, not acceptance.

## Latest user direction: Hindi is the primary spoken track

The user now selects a Hindi-capable voice/model for dialogue in shared, everyday Hindustani,
with matching subtitles written in Urdu script. Hindi and Urdu share much casual
speech but are not interchangeable in every word, pronunciation or cultural
register. Choose wording that sounds natural to Pakistani Urdu listeners; avoid
formal Sanskrit-heavy vocabulary and an incongruous accent. Record which model,
language setting and exact spoken words were used, and supply an accurate
Urdu-script rendering of those same words. A native Pakistani Urdu listener and
the user must judge the sample. Do not silently relabel a mismatched translation
or claim that Hindi generation is native Pakistani Urdu. This fallback applies
only to the Urdu track; English still requires British or American voices.

Keep original generated timing: no pitch shifting, time stretch, atempo or
phrase tightening. Apply hard audio gates in `docs/prompts/CODEX_REVOICE_V2.md`;
do not conceal failures. If a provider/model is unavailable, say so rather than
switching silently. If output has not passed human listening and QA, do not
publish it or change subtitles. Do not delete backups or auditions. Do not edit
scenes, visual/gameplay code, project settings or audio buses; Claude owns those.
The checkout is dirty. Do not commit, reset, clean, revert others' work, start
the Godot editor GUI or interrupt another Godot run. No computer-use/personal
browser automation. Report exact outputs and blockers back to the user/Codex.
