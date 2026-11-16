#!/usr/bin/env python3
"""Part 1 Audio Inventory & Quality Audit for THE UNCLE.

Scans every file in assets/audio/ (.wav, .ogg, .mp3, .tres), measures format,
channels, sample rate, duration, size, integrated loudness (LUFS), true peak (dBTP),
DC offset, silent head/tail, mono-in-stereo, audio fingerprint duplicates, and
static/dynamic usage across scripts/, scenes/, data/, and debug_tools/.

Outputs:
  - docs/audio_inventory.csv
  - docs/audio_inventory_summary.json
"""
from __future__ import annotations

import base64
import collections
import concurrent.futures
import csv
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path

import av
import imageio_ffmpeg
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
AUDIO_ROOT = ROOT / "assets/audio"
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()

EXTS = {".wav", ".ogg", ".mp3", ".tres"}


def classify_role(rel_path: str) -> str:
    p = rel_path.lower()
    if "/voice_final/" in p or "/voice_or/" in p or "/voice_ur/" in p or "/voice/" in p or "/phone/" in p:
        return "dialogue"
    if "/music/" in p or "lullaby" in p:
        return "music"
    if "/footsteps/" in p or "footstep" in p or "actor_boot" in p or "step_" in p:
        return "footsteps"
    if "/ambience/" in p or "/storm/" in p or p.endswith("_loop.ogg") or "amb_" in p or "weather_" in p or "drone" in p:
        return "ambience"
    if "stinger" in p or "sting" in p or "/gore/" in p or "impact" in p or "shotgun" in p or "scream" in p:
        return "sfx_impact"
    if "/doors/" in p or "door" in p:
        return "sfx_door"
    return "sfx_foley"


def check_loudness_target(role: str, lufs: float | None, tp: float | None) -> list[str]:
    flags: list[str] = []
    if lufs is None or lufs <= -69.0:
        flags.append("SILENT_OR_UNMEASURABLE")
        return flags
    if tp is not None and tp > -0.1:
        flags.append("CLIP_TP")
    if role == "dialogue":
        if not (-19.0 <= lufs <= -13.0):
            flags.append(f"WRONG_LOUDNESS({lufs:.1f} vs -16)")
        if tp is not None and tp > -1.0:
            flags.append(f"HOT_TP({tp:.1f}>-1)")
    elif role == "ambience":
        if not (-30.0 <= lufs <= -20.0):
            flags.append(f"WRONG_LOUDNESS({lufs:.1f} vs -28..-24)")
    elif role == "music":
        if not (-26.0 <= lufs <= -18.0):
            flags.append(f"WRONG_LOUDNESS({lufs:.1f} vs -22)")
    elif role == "footsteps":
        if not (-22.0 <= lufs <= -14.0):
            flags.append(f"WRONG_LOUDNESS({lufs:.1f} vs -18)")
    elif role == "sfx_impact":
        if not (-18.0 <= lufs <= -10.0):
            flags.append(f"WRONG_LOUDNESS({lufs:.1f} vs -14)")
    elif role == "sfx_door":
        if not (-22.0 <= lufs <= -14.0):
            flags.append(f"WRONG_LOUDNESS({lufs:.1f} vs -18)")
    else:
        if not (-24.0 <= lufs <= -16.0):
            flags.append(f"WRONG_LOUDNESS({lufs:.1f} vs -20)")
    return flags


