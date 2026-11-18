# GEMINI TASK — THE UNCLE: GENERATE THE FINAL BILINGUAL ENGLISH + PAKISTANI URDU VOICE PACK

**Mode:** Execute the approved TTS production task. Do not run another broad research audit, model comparison, Hindi experiment, or full dialogue rewrite. The dialogue has already been independently rewritten in the supplied package.

**Game:** The Uncle  
**TTS provider/model:** ElevenLabs Eleven v4  
**Languages:** English (`en`) and Pakistani Urdu (`ur`) only  
**English is the default game language. Urdu is the optional language selected by the player at the start of the game.**

---

## 1. Read the supplied package first

Read these files before generating anything:

1. `docs/DIALOGUE_REWRITE_REPORT.md`
2. `data/dialogue_rewrite.json`
3. `data/dialogue_master.json`
4. `data/i18n_ur.json`
5. `data/voice_v2_script.json`
6. `data/chacha_barks.json`
7. `data/voice_v2_directions.json`
8. `data/audio_generation_manifest.json`
9. `data/pending_voice_lines.json`
10. `docs/BLOCKERS_AND_STORY_WORK_REPORT.md`
11. `docs/CHARACTER_IDENTITY.md`
12. `docs/STORY_REVIEW.md`

The latest package-level identity and story-work documents take precedence over stale references in the older `data/story.md` when identifying the player-facing name and current spoken-line work.

**Do not silently alter the story, characters, timeline, setting, endings, clues, or relationships.** The player-facing protagonist is Noor. Preserve old `aarav_*` internal IDs and stems. Chachu, Uncle Nadeem, and Chachu Nadeem are the same character. The current fictional location remains Gulshan Enclave / Briar Lane. Do not relocate the game to Multan.

## 2. The game's language system is locked

The game has exactly two selectable languages:

- **English (`en`) — DEFAULT.**
- **Urdu (`ur`) — OPTIONAL.**

The player selects English or Urdu in the existing start-of-game language selection. Preserve the current settings and selection flow; do not add Hindi or another language.

For each spoken line:

- Generate English audio from the exact approved `en` field.
- Generate Urdu audio from the exact approved `ur` field.
- The language selector must choose the matching language's subtitles and voice assets.
- Never translate English into Urdu during TTS generation.
- Never translate Urdu into English during TTS generation.
- Never make one language a literal word-for-word copy of the other.
- Never change character intent, story facts, clues, or scene outcomes to make a translation easier.

The English and Urdu scripts are separately authored performances with shared story meaning. Use the approved text fields as they are.

### Urdu requirements

Urdu is the actual language, not a Hindi variant for game presentation.

- Use the supplied Urdu text in proper Urdu script.
- Use `language_code = "ur"` for Urdu generation.
- Use natural Pakistani Urdu pronunciation and vocabulary.
- Do not use Hindi/Devanagari script.
- Do not translate the dialogue into Hindi.
- Do not use Roman Urdu as the source text.
- Do not silently replace Pakistani Urdu expressions with Indian Hindi vocabulary.
- Do not alter an approved Urdu line simply because the provider's TTS struggles with one word. First use supported pronunciation guidance or an appropriate pronunciation dictionary, and record the correction separately if the original source text must remain unchanged.

### English requirements

- Use the approved English text exactly.
- Use `language_code = "en"`.
- Follow the existing voice-direction contract: consistent British or American English; do not use a caricatured accent or theatrical trailer-narrator delivery.
- English must sound like natural dialogue written by a person, not a formal translation of Urdu.

## 3. Generate with ElevenLabs Eleven v4 directly

Use ElevenLabs Eleven v4 as the selected production target. Do not spend Gemini usage on comparing v3, v2, Hindi TTS, open-source models, or unrelated providers.

Verify that the current ElevenLabs API endpoint, model ID, account, and selected language codes are available. If Eleven v4 or Urdu is blocked by a concrete API limitation, stop and report the exact error. Do not silently switch the model or language.

Use the API credentials from:

`C:\Users\error\Desktop\APIS.txt`

Credential security is mandatory:

- Never print or echo API keys.
- Never place keys in scripts, JSON, logs, screenshots, reports, command history, or Git.
- Do not copy the file into the project.
- Keep credentials in a secure local environment.
- Verify each key's workspace/account, actual remaining quota, access, and plan.
- Do not assume that three keys equal three independent 10,000-credit balances.
- Do not spend beyond the verified available quota.
- Do not upgrade a subscription or purchase credits automatically.

