"""Offline voice auditions for THE UNCLE. Never writes assets/audio/voice_final.

Run with G:/Games For Playstore/tts_local/.venv/Scripts/python.exe.
Examples: --lang en --stems uncle_door_greeting ; --compare ; --compare --lang en --engine kitten
All model/cache files stay outside the Godot project. No cloud API is used.
"""
from __future__ import annotations

import argparse
import csv
import hashlib
import html
import json
import os
import re
import subprocess
import time
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LOCAL = ROOT.parent / "tts_local"
MODELS = LOCAL / "models"
STAGE = ROOT.parent / "TheUncle_Assets"
COMPARE = ROOT / "evidence/tts_compare/local"
import shutil as _shutil
FFMPEG = Path(
    next(
        (
            p
            for p in [
                r"G:\video editing skills\bin\ffmpeg.exe",
                r"C:\Users\error\.gemini\antigravity\scratch\tts_gpu_env\Scripts\ffmpeg.exe",
                _shutil.which("ffmpeg") or "",
            ]
            if p and Path(p).exists()
        ),
        "ffmpeg",
    )
)
RATE = 24000
STEMS = ["uncle_door_greeting", "uncle_hallway_reply", "aarav_hungry", "station_attendant_2", "aarav_arrive_1", "police_farhan_greet"]
# Urdu Matcha is ONE native speaker; small pitch/rate differences do not create
# six independent actors. These are audition presets, not a production casting claim.
CAST = {
    "Unknown Caller": {"kokoro": "bm_lewis", "kitten": "Otis", "speed": .94, "pitch": -.3, "ur_speed": .96, "ur_pitch": -.1, "direction": "unrecognized quiet caller"},
    "Uncle Nadeem": {"kokoro": "bm_george", "kitten": "Otis", "speed": .88, "pitch": -.7, "ur_speed": .88, "ur_pitch": -.7, "direction": "old, slow, warm but quietly wrong"},
    "Noor": {"kokoro": "am_puck", "kitten": "Vincent", "speed": .98, "pitch": .2, "ur_speed": 1.02, "ur_pitch": .6, "direction": "young, tired and uneasy"},
    "Sub-Inspector Farhan Ali": {"kokoro": "bm_daniel", "kitten": "Vincent", "speed": .96, "pitch": -.2, "ur_speed": .97, "ur_pitch": 0, "direction": "tired, polite and careful"},
    "Attendant": {"kokoro": "bm_fable", "kitten": "Otis", "speed": .87, "pitch": -.4, "ur_speed": .91, "ur_pitch": -.5, "direction": "old, gravelly night-shift worker"},
    "TV Anchor": {"kokoro": "am_michael", "kitten": "Max", "speed": 1.03, "pitch": 0, "ur_speed": 1.02, "ur_pitch": .1, "direction": "crisp, restrained broadcast delivery"},
    "Newsreader": {"kokoro": "am_adam", "kitten": "Vincent", "speed": 1, "pitch": -.2, "ur_speed": .98, "ur_pitch": -.1, "direction": "formal and measured radio delivery"},
}
CAST["Radio Announcer"] = CAST["Newsreader"]
DEFAULT = CAST["Noor"]
MODEL_INFO = {
    "kokoro": {"repo": "hexgrad/Kokoro-82M", "revision": "model-files-v1.0 ONNX release; exact file hashes in tts_local/model_download_manifest.json", "license": "Apache-2.0", "runtime": "kokoro-onnx", "export": "thewh1teagle/kokoro-onnx model-files-v1.0 int8"},
    "matcha": {"repo": "AhsanTalal/urdu-matcha-tts", "revision": "d2201d251bf13bc461e7ef88ba889aa780246ee4", "license": "Apache-2.0", "vocoder": "BSC-LT/vocos-mel-22khz (Apache-2.0), k2-fsa ONNX export"},
    "kitten": {"repo": "KittenML/kitten-tts-2-mini", "revision": "c01797caec3967b400da457656e011eb81f530a4", "license": "Apache-2.0"},
}


def base_stem(stem: str) -> str:
    return re.sub(r"_(?:v\d+|n\d+)$", "", stem)


def load_lines():
    english, speakers = {}, {}
    with (ROOT / "docs/VOICE_LINES_FINAL.csv").open(encoding="utf-8-sig", newline="") as handle:
        for row in csv.DictReader(handle):
            english[row["stem"]], speakers[row["stem"]] = row["english"], row["speaker"]
    urdu = json.loads((ROOT / "data/i18n_ur.json").read_text(encoding="utf8"))["dialogue"]
    return english, urdu, speakers


