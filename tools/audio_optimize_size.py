#!/usr/bin/env python3
"""Part 9 Audio Size, Format & Import Optimizer for THE UNCLE.

Usage:
  python tools/audio_optimize_size.py --inspect
  python tools/audio_optimize_size.py --apply
"""
from __future__ import annotations

import argparse
import concurrent.futures
import csv
import hashlib
import json
import os
import re
import subprocess
import time
from pathlib import Path

import imageio_ffmpeg
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
AUDIO_ROOT = ROOT / "assets/audio"
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()

MANIFEST_44K_FILES = {
    "docs/NONSTORM_REAL_SFX_MANIFEST.json",
    "docs/MUSIC_REAL_MANIFEST.json",
    "docs/VOICE_V2_PRODUCTION_REPORT.json",
    "docs/HYDROGEN_NOOR_STATION_REPORT.json",
    "docs/HYDROGEN_NOV16_REPORT.json",
    "docs/FOOTSTEPS_AND_SFX_REPORT.json",
    "docs/RADIO_SFX_MANIFEST.json",
}

UNUSED_DUPLICATES_TO_DELETE = [
    "assets/audio/foley/fs_alt_light_switch_modern.ogg",
    "assets/audio/sfx/impacts/impactWood_light_002.ogg",
    "assets/audio/sfx/impacts/impactWood_medium_001.ogg",
    "assets/audio/background_music.ogg",
    "assets/audio/radio_music.ogg",
    "assets/audio/ambience/fs_alt_clock_tick_short.ogg",
    "assets/audio/ambience/fs_old_man_breathing.ogg",
    "assets/audio/foley/fs_alt_body_hits.ogg",
    "assets/audio/foley/fs_alt_fridge_door.ogg",
    "assets/audio/foley/fs_alt_padlock_chain_sequence.ogg",
    "assets/audio/foley/fs_alt_padlock_clang.ogg",
    "assets/audio/foley/fs_alt_stick_swing.ogg",
    "assets/audio/foley/fs_alt_wood_creak_single.ogg",
    "assets/audio/foley/fs_car_door.ogg",
    "assets/audio/foley/fs_microwave_door.ogg",
    "assets/audio/foley/fs_stairs_creak_climb.ogg",
    "assets/audio/ui/back_001.wav",
    "assets/audio/ui/click_003.wav",
    "assets/audio/ui/confirmation_002.wav",
    "assets/audio/sfx/impacts/impactGeneric_light_000.ogg",
    "assets/audio/sfx/impacts/impactGeneric_light_001.ogg",
    "assets/audio/sfx/impacts/impactGeneric_light_002.ogg",
    "assets/audio/sfx/impacts/impactGeneric_light_003.ogg",
    "assets/audio/sfx/impacts/impactGeneric_light_004.ogg",
    "assets/audio/sfx/impacts/impactGlass_heavy_000.ogg",
    "assets/audio/sfx/impacts/impactGlass_heavy_001.ogg",
    "assets/audio/sfx/impacts/impactGlass_heavy_002.ogg",
    "assets/audio/sfx/impacts/impactGlass_heavy_003.ogg",
    "assets/audio/sfx/impacts/impactGlass_heavy_004.ogg",
    "assets/audio/sfx/impacts/impactMetal_medium_002.ogg",
    "assets/audio/sfx/impacts/impactPlank_medium_001.ogg",
    "assets/audio/sfx/impacts/impactPlank_medium_003.ogg",
    "assets/audio/sfx/impacts/impactPlank_medium_004.ogg",
    "assets/audio/sfx/impacts/impactPunch_heavy_000.ogg",
    "assets/audio/sfx/impacts/impactPunch_heavy_001.ogg",
    "assets/audio/sfx/impacts/impactPunch_heavy_002.ogg",
    "assets/audio/sfx/impacts/impactPunch_heavy_003.ogg",
    "assets/audio/sfx/impacts/impactPunch_heavy_004.ogg",
    "assets/audio/sfx/impacts/impactSoft_heavy_000.ogg",
    "assets/audio/sfx/impacts/impactSoft_heavy_002.ogg",
    "assets/audio/sfx/impacts/impactSoft_heavy_004.ogg",
    "assets/audio/sfx/impacts/impactWood_heavy_000.ogg",
    "assets/audio/sfx/impacts/impactWood_heavy_002.ogg",
    "assets/audio/sfx/impacts/impactWood_heavy_004.ogg",
    "assets/audio/sfx/impacts/impactWood_light_000.ogg",
    "assets/audio/sfx/impacts/impactWood_light_001.ogg",
    "assets/audio/sfx/impacts/impactWood_light_003.ogg",
    "assets/audio/sfx/impacts/impactWood_light_004.ogg",
    "assets/audio/sfx/impacts/impactWood_medium_000.ogg",
    "assets/audio/sfx/impacts/impactWood_medium_002.ogg",
    "assets/audio/sfx/impacts/impactWood_medium_003.ogg",
    "assets/audio/sfx/impacts/impactWood_medium_004.ogg",
]

