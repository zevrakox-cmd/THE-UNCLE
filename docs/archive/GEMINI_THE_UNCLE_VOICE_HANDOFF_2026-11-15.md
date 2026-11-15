# Gemini handoff prompt: THE UNCLE dialogue and voice selection

**Copy everything between `BEGIN PROMPT` and `END PROMPT` into Gemini in
Antigravity.** This handoff is prepared, not sent. Codex cannot message the
Antigravity chat directly from this session.

--- BEGIN PROMPT ---

You are taking over the voice and dialogue work for THE UNCLE. Work in
`G:\Games For Playstore\the-uncle`. Reply to the user in English. The user wants
you to compare Gemini TTS through their Antigravity access, Deepgram TTS, and
local TTS, then recommend the best route based on actual listening examples.
The local engine is allowed for this comparison even though it was previously
stopped. Do not assume any provider is best before generating and listening to
the same revised lines.

## Start here

Read these files before editing or generating:

1. `docs/CODEX_AUDIO_CONTINUATION_2026-11-15.md`
2. `docs/prompts/CODEX_REVOICE_V2.md`
3. `docs/VOICE_V2_AUDITIONS.md`
4. `docs/VOICE_V2_SCRIPT_STAGE.md`
5. `docs/VOICE_V2_AUDIT_2026-11-15.md`
6. `docs/VOICE_V2_PERFORMANCE_DIRECTION.md`
7. `data/voice_v2_directions.json`
8. `docs/voice_v2_inventory.json`

Then verify live files, provider access, GPU/driver state, and running processes.
Do not assume the old inventory, hardware probe, model download, API quota, or
process state is current. The user corrected the GPU identification to a
**Sapphire RX 570 4 GB**. A Windows driver update recently caused a recognition
problem. Earlier WebGPU evidence only established an AMD GCN-4 adapter and did
not prove the exact card model. Verify the actual device and driver before
claiming GPU support. A Godot `full` harness run was active during handoff; check
current command lines, never stop Claude's run, and do not start Godot if another
run is active.

## User's current voice direction

- Use the user's available Gemini/Antigravity TTS access, Deepgram, and a viable
  local engine as candidates. Select from results, separately for English and
  Hindi if the evidence supports that. Google Gemini API returned HTTP 429 in a
  previous direct API test. That does not establish whether the user's paid
  Antigravity subscription can produce audio. Check the actual TTS route in
  Antigravity first; do not retry API requests repeatedly or conflate the app
  subscription with Gemini API quota/billing.
- Hindi is the primary spoken-language direction for the Hindi track. Use
  everyday, natural Hindustani and provide matching captions in Urdu script.
  Hindi and Urdu overlap substantially but are not interchangeable in every
  word. Captions must accurately represent the words actually spoken and should
  be reviewed by a Pakistani Urdu listener. Do not call Hindi generation native
  Urdu. English remains British or American only; no South Asian English.
- The user likes the naturalness of Deepgram's Hindi sample and selected
  `flux-rajesh-hi` as the preferred Chachu Hindi audition. Its welcome had a
  5.26% raw ASR mismatch because Nova-3 wrote `bag` in Latin script where the
  prompt supplied `बैग`; this may be script/ASR ambiguity, not proof of an
  audible error. The Rajesh capture sample had 18.75% raw WER and needs review.
  Preserve both results honestly.
- For English Chachu, the user prefers British `flux-conor-en`; the capture at
  native speed 0.90 is the current pace reference and passed automated checks
  (WER 0%, about 2.76 words/sec). The user says English Chachu still needs
  greater natural weight, maturity, and controlled aggression. Aura Zeus sounded
  as though crying; Aura Mars and Pluto were too gentle. Conor's speed-0.90
  default welcome had QA failures; speed-0.90 expressivity +1 passed ASR but was
  not accepted by the user and measured faster. The expressivity -1 variant was
  called robotic and failed WER/internal-pause gates. Do not reuse it as an
  improvement.
- Noor should sound like an 18–19-year-old young man. That is a voice-casting
  target, not a story-age change. Chachu Nadeem is a strong adult in his
  forties/fifties. He should have natural weight and authority, never a monster
  filter, artificial growl, or crying tone. Keep one identity/reference per
  character across moods and languages where the engine allows it.
- The user asks for the voice to adapt naturally to the actual situation: warm
  family conversation at the door, ordinary dinner talk with subtle control,
  tired/polite Noor on arrival, genuine whisper only while hiding, breath only
  after exertion, restrained fear when warranted, and close controlled authority
  at capture. Do not make every line a horror trailer. Preserve action, breath,
  bite, camera, knock, sleep, and player-control timing.

## Ownership and checkout rules

You own the spoken script, auditions, voices, and audio. Claude owns visual and
gameplay work, including lighting, environment, rigs, collisions, and scares.
The checkout is dirty. Preserve Claude's and other agents' changes: never reset,
clean, revert unrelated files, or commit. Do not modify scenes, `project.godot`,
export presets, audio buses, or gameplay logic. Do not launch the Godot editor
GUI, stop another Godot process, or use personal-browser/computer-use automation.
Do not contact anyone outside this user-controlled Gemini session.

The nine replacement UI cues under `assets/audio/ui_horror/` have source
licenses, backups, hashes, and measurements in `docs/UI_V2_MANIFEST.json`. Keep
them intact. They still need import and in-game listening. Production dialogue
voices and subtitles have not been replaced in this v2 phase. Keep them paired
until revised words and matching accepted audio can be staged together.