def lookup(mapping: dict, stem: str) -> str:
    if stem in mapping:
        return mapping[stem]
    return next((value for key, value in mapping.items() if base_stem(key) == base_stem(stem)), "")


def prepare_directml() -> None:
    """Expand 1-D transposed convolutions to equivalent 2-D for RX560 DirectML.

    Weights stay unchanged. A CPU inference parity check gates the derived graph;
    both the download and the private compatibility graph stay outside the game.
    Run this once in the CPU venv (which includes the ONNX graph tools).
    """
    import numpy as np
    import onnx
    import onnxruntime as ort
    from onnx import helper, TensorProto
    from kokoro_onnx import Kokoro
    folder = MODELS / "kokoro"
    source = folder / "kokoro-v1.0.int8.onnx"
    destination = folder / "kokoro-v1.0.int8-dml2d.onnx"
    temporary = destination.with_suffix(".part.onnx")
    source_hash = hashlib.sha256(source.read_bytes()).hexdigest()
    if source_hash != "6e742170d309016e5891a994e1ce1559c702a2ccd0075e67ef7157974f6406cb":
        raise ValueError("This compatibility conversion is verified only for the pinned Kokoro v1.0 int8 graph")
    model = onnx.load(str(source))
    converted, changed = [], []
    axes = "__uncle_dml_axis3"
    model.graph.initializer.append(helper.make_tensor(axes, TensorProto.INT64, [1], [3]))
    for node in model.graph.node:
        attributes = {attribute.name: helper.get_attribute_value(attribute) for attribute in node.attribute}
        if node.op_type != "ConvTranspose" or len(attributes.get("kernel_shape", [])) != 1:
            converted.append(node)
            continue
        input_4d = node.input[0] + "__uncle_4d"
        weight_4d = node.input[1] + "__uncle_4d_" + str(len(changed))
        output_4d = node.output[0] + "__uncle_4d"
        converted.append(helper.make_node("Unsqueeze", [node.input[0], axes], [input_4d], name=node.name + "__expand_x"))
        converted.append(helper.make_node("Unsqueeze", [node.input[1], axes], [weight_4d], name=node.name + "__expand_w"))
        for attribute in ("strides", "dilations", "kernel_shape", "output_shape"):
            if attribute in attributes:
                attributes[attribute] = list(attributes[attribute]) + [1]
        if "output_padding" in attributes:
            attributes["output_padding"] = list(attributes["output_padding"]) + [0]
        if "pads" in attributes:
            attributes["pads"] = [attributes["pads"][0], 0, attributes["pads"][1], 0]
        converted.append(helper.make_node("ConvTranspose", [input_4d, weight_4d] + list(node.input[2:]), [output_4d], name=node.name, **attributes))
        converted.append(helper.make_node("Squeeze", [output_4d, axes], [node.output[0]], name=node.name + "__restore_1d"))
        changed.append(node.name)
    if len(changed) != 6:
        raise ValueError("Unexpected graph: expected six 1-D transposed convolutions")
    del model.graph.node[:]
    model.graph.node.extend(converted)
    onnx.checker.check_model(model)
    onnx.save(model, str(temporary))
    options = ort.SessionOptions()
    options.intra_op_num_threads, options.inter_op_num_threads = 4, 1
    original = ort.InferenceSession(str(source), sess_options=options, providers=["CPUExecutionProvider"])
    updated = ort.InferenceSession(str(temporary), sess_options=options, providers=["CPUExecutionProvider"])
    captured = []

    class Capture:
        def run(self, outputs, inputs, *args, **kwargs):
            result = original.run(outputs, inputs, *args, **kwargs)
            captured.append((inputs, result))
            return result

        def __getattr__(self, attribute):
            return getattr(original, attribute)

    kokoro = Kokoro.from_session(original, str(folder / "voices-v1.0.bin"))
    kokoro.sess = Capture()
    kokoro.create("A quiet night at home.", voice="bm_george", lang="en-gb")
    maximum, rms = 0.0, 0.0
    for inputs, previous in captured:
        current = updated.run(None, inputs)
        for before, after in zip(previous, current):
            if before.shape != after.shape:
                raise ValueError("Compatibility graph output shape changed")
            maximum = max(maximum, float(np.max(np.abs(before - after))))
            rms = max(rms, float(np.sqrt(np.mean((before - after) ** 2))))
    if not captured or maximum > .001:
        raise ValueError(f"Compatibility graph failed CPU parity: max={maximum}, rms={rms}")
    temporary.replace(destination)
    report = {"changed_nodes": changed, "source_sha256": source_hash,
              "output_sha256": hashlib.sha256(destination.read_bytes()).hexdigest(),
              "cpu_parity_max_abs": maximum, "cpu_parity_rms": rms, "path": str(destination)}
    (folder / "dml2d_parity.json").write_text(json.dumps(report, indent=1) + "\n", encoding="utf8")
    print(json.dumps(report, indent=1), flush=True)