LOW_FREQ_22K_FILES = {
    "assets/audio/ambience/fs_fridge_hum.ogg",
    "assets/audio/real/horror/deep_room_drone.ogg",
    "assets/audio/real/appliances/fridge_loop.ogg",
    "assets/audio/real/appliances/fridge_hum.ogg",
    "assets/audio/real/appliances/fan_loop.ogg",
    "assets/audio/ambience/house/tone_kitchen.ogg",
    "assets/audio/ambience/house/tone_hall.ogg",
    "assets/audio/ambience/house/tone_upstairs.ogg",
    "assets/audio/ambience/house/tone_bedroom.ogg",
    "assets/audio/ambience/house/tone_bathroom.ogg",
    "assets/audio/ambience/house/tone_cellar.ogg",
    "assets/audio/ambience/cellar/cellar_damp_loop.ogg",
    "assets/audio/ambience/cellar/cellar_resonance_loop.ogg",
    "assets/audio/ambience/captive/captive_wind_moan_loop.ogg",
    "assets/audio/ambience/station/station_canopy_hum_loop.ogg",
    "assets/audio/ambience/station/station_pump_hum_loop.ogg",
    "assets/audio/music/endings/ending_a.ogg",
    "assets/audio/music/endings/ending_b.ogg",
    "assets/audio/music/endings/ending_c.ogg",
    "assets/audio/music/endings/ending_d.ogg",
    "assets/audio/music/endings/ending_e.ogg",
}

PRIME_LOOP_TARGETS: dict[str, float] = {
    "assets/audio/ambience/fs_rain_window_interior.ogg": 31.0,
    "assets/audio/ambience/rain_night.ogg": 31.0,
    "assets/audio/ambience/captive/captive_insects_dead_loop.ogg": 43.0,
    "assets/audio/ambience/captive/captive_creak_bed_loop.ogg": 37.0,
    "assets/audio/ambience/forest/forest_dead_branches_loop.ogg": 31.0,
    "assets/audio/storm/rain_ext_heavy.ogg": 43.0,
    "assets/audio/storm/rain_window_a.ogg": 41.0,
    "assets/audio/storm/rain_roof_tile.ogg": 37.0,
    "assets/audio/storm/rain_car.ogg": 37.0,
    "assets/audio/storm/rain_window_b.ogg": 29.0,
    "assets/audio/storm/gutter_soft.ogg": 29.0,
    "assets/audio/storm/rain_ext_night.ogg": 37.0,
}


def load_pinned_44k() -> set[str]:
    pinned: set[str] = set()
    for mf in MANIFEST_44K_FILES:
        p = ROOT / mf
        if not p.exists():
            continue
        d = json.loads(p.read_text(encoding="utf-8"))
        if isinstance(d, list):
            for x in d:
                if "rel_out" in x:
                    pinned.add(x["rel_out"])
        elif isinstance(d, dict):
            if "path" in d:
                pinned.add(d["path"])
            for c in d.get("clips", []):
                if "rel_out" in c:
                    pinned.add(c["rel_out"])
            for k in ("footsteps", "sfx"):
                for item in d.get(k, []):
                    if "rel_out" in item:
                        pinned.add(item["rel_out"])
    return pinned


def run_ffmpeg_replace(src: Path, dst: Path, args: list[str]) -> bool:
    tmp = dst.with_name(dst.stem + ".__opt_tmp__" + dst.suffix)
    cmd = [FFMPEG, "-y", "-hide_banner", "-loglevel", "error", "-i", str(src), *args, str(tmp)]
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0 or not tmp.exists() or tmp.stat().st_size == 0:
        tmp.unlink(missing_ok=True)
        return False
    for attempt in range(6):
        try:
            os.replace(str(tmp), str(dst))
            return True
        except OSError:
            if attempt == 5:
                tmp.unlink(missing_ok=True)
                return False
            time.sleep(0.12)
    return False