The developer intends the game to be commercially distributed. Verify that the account used for final production audio has the required commercial-use rights. Do not ship audio generated under a non-commercial/free entitlement. If only a non-commercial account is available, create at most a clearly labelled internal test sample and stop before producing the shipping pack.

Do not use the Epidemic API credential for this task. Its earlier probe returned HTTP 401 and game-distribution licensing was not established.

## 4. Character identity and voice consistency

Use one stable voice identity for each character in each language. A voice may have separate English and Urdu IDs only when necessary for natural language performance, but the actor profiles must still preserve the same character identity: perceived age, gender, vocal weight, texture, temperament, and speaking rhythm.

Use the following preferred previously auditioned ElevenLabs candidates if the IDs are still available in the account. These were already auditioned in the earlier project review; do not spend credits re-running a broad voice comparison.

| Character | Preferred voice | ElevenLabs voice ID | Direction |
|---|---|---|---|
| Noor | Kamran_M | `GnmcdQ5D9NktfEwK2h3j` | Young male; target youthful 18–19 vocal impression; restrained, natural, expressive only when the scene requires it |
| Chachu / Uncle Nadeem | Amjid | `vH5LP38dcYJ3CIbC2rKX` | Strong adult male, around 47; warm and familiar at first, quietly controlling and frightening later without changing identity |
| Sub-Inspector Farhan Ali | Naqsh | `L1f58R08RFtEqY28c3BT` | Male, around 40; tired, observant, measured authority |

If any preferred ID is absent or inaccessible, select one suitable voice from the connected ElevenLabs voice catalogue that matches the written role profile, record the exact ID, and use it consistently. Do not create random per-line voices.

For Attendant, Radio Announcer, TV Anchor, and Unknown Caller, choose one appropriate fixed voice per role and language. Keep broadcast voices clear and neutral, not horror-theatrical. Keep the Unknown Caller distinct if the current story actually retains that role.

**Important:** The `default_*` voice IDs and stock-speaker labels in `data/voice_v2_directions.json` are from earlier local audition work. They are not ElevenLabs voice IDs. Do not use them as ElevenLabs IDs. The older Deepgram Aura, Matcha, and Gemini TTS engine assignments in `data/voice_cast.json` are legacy metadata, not the new production engine.

## 5. Small quality gate, then direct batch production

Do not run a large voice comparison. Use the already selected candidate voices and Eleven v4.

Before the full batch, generate one representative line for each character in each language that character actually speaks. This is a basic technical quality gate, not a model bake-off.

Check only that:
- The intended language is spoken.
- Urdu is natural Pakistani Urdu, not Hindi.
- Pronunciation is correct.
- The chosen voice fits the role.
- The file is free of metallic/robotic artifacts, clipped words, strange breaths, and unexpected pitch changes.
- The same voice ID will remain fixed for every line of that character in that language.

If a hard problem appears, fix the generation text/settings or choose one better matching voice and repeat only that failed check. Do not generate multiple alternative takes for every line.

Once the gate passes, generate all approved rows in `data/audio_generation_manifest.json`.

## 6. Generation manifest rules

`data/audio_generation_manifest.json` is the sole authority for the 88 currently approved dialogue rows. It contains:

- 88 dialogue rows.
- 88 English files.
- 88 Urdu files.
- 176 planned audio assets.

Generate only `generation_entries`.

Do not generate any row marked:
- `CUT_GHOST_CLICHE_DO_NOT_GENERATE`
- `HUD_SILENT_ONLY_DO_NOT_GENERATE`
- `TEXT_ONLY_DO_NOT_GENERATE`
- `VERIFY_RUNTIME_TRIGGER_BEFORE_TTS`

There are six sofa conversation lines in `holdback_entries`. Inspect the current runtime scripts and verify that each has an active trigger and is actually spoken. If a call site is confirmed, document the file/line and ask Codex to add it to the manifest in a separate reviewed data change. Do not burn credits for orphaned or unused lines.

`data/pending_voice_lines.json` contains five additional story-work lines. They do not yet have confirmed stable runtime mappings. Find their intended call sites/stems without editing production code. Keep them pending unless the exact active trigger and required stem are established. Do not invent IDs or generate duplicate lines.

The four Chachu memory barks already in the manifest are approved spoken lines. Do not generate the retired laugh clichés as TTS. A laugh must be a genuine non-verbal performance only if a current approved runtime event actually requests it.

## 7. Performance direction and speech text must remain separate

Do not append English acting notes to Urdu text or English text.