class Runtime:
    def __init__(self, engine: str, provider: str, threads: int):
        import onnxruntime as ort
        self.engine, self.provider, self.threads = engine, provider, threads
        if provider == "directml" and "DmlExecutionProvider" not in ort.get_available_providers():
            raise RuntimeError("DirectML is not installed in this private venv; use the DirectML venv or --provider cpu. No silent GPU fallback.")
        self.options = ort.SessionOptions()
        self.options.intra_op_num_threads = threads
        self.options.inter_op_num_threads = 1
        self.options.execution_mode = ort.ExecutionMode.ORT_SEQUENTIAL
        if provider == "directml":
            self.options.enable_mem_pattern = False
        self.providers = (["DmlExecutionProvider", "CPUExecutionProvider"] if provider == "directml" else ["CPUExecutionProvider"])
        self.input_unknown = []
        if engine == "kokoro":
            from kokoro_onnx import Kokoro
            graph = MODELS / "kokoro/kokoro-v1.0.int8.onnx"
            compatible_graph = MODELS / "kokoro/kokoro-v1.0.int8-dml2d.onnx"
            if provider == "directml" and compatible_graph.exists():
                parity = json.loads((MODELS / "kokoro/dml2d_parity.json").read_text(encoding="utf8"))
                if hashlib.sha256(compatible_graph.read_bytes()).hexdigest() != parity["output_sha256"] or parity["cpu_parity_max_abs"] > .001:
                    raise ValueError("DirectML compatibility graph has no matching successful CPU parity record")
                graph = compatible_graph
            self.graph_path = str(graph)
            session = ort.InferenceSession(str(graph), sess_options=self.options, providers=self.providers)
            self.model = Kokoro.from_session(session, str(MODELS / "kokoro/voices-v1.0.bin"))
            self.actual_providers = session.get_providers()
        elif engine == "matcha":
            self.model = ort.InferenceSession(str(MODELS / "matcha/matcha_tts.onnx"), sess_options=self.options, providers=self.providers)
            self.vocoder = ort.InferenceSession(str(MODELS / "matcha/vocos-22khz-univ.onnx"), sess_options=self.options, providers=self.providers)
            self.vocab = json.loads((MODELS / "matcha/vocab.json").read_text(encoding="utf8"))
            self.actual_providers = self.model.get_providers()
        else:
            if provider != "cpu":
                raise RuntimeError("The Kitten audition uses its documented CPU backend; GPU selection is only implemented for the explicit ONNX sessions.")
            from huggingface_hub import snapshot_download
            from kittenml import KittenTTS
            destination = MODELS / "kitten-tts-2-mini"
            if not (destination / "config.json").exists():
                snapshot_download(MODEL_INFO[engine]["repo"], revision=MODEL_INFO[engine]["revision"], local_dir=destination,
                                  allow_patterns=["config.json", "vocab.json", "kitten_tts_2_mini.onnx", "voices_en.npz", "g2p/*"])
            self.model = KittenTTS(str(destination), backend="onnx")
            self.actual_providers = ["CPUExecutionProvider"]

    def generate(self, text: str, preset: dict, lang: str):
        import numpy as np
        self.input_unknown = []
        if self.engine == "kokoro":
            return self.model.create(text, voice=preset["kokoro"], speed=preset["speed"], lang="en-gb" if preset["kokoro"].startswith("b") else "en-us")
        if self.engine == "kitten":
            return self.model.generate(text, voice=preset["kitten"], speed=preset["speed"]), RATE
        normalized = unicodedata.normalize("NFC", text).translate(str.maketrans({"ي": "ی", "ك": "ک", "ـ": "", "…": ".", "—": ",", "–": ",", "“": '"', "”": '"', "‘": "'", "’": "'"}))
        # Preserve native Urdu graphemes. Reject unknown letters instead of silently dropping them.
        for char in normalized:
            if char not in self.vocab and unicodedata.category(char).startswith("L"):
                self.input_unknown.append(char)
        if self.input_unknown:
            raise ValueError("Urdu letters outside this model's vocabulary: " + ",".join(sorted(set(self.input_unknown))))
        encoded = [int(self.vocab.get(char, self.vocab[" "])) for char in normalized]
        tokens = np.zeros((1, len(encoded) * 2 + 1), dtype=np.int64)
        tokens[0, 1::2] = encoded
        mel = self.model.run(None, {"x": tokens, "x_lengths": np.array([tokens.shape[1]], dtype=np.int64),
                                   "scales": np.array([.667, 1.0 / preset["ur_speed"]], dtype=np.float32)})[0]
        outputs = self.vocoder.run(None, {self.vocoder.get_inputs()[0].name: mel})
        output_names = [item.name for item in self.vocoder.get_outputs()]
        if output_names == ["mag", "x", "y"]:
            # The pinned k2-fsa export stops before inverse STFT. These are
            # spectral magnitude, cos(phase), sin(phase), NOT audio samples.
            # Flattening mag produces unintelligible, metallic noise.
            import torch
            magnitude, phase_real, phase_imag = [torch.from_numpy(value) for value in outputs]
            spectrum = torch.complex(magnitude * phase_real, magnitude * phase_imag)
            audio = torch.istft(spectrum, n_fft=1024, hop_length=256, win_length=1024,
                                window=torch.hann_window(1024), center=True).numpy()
        elif len(outputs) == 1:
            audio = outputs[0]
        else:
            raise RuntimeError("Unsupported Vocos outputs: " + ", ".join(output_names))
        return np.asarray(audio).reshape(-1), 22050