Credentials may be read only from their existing environment variables. Never
print keys, copy credentials into prompts/files, or expose `.env`. Deepgram
access was available through `DEEPGRAM_API_KEY` in the prior environment; verify
it privately. Do not reveal the key. The current Codex session has stopped the
local ZONOS server and stopped the incomplete Dia Urdu download. Start no local
service until you have checked the GPU/driver and all processes; never stop
another task to free resources.

## Current candidate state and evidence

- **Deepgram:** Small audition artifacts are under
  `evidence/voice_v2/samples/` and external staging
  `G:\Games For Playstore\TheUncle_Assets\voice_v2_2026-11-15\auditions\`.
  Listening pages: `evidence/voice_v2/hindi_deepgram.html`,
  `evidence/voice_v2/chachu_flux_comparison.html`, and
  `evidence/voice_v2/chachu_scene_performance.html`.
- **Gemini:** Previous Gemini TTS API call returned HTTP 429. Test via the
  account's actual Antigravity capability if available. Save the selected model,
  voice, request text/style, output hash, exact error or success, and account/API
  route distinction. A model name in the Antigravity chat menu alone does not
  prove it has TTS capability.
- **Local:** ZONOS3-Mini model shards/runtime are present in
  `G:\Games For Playstore\tts_local\models\zonos3-mini\web` and
  `G:\Games For Playstore\tts_local\zonos3-src`; its local server is stopped.
  Prior auditions found the English engine natural but casting/identity needed
  work; local Urdu was rejected as robotic. Do not repeat rejected Urdu settings
  as if they were new. Hindi is listed as a supported language and can be a new
  small audition if GPU/driver/runtime support is verified. Dia Urdu is not
  installed: its `model.pth` download was incomplete, and its checked
  dependencies targeted CUDA/Triton; do not claim RX 570 GPU support or install
  it without a pinned-revision hardware/dependency/licence review. Prefer one
  justified local test, not a broad model installation spree.
- **Authoring:** `docs/VOICE_V2_SCRIPT_STAGE.md` is only a partial opening-scene
  draft, not a finished script. `docs/voice_v2_inventory.json` was refreshed
  with `_play_voice_line` calls (132 merged rows, 124 matching call sites and 44
  unmatched literals requiring classification). The separate dialogue database
  also has written notes, captions, stage directions, choices, and quoted speech.
  Trace and classify before claiming the spoken inventory is complete.

## Work sequence

1. Refresh the complete spoken inventory: live dialogue, `_say`,
   `_play_voice_line`, captions that are speech, station, phone, radio, TV,
   barks, legacy lines, branching choices and any caption-only speech. Mark UI
   labels, stage directions, written lore, and nonverbal cues separately. Preserve
   internal `aarav`/`chacha` stems where compatibility needs them. Canonical
   names: Noor-ul-Arafat Lashary Baloch (normally Noor), Chachu Nadeem,
   Sub-Inspector Farhan Ali. Bilal Ahmed is seventeen; stale files may say
   fourteen. Preserve chronology and known facts; don't silently rewrite story
   age/history.
2. Complete a coherent bilingual authoring script with stable compatibility
   stem, speaker, improved English, spoken Hindi, matching Urdu-script caption,
   scene/context, emotional direction, breathing, action/timing notes, device
   processing note, and nonverbal classification. Remove needless repetition
   without deleting meaningful clues. Do not publish subtitles ahead of matching
   approved audio.
3. Choose a small identical set of representative revised lines, including
   Chachu's welcome and capture in both languages plus a Noor calm/hiding contrast.
   For each provider, keep the text identical within the language, record exact
   voice/model, style controls, language setting, native speed, seed/reference if
   supported, output hash, transcripts, raw WER, word rate, pauses, LUFS, true
   peak, clipping/DC/repetition checks, and failures. Compare the same speaker
   identity across moods. Do not overdrive emotion controls to simulate
   aggression; ordinary firm breath, pacing and stress can be more convincing.
4. Keep the first audition set small (no full batch). The user listens and human
   judgement overrides scores. Report exactly which tests passed, failed, or
   could not run. Recommend Gemini, Deepgram, local, or a language-specific
   combination only after comparing samples and provider access/terms. Preserve
   evidence that the user already liked Rajesh's Hindi naturalness and Conor's
   British identity/pacing. Ask the user to choose only after presenting concrete
   comparative audio.
5. Do not generate or publish a full voice batch before the user accepts the
   casting and examples. Never pitch-shift, time-stretch, use `atempo`, or tighten
   phrases. Use native synthesis speed only; preserve the generated speaking
   performance and timing. No device/radio/TV/phone processing before clean-voice
   QA. After acceptance only, publish aliases consistently, synchronize
   subtitles to measured clip length + 0.35 sec, make sequential waits
   cancellation-safe, preserve action beats, rebuild lip envelopes from final
   audio, update manifests/listening pages/licences, then run appropriate checks
   when Godot is free.
6. The user earlier asked to clean up rejected caches/drafts once a viable route
   existed. Since the user now wants local TTS included in the comparison, do not
   delete any local model files before its candidate test is decided. Afterwards
   inventory exact disposable caches/rejected temporary takes and preserve the
   immutable v1 backup, accepted/reference auditions, current Deepgram evidence,
   licenses, UI cues, production assets, and QA records. Delete only clearly
   disposable files covered by the user's earlier cleanup request; record exact
   targets and hashes. Never recursively delete a broad parent directory.

## Required handback

Return to the user with a concise provider comparison, playable sample links,
measured results and honest failure notes; your recommendation by language and
character; any changed authoring files; and exact remaining blockers. State that
the job is unfinished until all speech is rewritten, approved audio and matching
captions are published together, timing and envelopes are synchronized, and
runtime/import checks and in-game listening are complete. Do not claim the whole
game or voice task is done. Do not commit.

--- END PROMPT ---