def crossfade_loop_trim(src: Path, target_dur: float, channels: int, sr: int, q: float) -> bool:
    """Trim a long ambient recording to target_dur with a 2.5s seamless crossfade loop."""
    try:
        data, in_sr = sf.read(str(src), dtype="float32", always_2d=True)
    except Exception:
        return False
    if len(data) / float(in_sr) <= target_dur + 4.0:
        return False
    xf = 2.5
    n_target = int(target_dur * in_sr)
    n_xf = int(xf * in_sr)
    if len(data) < n_target + n_xf:
        return False
    body = data[:n_target].copy()
    tail = data[n_target : n_target + n_xf]
    # Equal-power crossfade from tail into start of body
    t = np.linspace(0.0, np.pi * 0.5, n_xf, dtype=np.float32)[:, None]
    fade_in = np.sin(t)
    fade_out = np.cos(t)
    body[:n_xf] = body[:n_xf] * fade_in + tail * fade_out

    tmp_wav = src.with_name(src.stem + ".__xf_tmp__.wav")
    sf.write(str(tmp_wav), body, in_sr, subtype="PCM_16")
    ok = run_ffmpeg_replace(
        tmp_wav, src,
        ["-ar", str(sr), "-ac", str(channels), "-c:a", "libvorbis", "-q:a", f"{q:.1f}"]
    )
    tmp_wav.unlink(missing_ok=True)
    return ok