def finish_audio(samples, source_rate: int, pitch: float):
    """Trim only leading/trailing silence, retain acting pauses, export mono24k PCM16."""
    import numpy as np
    from scipy.signal import resample_poly
    from math import gcd
    audio = np.asarray(samples, dtype=np.float32).reshape(-1)
    if len(audio) < source_rate // 5 or not np.isfinite(audio).all():
        raise ValueError("Empty or invalid model output")
    active = np.flatnonzero(np.abs(audio) > .001)
    if not len(active):
        raise ValueError("Model output is silent")
    pad = int(.12 * source_rate)
    audio = audio[max(0, int(active[0]) - pad):min(len(audio), int(active[-1]) + pad + 1)]
    if source_rate != RATE:
        divisor = gcd(source_rate, RATE)
        audio = resample_poly(audio, RATE // divisor, source_rate // divisor).astype(np.float32)
    if abs(pitch) > .001:
        factor = 2 ** (pitch / 12)
        process = subprocess.run([str(FFMPEG), "-v", "error", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "pipe:0",
                                  "-af", f"asetrate={RATE * factor:.4f},aresample={RATE},atempo={1 / factor:.6f}", "-f", "f32le", "pipe:1"],
                                 input=audio.astype("<f4").tobytes(), stdout=subprocess.PIPE, stderr=subprocess.PIPE, check=True)
        audio = np.frombuffer(process.stdout, dtype="<f4").copy()
    peak = float(np.max(np.abs(audio)))
    audio *= min(10 ** (-3 / 20) / max(peak, 1e-9), 8.0)
    return audio


def compare_page() -> None:
    """Local A/B listening page; reference takes are copied without altering originals."""
    english, urdu, speakers = load_lines()
    sections = []
    references = []
    for lang in ["en", "ur"]:
        for stem in STEMS:
            clips = []
            for metadata in sorted((COMPARE / lang).glob("*/*/" + stem + ".json")):
                record = json.loads(metadata.read_text(encoding="utf8"))
                wav = metadata.with_suffix(".wav")
                if wav.exists():
                    label = f"{record['engine']} / {record['provider']} / {record['audio_seconds_per_compute_second']:.2f}x realtime"
                    clips.append((label, wav.relative_to(COMPARE).as_posix()))
            providers = ["deepgram", "gemini"] if lang == "en" else ["gemini"]
            for provider in providers:
                folder = STAGE / f"voice_{provider}_{lang}"
                matches = [path for path in folder.glob("*.wav") if base_stem(path.stem) == base_stem(stem)]
                exact = folder / (stem + ".wav")
                original = exact if exact.exists() else (sorted(matches)[-1] if matches else None)
                if original is not None:
                    copied = COMPARE / "references" / lang / provider / (stem + ".wav")
                    copied.parent.mkdir(parents=True, exist_ok=True)
                    if not copied.exists():
                        copied.write_bytes(original.read_bytes())
                    references.append({"lang": lang, "stem": stem, "provider": provider, "original": str(original), "copy": str(copied), "sha256": hashlib.sha256(copied.read_bytes()).hexdigest()})
                    clips.append((provider + " existing take (" + original.stem + ")", copied.relative_to(COMPARE).as_posix()))
            text = lookup(urdu if lang == "ur" else english, stem)
            import numpy as np
            import soundfile as sf
            control_parts = []
            for label, path in clips:
                signal, sample_rate = sf.read(COMPARE / path, dtype="float32", always_2d=True)
                mono = signal.mean(axis=1)
                active = mono[np.abs(mono) > .004]
                rms = float(np.sqrt(np.mean(active ** 2))) if len(active) else .0001
                db = float(20 * np.log10(max(rms, 1e-9)))
                control_parts.append(f'<li><span>{html.escape(label)}</span><audio controls preload="none" data-level="{db:.3f}" src="{html.escape(path, quote=True)}"></audio></li>')
            controls = "".join(control_parts)
            sections.append(f'<section><h2>{html.escape(stem)} · {lang}</h2><p>{html.escape(lookup(speakers, stem))}</p><blockquote dir="{"rtl" if lang == "ur" else "ltr"}">{html.escape(text)}</blockquote><ul>{controls}</ul></section>')
    COMPARE.mkdir(parents=True, exist_ok=True)
    (COMPARE / "references.json").write_text(json.dumps(references, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
    page = '<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>THE UNCLE — local voice comparison</title><style>body{font:17px/1.55 system-ui;background:#171514;color:#ece2d7;max-width:1050px;margin:40px auto;padding:0 24px}section{padding:24px 0;border-top:1px solid #66574b}h1,h2{line-height:1.2}h2{font-size:22px}blockquote{margin:16px 0;padding:16px;background:#26211d}ul{list-style:none;padding:0}li{display:flex;gap:20px;align-items:center;justify-content:space-between;margin:14px 0}audio{max-width:100%;width:360px}a{color:#e5bf9c}@media(max-width:650px){li{display:block}audio{display:block;margin-top:8px}}</style><h1>THE UNCLE — local voice auditions</h1><p>All six requested lines in both languages. Production voices are unchanged. Rate and pitch presets are auditions; Matcha has one native Urdu speaker. Speed excludes model startup/warm-up. Reference takes are existing recordings and may use a version suffix; compare the spoken words as well as the voice.</p>'
    listening = '<label><input id="levels" type="checkbox" checked> Match approximate active speech level</label><p>The players attenuate louder clips to the quietest clip in each group. Source WAV files remain unchanged. Play one clip at a time.</p><script>function matchLevels(){document.querySelectorAll("section").forEach(s=>{const a=[...s.querySelectorAll("audio")];const t=Math.min(...a.map(x=>Number(x.dataset.level)));a.forEach(x=>x.volume=document.getElementById("levels").checked?Math.min(1,Math.pow(10,(t-Number(x.dataset.level))/20)):1)})}document.addEventListener("DOMContentLoaded",()=>{matchLevels();document.getElementById("levels").addEventListener("change",matchLevels);document.querySelectorAll("audio").forEach(x=>x.addEventListener("play",()=>document.querySelectorAll("audio").forEach(y=>{if(y!==x)y.pause()})))})</script>'
    (COMPARE / "index.html").write_text(page + listening + "".join(sections) + "</html>", encoding="utf8")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--lang", choices=["en", "ur"])
    parser.add_argument("--stems", help="Comma-separated exact CSV stems; versions resolve like the existing pipelines")
    parser.add_argument("--compare", action="store_true", help="Six specified lines, both languages unless --lang selects one")
    parser.add_argument("--engine", choices=["auto", "kokoro", "matcha", "kitten"], default="auto")
    parser.add_argument("--provider", choices=["cpu", "directml"], default="cpu")
    parser.add_argument("--threads", type=int, default=4)
    parser.add_argument("--overwrite", action="store_true", help="Replace local audition outputs only")
    parser.add_argument("--prepare-directml", action="store_true", help="Create and parity-check the private Kokoro DirectML compatibility graph, then exit")
    args = parser.parse_args()
    if args.prepare_directml:
        prepare_directml()
        return 0
    if not args.compare and args.lang is None:
        parser.error("Use --lang en|ur, or --compare for both languages")
    if not 1 <= args.threads <= 16:
        parser.error("--threads must be between1 and16")
    english, urdu, speakers = load_lines()
    records = []
    for lang in ([args.lang] if args.lang else ["en", "ur"]):
        engine = args.engine if args.engine != "auto" else ("matcha" if lang == "ur" else "kokoro")
        if (lang == "ur") != (engine == "matcha"):
            parser.error("Native Urdu uses --engine matcha; English uses kokoro or kitten")
        shipped_stems = sorted(path.stem for path in (ROOT / "assets/audio/voice_final" / lang).glob("*.ogg"))
        stems = args.stems.split(",") if args.stems else (STEMS if args.compare else (shipped_stems or sorted(english)))
        runtime = None
        for stem in stems:
            if not re.fullmatch(r"[A-Za-z0-9_\-]+", stem):
                parser.error("Invalid stem: " + stem)
            text = lookup(urdu if lang == "ur" else english, stem)
            speaker = lookup(speakers, stem)
            if not text or not speaker:
                raise ValueError(f"Missing {lang} text or speaker for {stem}; no fabricated fallback")
            destination = (COMPARE / lang / engine / args.provider / (stem + ".wav") if args.compare else STAGE / f"voice_local_{lang}" / (stem + ".wav"))
            if destination.exists() and not args.overwrite:
                print("SKIP", destination, flush=True)
                continue
            if runtime is None:
                load_started = time.perf_counter()
                runtime = Runtime(engine, args.provider, args.threads)
                # Some phonemizers initialize/download dictionaries on their first call.
                # Keep that one-time cost out of the measured per-line generation rate.
                warm_samples, warm_rate = runtime.generate("ٹھیک ہے۔" if lang == "ur" else "Ready.", DEFAULT, lang)
                finish_audio(warm_samples, warm_rate, 0.0)
                print(f"MODEL {engine} loaded and warmed in {time.perf_counter() - load_started:.2f}s; providers={runtime.actual_providers}", flush=True)
            preset = CAST.get(speaker, DEFAULT)
            started = time.perf_counter()
            samples, native_rate = runtime.generate(text, preset, lang)
            pitch = preset["ur_pitch"] if lang == "ur" else preset["pitch"]
            audio = finish_audio(samples, native_rate, pitch)
            elapsed, seconds = time.perf_counter() - started, len(audio) / RATE
            destination.parent.mkdir(parents=True, exist_ok=True)
            import soundfile as sf
            sf.write(destination, audio, RATE, subtype="PCM_16")
            # Normal pipeline outputs are also kept outside the game for comparison jobs.
            staged = STAGE / f"voice_local_{lang}" / (stem + ".wav")
            if args.compare and engine in {"kokoro", "matcha"} and args.provider == "cpu" and (not staged.exists() or args.overwrite):
                staged.parent.mkdir(parents=True, exist_ok=True)
                staged.write_bytes(destination.read_bytes())
            record = {"stem": stem, "lang": lang, "speaker": speaker, "text": text, "engine": engine, "model": MODEL_INFO[engine],
                      "voice": preset.get(engine, "single native Urdu speaker"), "preset": preset, "provider": args.provider, "providers": runtime.actual_providers,
                      "threads": args.threads if engine != "kitten" else "library default", "audio_seconds": seconds, "compute_seconds": elapsed, "audio_seconds_per_compute_second": seconds / elapsed,
                      "warm_up_excluded": True,
                      "path": str(destination), "sha256": hashlib.sha256(destination.read_bytes()).hexdigest(), "sample_rate": RATE, "channels": 1}
            if engine == "kokoro":
                record["onnx_graph"] = runtime.graph_path
            destination.with_suffix(".json").write_text(json.dumps(record, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
            records.append(record)
            print(f"OK {lang} {engine} {stem}: {seconds:.2f}s audio / {elapsed:.2f}s compute = {seconds / elapsed:.2f}x realtime", flush=True)
    if records:
        target = COMPARE / ("metrics_" + (args.lang or "both") + "_" + args.engine + "_" + args.provider + ".json")
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(json.dumps(records, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
        total_audio = sum(item["audio_seconds"] for item in records)
        total_compute = sum(item["compute_seconds"] for item in records)
        print(f"TOTAL {total_audio:.2f}s audio / {total_compute:.2f}s compute = {total_audio / total_compute:.2f}x realtime (model load excluded)")
    if args.compare:
        compare_page()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
