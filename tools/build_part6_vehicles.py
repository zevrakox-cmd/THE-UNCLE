#!/usr/bin/env python3
"""Part 6 Vehicles & Intro Drive Audio Builder for THE UNCLE.

Creates under assets/audio/real/horror/:
  - car_start_escape.ogg  (grind 1 at 0.0 s, grind 2 at 1.4 s, catch at 2.5 s)
  - car_start.ogg         (clean starter catch alone, ~2.1 s)
  - car_idle_loop.ogg     (10.0 s seamless 80s sedan cabin idle + subtle rattle)
  - car_gravel_loop.ogg   (10.0 s seamless inside-cabin wet dirt/gravel track drive)
  - car_rev_away.ogg      (6.0 s 0 -> 40 km/h cabin acceleration over dirt/gravel)
  - wiper_swish.ogg       (1.15 s interior wet windscreen wiper sweep-and-return)

Also audits intro drive levels across engine, car rain, radio, and voicemail assets.
"""
from __future__ import annotations

import json
import re
import subprocess
from pathlib import Path

import imageio_ffmpeg
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
INDEX_PATH = ROOT / "docs/freesound_cache_index.json"
SR = 44100


def load_pcm(path: Path, sr: int = SR, channels: int = 1) -> np.ndarray:
    res = subprocess.run(
        [FFMPEG, "-hide_banner", "-loglevel", "error", "-i", str(path), "-ar", str(sr), "-ac", str(channels), "-f", "f32le", "pipe:1"],
        capture_output=True,
    )
    if res.returncode != 0 or not res.stdout:
        raise RuntimeError(f"Decode failed for {path}")
    arr = np.frombuffer(res.stdout, dtype="<f4").copy()
    return arr if channels == 1 else arr.reshape(-1, channels)


