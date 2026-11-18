# THE UNCLE — Bilingual Dialogue Rewrite Report

**Prepared:** 17 November 2026  
**Source:** `the_uncle_dialogue_package.zip` (17 source files)  
**Scope:** Dialogue copy, Urdu localization, voice-generation eligibility, and TTS handoff.  
**No Godot scripts, scenes, project settings, or production audio were modified. No TTS credits were used.**

## 1. Language decision

The game remains bilingual:

- **English (`en`) is the default language.**
- **Urdu (`ur`) is the only optional language.**
- The player chooses English or Urdu at the existing start-of-game language selection.
- Urdu subtitles and TTS use proper Pakistani Urdu in Urdu script.
- Hindi is not a game language, subtitle option, translation target, or TTS source in this production pass.
- Roman Urdu is not used as production TTS input.
- English and Urdu dialogue are independently authored. They share the same scene facts, dramatic intention, clues, relationships, and outcome, but they do not have to share sentence structure or literal wording.

## 2. Canon and compatibility decisions

The supplied package contains documents with different ages and some conflicting information. This rewrite follows the most recent package-level identity/story-work evidence:

- Player-facing protagonist name: **Noor**.
- Chachu / Uncle Nadeem is one character and must have one stable voice identity per language.
- The current fictional setting remains **Gulshan Enclave / Briar Lane**.
- The game is not silently relocated to Gulgasht Colony, Multan.
- Internal legacy identifiers and file stems such as `aarav_*` are preserved for compatibility; they are not player-facing character names.
- The latest story-work report is used for the current pending story lines and current captions. The older `data/story.md` contains legacy protagonist/ending references and should not be treated as the sole current canon authority.
- The rewrite does not invent new story revelations or resolve unrelated canon blockers.

## 3. Rewrite coverage and TTS eligibility

| Source | Rows | Treatment |
|---|---:|---|
| `data/dialogue_rewrite.json` main `lines` | 190 | 142 non-retired rows rewritten; 48 retired legacy ghost-cliché rows preserved for compatibility and marked no-TTS |
| `extra_in_game_lines` | 48 | All 48 rewritten or clarified; 5 are ready for TTS, 6 held pending runtime-call-site verification, 37 remain text-only |
| `data/dialogue_master.json` | 190 | Synced to the rewritten main dialogue while preserving IDs, stems, source links, and existing take paths |
| `data/i18n_ur.json` | Existing full localization file | 95 exact dialogue/localization keys updated where source keys matched; all unrelated localization retained |
| `data/voice_v2_script.json` | 133 | Rewritten text synchronized; 11 HUD-silent, 48 retired cut entries, 3 lore fixes, and the current spoken set retained |
| `data/chacha_barks.json` | Existing bark set | Four approved memory barks synchronized; laugh cliché entries are not sent to TTS |

### TTS manifest

`data/audio_generation_manifest.json` contains **88 approved dialogue rows**, each with separate English and Urdu source text: **176 planned audio files**.

Do not infer that every string in the localization files is spoken. The manifest is the generation authority.

### Held pending runtime verification

Six sofa conversation lines are rewritten but held under `VERIFY_RUNTIME_TRIGGER_BEFORE_TTS`. The current supplied package does not establish their active runtime call sites. Confirm the actual script references before spending credits.

### Additional story-work lines

`data/pending_voice_lines.json` contains five lines from the latest story-work report. They need exact runtime trigger/stem mapping before generation. They are not included in the 88-row ready manifest.

### Never synthesize

Do not generate TTS for:

- `CUT_GHOST_CLICHE_DO_NOT_GENERATE`
- `HUD_SILENT_ONLY_DO_NOT_GENERATE`
- `TEXT_ONLY_DO_NOT_GENERATE`
- `VERIFY_RUNTIME_TRIGGER_BEFORE_TTS` until call sites are proven
- the five pending story lines until actual call sites and stable identifiers are mapped

This avoids wasting credits on retired prototype voices, HUD-only captions, inventory observations, diary text, or non-spoken UI strings.

## 4. Important corrected content

