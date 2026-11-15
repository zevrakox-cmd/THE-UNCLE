# Voice v2 audit — 15 November 2026

Status: **incomplete, authoring only**. No production voice or subtitle was
published in this pass. The opening-scene draft is `VOICE_V2_SCRIPT_STAGE.md`.
It is not the requested complete bilingual script.

## Inventory boundaries

`tools/voice_v2_inventory.py` now also captures `_play_voice_line` calls and
uses an explicit voice path to resolve a stem before falling back to matching
text. A refreshed snapshot has 132 merged authoring rows and 124 matching call
sites: 59 `_say`, 23 `_play_voice_line`, 31 `show_subtitle`, six
`_set_subtitle` and five `_show_subtitle_raw`. These are call sites, not 124
unique spoken lines. Forty-four literals still require contextual classification;
some occur more than once. Dynamic expressions, translatable data and calls
outside these method names require separate review. Do not treat the snapshot
as a complete voice list.

The separate `scripts/systems/dialogue_database.gd` contains 132 catalogue
entries in a static source scan: nine tapes, 57 notes, five guest, four ending,
seven photo, four mirror, eight phone, five knock, one pickup, nine hint, two UI
and 21 lore. These overlap other authoring sources and contain long written
objects, stage description, quoted speech and UI labels. An `audio_path` alone
does not establish that a whole entry is speech or even reachable. House-builder
and bookshelf code reference portions of this catalogue; branch and sequence
definitions also exist. Trace consumers and classify individual utterances
before creating voice stems. Old tape dates/ages and earlier supernatural lore
may conflict with the current story; do not silently promote them to canon.

The two closet captions `Holding breath inside the closet...` and `Stepping
out...` are stage/action descriptions, not lines to read as dialogue. Other
unmatched literals still need scene-by-scene classification. Bilal is seventeen:
the refreshed inventory corrects the stale CSV entry, while the live caption
already says seventeen. Do not publish the older fourteen-year recording.

## Why the English Chachu takes diverged

Compared the saved `casting_youth_strength_1.request.json` files, not just the
human-readable scene descriptions. Both use the same speaker reference and
seed, age 0.4, deep 2.2, husky 0.8 and British accent condition 0.6. The warm
take uses `texture.authoritative=1.8` and `texture.soft=0.7`; the threatening
take uses 1.2 and 0.6. `request_for` merges scene controls over identity controls,
so the scene's `authority` actually overwrote the role's fixed value. Other
differences include serene 1 versus 2, expressive 0.5 versus -0.5, a whisper
condition, and a strong final-word emphasis/whisper span on the threatening
take. Text, loudness condition and computed speaking rate also differ. This is
a concrete confound, not proof of the perceptual cause.

Next controlled test: use the liked warm take's fixed raw identity and texture
settings for both revised lines; do not vary `authority`, `soft`, age, deep,
husky, accent, reference or seed across the comparison. Avoid final-word spans
and aggressive whispering; use only modest supported delivery changes. Compare
the same identity in a normal welcome and a restrained close threat, and retain
the request fingerprints, clean audio, hard-gate failures and human judgement.
The current positive reference has primary ASR WER 5.56%, so it is not itself a
technical pass or an accepted production voice.

## Urdu model status

The pinned Dia Urdu `model.pth` is not present in the model directory. Its
download process was still present at inspection, but the cached `.incomplete`
file was zero bytes. Do not start another copy while it remains active. Its
model card declares Apache-2.0 and describes `[ur]` input, but its example has an
undefined checkpoint variable. The checked-out upstream `pyproject.toml` pins
PyTorch/torchaudio 2.6 and Windows Triton, and its uv source points to CUDA 12.6;
that is not evidence that this AMD RX 560 can run it on GPU. No Dia package was
installed and no inference performed in this pass. Dataset provenance and
commercial suitability still need review, as do safe checkpoint loading,
training format and CPU feasibility. No current local Urdu sample is accepted.

References: https://huggingface.co/mahwizzzz/Dia-1.6B-Urdu and
https://github.com/nari-labs/dia. Model and dependency terms and hardware must be
verified at the pinned revisions before installation or inference.

## Next work

Finish tracing and classifying all sources, stage the rest of the bilingual
script, and review chronology, speaker knowledge and natural Urdu. Then make a
small set of revised-text English auditions with fixed identity and run the
recorded hard gates; human listening decides whether to continue. Research and
audition a viable Urdu voice separately. Only after acceptance should aliases,
subtitles, cancellable waits, envelopes and device processing be changed together.
The nine previously replaced UI cues still need import and in-game listening.
Godot station console/game processes were active during this pass; do not stop
them or start a second run. No tests here establish runtime or listening quality.