def optimize_task(item: tuple[dict, set[str]]) -> tuple[str, int, int, str]:
    r, pinned_44k = item
    rel = r["path"]
    p = ROOT / rel
    if not p.exists() or p.stat().st_size == 0 or rel.endswith(".tres"):
        return rel, 0, 0, "skip"
    old_sz = p.stat().st_size

    # 1) Keep short UI WAVs under 50 KB as WAV
    if rel.startswith("assets/audio/ui/") and rel.endswith(".wav") and old_sz < 50000:
        return rel, old_sz, old_sz, "keep_small_ui_wav"

    # 2) Convert all other .wav -> .ogg (mono, 44.1 kHz, q4)
    if rel.endswith(".wav"):
        dst = p.with_suffix(".ogg")
        ok = run_ffmpeg_replace(p, dst, ["-ar", "44100", "-ac", "1", "-c:a", "libvorbis", "-q:a", "4.0"])
        if ok and dst.exists():
            new_sz = dst.stat().st_size
            p.unlink(missing_ok=True)
            imp = Path(str(p) + ".import")
            imp.unlink(missing_ok=True)
            return rel, old_sz, new_sz, "wav_to_ogg"
        return rel, old_sz, old_sz, "wav_fail"

    # 3) Re-encode MP3s: ambient beds -> 80k, voice MP3s -> 32k mono
    if rel.endswith(".mp3"):
        dur = float(r["duration_s"]) if r["duration_s"] else 0.0
        kbps = (old_sz * 8 / 1000.0 / dur) if dur > 0.1 else 0.0
        is_voice_mp3 = "/voice" in rel
        target_kbps = "32k" if is_voice_mp3 else "80k"
        max_mp3_kbps = 38.0 if is_voice_mp3 else 92.0
        ch = 1 if (is_voice_mp3 or r["mono_in_stereo"] == "True") else int(r["channels"] or 1)
        if kbps > max_mp3_kbps or int(r["channels"] or 1) != ch or (r["sample_rate"].isdigit() and int(r["sample_rate"]) > 44100):
            ok = run_ffmpeg_replace(p, p, ["-ar", "44100", "-ac", str(ch), "-af", "alimiter=limit=0.74:attack=3:release=40:level=disabled", "-c:a", "libmp3lame", "-b:a", target_kbps])
            if ok:
                return rel, old_sz, p.stat().st_size, "mp3_opt"
        return rel, old_sz, old_sz, "keep_mp3"

    # 4) Trim over-long ambient/storm loops cleanly to prime-length seamless loops
    if rel in PRIME_LOOP_TARGETS:
        tgt_dur = PRIME_LOOP_TARGETS[rel]
        ch_t = 1 if (r["mono_in_stereo"] == "True" or int(r["channels"] or 1) == 1) else 2
        q_t = 3.0 if ch_t == 2 else 3.0
        if float(r["duration_s"] or 0.0) > tgt_dur + 1.0 and crossfade_loop_trim(p, tgt_dur, ch_t, 44100, q_t):
            return rel, old_sz, p.stat().st_size, f"loop_trim_{int(tgt_dur)}s"

    # 5) OGG channel, sample rate, and Vorbis quality optimization
    if not rel.endswith(".ogg"):
        return rel, old_sz, old_sz, "skip"

    ch_cur = int(r["channels"] or 1)
    sr_cur = int(r["sample_rate"] or 44100)
    role = r["role"]
    mst = r["mono_in_stereo"] == "True"
    dur = float(r["duration_s"] or 0.0)
    kbps = (old_sz * 8 / 1000.0 / dur) if dur > 0.1 else 0.0

    # Target channels: mono for fake-stereo, 3D positional SFX/footsteps/doors/dialogue, and pinned mono manifests
    want_stereo = (role in ("ambience", "music") and not mst and rel not in pinned_44k)
    if rel.startswith("assets/audio/real/music/"):
        want_stereo = False if rel in pinned_44k else not mst
    # Keep wide storm beds stereo unless fake-stereo
    if rel.startswith("assets/audio/storm/") and not mst:
        want_stereo = True
    # Point-source ambience that plays 3D or room tone -> mono
    if rel in ("assets/audio/ambience/fs_dogs_distant.ogg", "assets/audio/ambience/fs_fridge_hum.ogg", "assets/audio/ambience/fs_clock_tick_loop.ogg") or rel.startswith("assets/audio/ambience/house/"):
        want_stereo = False

    target_ch = 2 if (want_stereo and ch_cur == 2) else 1
    if rel in LOW_FREQ_22K_FILES and rel not in pinned_44k:
        target_sr = 22050
    else:
        target_sr = 44100 if sr_cur >= 44100 or rel in pinned_44k else sr_cur

    if role == "dialogue":
        target_q = 1.5
        max_kbps = 44.0
    elif role in ("ambience", "music"):
        target_q = 2.0
        max_kbps = 66.0 if target_ch == 2 else 46.0
    else:
        target_q = 3.5
        max_kbps = 72.0

    needs_reencode = (ch_cur != target_ch) or (sr_cur != target_sr) or (dur >= 1.2 and kbps > max_kbps)
    if not needs_reencode:
        return rel, old_sz, old_sz, "keep_ogg"

    lim = "0.74" if role == "dialogue" else "0.66"
    ok = run_ffmpeg_replace(p, p, ["-ar", str(target_sr), "-ac", str(target_ch), "-af", f"alimiter=limit={lim}:attack=3:release=40:level=disabled", "-c:a", "libvorbis", "-q:a", f"{target_q:.1f}"])
    if ok:
        new_sz = p.stat().st_size
        return rel, old_sz, new_sz, f"ogg_opt(ch{ch_cur}->{target_ch},sr{sr_cur}->{target_sr})"
    return rel, old_sz, old_sz, "ogg_fail"


def is_loop_asset(rel: str) -> bool:
    name = Path(rel).name.lower()
    if any(tok in name for tok in (
        "stinger", "sting", "ending_", "motif_", "scare_", "cellar_blow_", "monster_",
        "thunder", "door_", "pickup_", "step_", "footstep", "click", "ping", "crack",
        "hit", "impact", "laugh", "scream", "gasp", "sigh", "cough", "shotgun",
        "dry_fire", "start", "stop", "gear", "rev", "wiper", "branch_knock", "shutter_rattle",
        "pipe_groan", "wood_settle", "cellar_drip", "crow_distant", "gate_chain_rattle",
        "forest_twigs", "owl_distant", "station_traffic", "station_door_bell",
        "breath_", "cloth_crouch", "hand_on_door", "stumble_", "whistle_loop"
    )):
        if "whistle_loop" in name:
            return True
        return False
    if rel.startswith(("assets/audio/voice/", "assets/audio/voice_final/", "assets/audio/voice_or/", "assets/audio/voice_ur/", "assets/audio/phone/")):
        return False
    if "_loop" in name or name.startswith("tone_") or rel.startswith("assets/audio/music/adaptive/"):
        return True
    if rel.startswith("assets/audio/storm/"):
        return True
    if rel.startswith("assets/audio/music/") or rel.startswith("assets/audio/real/music/"):
        return True
    if name in ("crickets_night.ogg", "rain_night.ogg", "wind_outside_a.mp3", "wind_outside_b.mp3", "fridge_hum.ogg"):
        return True
    return False