- The hinge-screw Urdu line is corrected; the unrelated “clothes pegs and string” text is no longer used for the hinge-screw discovery.
- The TV bulletin refers to the two missing people established by the current story evidence; the unsupported third missing-person report is removed.
- Repeated English/Urdu dialogue was made more distinct where it was duplicated.
- Character address is context-sensitive: Noor can use familiar `چاچو`, while formal speakers can use respectful forms where appropriate. Do not globally replace every `چچا` with `چاچو`.
- Dialogue is kept concise and speakable. Long broadcast lines may still need subtitle segmentation/timing in the game; do not delete story information simply to hit an arbitrary character count.
- The diary remains text-only and its existing supernatural-sounding claims are not silently rewritten as part of this speech pass. Any conflict with a later grounded-story direction remains a canon-owner decision.

## 5. ElevenLabs production target

The handoff selects **ElevenLabs Eleven v4** as the production target. It does not ask Gemini to perform a model bake-off or a Hindi experiment.

- English API language: `en`.
- Urdu API language: `ur`.
- Urdu source must be Urdu script.
- English source must be English.
- Do not translate either field during generation.
- Use one stable voice identity per character per language. If different actors are needed for English and Urdu, preserve the same perceived age, gender, vocal weight, temperament, and performance identity across both language versions.
- Chachu / Uncle Nadeem / Chachu Nadeem are one character and must not receive different voices merely because the speaker label varies.

Previously auditioned ElevenLabs voice candidates recorded in the earlier audit may be reused if the same voice IDs are still accessible:
- Noor: `Kamran_M` — `GnmcdQ5D9NktfEwK2h3j`
- Chachu Nadeem: `Amjid` — `vH5LP38dcYJ3CIbC2rKX`
- Sub-Inspector Farhan Ali: `Naqsh` — `L1f58R08RFtEqY28c3BT`

These are preferred existing audition candidates, not a claim that every English and Urdu take has already passed final QA. Do not reuse the `default_*` local speaker IDs in `voice_v2_directions.json` as ElevenLabs IDs. For remaining roles, choose a suitable fixed ElevenLabs voice from the accessible account catalogue and record its exact ID.

## 6. Audio format and quality

Preserve the provided target format from `voice_cast.json`:

- Mono
- 44,100 Hz
- Ogg Vorbis, quality 5
- Integrated loudness target: approximately -16 LUFS
- True peak no higher than -1 dBTP
- Edge silence no longer than 0.15 seconds

Do not pitch-shift or time-stretch the speech. Do not use `asetrate`/`atempo` to fake age, gender, emotion, or character identity. Do not trim internal pauses that are part of the performance. Use native voice controls and performance directions.

## 7. Safety, credit, and licensing

`C:\Users\error\Desktop\APIS.txt` is a private credential source. Never print, echo, screenshot, commit, or copy API keys into project files or reports.

Verify the actual ElevenLabs account/workspace, model access, quota, and commercial-use entitlement before production generation. Three API keys do not necessarily represent three independent credit pools. Do not assume the approximate balances are additive.

Do not ship audio generated under a non-commercial/free entitlement in a commercial game. If the available account cannot generate commercially licensed final assets, stop after a clearly labelled internal sample or report the exact blocker for the developer to resolve. Do not use the Epidemic credential; the earlier audit received HTTP 401 and did not establish game-distribution licensing.

## 8. Working-tree protection

The source audit reported a large set of prior uncommitted changes. Preserve the working tree:

- No `git reset`, `git clean`, bulk restore, or destructive cleanup.
- Do not overwrite existing production audio.
- Do not modify GDScript, scenes, project settings, or autoloads in this audio-generation pass.
- Generate into a separate staging folder outside the Git repository.
- Keep old audio and new audio side by side until Codex performs an explicitly approved integration.

## 9. Deliverables

This package includes:
- Updated `dialogue_rewrite.json`
- Updated `dialogue_master.json`
- Updated `i18n_ur.json`
- Updated `voice_v2_script.json`
- Updated `chacha_barks.json`
- Updated `voice_v2_directions.json`
- `audio_generation_manifest.json`
- `pending_voice_lines.json`
- The original supporting source documents and code file for context
- `GEMINI_ELEVENLABS_TTS_HANDOFF.md`

The TTS handoff is a generation task, not permission to change story canon or production code. After audio generation, Codex should receive the audio manifest and staged files for a separate integration task.