def measure_file(path: Path) -> tuple[float, float, float]:
    res = subprocess.run(
        [FFMPEG, "-nostats", "-hide_banner", "-i", str(path), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True, text=True, encoding="utf-8", errors="replace",
    )
    idx = res.stderr.rfind("Summary:")
    tail = res.stderr[idx:] if idx != -1 else res.stderr
    m_i = re.search(r"I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", tail)
    m_tp = re.search(r"Peak:\s+(-?\d+(?:\.\d+)?)\s+dBFS", tail)
    info = sf.info(str(path))
    return (
        float(m_i.group(1)) if m_i else -99.0,
        float(m_tp.group(1)) if m_tp else -99.0,
        float(info.duration),
    )


def save_ogg(
    pcm: np.ndarray,
    out_path: Path,
    target_lufs: float,
    max_tp_db: float = -2.0,
    q: float = 4.5,
    extra_af: str = "",
) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    ch = 1 if pcm.ndim == 1 else pcm.shape[1]
    tmp_wav = out_path.with_name(out_path.stem + ".__p6__.wav")
    sf.write(str(tmp_wav), np.clip(pcm, -0.99, 0.99), SR, subtype="PCM_16")
    cur_lufs, _, _ = measure_file(tmp_wav)
    gain_db = max(-24.0, min(28.0, target_lufs - cur_lufs))
    lim_lin = 10.0 ** ((max_tp_db - 1.5) / 20.0)
    filters = ["dcshift=shift=0", "highpass=f=28"]
    if extra_af:
        filters.append(extra_af)
    filters.append(f"volume={gain_db:.2f}dB")
    filters.append(f"alimiter=limit={lim_lin:.4f}:attack=3:release=45:level=disabled")

    subprocess.run(
        [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(tmp_wav),
            "-af", ",".join(filters),
            "-ar", str(SR), "-ac", str(ch), "-c:a", "libvorbis", "-q:a", f"{q:.1f}",
            str(out_path),
        ],
        check=True,
    )
    tmp_wav.unlink(missing_ok=True)


def extract_loudest_span(pcm: np.ndarray, dur_s: float, min_start_s: float = 0.0, rank: int = 0) -> np.ndarray:
    win = int(dur_s * SR)
    if len(pcm) <= win:
        return np.pad(pcm, (0, win - len(pcm)))
    s0 = int(min_start_s * SR)
    step = int(0.20 * SR)
    spans = []
    for i in range(s0, len(pcm) - win + 1, step):
        seg = pcm[i : i + win]
        spans.append((float(np.sqrt(np.mean(seg ** 2))), i))
    spans.sort(reverse=True)
    idx = spans[min(rank, len(spans) - 1)][1] if spans else 0
    return pcm[idx : idx + win].copy()


def seamless_loop(pcm: np.ndarray, dur_s: float, xfade_s: float = 1.2) -> np.ndarray:
    n = int(dur_s * SR)
    xf = int(xfade_s * SR)
    if pcm.ndim == 1:
        pcm_c = pcm[:, None]
    else:
        pcm_c = pcm
    need = n + xf
    if len(pcm_c) < need:
        reps = int(np.ceil(need / max(1, len(pcm_c))))
        pcm_c = np.tile(pcm_c, (reps, 1))
    # Skip first 1s to avoid recording fades
    offset = min(int(1.0 * SR), max(0, len(pcm_c) - need))
    seg = pcm_c[offset : offset + need].copy()
    body = seg[:n].copy()
    tail = seg[n : n + xf]
    t = np.linspace(0.0, np.pi * 0.5, xf, dtype=np.float32)[:, None]
    body[:xf] = body[:xf] * np.sin(t) + tail * np.cos(t)
    return body[:, 0] if pcm.ndim == 1 else body


def append_licenses(entries: list[tuple[str, str]]) -> None:
    lic_path = ROOT / "docs/ASSET_LICENSES.md"
    cred_path = ROOT / "assets/licenses/GAME_CREDITS.txt"
    lic_txt = lic_path.read_text(encoding="utf-8") if lic_path.exists() else ""
    cred_txt = cred_path.read_text(encoding="utf-8") if cred_path.exists() else ""
    new_l, new_c = [], []
    for rel, note in entries:
        if rel not in lic_txt:
            new_l.append(f"| `{rel}` | {note} |")
        if rel not in cred_txt:
            new_c.append(f"- {rel}: {note}")
    if new_l:
        lic_path.write_text(lic_txt.rstrip() + "\n" + "\n".join(new_l) + "\n", encoding="utf-8")
    if new_c:
        cred_path.write_text(cred_txt.rstrip() + "\n" + "\n".join(new_c) + "\n", encoding="utf-8")


def main() -> None:
    index = json.loads(INDEX_PATH.read_text(encoding="utf-8"))

    def cc0(sid: int) -> Path:
        return Path(index[str(sid)]["local_path"])

    def cc0_credit(sids: list[int], note: str = "") -> str:
        s = " + ".join(f"Freesound #{i} ({index[str(i)]['name']}) by {index[str(i)]['author']} [CC0]" for i in sids)
        return f"{s} ({note})" if note else s

    crank1 = load_pcm(cc0(579213), channels=1)
    crank2 = load_pcm(cc0(579212), channels=1)
    gravel = load_pcm(cc0(718299), channels=2)
    wipers = load_pcm(cc0(180946), channels=1)
    rain_wiper = load_pcm(cc0(833923), channels=1)
    accel = load_pcm(cc0(333320), channels=1)
    sedan_old = load_pcm(ROOT / "assets/audio/ambience/fs_car_idle_interior.ogg", channels=2)

    credits: list[tuple[str, str]] = []

    print("[1/6] Building car_start_escape.ogg (grind @ 0.0s, grind @ 1.4s, catch @ 2.5s)...")
    g1 = extract_loudest_span(crank1, 0.95, 0.2, 0)
    g2 = extract_loudest_span(crank2, 0.95, 2.0, 2)
    catch_part = extract_loudest_span(accel, 2.10, 0.1, 0)
    for seg in (g1, g2):
        fi = int(0.025 * SR)
        fo = int(0.08 * SR)
        seg[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
        seg[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
    fi_c = int(0.03 * SR)
    fo_c = int(0.25 * SR)
    catch_part[:fi_c] *= np.linspace(0.0, 1.0, fi_c, dtype=np.float32)
    catch_part[-fo_c:] *= np.linspace(1.0, 0.0, fo_c, dtype=np.float32)

    esc_buf = np.zeros(int(4.65 * SR), dtype=np.float32)
    esc_buf[: len(g1)] += g1 / max(0.05, float(np.sqrt(np.mean(g1 ** 2)))) * 0.16
    s2 = int(1.40 * SR)
    esc_buf[s2 : s2 + len(g2)] += g2 / max(0.05, float(np.sqrt(np.mean(g2 ** 2)))) * 0.18
    s3 = int(2.50 * SR)
    esc_buf[s3 : s3 + len(catch_part)] += catch_part / max(0.05, float(np.sqrt(np.mean(catch_part ** 2)))) * 0.24
    out = "assets/audio/real/horror/car_start_escape.ogg"
    save_ogg(esc_buf, ROOT / out, -16.0, -2.0, 4.5, "lowpass=f=3600,equalizer=f=180:t=q:w=1.2:g=3.0")
    credits.append((out, cc0_credit([579213, 579212, 333320], "timed grind 0.0s, grind 1.4s, catch 2.5s")))

    print("[2/6] Building car_start.ogg (catch alone)...")
    c_only = catch_part.copy()
    out = "assets/audio/real/horror/car_start.ogg"
    save_ogg(c_only, ROOT / out, -16.0, -2.0, 4.5, "lowpass=f=3800,equalizer=f=190:t=q:w=1.2:g=2.5")
    credits.append((out, cc0_credit([333320], "clean starter catch inside cabin")))

    print("[3/6] Building car_idle_loop.ogg (10.0s seamless 80s sedan cabin + rattle)...")
    idle_base = seamless_loop(sedan_old, 10.0, 1.2)
    # Add subtle 210 Hz mechanical dash/door rattle micro-modulation for an 80s sedan feel
    t_idle = np.arange(len(idle_base), dtype=np.float32) / float(SR)
    rattle = (np.sin(2.0 * np.pi * 24.5 * t_idle) * 0.012 + np.sin(2.0 * np.pi * 49.0 * t_idle) * 0.015) * (
        0.5 + 0.5 * np.sin(2.0 * np.pi * 1.1 * t_idle)
    )
    idle_mix = idle_base.copy()
    idle_mix[:, 0] += rattle
    idle_mix[:, 1] += rattle * 0.85
    out = "assets/audio/real/horror/car_idle_loop.ogg"
    save_ogg(idle_mix, ROOT / out, -20.0, -2.0, 4.5, "lowpass=f=2800,equalizer=f=210:t=q:w=1.2:g=2.5")
    credits.append((out, "Derived from CC0 fs_car_idle_interior.ogg (80s sedan cabin idle + subtle rattle loop)"))

    print("[4/6] Building car_gravel_loop.ogg (10.0s seamless wet dirt/gravel track)...")
    grav_loop = seamless_loop(gravel, 10.0, 1.2)
    out = "assets/audio/real/horror/car_gravel_loop.ogg"
    save_ogg(grav_loop, ROOT / out, -18.0, -2.0, 4.5, "lowpass=f=4200,equalizer=f=250:t=q:w=1.0:g=2.0")
    credits.append((out, cc0_credit([718299], "10s seamless inside-cabin wet dirt/gravel loop")))

    print("[5/6] Building car_rev_away.ogg (6.0s 0 -> 40 km/h inside cabin)...")
    rev_src = accel[: min(len(accel), int(6.0 * SR))].copy()
    if len(rev_src) < int(6.0 * SR):
        rev_src = np.pad(rev_src, (0, int(6.0 * SR) - len(rev_src)))
    gr_mono = np.mean(gravel[: int(6.0 * SR)], axis=1)
    # Swell tire-on-gravel as speed rises 0 -> 40 km/h
    speed_env = np.linspace(0.08, 1.0, int(6.0 * SR), dtype=np.float32) ** 1.35
    tail_fade = np.ones(int(6.0 * SR), dtype=np.float32)
    tail_fade[-int(0.8 * SR) :] = np.linspace(1.0, 0.0, int(0.8 * SR), dtype=np.float32)
    rev_mix = (rev_src * 0.85 + gr_mono * speed_env * 0.65) * tail_fade
    out = "assets/audio/real/horror/car_rev_away.ogg"
    save_ogg(rev_mix, ROOT / out, -16.0, -2.0, 4.5, "lowpass=f=3800,equalizer=f=220:t=q:w=1.0:g=2.5")
    credits.append((out, cc0_credit([333320, 718299], "0->40 km/h inside cabin acceleration over gravel")))

    print("[6/6] Building wiper_swish.ogg (1.15s interior wiper sweep)...")
    wi_seg = extract_loudest_span(wipers, 1.15, 0.5, 0)
    rw_seg = extract_loudest_span(rain_wiper, 1.15, 0.5, 0)
    fi_w = int(0.03 * SR)
    fo_w = int(0.10 * SR)
    w_mix = wi_seg * 0.80 + rw_seg * 0.30
    w_mix[:fi_w] *= np.linspace(0.0, 1.0, fi_w, dtype=np.float32)
    w_mix[-fo_w:] *= np.linspace(1.0, 0.0, fo_w, dtype=np.float32)
    out = "assets/audio/real/horror/wiper_swish.ogg"
    save_ogg(w_mix, ROOT / out, -20.0, -2.0, 4.5, "highpass=f=120,lowpass=f=5200")
    credits.append((out, cc0_credit([180946, 833923], "interior windscreen wiper swish")))

    append_licenses(credits)

    print("\n--- Intro Drive Audio Audit ---")
    audit_paths = [
        "assets/audio/ambience/fs_car_idle_interior.ogg",
        "assets/audio/ambience/fs_alt_engine_idle_outside.ogg",
        "assets/audio/real/horror/car_asphalt_loop.ogg",
        "assets/audio/storm/rain_car.ogg",
        "assets/audio/voice_final/en/radio_bulletin.ogg",
        "assets/audio/voice_final/ur/radio_bulletin.ogg",
        "assets/audio/voice_final/en/aarav_comforting.ogg",
        "assets/audio/voice_final/ur/aarav_comforting.ogg",
        "assets/audio/real/horror/car_start_escape.ogg",
        "assets/audio/real/horror/car_start.ogg",
        "assets/audio/real/horror/car_idle_loop.ogg",
        "assets/audio/real/horror/car_gravel_loop.ogg",
        "assets/audio/real/horror/car_rev_away.ogg",
        "assets/audio/real/horror/wiper_swish.ogg",
    ]
    for rel in audit_paths:
        p = ROOT / rel
        if p.exists():
            i, tp, dur = measure_file(p)
            print(f"{rel:52s} dur={dur:5.2f}s I={i:6.1f} LUFS TP={tp:5.1f} dBFS")
        else:
            print(f"{rel:52s} MISSING")


if __name__ == "__main__":
    main()