def decode_tres(path: Path) -> tuple[np.ndarray | None, int, int, str]:
    txt = path.read_text(encoding="utf-8", errors="replace")
    m = re.search(r'data = PackedByteArray\("([^"]+)"\)', txt)
    if not m:
        return None, 0, 0, "tres_non_pcm"
    raw = base64.b64decode(m.group(1))
    rm = re.search(r"mix_rate = (\d+)", txt)
    rate = int(rm.group(1)) if rm else 44100
    fm = re.search(r"^format = (\d+)", txt, re.M)
    fmt = int(fm.group(1)) if fm else 1
    stereo = "stereo = true" in txt
    ch = 2 if stereo else 1
    if fmt == 0:
        x = np.frombuffer(raw, dtype=np.int8).astype(np.float32) / 128.0
    else:
        n = (len(raw) // 2) * 2
        x = np.frombuffer(raw[:n], dtype="<i2").astype(np.float32) / 32768.0
    if ch == 2:
        n2 = (len(x) // 2) * 2
        x = x[:n2].reshape(-1, 2)
    else:
        x = x.reshape(-1, 1)
    return x, rate, ch, "tres_wav"


def decode_audio(path: Path) -> tuple[np.ndarray | None, int, int, str]:
    ext = path.suffix.lower()
    if ext == ".tres":
        return decode_tres(path)
    try:
        data, sr = sf.read(str(path), dtype="float32", always_2d=True)
        return data, int(sr), data.shape[1], ext.lstrip(".")
    except Exception:
        pass
    try:
        container = av.open(str(path))
        stream = next(s for s in container.streams if s.type == "audio")
        sr = stream.rate or 44100
        frames = []
        for frame in container.decode(stream):
            arr = frame.to_ndarray()
            if arr.dtype.kind in ("i", "u"):
                max_v = float(np.iinfo(arr.dtype).max)
                arr = arr.astype(np.float32) / max_v
            else:
                arr = arr.astype(np.float32)
            # PyAV planar shape is (channels, samples)
            if arr.ndim == 2 and arr.shape[0] <= 8 and arr.shape[0] < arr.shape[1]:
                arr = arr.T
            elif arr.ndim == 1:
                arr = arr.reshape(-1, 1)
            frames.append(arr)
        if not frames:
            return None, sr, 0, ext.lstrip(".")
        data = np.vstack(frames)
        return data, int(sr), data.shape[1], ext.lstrip(".")
    except Exception:
        return None, 0, 0, ext.lstrip(".")


def measure_ebur128_ffmpeg(path: Path, pcm: np.ndarray | None, sr: int) -> tuple[float | None, float | None]:
    ext = path.suffix.lower()
    dur = (len(pcm) / float(sr)) if (pcm is not None and sr > 0) else 0.0
    if ext != ".tres" and dur >= 0.5:
        cmd = [FFMPEG, "-nostats", "-hide_banner", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"]
        res = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
        txt = res.stderr
    else:
        if pcm is None or len(pcm) == 0 or sr <= 0:
            return None, None
        pcm_in = pcm
        # EBU R128 integrated loudness requires >= 400 ms gating block; tile short transients to >= 0.8 s
        if len(pcm_in) < int(sr * 0.8):
            reps = max(1, int(np.ceil((sr * 0.8) / len(pcm_in))))
            pcm_in = np.tile(pcm_in, (reps, 1))
        ch = pcm_in.shape[1]
        raw_bytes = np.clip(pcm_in, -1.0, 1.0).astype("<f4").tobytes()
        cmd = [
            FFMPEG, "-nostats", "-hide_banner",
            "-f", "f32le", "-ar", str(sr), "-ac", str(ch), "-i", "pipe:0",
            "-af", "ebur128=peak=true", "-f", "null", "-",
        ]
        res = subprocess.run(cmd, input=raw_bytes, capture_output=True)
        txt = res.stderr.decode("utf-8", errors="replace")

    # Summary block is at the bottom
    lufs = None
    tp = None
    summary_idx = txt.rfind("Summary:")
    tail = txt[summary_idx:] if summary_idx != -1 else txt
    m_i = re.search(r"I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", tail)
    m_tp = re.search(r"Peak:\s+(-?\d+(?:\.\d+)?)\s+dBFS", tail)
    if m_i:
        lufs = float(m_i.group(1))
    if m_tp:
        tp = float(m_tp.group(1))
    return lufs, tp


def analyze_file(rel_path: str) -> dict:
    p = ROOT / rel_path
    size_bytes = p.stat().st_size
    role = classify_role(rel_path)
    pcm, sr, ch, fmt = decode_audio(p)
    if pcm is None or sr <= 0 or len(pcm) == 0:
        return {
            "path": rel_path,
            "format": fmt,
            "channels": ch,
            "sample_rate": sr,
            "duration_s": 0.0,
            "size_bytes": size_bytes,
            "lufs": None,
            "true_peak_db": None,
            "rms_db": None,
            "dc_offset": 0.0,
            "silent_head_s": 0.0,
            "silent_tail_s": 0.0,
            "mono_in_stereo": False,
            "role": role,
            "fingerprint": "",
            "broken_flags": ["DECODE_ERROR" if fmt != "tres_non_pcm" else "NON_PCM_TRES"],
        }

    dur = len(pcm) / float(sr)
    mono = pcm.mean(axis=1)
    rms = float(np.sqrt(np.mean(mono ** 2)))
    rms_db = 20.0 * np.log10(max(rms, 1e-9))
    sample_peak = float(np.max(np.abs(pcm)))
    dc = float(np.mean(mono))

    # Silent head & tail (threshold -60 dBFS = 0.001)
    amp = np.max(np.abs(pcm), axis=1)
    nz = np.where(amp > 0.001)[0]
    if len(nz) == 0:
        head_s = dur
        tail_s = dur
    else:
        head_s = float(nz[0]) / float(sr)
        tail_s = float(len(amp) - 1 - nz[-1]) / float(sr)

    mono_in_stereo = False
    if ch == 2:
        diff = float(np.sqrt(np.mean((pcm[:, 0] - pcm[:, 1]) ** 2)))
        if diff < 1e-4 or (rms > 1e-5 and diff / rms < 0.005):
            mono_in_stereo = True

    lufs, tp = measure_ebur128_ffmpeg(p, pcm, sr)

    # Normalized perceptual fingerprint (64-bin envelope + normalized FFT + rounded duration)
    if rms > 1e-6:
        norm = mono / (np.max(np.abs(mono)) + 1e-9)
        # Resample to fixed 256 points via linear interp for shape hash + spectral fingerprint
        idx = np.linspace(0, len(norm) - 1, 512)
        ds = np.interp(idx, np.arange(len(norm)), norm)
        # Quantize coarse envelope (32 bins of RMS)
        env = np.sqrt(np.mean(ds.reshape(32, 16) ** 2, axis=1))
        env_q = tuple(int(round(v * 20)) for v in env)
        # Coarse spectrum (16 bins)
        n_fft = min(len(norm), 32768)
        sp = np.abs(np.fft.rfft(norm[:n_fft]))
        sp = sp / (np.max(sp) + 1e-9)
        bins = np.array_split(sp[:min(len(sp), 2048)], 16)
        sp_q = tuple(int(round(float(np.mean(b)) * 20)) for b in bins)
        fp_raw = f"{round(dur, 2)}|{env_q}|{sp_q}"
        fp = hashlib.sha1(fp_raw.encode()).hexdigest()[:16]
    else:
        fp = f"silent|{round(dur, 2)}"

    flags = []
    if sample_peak >= 0.999:
        flags.append("CLIP_SAMPLE")
    if abs(dc) > 0.01:
        flags.append(f"DC_OFFSET({dc:.3f})")
    if head_s > 0.30 and role not in ("ambience", "music"):
        flags.append(f"SILENT_HEAD({head_s:.2f}s)")
    if tail_s > 0.30 and role not in ("ambience", "music"):
        flags.append(f"SILENT_TAIL({tail_s:.2f}s)")
    if mono_in_stereo:
        flags.append("MONO_IN_STEREO")
    flags.extend(check_loudness_target(role, lufs, tp))

    return {
        "path": rel_path,
        "format": fmt,
        "channels": ch,
        "sample_rate": sr,
        "duration_s": round(dur, 3),
        "size_bytes": size_bytes,
        "lufs": round(lufs, 2) if lufs is not None else None,
        "true_peak_db": round(tp, 2) if tp is not None else None,
        "rms_db": round(rms_db, 2),
        "dc_offset": round(dc, 5),
        "silent_head_s": round(head_s, 3),
        "silent_tail_s": round(tail_s, 3),
        "mono_in_stereo": mono_in_stereo,
        "role": role,
        "fingerprint": fp,
        "broken_flags": flags,
    }


def collect_usage(all_rel_paths: list[str]) -> dict[str, list[str]]:
    usage: dict[str, set[str]] = collections.defaultdict(set)

    # Read all text files in scripts, scenes, data, debug_tools
    search_files: list[Path] = []
    for folder in ("scripts", "scenes", "data", "debug_tools"):
        d = ROOT / folder
        if d.exists():
            for ext in ("*.gd", "*.tscn", "*.tres", "*.json", "*.cfg"):
                search_files.extend(d.rglob(ext))

    corpus: list[tuple[str, str]] = []
    for sf_path in search_files:
        rel = sf_path.relative_to(ROOT).as_posix()
        txt = sf_path.read_text(encoding="utf-8", errors="replace")
        corpus.append((rel, txt))

    # Also parse RecordedSFX and PackagedDialogue maps
    rec_src = (ROOT / "scripts/audio/recorded_sfx.gd").read_text(encoding="utf-8", errors="replace")
    rec_paths_m = re.search(r"const PATHS\s*:\s*Dictionary\s*=\s*\{(.*?)\n\}", rec_src, re.S)
    rec_paths = dict(re.findall(r'"([^"]+)"\s*:\s*"([^"]+)"', rec_paths_m.group(1))) if rec_paths_m else {}
    rec_leg_m = re.search(r"const LEGACY\s*:\s*Dictionary\s*=\s*\{(.*?)\n\}", rec_src, re.S)
    rec_leg = dict(re.findall(r'"([^"]+)"\s*:\s*"([^"]+)"', rec_leg_m.group(1))) if rec_leg_m else {}

    pd_src = (ROOT / "scripts/audio/packaged_dialogue.gd").read_text(encoding="utf-8", errors="replace")
    pd_leg_m = re.search(r"const LEGACY\s*:\s*Dictionary\s*=\s*\{(.*?)\n\}", pd_src, re.S)
    pd_leg = dict(re.findall(r'"([^"]+)"\s*:\s*"([^"]+)"', pd_leg_m.group(1))) if pd_leg_m else {}

    # Which RecordedSFX cues are actually called in scripts?
    cue_callers: dict[str, set[str]] = collections.defaultdict(set)
    for rel, txt in corpus:
        if rel.startswith("scripts/audio/recorded_sfx"):
            continue
        for cue, target_res in rec_paths.items():
            if f'"{cue}"' in txt or target_res in txt:
                cue_callers[target_res.removeprefix("res://")].add(rel)
        for leg_res, cue in rec_leg.items():
            if leg_res in txt or Path(leg_res).name in txt:
                target_res = rec_paths.get(cue, "")
                if target_res:
                    cue_callers[target_res.removeprefix("res://")].add(f"{rel} (via {leg_res})")
                cue_callers[leg_res.removeprefix("res://")].add(f"{rel} (redirected->recorded)")

    # Direct res://assets/audio/... string scan
    all_set = set(all_rel_paths)
    for rel, txt in corpus:
        for m in re.finditer(r"res://assets/audio/[^\"'\s\)]+", txt):
            p = m.group(0).removeprefix("res://")
            if p in all_set:
                usage[p].add(rel)

    for p, callers in cue_callers.items():
        if p in all_set:
            usage[p].update(callers)

    # Parse .tres files under assets/audio/real/cc0/*.tres that reference variant files
    for tres_p in (ROOT / "assets/audio/real/cc0").rglob("*.tres"):
        rel_t = tres_p.relative_to(ROOT).as_posix()
        t_txt = tres_p.read_text(encoding="utf-8", errors="replace")
        for m in re.finditer(r"res://assets/audio/[^\"'\s\)]+", t_txt):
            sub_p = m.group(0).removeprefix("res://")
            if sub_p in all_set:
                usage[sub_p].add(rel_t)

    # Dynamic families
    # 1) voice_final/<lang>/<stem>.ogg and barks/
    # Extract stems from data/voice_v2_script.json, data/legacy_voice_lines.json, data/chacha_barks.json, and _say/_play_voice_line/station/intro
    voice_stems: set[str] = set()
    for jf in ("data/voice_v2_script.json", "data/legacy_voice_lines.json", "data/chacha_barks.json"):
        jp = ROOT / jf
        if jp.exists():
            data = json.loads(jp.read_text(encoding="utf-8"))
            if isinstance(data, dict) and "entries" in data:
                for e in data["entries"]:
                    if "stem" in e:
                        voice_stems.add(e["stem"])
            elif isinstance(data, list):
                for e in data:
                    if "stem" in e:
                        voice_stems.add(e["stem"])
            elif isinstance(data, dict):
                for k in data:
                    if not k.startswith("_"):
                        voice_stems.add(k)
    for rel, txt in corpus:
        for m in re.finditer(r'(?:_say|_play_voice_line|_noor_line)\((?:"res://assets/audio/voice/)?"?([a-z0-9_]+)', txt):
            voice_stems.add(m.group(1))
        for m in re.finditer(r'\[\s*[\d.]+,\s*"([a-z0-9_]+)"', txt):
            voice_stems.add(m.group(1))
        for m in re.finditer(r'\["([a-z0-9_]+)",\s*"(?:Attendant|Noor)"', txt):
            voice_stems.add(m.group(1))
        for m in re.finditer(r'voice_final/[^/]+/([a-z0-9_]+)', txt):
            voice_stems.add(m.group(1))
    # Also PackagedDialogue values
    for v in pd_leg.values():
        voice_stems.add(v)

    # Check escape_house.gd dynamic esc_ stems (all string literals in _say, EMPTY_LINES, LOCKED_LINE, CHAIN_LINES, SPOT_LINES, ITEMS, etc.)
    esc_txt = (ROOT / "scripts/systems/escape_house.gd").read_text(encoding="utf-8", errors="replace")
    for line_m in re.finditer(r'"([^"\n]{4,200})"', esc_txt):
        s_val = line_m.group(1)
        if s_val.startswith("res://"):
            continue
        words = re.findall(r"[a-z0-9]+", s_val.lower())[:7]
        if words:
            voice_stems.add("esc_" + "_".join(words))
    # Also check voice_final/en/*.ogg stems that exist in docs/HYDROGEN_NOV16_REPORT.json or docs/HYDROGEN_NOOR_STATION_REPORT.json
    for rep_name in ("docs/HYDROGEN_NOV16_REPORT.json", "docs/HYDROGEN_NOOR_STATION_REPORT.json", "docs/VOICE_V2_PRODUCTION_REPORT.json"):
        rp = ROOT / rep_name
        if rp.exists():
            rep_d = json.loads(rp.read_text(encoding="utf-8"))
            for c in rep_d.get("clips", []):
                if "stem" in c:
                    voice_stems.add(c["stem"])

    for p in all_rel_paths:
        if p.startswith("assets/audio/voice_final/"):
            stem = Path(p).stem
            if stem in voice_stems or "/en_dg/" in p and stem in voice_stems:
                usage[p].add("dynamic:voice_final_stem")
            elif "/barks/" in p and stem in voice_stems:
                usage[p].add("dynamic:chacha_barks")
        # 2) storm/*.ogg
        if p.startswith("assets/audio/storm/"):
            stem = Path(p).stem
            storm_txt = (ROOT / "scripts/world/storm.gd").read_text(encoding="utf-8") + "\n" + (ROOT / "scripts/ui/menu_storm.gd").read_text(encoding="utf-8")
            if f'"{stem}"' in storm_txt:
                usage[p].add("scripts/world/storm.gd (BEDS/CLOSE/FAR)")
        # 3) footsteps/<surface>/<kind>_<idx>.ogg
        if p.startswith("assets/audio/footsteps/"):
            usage[p].add("scripts/player/player_controller.gd (STEP_SET dynamic)")
        # 4) real/horror/actor_boot_%d.ogg, night_event_%d.ogg, item_metal_dry_%d.ogg, metal_sting_%d.ogg
        if re.match(r"assets/audio/real/horror/actor_boot_\d+\.ogg", p):
            usage[p].add("scripts/audio/actor_footsteps.gd (dynamic)")
        if re.match(r"assets/audio/real/horror/night_event_\d+\.ogg", p):
            usage[p].add("scripts/audio/night_audio.gd (dynamic)")
        if re.match(r"assets/audio/real/horror/item_metal_dry_\d+\.ogg", p):
            usage[p].add("scripts/systems/item_sfx.gd / horror_pass (dynamic)")
        if re.match(r"assets/audio/sfx/footsteps/footstep_(concrete|grass|wood|carpet|tile)_00[0-4]\.ogg", p):
            usage[p].add("scripts/audio/actor_footsteps.gd / player_controller.gd (STEP_DIR dynamic)")
        if re.match(r"assets/audio/sfx/doors/door_creak_\d+\.ogg", p):
            usage[p].add("scripts/systems/horror_ambience.gd / recorded_sfx (dynamic)")
        if re.match(r"assets/audio/sfx/impacts/impactMetal_heavy_\d+\.ogg", p):
            usage[p].add("scripts/systems/captive_traps.gd / horror_ambience (dynamic)")
        # 5) real/cc0/<group>/...
        if p.startswith("assets/audio/real/cc0/") and not p.endswith(".tres"):
            group = Path(p).parent.name
            if (ROOT / f"assets/audio/real/cc0/{group}.tres").exists() and f'"{group}"' in rec_src:
                usage[p].add(f"assets/audio/real/cc0/{group}.tres (RecordedSFX:{group})")
        # 6) Check audio_manager.gd dynamic paths (sfx/house/, sfx/escape/, ui_horror/)
        name = Path(p).name
        stem = Path(p).stem
        for rel, txt in corpus:
            if name in txt or f'"{stem}"' in txt:
                usage[p].add(f"{rel} (name/stem match)")

    return {k: sorted(v) for k, v in usage.items()}


def main() -> None:
    files = sorted(
        p.relative_to(ROOT).as_posix()
        for p in AUDIO_ROOT.rglob("*")
        if p.is_file() and p.suffix.lower() in EXTS
    )
    print(f"Scanning {len(files)} audio files in assets/audio/ ...")
    rows: list[dict] = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
        for res in ex.map(analyze_file, files):
            rows.append(res)

    usage = collect_usage(files)

    # Duplicate detection by perceptual fingerprint (non-silent)
    by_fp: dict[str, list[str]] = collections.defaultdict(list)
    for r in rows:
        if r["fingerprint"] and not r["fingerprint"].startswith("silent"):
            by_fp[r["fingerprint"]].append(r["path"])

    dup_map: dict[str, str] = {}
    for fp, paths in by_fp.items():
        if len(paths) > 1:
            # Prefer real/ or voice_final/ as canonical
            canonical = sorted(paths, key=lambda x: (0 if "/real/" in x or "/voice_final/" in x else 1, x))[0]
            for p in paths:
                if p != canonical:
                    dup_map[p] = canonical

    for r in rows:
        used_by = usage.get(r["path"], [])
        r["used"] = len(used_by) > 0
        r["used_by"] = "; ".join(used_by[:6]) + (f" (+{len(used_by)-6})" if len(used_by) > 6 else "")
        r["duplicate_of"] = dup_map.get(r["path"], "")
        status = []
        status.append("USED" if r["used"] else "UNUSED")
        if r["duplicate_of"]:
            status.append("DUPLICATE")
        if r["broken_flags"]:
            status.append("BROKEN")
        r["status"] = "|".join(status)

    csv_path = ROOT / "docs/audio_inventory.csv"
    fieldnames = [
        "path", "format", "channels", "sample_rate", "duration_s", "size_bytes",
        "lufs", "true_peak_db", "rms_db", "dc_offset", "silent_head_s", "silent_tail_s",
        "mono_in_stereo", "role", "used", "duplicate_of", "status", "broken_flags", "used_by", "fingerprint"
    ]
    with csv_path.open("w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=fieldnames)
        w.writeheader()
        for r in rows:
            row_out = dict(r)
            row_out["broken_flags"] = "; ".join(r["broken_flags"])
            w.writerow(row_out)

    # Summary stats
    total_bytes = sum(r["size_bytes"] for r in rows)
    ext_counts = collections.Counter(Path(r["path"]).suffix.lower() for r in rows)
    ext_bytes = collections.Counter()
    for r in rows:
        ext_bytes[Path(r["path"]).suffix.lower()] += r["size_bytes"]

    unused = [r for r in rows if not r["used"]]
    dups = [r for r in rows if r["duplicate_of"]]
    unused_and_dup = [r for r in rows if (not r["used"]) and r["duplicate_of"]]
    broken = [r for r in rows if r["broken_flags"]]
    mono_in_stereo = [r for r in rows if r["mono_in_stereo"]]
    high_sr = [r for r in rows if r["sample_rate"] > 44100]

    summary = {
        "total_files": len(rows),
        "total_bytes": total_bytes,
        "total_mb": round(total_bytes / 1e6, 2),
        "by_ext_count": dict(ext_counts),
        "by_ext_mb": {k: round(v / 1e6, 2) for k, v in ext_bytes.items()},
        "used_count": len(rows) - len(unused),
        "unused_count": len(unused),
        "unused_mb": round(sum(r["size_bytes"] for r in unused) / 1e6, 2),
        "duplicate_count": len(dups),
        "unused_and_duplicate_count": len(unused_and_dup),
        "unused_and_duplicate_mb": round(sum(r["size_bytes"] for r in unused_and_dup) / 1e6, 2),
        "broken_count": len(broken),
        "mono_in_stereo_count": len(mono_in_stereo),
        "sample_rate_gt_44100_count": len(high_sr),
    }
    (ROOT / "docs/audio_inventory_summary.json").write_text(
        json.dumps(summary, indent=2), encoding="utf-8"
    )
    print(json.dumps(summary, indent=2))
    print(f"Wrote {csv_path}")


if __name__ == "__main__":
    main()
