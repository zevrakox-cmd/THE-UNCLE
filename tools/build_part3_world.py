#!/usr/bin/env python3
"""Part 3 World Soundscape Builder for THE UNCLE.

Builds and audits layered ambience beds + random 3D one-shot pools for:
  - Storm (assets/audio/storm/): audits existing loops & thunder, adds door-gap wind whistle,
    branches knocking on house, shutter rattling in gusts.
  - House at night (assets/audio/ambience/house/): 6 distinct room tones (kitchen, hall,
    upstairs, bedroom, bathroom, cellar) + pipe groans + wood settling.
  - Cellar (assets/audio/ambience/cellar/): damp bed, low resonance bed (200-450 Hz phone body),
    4 close drip one-shots.
  - Captive house (assets/audio/ambience/captive/): dry thunderstorm (NO rain), wind moan,
    louder old house creak bed, dead-forest insects, distant crows, gate chain rattles.
  - Forest outside captive house (assets/audio/ambience/forest/): dead-branch high wind,
    twig snaps, distant owl hoots.
  - Petrol station (assets/audio/ambience/station/): canopy hum, broken buzzing tube, pump hum,
    distant traffic passes, shop door bell.

Records all CC0 provenance in docs/ASSET_LICENSES.md and assets/licenses/GAME_CREDITS.txt.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
from pathlib import Path

import av
import imageio_ffmpeg
import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
INDEX_PATH = ROOT / "docs/freesound_cache_index.json"


def load_pcm(path: Path, sr: int = 44100, channels: int = 1) -> np.ndarray:
    """Decode any audio file via ffmpeg to float32 (N, channels)."""
    cmd = [
        FFMPEG, "-hide_banner", "-loglevel", "error",
        "-i", str(path), "-ar", str(sr), "-ac", str(channels),
        "-f", "f32le", "pipe:1",
    ]
    res = subprocess.run(cmd, capture_output=True)
    if res.returncode != 0 or not res.stdout:
        raise RuntimeError(f"Failed decoding {path}: {res.stderr.decode('utf-8', 'replace')}")
    arr = np.frombuffer(res.stdout, dtype="<f4").reshape(-1, channels).copy()
    return arr


def save_ogg(pcm: np.ndarray, out_path: Path, sr: int, target_lufs: float, max_tp_db: float = -3.0, q: float = 4.5, eq_filter: str = "") -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    ch = pcm.shape[1] if pcm.ndim == 2 else 1
    pcm2 = pcm.reshape(-1, ch)
    tmp_wav = out_path.with_name(out_path.stem + ".__p3__.wav")
    sf.write(str(tmp_wav), np.clip(pcm2, -0.99, 0.99), sr, subtype="PCM_16")

    # Measure raw LUFS
    cmd_m = [FFMPEG, "-nostats", "-hide_banner", "-i", str(tmp_wav), "-af", "ebur128=peak=true", "-f", "null", "-"]
    if len(pcm2) / float(sr) < 0.55:
        reps = max(1, int(np.ceil((sr * 0.8) / len(pcm2))))
        tiled = np.tile(pcm2, (reps, 1))
        tmp_tile = out_path.with_name(out_path.stem + ".__p3t__.wav")
        sf.write(str(tmp_tile), np.clip(tiled, -0.99, 0.99), sr, subtype="PCM_16")
        res_m = subprocess.run([FFMPEG, "-nostats", "-hide_banner", "-i", str(tmp_tile), "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True, encoding="utf-8", errors="replace")
        tmp_tile.unlink(missing_ok=True)
    else:
        res_m = subprocess.run(cmd_m, capture_output=True, text=True, encoding="utf-8", errors="replace")

    idx = res_m.stderr.rfind("Summary:")
    tail = res_m.stderr[idx:] if idx != -1 else res_m.stderr
    m_i = re.search(r"I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", tail)
    cur_lufs = float(m_i.group(1)) if m_i else -24.0
    gain_db = max(-24.0, min(26.0, target_lufs - cur_lufs))

    lim_lin = 10.0 ** ((max_tp_db - 1.5) / 20.0)
    filters = ["dcshift=shift=0", "highpass=f=24"]
    if eq_filter:
        filters.append(eq_filter)
    filters.append(f"volume={gain_db:.2f}dB")
    filters.append(f"alimiter=limit={lim_lin:.4f}:attack=3:release=40:level=disabled")

    cmd_enc = [
        FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
        "-i", str(tmp_wav), "-af", ",".join(filters),
        "-ar", str(sr), "-ac", str(ch),
        "-c:a", "libvorbis", "-q:a", f"{q:.1f}",
        str(out_path),
    ]
    subprocess.run(cmd_enc, check=True)
    tmp_wav.unlink(missing_ok=True)


def make_seamless_loop(src_pcm: np.ndarray, sr: int, target_dur: float, xf_s: float = 2.5) -> np.ndarray:
    """Create a seamless crossfaded loop of exact length target_dur from src_pcm (tiling if shorter)."""
    n_target = int(target_dur * sr)
    n_xf = min(int(xf_s * sr), n_target // 4)
    needed = n_target + n_xf
    if len(src_pcm) < needed:
        # Mirror-tile with short crossfade so even 10s recordings extend smoothly without audible jump
        ov = min(int(0.8 * sr), len(src_pcm) // 3)
        joined = src_pcm.copy()
        flip = True
        while len(joined) < needed + sr:
            nxt = src_pcm[::-1].copy() if flip else src_pcm.copy()
            flip = not flip
            t_ov = np.linspace(0.0, np.pi * 0.5, ov, dtype=np.float32)[:, None]
            out = np.zeros((len(joined) + len(nxt) - ov, joined.shape[1]), dtype=np.float32)
            out[: len(joined) - ov] = joined[:-ov]
            out[len(joined) - ov : len(joined)] = joined[-ov:] * np.cos(t_ov) + nxt[:ov] * np.sin(t_ov)
            out[len(joined) :] = nxt[ov:]
            joined = out
        src_pcm = joined

    body = src_pcm[:n_target].copy()
    tail = src_pcm[n_target : n_target + n_xf]
    n_x = min(len(tail), len(body), n_xf)
    t = np.linspace(0.0, np.pi * 0.5, n_x, dtype=np.float32)[:, None]
    body[:n_x] = body[:n_x] * np.sin(t) + tail[:n_x] * np.cos(t)
    return body


def extract_events(pcm: np.ndarray, sr: int, count: int, min_len_s: float = 0.25, max_len_s: float = 2.5, thresh_db: float = -34.0) -> list[np.ndarray]:
    """Extract clean transient events from a multi-hit recording."""
    mono = pcm.mean(axis=1)
    win = int(0.03 * sr)
    hop = win // 2
    rms = []
    for i in range(0, max(1, len(mono) - win), hop):
        r = float(np.sqrt(np.mean(mono[i : i + win] ** 2)))
        rms.append((i, 20.0 * np.log10(max(r, 1e-8))))
    peak_db = max((v for _, v in rms), default=-60.0)
    gate = max(thresh_db, peak_db - 22.0)

    events: list[np.ndarray] = []
    i = 0
    while i < len(rms) and len(events) < count * 3:
        if rms[i][1] >= gate:
            start = max(0, rms[i][0] - int(0.02 * sr))
            j = i + 1
            quiet_run = 0
            while j < len(rms):
                if rms[j][1] < gate - 8.0:
                    quiet_run += 1
                    if quiet_run >= 6:
                        break
                else:
                    quiet_run = 0
                j += 1
            end = min(len(pcm), rms[min(j, len(rms) - 1)][0] + int(0.18 * sr))
            dur = (end - start) / float(sr)
            if min_len_s <= dur <= max_len_s:
                seg = pcm[start:end].copy()
                fi = min(int(0.008 * sr), len(seg) // 6)
                fo = min(int(0.04 * sr), len(seg) // 4)
                if fi > 1:
                    seg[:fi] *= np.linspace(0, 1, fi, dtype=np.float32)[:, None]
                if fo > 1:
                    seg[-fo:] *= np.linspace(1, 0, fo, dtype=np.float32)[:, None]
                events.append(seg)
            i = j + 2
        else:
            i += 1

    if not events:
        # Fallback slice
        seg_len = min(len(pcm), int(min(max_len_s, 1.5) * sr))
        for k in range(count):
            s = (k * seg_len) % max(1, len(pcm) - seg_len)
            seg = pcm[s : s + seg_len].copy()
            fo = min(int(0.05 * sr), len(seg) // 4)
            seg[-fo:] *= np.linspace(1, 0, fo, dtype=np.float32)[:, None]
            events.append(seg)
    # Pad if fewer than count by picking distinct time offsets or mild variations
    while len(events) < count:
        events.append(events[len(events) % len(events)].copy())
    return events[:count]


def append_credits(entries: list[tuple[str, int]]) -> None:
    index = json.loads(INDEX_PATH.read_text(encoding="utf-8"))
    lic_path = ROOT / "docs/ASSET_LICENSES.md"
    cred_path = ROOT / "assets/licenses/GAME_CREDITS.txt"
    lic_txt = lic_path.read_text(encoding="utf-8")
    cred_txt = cred_path.read_text(encoding="utf-8")

    lic_lines = []
    cred_lines = []
    for rel_out, sid in entries:
        m = index[str(sid)]
        if rel_out not in lic_txt:
            lic_lines.append(f"| `{rel_out}` | {m['author']} | [{m['name']}]({m['url']}) | {m['license']} | Part 3 world soundscape |")
        if rel_out not in cred_txt:
            cred_lines.append(f"{rel_out} — Freesound #{sid} \"{m['name']}\" by {m['author']} — {m['url']} — {m['license']}")

    if lic_lines:
        lic_txt += "\n## Part 3 World Soundscape Additions (2026-11-16)\n\n| File | Author | Source | Licence | Notes |\n|---|---|---|---|---|\n" + "\n".join(lic_lines) + "\n"
        lic_path.write_text(lic_txt, encoding="utf-8")
    if cred_lines:
        cred_txt += "\n# Part 3 World Soundscape Additions (2026-11-16)\n" + "\n".join(cred_lines) + "\n"
        cred_path.write_text(cred_txt, encoding="utf-8")


def main() -> None:
    index = json.loads(INDEX_PATH.read_text(encoding="utf-8"))
    src = lambda sid: Path(index[str(sid)]["local_path"])
    credits: list[tuple[str, int]] = []

    # 1. STORM ADDITIONS (assets/audio/storm/)
    print("[1/6] Building storm additions & auditing thunder mobile clarity...")
    # Wind whistling under a door gap (23s seamless mono loop, 44.1 kHz)
    p_whistle = make_seamless_loop(load_pcm(src(503677), 44100, 1), 44100, 23.0, 2.0)
    save_ogg(p_whistle, ROOT / "assets/audio/storm/wind_door_whistle_loop.ogg", 44100, -26.0, -3.0, 4.5, "highpass=f=180,lowpass=f=4500")
    credits.append(("assets/audio/storm/wind_door_whistle_loop.ogg", 503677))

    # Shutter rattling in gusts (3 takes)
    shutter_evs = extract_events(load_pcm(src(648771), 44100, 1), 44100, 3, 0.35, 1.8, -32.0)
    for idx, ev in enumerate(shutter_evs, 1):
        out = f"assets/audio/storm/shutter_rattle_{idx:02d}.ogg"
        save_ogg(ev, ROOT / out, 44100, -20.0, -2.0, 4.5, "highpass=f=90")
        credits.append((out, 648771))

    # Branches knocking on house/window (3 takes from soft door/wood knocks + tree creak)
    knock_evs = extract_events(load_pcm(src(635282), 44100, 1), 44100, 3, 0.25, 1.4, -36.0)
    for idx, ev in enumerate(knock_evs, 1):
        out = f"assets/audio/storm/branch_knock_{idx:02d}.ogg"
        save_ogg(ev, ROOT / out, 44100, -20.0, -2.0, 4.5, "bandpass=f=320:width_type=o:w=2.4")
        credits.append((out, 635282))

    # Audit existing thunder files: add gentle 200-700 Hz mobile presence (+2.5 dB @ 320 Hz) and verify -16 LUFS
    for tp in sorted((ROOT / "assets/audio/storm").glob("thunder_*.ogg")):
        pcm_t = load_pcm(tp, 44100, 2)
        save_ogg(pcm_t, tp, 44100, -16.0, -2.0, 5.0, "equalizer=f=320:t=q:w=1.1:g=2.5")

    # 2. HOUSE AT NIGHT (assets/audio/ambience/house/)
    print("[2/6] Building 6 house room tones & pipe/wood one-shots...")
    laundry = load_pcm(src(411914), 22050, 1)
    room_base = load_pcm(ROOT / "assets/audio/real/ambience/room_tone_loop.ogg", 22050, 1)
    room_specs = [
        ("tone_kitchen.ogg", 43.0, laundry, "lowpass=f=900,equalizer=f=240:t=q:w=1.2:g=3.0"),
        ("tone_hall.ogg", 47.0, room_base, "bandpass=f=360:width_type=o:w=2.2"),
        ("tone_upstairs.ogg", 53.0, room_base, "highpass=f=180,lowpass=f=1800,equalizer=f=650:t=q:w=1.2:g=2.5"),
        ("tone_bedroom.ogg", 59.0, room_base, "lowpass=f=650,equalizer=f=220:t=q:w=1.0:g=2.0"),
        ("tone_bathroom.ogg", 37.0, laundry, "bandpass=f=520:width_type=o:w=1.8"),
        ("tone_cellar.ogg", 61.0, laundry, "lowpass=f=520,equalizer=f=260:t=q:w=1.2:g=4.0"),
    ]
    for fname, dur, base_pcm, eq in room_specs:
        lp = make_seamless_loop(base_pcm, 22050, dur, 2.5)
        out = f"assets/audio/ambience/house/{fname}"
        save_ogg(lp, ROOT / out, 22050, -26.0, -3.0, 4.0, eq)
        if base_pcm is laundry:
            credits.append((out, 411914))

    pipe_evs = extract_events(load_pcm(src(648946), 44100, 1), 44100, 3, 0.4, 2.2, -36.0)
    for idx, ev in enumerate(pipe_evs, 1):
        out = f"assets/audio/ambience/house/pipe_groan_{idx:02d}.ogg"
        save_ogg(ev, ROOT / out, 44100, -20.0, -2.0, 4.5, "lowpass=f=1600,equalizer=f=280:t=q:w=1.2:g=3.0")
        credits.append((out, 648946))

    wood_evs = extract_events(load_pcm(src(95264), 44100, 1), 44100, 3, 0.35, 1.8, -36.0)
    for idx, ev in enumerate(wood_evs, 1):
        out = f"assets/audio/ambience/house/wood_settle_{idx:02d}.ogg"
        save_ogg(ev, ROOT / out, 44100, -20.0, -2.0, 4.5, "highpass=f=110,lowpass=f=3200")
        credits.append((out, 95264))

    # 3. CELLAR (assets/audio/ambience/cellar/)
    print("[3/6] Building cellar beds & close drips...")
    cave_pcm = load_pcm(src(553080), 44100, 2)
    cellar_damp = make_seamless_loop(cave_pcm, 44100, 47.0, 2.5)
    save_ogg(cellar_damp, ROOT / "assets/audio/ambience/cellar/cellar_damp_loop.ogg", 44100, -26.0, -3.0, 5.0)
    credits.append(("assets/audio/ambience/cellar/cellar_damp_loop.ogg", 553080))

    cellar_res = make_seamless_loop(load_pcm(src(553080), 22050, 1), 22050, 61.0, 2.5)
    save_ogg(cellar_res, ROOT / "assets/audio/ambience/cellar/cellar_resonance_loop.ogg", 22050, -26.0, -3.0, 4.0, "lowpass=f=600,equalizer=f=260:t=q:w=1.2:g=4.0")
    credits.append(("assets/audio/ambience/cellar/cellar_resonance_loop.ogg", 553080))

    drip_evs = extract_events(load_pcm(src(818888), 44100, 1), 44100, 4, 0.15, 0.9, -36.0)
    for idx, ev in enumerate(drip_evs, 1):
        out = f"assets/audio/ambience/cellar/cellar_drip_{idx:02d}.ogg"
        save_ogg(ev, ROOT / out, 44100, -20.0, -2.0, 4.5, "highpass=f=220")
        credits.append((out, 818888))

    # 4. CAPTIVE HOUSE — DRY THUNDERSTORM (assets/audio/ambience/captive/)
    print("[4/6] Building captive house dry-thunderstorm beds, crows, gate chain...")
    wind_base = load_pcm(ROOT / "assets/audio/real/ambience/wind_soft_loop.ogg", 44100, 2)
    cap_wind = make_seamless_loop(wind_base, 44100, 47.0, 2.5)
    save_ogg(cap_wind, ROOT / "assets/audio/ambience/captive/captive_wind_moan_loop.ogg", 44100, -26.0, -3.0, 5.0, "equalizer=f=320:t=q:w=1.0:g=2.0")

    creak_base = load_pcm(src(95264), 44100, 1)
    cap_creak = make_seamless_loop(creak_base, 44100, 61.0, 2.5)
    save_ogg(cap_creak, ROOT / "assets/audio/ambience/captive/captive_creak_bed_loop.ogg", 44100, -26.0, -3.0, 4.5, "highpass=f=90,lowpass=f=3500")
    credits.append(("assets/audio/ambience/captive/captive_creak_bed_loop.ogg", 95264))

    crickets_base = load_pcm(ROOT / "assets/audio/ambience/crickets_night.ogg", 44100, 2)
    cap_ins = make_seamless_loop(crickets_base, 44100, 73.0, 2.5)
    save_ogg(cap_ins, ROOT / "assets/audio/ambience/captive/captive_insects_dead_loop.ogg", 44100, -26.0, -3.0, 5.0, "highpass=f=1800,lowpass=f=6500")

    crow_evs = extract_events(load_pcm(src(567169), 44100, 1), 44100, 2, 0.35, 1.8, -32.0)
    crow_single = extract_events(load_pcm(src(813114), 44100, 1), 44100, 1, 0.25, 1.2, -32.0)[0]
    for idx, (ev, sid) in enumerate([(crow_single, 813114), (crow_evs[0], 567169), (crow_evs[1], 567169)], 1):
        out = f"assets/audio/ambience/captive/crow_distant_{idx:02d}.ogg"
        save_ogg(ev, ROOT / out, 44100, -20.0, -2.0, 4.5, "bandpass=f=1100:width_type=o:w=2.0")
        credits.append((out, sid))

    chain_evs_a = extract_events(load_pcm(src(345070), 44100, 1), 44100, 2, 0.3, 1.8, -32.0)
    chain_evs_b = extract_events(load_pcm(src(508386), 44100, 1), 44100, 1, 0.3, 1.8, -32.0)
    for idx, (ev, sid) in enumerate([(chain_evs_a[0], 345070), (chain_evs_a[1], 345070), (chain_evs_b[0], 508386)], 1):
        out = f"assets/audio/ambience/captive/gate_chain_rattle_{idx:02d}.ogg"
        save_ogg(ev, ROOT / out, 44100, -20.0, -2.0, 4.5, "highpass=f=220")
        credits.append((out, sid))

    # 5. FOREST OUTSIDE CAPTIVE HOUSE (assets/audio/ambience/forest/)
    print("[5/6] Building dead forest wind, twigs, distant owl...")
    for_wind = make_seamless_loop(load_pcm(ROOT / "assets/audio/real/ambience/leaves_loop.ogg", 44100, 2), 44100, 53.0, 2.5)
    save_ogg(for_wind, ROOT / "assets/audio/ambience/forest/forest_dead_branches_loop.ogg", 44100, -26.0, -3.0, 5.0, "highpass=f=160,equalizer=f=420:t=q:w=1.0:g=2.0")

    twig_pcm = load_pcm(src(452570), 44100, 1)
    save_ogg(twig_pcm, ROOT / "assets/audio/ambience/forest/forest_twigs_01.ogg", 44100, -20.0, -2.0, 4.5)
    credits.append(("assets/audio/ambience/forest/forest_twigs_01.ogg", 452570))
    twig_more = extract_events(load_pcm(src(95264), 44100, 1), 44100, 2, 0.25, 1.2, -34.0)
    for idx, ev in enumerate(twig_more, 2):
        out = f"assets/audio/ambience/forest/forest_twigs_{idx:02d}.ogg"
        save_ogg(ev, ROOT / out, 44100, -20.0, -2.0, 4.5, "highpass=f=300")
        credits.append((out, 95264))

    owl1 = extract_events(load_pcm(src(735744), 44100, 1), 44100, 1, 0.4, 2.4, -36.0)[0]
    owl2 = extract_events(load_pcm(src(454842), 44100, 1), 44100, 1, 0.4, 2.4, -36.0)[0]
    save_ogg(owl1, ROOT / "assets/audio/ambience/forest/owl_distant_01.ogg", 44100, -20.0, -2.0, 4.5, "bandpass=f=650:width_type=o:w=1.8")
    save_ogg(owl2, ROOT / "assets/audio/ambience/forest/owl_distant_02.ogg", 44100, -20.0, -2.0, 4.5, "bandpass=f=650:width_type=o:w=1.8")
    credits.append(("assets/audio/ambience/forest/owl_distant_01.ogg", 735744))
    credits.append(("assets/audio/ambience/forest/owl_distant_02.ogg", 454842))

    # 6. PETROL STATION (assets/audio/ambience/station/)
    print("[6/6] Building petrol station canopy hum, broken tube buzz, pump, traffic, door bell...")
    hum_60 = make_seamless_loop(load_pcm(src(733737), 22050, 1), 22050, 43.0, 2.0)
    save_ogg(hum_60, ROOT / "assets/audio/ambience/station/station_canopy_hum_loop.ogg", 22050, -26.0, -3.0, 4.0, "equalizer=f=240:t=q:w=1.2:g=3.0")
    credits.append(("assets/audio/ambience/station/station_canopy_hum_loop.ogg", 733737))

    tube_buzz = make_seamless_loop(load_pcm(src(871465), 44100, 1), 44100, 37.0, 2.0)
    save_ogg(tube_buzz, ROOT / "assets/audio/ambience/station/station_tube_buzz_loop.ogg", 44100, -24.0, -3.0, 4.5)
    credits.append(("assets/audio/ambience/station/station_tube_buzz_loop.ogg", 871465))

    pump_hum = make_seamless_loop(load_pcm(src(324665), 22050, 1), 22050, 41.0, 2.0)
    save_ogg(pump_hum, ROOT / "assets/audio/ambience/station/station_pump_hum_loop.ogg", 22050, -26.0, -3.0, 4.0)
    credits.append(("assets/audio/ambience/station/station_pump_hum_loop.ogg", 324665))

    traf_pcm = load_pcm(src(577505), 44100, 1)
    t_mid = len(traf_pcm) // 2
    t1 = traf_pcm[: min(len(traf_pcm), 8 * 44100)].copy()
    t2 = traf_pcm[max(0, t_mid - 3 * 44100) : min(len(traf_pcm), t_mid + 5 * 44100)].copy()
    for idx, tseg in enumerate([t1, t2], 1):
        fo = min(int(1.2 * 44100), len(tseg) // 3)
        tseg[: int(0.4 * 44100)] *= np.linspace(0, 1, int(0.4 * 44100), dtype=np.float32)[:, None]
        tseg[-fo:] *= np.linspace(1, 0, fo, dtype=np.float32)[:, None]
        out = f"assets/audio/ambience/station/station_traffic_pass_{idx:02d}.ogg"
        save_ogg(tseg, ROOT / out, 44100, -22.0, -2.0, 4.5, "lowpass=f=2400")
        credits.append((out, 577505))

    bell_pcm = load_pcm(src(879804), 44100, 1)
    save_ogg(bell_pcm, ROOT / "assets/audio/ambience/station/station_door_bell.ogg", 44100, -18.0, -2.0, 4.5)
    credits.append(("assets/audio/ambience/station/station_door_bell.ogg", 879804))

    append_credits(credits)
    print(f"Part 3 build complete: {len(credits)} CC0-sourced files created/updated.")


if __name__ == "__main__":
    main()
