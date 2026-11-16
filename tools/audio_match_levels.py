#!/usr/bin/env python3
"""Part 2 Loudness & Peak Enforcer for THE UNCLE.

Measures and normalizes audio files under assets/audio/ to the targets in
docs/AUDIO_MIX_RULES.md using linear gain + soft true-peak limiting (preserving
natural dynamics), then refreshes SHA-256 / true_peak_dbtp in any matching
docs/*_REPORT.json or *_MANIFEST.json so voice_v2_rules_test.py stays consistent.

Usage:
  python tools/audio_match_levels.py --check         # audit off-target files
  python tools/audio_match_levels.py --apply         # re-level off-target files
  python tools/audio_match_levels.py --tres-git      # legacy .tres git-HEAD RMS match
"""
from __future__ import annotations

import argparse
import base64
import concurrent.futures
import csv
import hashlib
import json
import os
import re
import shutil
import subprocess
import tempfile
from pathlib import Path

import imageio_ffmpeg
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()

# (target_lufs, tolerance_lu, max_tp_dbtp)
TARGETS: dict[str, tuple[float, float, float]] = {
    "dialogue": (-16.0, 1.5, -1.0),
    "ambience": (-26.0, 2.0, -3.0),
    "music": (-22.0, 1.5, -2.0),
    "footsteps": (-18.0, 1.5, -2.0),
    "sfx_foley": (-20.0, 2.0, -2.0),
    "sfx_door": (-18.0, 1.5, -2.0),
    "sfx_impact": (-14.0, 1.5, -2.0),
}


def classify_role(rel_path: str) -> str:
    p = rel_path.lower()
    if "/voice_final/" in p or "/voice_or/" in p or "/voice_ur/" in p or "/voice/" in p or "/phone/" in p:
        return "dialogue"
    if "/music/" in p or "lullaby" in p:
        return "music"
    if "/footsteps/" in p or "footstep" in p or "actor_boot" in p or "step_" in p or "stumble_" in p or "/landing/" in p or "/stairs/" in p:
        return "footsteps"
    if "/ambience/" in p or "/storm/" in p or p.endswith("_loop.ogg") or "amb_" in p or "weather_" in p or "drone" in p:
        return "ambience"
    if "_soft.ogg" in p or "/real/body/" in p:
        return "sfx_foley"
    if "stinger" in p or "sting" in p or "/gore/" in p or "impact" in p or "shotgun" in p or "scream" in p or "scare" in p or "cellar_blow" in p:
        return "sfx_impact"
    if "/doors/" in p or "door" in p:
        return "sfx_door"
    return "sfx_foley"


