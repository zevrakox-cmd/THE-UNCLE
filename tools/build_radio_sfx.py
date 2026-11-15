"""Replace the tonal UI scratch_001.wav chime with a recorded CC0 car-radio switch + static squelch.

Uses verified CC0 Freesound recordings from TheUncle_Assets/voice_v2_2026-11-15/sources_radio.
Preserves the original asset in external backup before updating assets/audio/ui/scratch_001.wav.
"""
from __future__ import annotations

import hashlib
import html
import json
import shutil
import sys
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import butter, resample_poly, sosfilt

sys.path.insert(0, str(Path(__file__).resolve().parent))
from revoice_v2 import FF, ROOT, STAGE, ffmpeg, loudness, write_json, digest  # noqa: E402

RATE = 44100
EXT_BACKUP = STAGE / "backups/assets/audio/ui/scratch_001.wav"
SOURCES_DIR = STAGE / "sources_radio"
TARGET_PATH = ROOT / "assets/audio/ui/scratch_001.wav"
REVIEW_DIR = ROOT / "evidence/voice_v2/radio_sfx"


def load_mono(path: Path) -> np.ndarray:
    samples, sr = sf.read(path, always_2d=True)
    mono = samples.mean(axis=1).astype("float64")
    if sr != RATE:
        mono = resample_poly(mono, RATE, sr)
    return mono


