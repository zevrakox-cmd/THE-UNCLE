# THE UNCLE — local voice auditions

**V2 correction, 15 November 2026:** the earlier Urdu auditions and Urdu duration/
RTF figures below are invalid as a voice-quality comparison. The installed Vocos
ONNX export returns `mag`, `x`, `y` (spectral magnitude and phase components),
not waveform PCM. The old tool flattened its first output into a WAV. The tool
now reconstructs the complex spectrum and runs inverse STFT (Hann1024,
hop256, centre padding) at22050Hz. Existing English auditions are unaffected.
Corrected Urdu auditions and both ASR measurements are in
`evidence/voice_v2/index.html`; production voices have not been changed by this
audition work. Matcha remains one trained speaker with one style, and cannot
provide a distinct cast or prompted acting. NumPy's random seed does not seed
the acoustic ONNX graph's random operator.

15 November 2026. Windows11, Radeon RX560 (4GB, no CUDA), Xeon E3-1271v3 (4cores/8threads),16GB RAM.
Everything is installed in private environments under `G:/Games For Playstore/tts_local/`; no system Python packages or production game voices are replaced.

## Choice and licence comparison

| Candidate | Languages / commercial licence | Decision on this PC |
|---|---|---|
| [Kokoro82M](https://huggingface.co/hexgrad/Kokoro-82M), [kokoro-onnx](https://github.com/thewh1teagle/kokoro-onnx) | English audition weights Apache2.0; runtime MIT | Installed int8 ONNX. Preferred practical English baseline: six distinct male voice presets. CPU and DirectML inference work. This does not supply a guaranteed Pakistani accent or prompted acting. |
| [Kitten TTS2 Mini](https://huggingface.co/KittenML/kitten-tts-2-mini) | Apache2.0; newer82M multilingual model, no native Urdu | Installed and rendered the same six English lines. Its English male pool gives less casting separation here. Audition before claiming it sounds better than Kokoro or Deepgram. |
| [Chatterbox Nano](https://huggingface.co/ResembleAI/chatterbox-nano) | MIT;110M English model | Considered, not installed. Interesting expressive tags; publisher CPU speed claims are not measurements of this four-core PC. No need to clone the existing cloud actors for this comparison. |
| [Urdu Matcha TTS](https://huggingface.co/AhsanTalal/urdu-matcha-tts) + [BSC-LT Vocos22kHz](https://huggingface.co/BSC-LT/vocos-mel-22khz) | Both Apache2.0; native Urdu graphemes | Installed75.3MB acoustic ONNX +53.9MB vocoder. CPU and DirectML runs completed. One native speaker; rate/pitch presets do not make six independent actors. |
| [Indic Parler](https://huggingface.co/ai4bharat/indic-parler-tts) | Apache2.0; native Urdu among its languages | Current checkpoint downloads are gated and returned401. No access terms accepted and no mirror used. Could be a stronger multilingual casting candidate with authorized access; not benchmarked here. |
| [Indic-Speak](https://huggingface.co/bodhan-ai/indic-speak) | Newer multilingual model, custom licence | Gated. Not installed or treated as commercially cleared without reviewing its access terms. |
| [Meta MMS Urdu](https://huggingface.co/facebook/mms-tts-urd-script_arabic) | CC BY-NC4.0 | Excluded from this commercial-game pipeline. |
| [XTTSv2](https://huggingface.co/coqui/XTTS-v2) | Coqui Public Model License | Excluded. A Hindi/transliteration workaround is also not a native Urdu cast. |

The Matcha card's example names a22kHz `charactr` vocoder that was unavailable. The installed BSC-LT universal vocoder explicitly supports80-bin22.05kHz Matcha-style mels; its ONNX metadata identifies the upstream source. Model paths, download URLs and SHA256 hashes are outside the project in `tts_local/model_download_manifest.json`. Kitten uses the pinned model revision recorded in `tools/local_tts.py` and its local Hugging Face metadata.

## Run

From `G:/Games For Playstore/the-uncle` in PowerShell:

```powershell
$ttsPython = 'G:/Games For Playstore/tts_local/.venv/Scripts/python.exe'
& $ttsPython tools/local_tts.py --compare
& $ttsPython tools/local_tts.py --lang en --engine kitten --compare
& $ttsPython tools/local_tts.py --lang en --stems uncle_door_greeting,aarav_hungry
& $ttsPython tools/local_tts.py --lang ur --stems uncle_door_greeting,aarav_hungry
```

DirectML, using its separate private runtime. Prepare the English compatibility graph once in the CPU environment:

```powershell
& $ttsPython tools/local_tts.py --prepare-directml
$dmlPython = 'G:/Games For Playstore/tts_local/.venv-directml/Scripts/python.exe'
& $dmlPython tools/local_tts.py --lang en --provider directml --compare
& $dmlPython tools/local_tts.py --lang ur --provider directml --compare
```

Existing local outputs are skipped; `--overwrite` regenerates audition files. No command writes `assets/audio/voice_final/`.
Default non-compare jobs use the stems present in the selected production-language folder, matching the existing pipeline; `--stems` can request new CSV lines explicitly. Unknown text/speakers/Urdu letters fail visibly.

The stock English ONNX graph failed in `/encoder/N.1/pool/ConvTranspose` with `0x80070057` on this RX560. `--prepare-directml` rewrites six one-dimensional transposed convolutions as equivalent two-dimensional operations with a dummy axis. It retains the original weights, checks the source hash, and verifies CPU inference parity before publishing a private compatibility graph. The measured parity difference was exactly zero (maximum absolute and RMS). All six English DirectML auditions then completed. This is a narrow workaround for the pinned graph, not a general model converter.

DirectML sessions retain CPU fallback for unsupported operators. These are measured DirectML-provider results; they do not establish that every node ran on the GPU. The tool checks the compatibility graph against its parity record. Logs and parity evidence: `evidence/tts_compare/local/kokoro_dml2d_prepare.log`, `directml_en_compat.log`, `directml_ur_warmed.log`; the initial stock-graph failure remains in `directml_en.log`.

## Files and listening

Open **`evidence/tts_compare/local/index.html`** for42 local/reference audio players:30 local takes plus12 copied existing cloud takes. The optional player-level matching attenuates louder clips approximately; source WAVs are preserved.

Each language renders: `uncle_door_greeting`, `uncle_hallway_reply`, `aarav_hungry`, `station_attendant_2`, `aarav_arrive_1`, `police_farhan_greet`.

- `evidence/tts_compare/local/en/kokoro/cpu/<stem>.wav`
- `evidence/tts_compare/local/en/kokoro/directml/<stem>.wav`
- `evidence/tts_compare/local/en/kitten/cpu/<stem>.wav`
- `evidence/tts_compare/local/ur/matcha/cpu/<stem>.wav`
- `evidence/tts_compare/local/ur/matcha/directml/<stem>.wav`
- `evidence/tts_compare/local/references/en/deepgram/<stem>.wav`
- `evidence/tts_compare/local/references/ur/gemini/<stem>.wav`

All new WAVs are mono24kHz PCM16. Per-take JSON records text, speaker, preset, engine/provider, output hash and measured throughput. Default CPU auditions are also staged at `G:/Games For Playstore/TheUncle_Assets/voice_local_en/` and `voice_local_ur/` for the existing processing pipeline. Do not run `voice_pacing.py` against these until a voice set has been chosen: that processing tool writes production outputs.

## Interpretation

The CAST maps Nadeem, Noor, Farhan, the attendant, TV anchor and radio newsreader to voice/rate/pitch presets. The recorded direction strings document intent; these engines do not execute Gemini-style acting instructions. English voices have US/UK voice identities. Urdu has one source voice with small rate/pitch variations, and the sample takes are comparatively long.

**English:** useful quota-free offline baseline and a genuine A/B candidate; natural dramatic superiority over Deepgram is unverified. **Urdu:** native-script offline rendering works, but a one-speaker baseline cannot replace the six-character Gemini performance cast. Keep production voices until the developer auditions the matched lines. No subjective listening claim is made from throughput or file existence.

Measured rates and final verification follow. Initial runs, including first-use phonemizer downloads, are preserved outside the game in `_task_backups/content_finish_20261115/tts_initial_runs/`. The current script warms models/frontends before measuring takes so setup costs are reported separately. Other desktop/game tasks may affect these machine-specific rates.


## Measured generation speed

Six requested lines per row, measured on this PC after model/frontend warm-up. Compute includes generation, trimming, resampling and pitch processing, excludes model loading and final disk writes. Audio-seconds divided by compute-seconds is throughput; individual short lines vary. The different Urdu duration is actual model output, not a matched acting pace.

| Language / model | Provider | Audio seconds | Compute seconds | Throughput |
|---|---|---:|---:|---:|
| English / Kokoro82M int8 | CPU,4 threads | 33.41 | 17.02 | 1.96x |
| English / Kokoro82M int8 compatibility graph | DirectML + CPU fallback | 33.37 | 8.39 | 3.98x |
| English / Kitten2 Mini | CPU, library default | 31.91 | 16.86 | 1.89x |
| Urdu / Matcha + Vocos | CPU,4 threads | 91.91 | 4.20 | 21.89x |
| Urdu / Matcha + Vocos | DirectML + CPU fallback | 91.93 | 4.99 | 18.44x |

CPU is the more practical Urdu default here: this small model did not benefit from DirectML in these runs. English benefits from the verified compatibility graph. Audition both before choosing character performances.

The private environments use Python3.12 because native inference packages were available for it; the system's Python3.14 installation was not modified. CPU runtime: ONNX Runtime1.32.0; DirectML runtime: ONNX Runtime DirectML1.24.4. Do not install the ordinary CPU `onnxruntime` distribution over the DirectML environment. Exact installed-package snapshots are `tts_local/requirements_cpu.lock` and `requirements_directml.lock`. Model downloads, phonemizer data and derived graphs are outside the Godot project/APK.


## Verification

`evidence/tts_compare/local/verification_2026-11-15.json` verifies all30 local takes as non-silent mono24kHz PCM16, matches their per-take hashes, verifies the12 existing reference files against their originals, and counts42 listening-page players. The task-start hashes of all412 production voice files (including import sidecars) are unchanged; see `evidence/content_finish_verification_2026-11-15.json`. The private Kokoro graph conversion and all30 actual renders completed successfully. No production voice selection was changed.