def measure_lufs_tp(path: Path) -> tuple[float | None, float | None, int, int, float]:
    try:
        data, sr = sf.read(str(path), dtype="float32", always_2d=True)
    except Exception:
        return None, None, 0, 0, 0.0
    if len(data) == 0 or sr <= 0:
        return None, None, 0, 0, 0.0
    ch = data.shape[1]
    dur = len(data) / float(sr)
    if dur >= 0.5:
        cmd = [FFMPEG, "-nostats", "-hide_banner", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"]
        res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
        txt = res.stderr
    else:
        reps = max(1, int(np.ceil((sr * 0.8) / len(data))))
        tiled = np.tile(data, (reps, 1))
        raw_bytes = np.clip(tiled, -1.0, 1.0).astype("<f4").tobytes()
        cmd = [
            FFMPEG, "-nostats", "-hide_banner",
            "-f", "f32le", "-ar", str(sr), "-ac", str(ch), "-i", "pipe:0",
            "-af", "ebur128=peak=true", "-f", "null", "-",
        ]
        res = subprocess.run(cmd, input=raw_bytes, capture_output=True)
        txt = res.stderr.decode("utf-8", errors="replace")
    idx = txt.rfind("Summary:")
    tail = txt[idx:] if idx != -1 else txt
    m_i = re.search(r"I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", tail)
    m_tp = re.search(r"Peak:\s+(-?\d+(?:\.\d+)?)\s+dBFS", tail)
    lufs = float(m_i.group(1)) if m_i else None
    tp = float(m_tp.group(1)) if m_tp else None
    return lufs, tp, sr, ch, dur


def process_file(rel_path: str, apply: bool) -> dict | None:
    p = ROOT / rel_path
    if p.stat().st_size == 0:
        return None
    role = classify_role(rel_path)
    target_lufs, tol, max_tp = TARGETS[role]
    lufs, tp, sr, ch, dur = measure_lufs_tp(p)
    if lufs is None or lufs <= -68.0 or tp is None:
        return None

    lufs_err = abs(lufs - target_lufs)
    needs_lufs = lufs_err > tol
    needs_tp = tp > max_tp
    if not needs_lufs and not needs_tp:
        return None

    info = {
        "path": rel_path,
        "role": role,
        "old_lufs": lufs,
        "old_tp": tp,
        "target_lufs": target_lufs,
        "max_tp": max_tp,
        "applied": False,
    }
    if not apply:
        return info

    gain_db = target_lufs - lufs
    # Never push transient spikes more than 4 dB into the limiter, and cap linear boost at +28 dB
    max_clean_gain = (max_tp - tp) + 4.0
    if gain_db > max_clean_gain:
        gain_db = max_clean_gain
    gain_db = max(-24.0, min(28.0, gain_db))
    if abs(gain_db) < 0.3 and tp <= max_tp:
        return None
    # Pre-encode limiter margin (-1.6 dB) prevents Ogg Vorbis intersample true-peak overshoot
    lim_db = max_tp - 1.6
    tp_lin = 10.0 ** (lim_db / 20.0)
    # Remove DC offset, apply linear gain, soft limit before Vorbis encode
    af = f"dcshift=shift=0,highpass=f=20,volume={gain_db:.2f}dB,alimiter=limit={tp_lin:.4f}:attack=3:release=40:level=disabled"

    ext = p.suffix.lower()
    tmp_out = p.with_name(p.stem + ".__lvl_tmp__" + ext)
    q_val = "1.5" if role == "dialogue" else ("2.0" if role in ("music", "ambience") else "3.5")
    codec_args = ["-c:a", "libvorbis", "-q:a", q_val] if ext == ".ogg" else ["-c:a", "pcm_s16le"]
    out_sr = min(sr, 44100) if sr > 0 else 44100
    cmd = [
        FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
        "-i", str(p),
        "-af", af,
        "-ar", str(out_sr),
        "-ac", str(ch),
        *codec_args,
        str(tmp_out),
    ]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0 or not tmp_out.exists() or tmp_out.stat().st_size == 0:
        tmp_out.unlink(missing_ok=True)
        info["error"] = res.stderr.strip()
        return info

    # Iterative post-encode true-peak guard (prevents Vorbis quantization overshoot on sharp transients)
    new_lufs, new_tp, _, _, _ = measure_lufs_tp(tmp_out)
    for _tp_try in range(3):
        if new_tp is None or new_tp <= max_tp:
            break
        trim_db = (max_tp - new_tp) - 0.6
        tmp2 = p.with_name(f"{p.stem}.__lvl_tmp_tp{_tp_try}__{ext}")
        hi_q = ["-c:a", "libvorbis", "-q:a", "3.5"] if ext == ".ogg" else codec_args
        cmd2 = [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(tmp_out), "-af", f"volume={trim_db:.2f}dB,alimiter=limit={tp_lin:.4f}:attack=2:release=40:level=disabled",
            "-ar", str(out_sr), "-ac", str(ch), *hi_q, str(tmp2),
        ]
        res2 = subprocess.run(cmd2, capture_output=True, text=True)
        if res2.returncode == 0 and tmp2.exists() and tmp2.stat().st_size > 0:
            tmp_out.unlink(missing_ok=True)
            tmp_out = tmp2
            new_lufs, new_tp, _, _, _ = measure_lufs_tp(tmp_out)
        else:
            tmp2.unlink(missing_ok=True)
            break
    if new_lufs is not None and abs(new_lufs - target_lufs) > tol and (new_tp is not None and new_tp < max_tp - 1.5):
        gain2 = max(-6.0, min(6.0, target_lufs - new_lufs))
        tmp2 = p.with_name(f"{p.stem}.__lvl_tmp_g__{ext}")
        af2 = f"volume={gain2:.2f}dB,alimiter=limit={tp_lin:.4f}:attack=3:release=40:level=disabled"
        cmd2 = [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(tmp_out), "-af", af2, "-ar", str(out_sr), "-ac", str(ch), *codec_args, str(tmp2),
        ]
        res2 = subprocess.run(cmd2, capture_output=True, text=True)
        if res2.returncode == 0 and tmp2.exists() and tmp2.stat().st_size > 0:
            tmp_out.unlink(missing_ok=True)
            tmp_out = tmp2
            new_lufs, new_tp, _, _, _ = measure_lufs_tp(tmp_out)
        else:
            tmp2.unlink(missing_ok=True)

    import time
    for attempt in range(6):
        try:
            os.replace(str(tmp_out), str(p))
            break
        except OSError:
            if attempt == 5:
                raise
            time.sleep(0.15)
    info["new_lufs"] = new_lufs
    info["new_tp"] = new_tp
    info["applied"] = True
    return info


def refresh_manifests(updated_paths: set[str]) -> None:
    if not updated_paths:
        return

    def sha256(path: Path) -> str:
        return hashlib.sha256(path.read_bytes()).hexdigest()

    # Refresh docs/*.json manifests checked by voice_v2_rules_test.py
    for mf_rel in [
        "docs/NONSTORM_REAL_SFX_MANIFEST.json",
        "docs/MUSIC_REAL_MANIFEST.json",
    ]:
        mp = ROOT / mf_rel
        if not mp.exists():
            continue
        rows = json.loads(mp.read_text(encoding="utf-8"))
        changed = False
        for row in rows:
            rel = row.get("rel_out", "")
            if rel in updated_paths and (ROOT / rel).exists():
                lufs, tp, _, _, _ = measure_lufs_tp(ROOT / rel)
                row["out_sha256"] = sha256(ROOT / rel)
                if tp is not None:
                    row["true_peak_dbtp"] = round(tp, 2)
                if lufs is not None and "lufs" in row:
                    row["lufs"] = round(lufs, 2)
                changed = True
        if changed:
            mp.write_text(json.dumps(rows, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    for rep_rel in [
        "docs/VOICE_V2_PRODUCTION_REPORT.json",
        "docs/HYDROGEN_NOOR_STATION_REPORT.json",
        "docs/HYDROGEN_NOV16_REPORT.json",
    ]:
        rp = ROOT / rep_rel
        if not rp.exists():
            continue
        rep = json.loads(rp.read_text(encoding="utf-8"))
        changed = False
        for c in rep.get("clips", []):
            rel = c.get("rel_out", "")
            if rel in updated_paths and (ROOT / rel).exists():
                lufs, tp, _, _, _ = measure_lufs_tp(ROOT / rel)
                c["sha256"] = sha256(ROOT / rel)
                if tp is not None:
                    c["true_peak_dbtp"] = round(tp, 2)
                if lufs is not None and "lufs" in c:
                    c["lufs"] = round(lufs, 2)
                changed = True
        if changed:
            rp.write_text(json.dumps(rep, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    fp_rep = ROOT / "docs/FOOTSTEPS_AND_SFX_REPORT.json"
    if fp_rep.exists():
        rep = json.loads(fp_rep.read_text(encoding="utf-8"))
        changed = False
        for key in ("footsteps", "sfx"):
            for item in rep.get(key, []):
                rel = item.get("rel_out", "")
                if rel in updated_paths and (ROOT / rel).exists():
                    lufs, tp, _, _, _ = measure_lufs_tp(ROOT / rel)
                    item["sha256"] = sha256(ROOT / rel)
                    if tp is not None:
                        item["true_peak_dbtp"] = round(tp, 2)
                    changed = True
        if changed:
            fp_rep.write_text(json.dumps(rep, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def legacy_tres_git() -> None:
    def parse(s: str):
        m = re.search(r'data = PackedByteArray\("([^"]+)"\)', s)
        raw = base64.b64decode(m.group(1))
        return np.frombuffer(raw[: len(raw) // 2 * 2], dtype="<i2").astype(np.float64) / 32768.0, m

    files = subprocess.check_output(["git", "diff", "--name-only", "--", "assets/audio"], cwd=ROOT, text=True).split()
    for rel in files:
        if not rel.endswith(".tres"):
            continue
        try:
            old = subprocess.check_output(["git", "show", "HEAD:" + rel], cwd=ROOT, text=True, encoding="utf-8", errors="ignore")
        except subprocess.CalledProcessError:
            continue
        path = ROOT / rel
        new = path.read_text(encoding="utf-8")
        xo, _ = parse(old)
        xn, m = parse(new)
        ro = float(np.sqrt((xo ** 2).mean()))
        rn = float(np.sqrt((xn ** 2).mean())) + 1e-9
        g = ro / rn
        pk = float(np.abs(xn).max()) * g
        if pk > 0.95:
            g *= 0.95 / pk
        y = np.clip(xn * g, -1, 1)
        pcm = (y * 32767).astype("<i2").tobytes()
        new = new[: m.start(1)] + base64.b64encode(pcm).decode() + new[m.end(1) :]
        path.write_text(new, encoding="utf-8", newline="\n")
        print("%-40s rms %.3f -> %.3f (x%.2f)" % (rel.replace("assets/audio/", ""), rn, ro if pk <= 0.95 else rn * g, g))


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="Audit off-target files without modifying")
    ap.add_argument("--apply", action="store_true", help="Re-level off-target .ogg/.wav files")
    ap.add_argument("--tres-git", action="store_true", help="Run legacy .tres git-HEAD RMS match")
    ap.add_argument("--include-legacy", action="store_true", help="Also re-level legacy voice/ voice_or/ voice_ur/ ui/")
    args = ap.parse_args()

    if args.tres_git:
        legacy_tres_git()
        return

    apply = bool(args.apply)
    # Default: active .ogg assets (plus .wav if --include-legacy; Part 9 converts .wav->.ogg anyway)
    exts = {".ogg", ".wav"} if args.include_legacy else {".ogg"}
    targets = []
    for p in sorted((ROOT / "assets/audio").rglob("*")):
        if not p.is_file() or p.suffix.lower() not in exts:
            continue
        rel = p.relative_to(ROOT).as_posix()
        if not args.include_legacy and any(seg in rel for seg in ("/voice/", "/voice_or/", "/voice_ur/")):
            continue
        targets.append(rel)

    print(f"Checking {len(targets)} audio files against AUDIO_MIX_RULES targets (apply={apply})...")
    results: list[dict] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
        for res in ex.map(lambda r: process_file(r, apply), targets):
            if res is not None:
                results.append(res)

    updated = {r["path"] for r in results if r.get("applied")}
    if apply:
        # Refresh manifests for all target files (including any modified in an interrupted prior pass)
        refresh_manifests(set(targets))

    out_json = ROOT / "docs/audio_level_pass.json"
    out_json.write_text(json.dumps(results, indent=2), encoding="utf-8")
    print(f"Off-target files: {len(results)} | Applied: {len(updated)} | Log: {out_json.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