def fade_edges(x: np.ndarray, ms_in: float = 4.0, ms_out: float = 12.0) -> np.ndarray:
    y = x.copy()
    n_in = min(len(y) // 2, int(ms_in * 0.001 * RATE))
    n_out = min(len(y) // 2, int(ms_out * 0.001 * RATE))
    if n_in > 1:
        y[:n_in] *= np.linspace(0.0, 1.0, n_in)
    if n_out > 1:
        y[-n_out:] *= np.linspace(1.0, 0.0, n_out)
    return y


def main() -> None:
    meta_path = SOURCES_DIR / "sources_metadata.json"
    if not meta_path.exists():
        raise FileNotFoundError(f"Missing radio CC0 metadata: {meta_path}")
    sources_meta = {int(r["id"]): r for r in json.loads(meta_path.read_text(encoding="utf8"))}
    for sid in (484421, 512947, 875403):
        info = sources_meta[sid]
        if "zero/1.0" not in info.get("license", ""):
            raise ValueError(f"Non-CC0 source {sid}: {info.get('license')}")
        if digest(Path(info["file"])) != info["sha256"]:
            raise ValueError(f"Source checksum mismatch for {sid}")

    # Preserve original scratch_001.wav safely before touching target.
    EXT_BACKUP.parent.mkdir(parents=True, exist_ok=True)
    if not EXT_BACKUP.exists():
        shutil.copy2(TARGET_PATH, EXT_BACKUP)
    old_sha = digest(EXT_BACKUP)

    # 1. Mechanical car-radio button press + spring release ("chik... chik") from 484421 (natural rate)
    car_btn = load_mono(SOURCES_DIR / "484421.ogg")
    # Press ~0.08s..0.32s covers both press down (~0.10s) and release snap (~0.25s)
    btn_slice = fade_edges(car_btn[int(0.075 * RATE) : int(0.325 * RATE)], ms_in=3.0, ms_out=15.0)
    btn_slice = sosfilt(butter(2, [90, 8000], btype="bandpass", fs=RATE, output="sos"), btn_slice)
    btn_slice /= max(np.max(np.abs(btn_slice)), 1e-9)

    # 2. Crisp micro-switch click accent at 0.025s + 0.175s to give unmistakable tactile double-detent
    sw = load_mono(SOURCES_DIR / "512947.ogg")
    sw_slice = fade_edges(sw[int(0.005 * RATE) : int(0.050 * RATE)], ms_in=1.5, ms_out=8.0)
    sw_slice = sosfilt(butter(2, [180, 9000], btype="bandpass", fs=RATE, output="sos"), sw_slice)
    sw_slice /= max(np.max(np.abs(sw_slice)), 1e-9)

    # 3. Analog AM radio tuning static squelch burst (0.11s..0.42s), zero musical pitch
    static = load_mono(SOURCES_DIR / "875403.ogg")
    st_slice = fade_edges(static[int(0.020 * RATE) : int(0.340 * RATE)], ms_in=18.0, ms_out=75.0)
    st_slice = sosfilt(butter(2, [320, 5200], btype="bandpass", fs=RATE, output="sos"), st_slice)
    st_slice /= max(np.max(np.abs(st_slice)), 1e-9)

    total_samples = int(0.43 * RATE)
    mix = np.zeros(total_samples, dtype="float64")

    def add_at(buf: np.ndarray, sig: np.ndarray, t_sec: float, gain_db: float) -> None:
        i0 = int(t_sec * RATE)
        i1 = min(len(buf), i0 + len(sig))
        if i1 > i0:
            buf[i0:i1] += sig[: i1 - i0] * (10.0 ** (gain_db / 20.0))

    add_at(mix, btn_slice, 0.000, -2.0)   # car dashboard button housing + press + release
    add_at(mix, sw_slice, 0.018, -3.5)    # first crisp detent ("chik")
    add_at(mix, sw_slice, 0.165, -5.0)    # second release detent ("chik")
    add_at(mix, st_slice, 0.105, -10.5)   # analog AM squelch / carrier static burst

    # Short dash-housing early reflection + soft fade at end
    tail = np.zeros_like(mix)
    for sec, lvl in ((0.017, 0.08), (0.033, 0.035)):
        n = int(sec * RATE)
        tail[n:] += mix[:-n] * lvl
    mix = fade_edges(mix + tail, ms_in=2.0, ms_out=35.0)

    stage_dir = STAGE / "radio_sfx"
    stage_dir.mkdir(parents=True, exist_ok=True)
    raw = stage_dir / "scratch_001.raw.wav"
    comp = stage_dir / "scratch_001.comp.wav"
    meter = stage_dir / "scratch_001.meter.wav"
    out_wav = stage_dir / "scratch_001.wav"
    sf.write(raw, mix, RATE, subtype="PCM_24")

    ffmpeg([
        "-v", "error", "-y", "-i", str(raw),
        "-af", "acompressor=threshold=0.04:ratio=4:attack=2:release=25:knee=3:mix=1",
        "-c:a", "pcm_s24le", str(comp),
    ])
    mixed, _ = sf.read(comp)
    sf.write(meter, np.pad(mixed, (0, max(0, int(0.45 * RATE) - len(mixed)))), RATE, subtype="PCM_24")
    stats = loudness(meter)
    measured = float(stats["input_i"])
    gain_db = min(-18.0 - measured, -2.5 - float(stats["input_tp"]))

    ffmpeg([
        "-v", "error", "-y", "-i", str(comp),
        "-af", f"volume={gain_db}dB",
        "-ar", str(RATE), "-ac", "1", "-c:a", "pcm_s16le", str(out_wav),
    ])
    decoded, sr = sf.read(out_wav)
    sf.write(meter, np.pad(decoded, (0, max(0, int(0.45 * RATE) - len(decoded)))), sr, subtype="PCM_24")
    final = loudness(meter)
    for p in (raw, comp, meter):
        p.unlink(missing_ok=True)

    lufs = float(final["input_i"])
    tp = float(final["input_tp"])
    dur = len(decoded) / sr
    # Verify in-band (400-4800 Hz) tail flatness > 0.45 (analog AM static, not a tonal chime)
    tail_seg = decoded[int(0.22 * sr) : int(0.38 * sr)]
    spec = np.abs(np.fft.rfft(tail_seg * np.hanning(len(tail_seg))))
    freqs = np.fft.rfftfreq(len(tail_seg), 1.0 / sr)
    band = spec[(freqs >= 400.0) & (freqs <= 4800.0)]
    flatness = float(np.exp(np.mean(np.log(band + 1e-12))) / (np.mean(band) + 1e-12))

    failures = []
    if not (0.28 <= dur <= 0.55):
        failures.append("duration")
    if tp > -2.0:
        failures.append("true_peak")
    if not (-21.0 <= lufs <= -15.5):
        failures.append("loudness")
    if flatness < 0.45:
        failures.append(f"tonal_tail:{flatness:.2f}")
    if failures:
        raise RuntimeError(f"Radio SFX QA failed: {failures}")

    shutil.copy2(out_wav, TARGET_PATH)
    new_sha = digest(TARGET_PATH)

    REVIEW_DIR.mkdir(parents=True, exist_ok=True)
    shutil.copy2(EXT_BACKUP, REVIEW_DIR / "old_scratch_001.wav")
    shutil.copy2(TARGET_PATH, REVIEW_DIR / "new_scratch_001.wav")

    manifest = {
        "cue": "scratch_001",
        "path": "assets/audio/ui/scratch_001.wav",
        "purpose": "Car dashboard radio power-on mechanical button double-click + analog AM static squelch before radio_bulletin",
        "old_backup": str(EXT_BACKUP),
        "old_sha256": old_sha,
        "new_sha256": new_sha,
        "duration_s": round(dur, 4),
        "sample_rate": sr,
        "channels": 1,
        "lufs_400ms_padded": round(lufs, 2),
        "true_peak_dbtp": round(tp, 2),
        "static_tail_flatness": round(flatness, 3),
        "sources": [sources_meta[sid] for sid in (484421, 512947, 875403)],
        "failures": failures,
    }
    write_json(ROOT / "docs/RADIO_SFX_MANIFEST.json", manifest)

    (REVIEW_DIR / "index.html").write_text(
        "<!doctype html><meta charset='utf-8'><title>Radio Start SFX — Old vs New</title>"
        "<style>body{background:#151412;color:#eee;font:17px system-ui;max-width:760px;margin:36px auto;padding:20px}"
        ".card{border:1px solid #443;padding:18px;border-radius:8px;margin:16px 0}audio{width:100%}</style>"
        "<h1>Car Radio Start SFX (scratch_001.wav)</h1>"
        "<p>Replaced the tonal 1637/3363 Hz Kenney chime ('tun-tun') with a layered CC0 car-radio button click-release ('chik-chik') + AM tuning static burst.</p>"
        f"<div class='card'><h2>Old (UI chime)</h2><audio controls src='old_scratch_001.wav'></audio></div>"
        f"<div class='card'><h2>New (Mechanical button + AM squelch)</h2><audio controls src='new_scratch_001.wav'></audio>"
        f"<p>{dur:.3f}s · {lufs:.1f} LUFS (400ms padded) · {tp:.1f} dBTP · noise flatness {flatness:.2f} · QA PASS</p></div>",
        encoding="utf8",
    )
    print(f"PASS scratch_001.wav: dur={dur:.3f}s lufs={lufs:.2f} tp={tp:.2f}dBTP flatness={flatness:.2f}")


if __name__ == "__main__":
    main()