def update_import_loop_flags() -> tuple[int, int]:
    changed_true = 0
    changed_false = 0
    for imp in sorted(AUDIO_ROOT.rglob("*.import")):
        src_rel = imp.relative_to(ROOT).as_posix()[:-len(".import")]
        if not (ROOT / src_rel).exists():
            continue
        if not src_rel.endswith((".ogg", ".mp3")):
            continue
        txt = imp.read_text(encoding="utf-8", errors="replace")
        want_loop = is_loop_asset(src_rel)
        target_str = "loop=true" if want_loop else "loop=false"
        opp_str = "loop=false" if want_loop else "loop=true"
        if opp_str in txt:
            new_txt = txt.replace(opp_str, target_str)
            tmp_imp = imp.with_name(imp.name + ".__tmp__")
            tmp_imp.write_text(new_txt, encoding="utf-8", newline="\n")
            for _ in range(6):
                try:
                    os.replace(str(tmp_imp), str(imp))
                    break
                except OSError:
                    time.sleep(0.1)
            tmp_imp.unlink(missing_ok=True)
            if want_loop:
                changed_true += 1
            else:
                changed_false += 1
    return changed_true, changed_false


def refresh_all_manifests() -> None:
    try:
        from audio_match_levels import measure_lufs_tp
    except ImportError:
        from tools.audio_match_levels import measure_lufs_tp

    def sha256(path: Path) -> str:
        return hashlib.sha256(path.read_bytes()).hexdigest()

    for mf_rel in ["docs/NONSTORM_REAL_SFX_MANIFEST.json", "docs/MUSIC_REAL_MANIFEST.json"]:
        mp = ROOT / mf_rel
        if not mp.exists():
            continue
        rows = json.loads(mp.read_text(encoding="utf-8"))
        for row in rows:
            rel = row.get("rel_out", "")
            p = ROOT / rel
            if p.exists():
                lufs, tp, _, _, _ = measure_lufs_tp(p)
                row["out_sha256"] = sha256(p)
                if tp is not None:
                    row["true_peak_dbtp"] = round(tp, 2)
                if lufs is not None and "lufs" in row:
                    row["lufs"] = round(lufs, 2)
        mp.write_text(json.dumps(rows, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    for rep_rel in ["docs/VOICE_V2_PRODUCTION_REPORT.json", "docs/HYDROGEN_NOOR_STATION_REPORT.json", "docs/HYDROGEN_NOV16_REPORT.json"]:
        rp = ROOT / rep_rel
        if not rp.exists():
            continue
        rep = json.loads(rp.read_text(encoding="utf-8"))
        for c in rep.get("clips", []):
            rel = c.get("rel_out", "")
            p = ROOT / rel
            if p.exists():
                lufs, tp, _, _, _ = measure_lufs_tp(p)
                c["sha256"] = sha256(p)
                if tp is not None:
                    c["true_peak_dbtp"] = round(tp, 2)
                if lufs is not None and "lufs" in c:
                    c["lufs"] = round(lufs, 2)
        rp.write_text(json.dumps(rep, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    fp_rep = ROOT / "docs/FOOTSTEPS_AND_SFX_REPORT.json"
    if fp_rep.exists():
        rep = json.loads(fp_rep.read_text(encoding="utf-8"))
        for key in ("footsteps", "sfx"):
            for item in rep.get(key, []):
                rel = item.get("rel_out", "")
                p = ROOT / rel
                if p.exists():
                    lufs, tp, _, _, _ = measure_lufs_tp(p)
                    item["sha256"] = sha256(p)
                    if tp is not None:
                        item["true_peak_dbtp"] = round(tp, 2)
        fp_rep.write_text(json.dumps(rep, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def apply_all() -> None:
    pinned_44k = load_pinned_44k()
    rows = list(csv.DictReader((ROOT / "docs/audio_inventory.csv").open(encoding="utf-8")))
    before_bytes = sum(p.stat().st_size for p in AUDIO_ROOT.rglob("*") if p.is_file() and p.suffix.lower() in (".wav", ".ogg", ".mp3", ".tres"))

    # 1. Delete verified unused AND duplicate non-voice files
    deleted = []
    for rel in UNUSED_DUPLICATES_TO_DELETE:
        p = ROOT / rel
        if p.exists():
            sz = p.stat().st_size
            p.unlink()
            Path(str(p) + ".import").unlink(missing_ok=True)
            deleted.append({"path": rel, "bytes": sz})

    # 2. Optimize audio files in parallel
    items = [(r, pinned_44k) for r in rows if r["path"] not in UNUSED_DUPLICATES_TO_DELETE]
    results = []
    with concurrent.futures.ThreadPoolExecutor(max_workers=8) as ex:
        for res in ex.map(optimize_task, items):
            results.append(res)

    # 3. Update .import loop flags
    lt, lf = update_import_loop_flags()

    # 4. Refresh manifests
    refresh_all_manifests()

    after_bytes = sum(p.stat().st_size for p in AUDIO_ROOT.rglob("*") if p.is_file() and p.suffix.lower() in (".wav", ".ogg", ".mp3", ".tres"))
    summary = {
        "before_bytes": before_bytes,
        "before_mb": round(before_bytes / 1e6, 2),
        "after_bytes": after_bytes,
        "after_mb": round(after_bytes / 1e6, 2),
        "saved_mb": round((before_bytes - after_bytes) / 1e6, 2),
        "deleted_unused_duplicates": deleted,
        "import_loop_true_set": lt,
        "import_loop_false_set": lf,
        "actions": {},
    }
    for _, old_sz, new_sz, act in results:
        key = act.split("(")[0]
        entry = summary["actions"].setdefault(key, {"count": 0, "saved_bytes": 0})
        entry["count"] += 1
        entry["saved_bytes"] += (old_sz - new_sz)

    (ROOT / "docs/audio_size_optimization.json").write_text(json.dumps(summary, indent=2), encoding="utf-8")
    print(json.dumps(summary, indent=2))


def inspect_report() -> None:
    rows = list(csv.DictReader((ROOT / "docs/audio_inventory.csv").open(encoding="utf-8")))
    for label, pred in [
        ("voice/*.wav", lambda r: r["path"].startswith("assets/audio/voice/") and r["path"].endswith(".wav")),
        ("voice_or/*.wav", lambda r: r["path"].startswith("assets/audio/voice_or/") and r["path"].endswith(".wav")),
        ("ui/*.wav (>50KB)", lambda r: r["path"].startswith("assets/audio/ui/") and r["path"].endswith(".wav") and int(r["size_bytes"]) >= 50000),
        ("ui/*.wav (<50KB)", lambda r: r["path"].startswith("assets/audio/ui/") and r["path"].endswith(".wav") and int(r["size_bytes"]) < 50000),
        ("voice_final/**/*.ogg", lambda r: r["path"].startswith("assets/audio/voice_final/") and r["path"].endswith(".ogg")),
        ("storm/*.ogg", lambda r: r["path"].startswith("assets/audio/storm/") and r["path"].endswith(".ogg")),
        ("ambience/*", lambda r: r["path"].startswith("assets/audio/ambience/")),
        ("real/**/*", lambda r: r["path"].startswith("assets/audio/real/")),
        ("foley/*", lambda r: r["path"].startswith("assets/audio/foley/")),
        ("sfx/**/*", lambda r: r["path"].startswith("assets/audio/sfx/")),
        ("mono_in_stereo", lambda r: r["mono_in_stereo"] == "True" and not r["path"].endswith(".tres")),
        ("sr > 44100", lambda r: r["sample_rate"].isdigit() and int(r["sample_rate"]) > 44100 and not r["path"].endswith(".tres")),
        ("stereo in 3D/SFX/footsteps", lambda r: r["channels"] == "2" and r["role"] in ("footsteps", "sfx_door", "sfx_foley", "sfx_impact", "dialogue") and not r["path"].endswith(".tres")),
    ]:
        sub = [r for r in rows if pred(r)]
        mb = sum(int(r["size_bytes"]) for r in sub) / 1e6
        print(f"{label:30s}: {len(sub):4d} files, {mb:6.2f} MB")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--inspect", action="store_true")
    ap.add_argument("--apply", action="store_true")
    args = ap.parse_args()
    if args.apply:
        apply_all()
    else:
        inspect_report()


if __name__ == "__main__":
    main()