Use the manifest's `performance_direction` as generation guidance or supported Eleven v4 acting instructions. Ensure stage directions are never spoken aloud.

Examples of performance distinctions:
- Noor's inner thought: close, quiet, conversational; not a narrator.
- Noor addressing another person: natural projected speech, not inner monologue.
- Chachu's welcoming lines: genuinely warm, restrained, familiar.
- Chachu's threatening lines: controlled, intimate, quietly possessive; do not turn him into a monster voice.
- Farhan: tired but observant, credible police authority.
- Whisper: generate an actual whispered performance where a whisper take is explicitly requested; do not merely generate normal speech and lower the volume.
- Radio/TV: neutral broadcast delivery, to be spatialized later by the game.

Do not add random gasps, grunts, laughter, breaths, screams, or exaggerated horror tags to normal dialogue.

Keep the same character identity across calm, concerned, angry, frightened, and whispered performances. Emotional variation must come from acting, not switching speakers.

## 8. Audio export and mastering

Use the target format already specified in `voice_cast.json`:

- Mono
- 44,100 Hz
- Ogg Vorbis, quality 5
- Target integrated loudness: approximately -16 LUFS
- True peak: no higher than -1 dBTP
- Leading/trailing edge silence: no more than 0.15 seconds

Preserve natural breath and internal pauses. Do not time-stretch, pitch-shift, or use `ffmpeg asetrate` / `atempo`. Do not apply a generic effect chain to every character.

If the API response is not Ogg, preserve the best available source master and make a format-only encode to the target Ogg settings. Do not alter pitch, tempo, or acting.

Record per file:
- source line ID and stem
- language code
- model ID
- ElevenLabs voice ID and voice name
- relevant model/settings parameters
- actual API usage/credit cost
- duration
- sample rate and channel count
- loudness and true peak
- output path
- SHA-256 checksum
- generation status and any retry reason

No guessed metadata.

## 9. Output location and non-destructive rules

Generate all output to this folder, outside the project Git repository:

`G:\Games For Playstore\_the_uncle_voice_staging_2026-11-17`

Create:
- `en\` for English `.ogg`
- `ur\` for Urdu `.ogg`
- `manifest_generated.json` containing actual generation results and metadata
- `VOICE_QA_REPORT.md` containing pronunciation/artifact/consistency findings
- `VOICE_CAST_LOCK.json` with the final fixed voice IDs and per-character language profiles
- `credit_usage_report.md` with actual usage, remaining quota, workspace identity (no secrets), and commercial-license status
- `CODEX_AUDIO_INTEGRATION_HANDOFF.md` describing the approved staged asset paths and runtime mapping requirements

Never overwrite existing audio in `the-uncle\assets`. Keep all prior production assets intact.

The previous project audit reported many uncommitted or untracked files. Absolutely do not:
- run `git reset`
- run `git clean`
- discard working-tree changes
- restore or overwrite unrelated files
- modify `.gd`, `.tscn`, `.tres`, `project.godot`, autoloads, or production systems
- modify the language selector or settings system in this task

This is audio production and staging only. Codex remains the production-code implementation agent.

## 10. Final verification

Before reporting completion, verify:

1. All 88 manifest rows have an English and Urdu output, or an explicit failure status.
2. No output was produced for cut, HUD-only, or text-only entries.
3. Six holdback sofa rows were not generated unless runtime call sites were proven and separately approved.
4. Five pending story-work lines were not generated without stable runtime mapping.
5. Every Urdu file used Urdu text and `language_code=ur`.
6. Every English file used English text and `language_code=en`.
7. No Hindi, Devanagari, or Roman Urdu was used.
8. Noor is the player-facing speaker name while legacy audio stems remain unchanged.
9. Chachu / Uncle Nadeem aliases use the same voice identity.
10. Every output passes technical audio checks and a spoken-content spot check.
11. No credentials appear in outputs or logs.
12. Commercial-use entitlement is documented for the generated shipping assets.
13. The source Git repository and existing production assets remain unchanged.

## Final report to the developer

Return:
- Exact staging folder.
- Count of successful English assets.
- Count of successful Urdu assets.
- Failed lines and reasons.
- Confirmed voice IDs per character and language.
- Actual credit usage.
- Commercial licensing status.
- QA findings.
- Any held lines and their unresolved runtime references.
- A concise Codex integration handoff.

Do not claim that a line was generated, tested, licensed, or integrated unless you actually verified it.

**Execute this production task directly. Do not spend the remaining Gemini usage on another generic audit or comparison.**
