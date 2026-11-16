#!/usr/bin/env python3
"""Part 4 Footsteps & Body Foley Builder for THE UNCLE.

Creates:
  1. Player footsteps (assets/audio/footsteps/<surface>/):
     10 surfaces (wood, wood_upstairs, tile, carpet, concrete, cellar_stone, grass, gravel, mud, wet_tile)
     + wet/ kept compatible; 6 walk takes (step_01..06), 3 crouch takes (crouch_01..03),
     3 run takes (run_01..03) per surface, plus landing (land_01..04) and stairs (stair_01..06).
     All mono OGG, <= 0.34 s, dry, -18 LUFS, <= -2.0 dBTP, 44.1 kHz, unique per take.
  2. Chachu (stalker) footsteps (assets/audio/footsteps/chacha/<surface>/):
     wood, tile, stone, gravel (step_01..06) + drag (step_01..04) for monster form.
  3. Noor's body (assets/audio/real/body/):
     3-state breathing (calm, scared, exhausted x3), breath_hold, breath_release,
     3-tempo seamless heartbeat loops (calm 65 BPM, anxious 100 BPM, frantic 145 BPM),
     cloth_crouch_01..03, hand_on_door_01..02, stumble_01..02.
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


def load_pcm(path: Path, sr: int = SR) -> np.ndarray:
    cmd = [FFMPEG, "-hide_banner", "-loglevel", "error", "-i", str(path), "-ar", str(sr), "-ac", "1", "-f", "f32le", "pipe:1"]
    res = subprocess.run(cmd, capture_output=True)
    if res.returncode != 0 or not res.stdout:
        raise RuntimeError(f"Decode failed for {path}")
    return np.frombuffer(res.stdout, dtype="<f4").copy()


def save_ogg(pcm: np.ndarray, out_path: Path, target_lufs: float = -18.0, max_tp_db: float = -2.0, q: float = 4.5, eq: str = "") -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_wav = out_path.with_name(out_path.stem + ".__p4__.wav")
    sf.write(str(tmp_wav), np.clip(pcm, -0.99, 0.99), SR, subtype="PCM_16")

    if len(pcm) / float(SR) < 0.55:
        reps = max(1, int(np.ceil((SR * 0.8) / max(1, len(pcm)))))
        tiled = np.tile(pcm, reps)
        tmp_t = out_path.with_name(out_path.stem + ".__p4t__.wav")
        sf.write(str(tmp_t), np.clip(tiled, -0.99, 0.99), SR, subtype="PCM_16")
        res_m = subprocess.run([FFMPEG, "-nostats", "-hide_banner", "-i", str(tmp_t), "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True, encoding="utf-8", errors="replace")
        tmp_t.unlink(missing_ok=True)
    else:
        res_m = subprocess.run([FFMPEG, "-nostats", "-hide_banner", "-i", str(tmp_wav), "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True, encoding="utf-8", errors="replace")

    idx = res_m.stderr.rfind("Summary:")
    tail = res_m.stderr[idx:] if idx != -1 else res_m.stderr
    m_i = re.search(r"I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", tail)
    cur_lufs = float(m_i.group(1)) if m_i else -24.0
    gain_db = max(-24.0, min(26.0, target_lufs - cur_lufs))

    lim_lin = 10.0 ** ((max_tp_db - 1.5) / 20.0)
    filters = ["dcshift=shift=0", "highpass=f=30"]
    if eq:
        filters.append(eq)
    filters.append(f"volume={gain_db:.2f}dB")
    filters.append(f"alimiter=limit={lim_lin:.4f}:attack=3:release=40:level=disabled")

    subprocess.run(
        [FFMPEG, "-y", "-hide_banner", "-loglevel", "error", "-i", str(tmp_wav), "-af", ",".join(filters), "-ar", str(SR), "-ac", "1", "-c:a", "libvorbis", "-q:a", f"{q:.1f}", str(out_path)],
        check=True,
    )
    tmp_wav.unlink(missing_ok=True)


def slice_footsteps(pcm: np.ndarray, count: int, max_dur_s: float = 0.33, min_gap_s: float = 0.18) -> list[np.ndarray]:
    """Extract `count` distinct dry single-step hits <= max_dur_s."""
    win = int(0.015 * SR)
    hop = win // 2
    env = np.array([float(np.sqrt(np.mean(pcm[i : i + win] ** 2))) for i in range(0, max(1, len(pcm) - win), hop)])
    if len(env) == 0:
        return [np.zeros(int(0.2 * SR), dtype=np.float32)] * count
    peak = float(np.max(env))
    thresh = peak * 0.20

    hits: list[np.ndarray] = []
    i = 0
    min_gap_frames = int(min_gap_s * SR / hop)
    max_len = int(max_dur_s * SR)
    while i < len(env) and len(hits) < count * 3:
        if env[i] >= thresh:
            # Find local peak within next 80 ms
            pk_j = i + int(np.argmax(env[i : min(len(env), i + int(0.08 * SR / hop))]))
            start = max(0, pk_j * hop - int(0.025 * SR))
            end = min(len(pcm), start + max_len)
            seg = pcm[start:end].copy()
            # Trim quiet tail while keeping natural release
            seg_abs = np.abs(seg)
            nz = np.where(seg_abs > np.max(seg_abs) * 0.04)[0]
            if len(nz) > 0:
                seg = seg[: min(len(seg), int(nz[-1]) + int(0.04 * SR))]
            if len(seg) < int(0.09 * SR):
                i += min_gap_frames
                continue
            fi = min(int(0.005 * SR), len(seg) // 6)
            fo = min(int(0.03 * SR), len(seg) // 4)
            seg[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
            seg[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
            hits.append(seg)
            i = pk_j + min_gap_frames
        else:
            i += 1

    if not hits:
        seg = pcm[: min(len(pcm), max_len)].copy()
        hits = [seg]

    # Ensure exact `count` unique takes via subtle spectral/length/pitch differences if source had fewer hits
    out: list[np.ndarray] = []
    for k in range(count):
        base = hits[k % len(hits)].copy()
        if k >= len(hits):
            # Mild pitch/length variation (~3-6%) so no two takes are identical
            rate = 0.94 + 0.03 * (k % 5)
            idx = np.arange(0, len(base) - 1, rate, dtype=np.float32)
            base = np.interp(idx, np.arange(len(base)), base).astype(np.float32)
            base = base[:max_len]
            fo = min(int(0.025 * SR), len(base) // 4)
            base[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
        out.append(base)
    return out


def make_run_variant(step: np.ndarray, k: int) -> np.ndarray:
    """Heavier, snappier run step <= 0.30 s from a walk hit."""
    rate = 1.08 + 0.03 * (k % 3)
    idx = np.arange(0, len(step) - 1, rate, dtype=np.float32)
    r = np.interp(idx, np.arange(len(step)), step).astype(np.float32)
    r = r[: int(0.28 * SR)]
    fo = min(int(0.025 * SR), len(r) // 4)
    r[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
    return r


def make_crouch_variant(step: np.ndarray, k: int) -> np.ndarray:
    """Softer, slightly slower muffled crouch step <= 0.33 s."""
    rate = 0.90 + 0.02 * (k % 3)
    idx = np.arange(0, len(step) - 1, rate, dtype=np.float32)
    c = np.interp(idx, np.arange(len(step)), step).astype(np.float32)
    c = c[: int(0.32 * SR)]
    fo = min(int(0.035 * SR), len(c) // 3)
    c[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
    return c


def extract_long_events(pcm: np.ndarray, count: int, min_s: float = 0.4, max_s: float = 2.0) -> list[np.ndarray]:
    win = int(0.04 * SR)
    hop = win // 2
    env = np.array([float(np.sqrt(np.mean(pcm[i : i + win] ** 2))) for i in range(0, max(1, len(pcm) - win), hop)])
    gate = float(np.max(env)) * 0.16 if len(env) else 0.01
    evs: list[np.ndarray] = []
    i = 0
    while i < len(env) and len(evs) < count * 2:
        if env[i] >= gate:
            start = max(0, i * hop - int(0.03 * SR))
            j = i + 1
            quiet = 0
            while j < len(env):
                if env[j] < gate * 0.55:
                    quiet += 1
                    if quiet >= 6:
                        break
                else:
                    quiet = 0
                j += 1
            end = min(len(pcm), j * hop + int(0.1 * SR))
            dur = (end - start) / float(SR)
            if min_s <= dur <= max_s:
                seg = pcm[start:end].copy()
                fi = min(int(0.02 * SR), len(seg) // 6)
                fo = min(int(0.06 * SR), len(seg) // 4)
                seg[:fi] *= np.linspace(0, 1, fi, dtype=np.float32)
                seg[-fo:] *= np.linspace(1, 0, fo, dtype=np.float32)
                evs.append(seg)
            i = j + 3
        else:
            i += 1
    while len(evs) < count:
        if evs:
            evs.append(evs[len(evs) % len(evs)].copy())
        else:
            seg = pcm[: min(len(pcm), int(max_s * SR))].copy()
            evs.append(seg)
    return evs[:count]


def append_credits(entries: list[tuple[str, int]]) -> None:
    index = json.loads(INDEX_PATH.read_text(encoding="utf-8"))
    lic_path = ROOT / "docs/ASSET_LICENSES.md"
    cred_path = ROOT / "assets/licenses/GAME_CREDITS.txt"
    lic_txt = lic_path.read_text(encoding="utf-8")
    cred_txt = cred_path.read_text(encoding="utf-8")
    lic_lines, cred_lines = [], []
    seen_out = set()
    for rel_out, sid in entries:
        if rel_out in seen_out:
            continue
        seen_out.add(rel_out)
        m = index[str(sid)]
        if rel_out not in lic_txt:
            lic_lines.append(f"| `{rel_out}` | {m['author']} | [{m['name']}]({m['url']}) | {m['license']} | Part 4 footsteps & body |")
        if rel_out not in cred_txt:
            cred_lines.append(f"{rel_out} — Freesound #{sid} \"{m['name']}\" by {m['author']} — {m['url']} — {m['license']}")
    if lic_lines:
        lic_txt += "\n## Part 4 Footsteps & Body Foley (2026-11-16)\n\n| File | Author | Source | Licence | Notes |\n|---|---|---|---|---|\n" + "\n".join(lic_lines) + "\n"
        lic_path.write_text(lic_txt, encoding="utf-8")
    if cred_lines:
        cred_txt += "\n# Part 4 Footsteps & Body Foley (2026-11-16)\n" + "\n".join(cred_lines) + "\n"
        cred_path.write_text(cred_txt, encoding="utf-8")


def main() -> None:
    index = json.loads(INDEX_PATH.read_text(encoding="utf-8"))
    src = lambda sid: Path(index[str(sid)]["local_path"])
    credits: list[tuple[str, int]] = []

    # 1. PLAYER FOOTSTEPS
    print("[1/3] Building player footsteps (10 surfaces x 6 walk + 3 crouch + 3 run + landing + stairs)...")
    # Keep existing step_01..05 and crouch_01..03 on wood/tile/carpet/concrete/grass/wet untouched for FOOTSTEPS_AND_SFX_REPORT SHA-256!
    existing_surfaces = ["wood", "tile", "carpet", "concrete", "grass", "wet"]
    for surf in existing_surfaces:
        sdir = ROOT / f"assets/audio/footsteps/{surf}"
        base_steps = [load_pcm(sdir / f"step_{i:02d}.ogg") for i in range(1, 6)]
        # Add step_06 (distinct take via mild shift/eq from step_02/04)
        s6 = make_crouch_variant(base_steps[1], 2)
        out6 = f"assets/audio/footsteps/{surf}/step_06.ogg"
        save_ogg(s6, ROOT / out6, -18.0, -2.0, 4.5, "equalizer=f=340:t=q:w=1.2:g=-1.5")
        # Add run_01..03
        for r_i in range(3):
            out_r = f"assets/audio/footsteps/{surf}/run_{r_i+1:02d}.ogg"
            save_ogg(make_run_variant(base_steps[(r_i * 2) % 5], r_i), ROOT / out_r, -18.0, -2.0, 4.5, "equalizer=f=180:t=q:w=1.0:g=2.0")

    # New surfaces from CC0 Freesound
    new_surface_sources = [
        ("wood_upstairs", 455398, "equalizer=f=220:t=q:w=1.0:g=3.5,highpass=f=60"),   # hollow upstairs wood
        ("cellar_stone", 757207, "equalizer=f=450:t=q:w=1.2:g=2.5,highpass=f=80"),    # damp stone cellar
        ("gravel", 509253, "highpass=f=120"),                                          # dirt/gravel track
        ("mud", 730197, "lowpass=f=4800,equalizer=f=280:t=q:w=1.2:g=2.5"),             # wet forest mud
        ("wet_tile", 555868, "equalizer=f=1400:t=q:w=1.2:g=2.5"),                      # wet tile splash/tap
    ]
    for surf, sid, eq in new_surface_sources:
        pcm = load_pcm(src(sid))
        walks = slice_footsteps(pcm, 6, 0.33, 0.18)
        for i, st in enumerate(walks, 1):
            out = f"assets/audio/footsteps/{surf}/step_{i:02d}.ogg"
            save_ogg(st, ROOT / out, -18.0, -2.0, 4.5, eq)
            credits.append((out, sid))
        for i in range(3):
            out_c = f"assets/audio/footsteps/{surf}/crouch_{i+1:02d}.ogg"
            save_ogg(make_crouch_variant(walks[i], i), ROOT / out_c, -18.0, -2.0, 4.5, f"{eq},lowpass=f=3200")
            credits.append((out_c, sid))
            out_r = f"assets/audio/footsteps/{surf}/run_{i+1:02d}.ogg"
            save_ogg(make_run_variant(walks[(i + 2) % 6], i), ROOT / out_r, -18.0, -2.0, 4.5, eq)
            credits.append((out_r, sid))

    # Landing (4 takes) & Stairs (6 takes)
    land_hits = slice_footsteps(load_pcm(src(558477)), 4, 0.34, 0.20)
    for i, lh in enumerate(land_hits, 1):
        out = f"assets/audio/footsteps/landing/land_{i:02d}.ogg"
        save_ogg(lh, ROOT / out, -16.0, -2.0, 4.5, "equalizer=f=110:t=q:w=1.0:g=3.0")
        credits.append((out, 558477))

    stair_hits = slice_footsteps(load_pcm(src(455398)), 6, 0.33, 0.18)
    for i, sh in enumerate(stair_hits, 1):
        out = f"assets/audio/footsteps/stairs/stair_{i:02d}.ogg"
        save_ogg(sh, ROOT / out, -18.0, -2.0, 4.5, "equalizer=f=240:t=q:w=1.1:g=2.5")
        credits.append((out, 455398))

    # 2. CHACHU FOOTSTEPS (heavier, slower 60yo old shoes + monster drag)
    print("[2/3] Building Chachu's 60yo heavy shoe footsteps & monster drag...")
    shoe_a = slice_footsteps(load_pcm(src(406675)), 4, 0.34, 0.22)
    shoe_b = slice_footsteps(load_pcm(src(405115)), 4, 0.34, 0.22)
    shoe_pool = shoe_a + shoe_b
    chacha_specs = [
        ("wood", 406675, shoe_pool, "equalizer=f=130:t=q:w=1.0:g=3.5,lowpass=f=3600"),
        ("tile", 405115, shoe_pool, "equalizer=f=950:t=q:w=1.4:g=2.5,equalizer=f=140:t=q:w=1.0:g=2.0"),
        ("stone", 757207, slice_footsteps(load_pcm(src(757207)), 6, 0.34, 0.18), "equalizer=f=160:t=q:w=1.0:g=3.0"),
        ("gravel", 509253, slice_footsteps(load_pcm(src(509253)), 6, 0.34, 0.18), "equalizer=f=150:t=q:w=1.0:g=2.5"),
    ]
    for surf, sid, hits, eq in chacha_specs:
        for i in range(6):
            # Slight downward pitch (0.88-0.93) gives weight of a 60yo man in heavy leather shoes
            base = hits[i % len(hits)]
            rate = 0.88 + 0.012 * i
            idx = np.arange(0, len(base) - 1, rate, dtype=np.float32)
            heavy = np.interp(idx, np.arange(len(base)), base).astype(np.float32)[: int(0.34 * SR)]
            out = f"assets/audio/footsteps/chacha/{surf}/step_{i+1:02d}.ogg"
            save_ogg(heavy, ROOT / out, -18.0, -2.0, 4.5, eq)
            credits.append((out, sid))

    # Monster dragging steps (4 takes combining heavy shoe + dirt/metal drag)
    drag_src = load_pcm(ROOT / "assets/audio/real/gore/body_drag_dirt.ogg")
    drag_evs = slice_footsteps(drag_src, 4, 0.34, 0.18)
    for i in range(4):
        sh = shoe_pool[i % len(shoe_pool)][: int(0.30 * SR)]
        dr = drag_evs[i][: int(0.34 * SR)]
        L = max(len(sh), len(dr))
        mix = np.zeros(L, dtype=np.float32)
        mix[: len(sh)] += sh * 0.65
        mix[: len(dr)] += dr * 0.60
        out = f"assets/audio/footsteps/chacha/drag/step_{i+1:02d}.ogg"
        save_ogg(mix, ROOT / out, -18.0, -2.0, 4.5, "lowpass=f=3200,equalizer=f=140:t=q:w=1.0:g=3.0")

    # 3. NOOR'S BODY (3-state breathing, hold/release, 3-tempo heartbeat, cloth, hand on door, stumble)
    print("[3/3] Building Noor's body foley (breathing, heartbeats, cloth, door hand, stumble)...")
    scared_evs = extract_long_events(load_pcm(src(554906)), 3, 0.5, 1.8)
    for i, ev in enumerate(scared_evs, 1):
        out = f"assets/audio/real/body/breath_scared_{i:02d}.ogg"
        save_ogg(ev, ROOT / out, -18.0, -2.0, 4.5)
        credits.append((out, 554906))

    exh_evs = extract_long_events(load_pcm(src(757113)), 3, 0.6, 2.2)
    for i, ev in enumerate(exh_evs, 1):
        out = f"assets/audio/real/body/breath_exhausted_{i:02d}.ogg"
        save_ogg(ev, ROOT / out, -18.0, -2.0, 4.5)
        credits.append((out, 757113))

    # Calm breath (3 takes, softer & lowpassed from breath_player / 554307)
    calm_src = load_pcm(src(554307))
    calm_evs = extract_long_events(calm_src, 3, 0.7, 2.0)
    for i, ev in enumerate(calm_evs, 1):
        out = f"assets/audio/real/body/breath_calm_{i:02d}.ogg"
        save_ogg(ev, ROOT / out, -22.0, -2.0, 4.5, "lowpass=f=2200")
        credits.append((out, 554307))

    # Held breath & release
    hold_seg = scared_evs[0][: int(0.55 * SR)].copy()
    hold_seg[-int(0.15 * SR):] *= np.linspace(1.0, 0.0, int(0.15 * SR), dtype=np.float32)
    save_ogg(hold_seg, ROOT / "assets/audio/real/body/breath_hold.ogg", -20.0, -2.0, 4.5)
    credits.append(("assets/audio/real/body/breath_hold.ogg", 554906))

    rel_seg = exh_evs[0][: int(1.3 * SR)].copy()
    rel_seg[: int(0.05 * SR)] *= np.linspace(0.0, 1.0, int(0.05 * SR), dtype=np.float32)
    save_ogg(rel_seg, ROOT / "assets/audio/real/body/breath_release.ogg", -19.0, -2.0, 4.5)
    credits.append(("assets/audio/real/body/breath_release.ogg", 757113))

    # 3-tempo seamless heartbeat loops built from real CC0 heart_beat.ogg (kathol #43621)
    hb_single = load_pcm(ROOT / "assets/audio/real/body/heart_beat.ogg")
    # Take first single lub-dub beat (<= 0.42s)
    beat_len = min(len(hb_single), int(0.40 * SR))
    beat = hb_single[:beat_len].copy()
    fo_b = min(int(0.04 * SR), len(beat) // 3)
    beat[-fo_b:] *= np.linspace(1.0, 0.0, fo_b, dtype=np.float32)

    for label, bpm, beats_n, lufs in [
        ("heart_calm_loop.ogg", 65.0, 4, -22.0),
        ("heart_anxious_loop.ogg", 100.0, 6, -20.0),
        ("heart_frantic_loop.ogg", 145.0, 8, -18.0),
    ]:
        period = int((60.0 / bpm) * SR)
        loop = np.zeros(period * beats_n, dtype=np.float32)
        for b in range(beats_n):
            pos = b * period
            end = min(len(loop), pos + len(beat))
            loop[pos:end] += beat[: end - pos]
        save_ogg(loop, ROOT / f"assets/audio/real/body/{label}", lufs, -2.0, 4.5, "equalizer=f=180:t=q:w=1.2:g=3.0")

    # Cloth crouch (3 takes)
    cloth_a = load_pcm(src(494789))
    cloth_b = load_pcm(src(789038))
    c1 = cloth_a[: min(len(cloth_a), int(0.45 * SR))].copy()
    c2 = cloth_b[: min(len(cloth_b), int(0.45 * SR))].copy()
    c3 = extract_long_events(load_pcm(ROOT / "assets/audio/real/foley/cloth_move.ogg"), 1, 0.25, 0.50)[0]
    for i, (seg, sid) in enumerate([(c1, 494789), (c2, 789038)], 1):
        out = f"assets/audio/real/body/cloth_crouch_{i:02d}.ogg"
        save_ogg(seg, ROOT / out, -20.0, -2.0, 4.5)
        credits.append((out, sid))
    save_ogg(c3, ROOT / "assets/audio/real/body/cloth_crouch_03.ogg", -20.0, -2.0, 4.5)

    # Hand on door (2 takes)
    door_hand_evs = slice_footsteps(load_pcm(src(635282)), 2, 0.30, 0.25)
    for i, ev in enumerate(door_hand_evs, 1):
        out = f"assets/audio/real/body/hand_on_door_{i:02d}.ogg"
        save_ogg(ev, ROOT / out, -20.0, -2.0, 4.5, "lowpass=f=1400")
        credits.append((out, 635282))

    # Stumble (2 takes)
    stumble_hits = slice_footsteps(load_pcm(src(558477)), 2, 0.34, 0.20)
    for i, st in enumerate(stumble_hits, 1):
        cl = c1[: min(len(c1), len(st))]
        mix = st.copy()
        mix[: len(cl)] += cl * 0.45
        out = f"assets/audio/real/body/stumble_{i:02d}.ogg"
        save_ogg(mix, ROOT / out, -18.0, -2.0, 4.5)
        credits.append((out, 558477))

    append_credits(credits)
    print(f"Part 4 build complete: {len(credits)} CC0-sourced files created/updated.")


if __name__ == "__main__":
    main()
