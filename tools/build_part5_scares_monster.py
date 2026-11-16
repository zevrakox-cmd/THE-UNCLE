#!/usr/bin/env python3
"""Part 5 Jump Scares & Monster Vocals Builder for THE UNCLE.

Creates:
  1. Designed horror stingers (assets/audio/real/scares/):
     - scare_a_01..03.ogg  (sharp sting: bowed string screech + metallic transient + sub drop, -14 LUFS)
     - scare_b_01..03.ogg  (heavy scare: slam + beast transient + deep sub drop, -14 LUFS)
     - scare_c_01..03.ogg  (fracture sting: glass shatter + dissonant scrape + sub drop, -14 LUFS)
     - cellar_blow_01..03.ogg (cellar breaker/pipe blow + electric crack + sub boom, -14 LUFS)
     Plus a `_soft.ogg` gentle-scares variant for all 12 (-20 LUFS, 25 ms soft onset, < 2.8 kHz, trimmed sub).
     All normal scares strictly <= 1.85 s (decay tail < 2 s), mono 44.1 kHz, <= -2.0 dBTP.

  2. Doppelganger non-verbal vocals (assets/audio/real/monster/, 12 mono 3D cues at -18 LUFS, <= -2.0 dBTP):
     - monster_idle_breath_01..02.ogg
     - monster_click_breath_01..02.ogg
     - monster_search_growl_01..02.ogg
     - monster_spot_01..02.ogg
     - monster_chase_scream_01..02.ogg
     - monster_lose_hiss_01.ogg
     - monster_catch_shift_01.ogg (Chachu voice dropping via pitch/formant fracture into inhuman growl)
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
    res = subprocess.run(
        [FFMPEG, "-hide_banner", "-loglevel", "error", "-i", str(path), "-ar", str(sr), "-ac", "1", "-f", "f32le", "pipe:1"],
        capture_output=True,
    )
    if res.returncode != 0 or not res.stdout:
        raise RuntimeError(f"Decode failed for {path}")
    return np.frombuffer(res.stdout, dtype="<f4").copy()


def pitch_shift_pcm(pcm: np.ndarray, semitones: float) -> np.ndarray:
    """High-quality pitch shift (and duration scale) via FFmpeg asetrate+aresample."""
    ratio = 2.0 ** (semitones / 12.0)
    tmp_in = ROOT / "docs/__p5_ps_in__.wav"
    tmp_out = ROOT / "docs/__p5_ps_out__.wav"
    sf.write(str(tmp_in), np.clip(pcm, -0.99, 0.99), SR, subtype="PCM_16")
    new_rate = max(8000, int(round(SR * ratio)))
    subprocess.run(
        [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(tmp_in),
            "-af", f"asetrate={new_rate},aresample={SR}",
            str(tmp_out),
        ],
        check=True,
    )
    out, _ = sf.read(str(tmp_out), dtype="float32")
    tmp_in.unlink(missing_ok=True)
    tmp_out.unlink(missing_ok=True)
    return np.asarray(out, dtype=np.float32)


def measure_lufs(wav_path: Path) -> float:
    res = subprocess.run(
        [FFMPEG, "-nostats", "-hide_banner", "-i", str(wav_path), "-af", "ebur128=peak=true", "-f", "null", "-"],
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    idx = res.stderr.rfind("Summary:")
    tail = res.stderr[idx:] if idx != -1 else res.stderr
    m = re.search(r"I:\s+(-?\d+(?:\.\d+)?)\s+LUFS", tail)
    return float(m.group(1)) if m else -22.0


def save_ogg(
    pcm: np.ndarray,
    out_path: Path,
    target_lufs: float,
    max_tp_db: float = -2.0,
    q: float = 4.5,
    extra_af: str = "",
) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    tmp_wav = out_path.with_name(out_path.stem + ".__p5__.wav")
    sf.write(str(tmp_wav), np.clip(pcm, -0.99, 0.99), SR, subtype="PCM_16")
    if len(pcm) / float(SR) < 0.65:
        reps = max(1, int(np.ceil((SR * 0.9) / max(1, len(pcm)))))
        tmp_t = out_path.with_name(out_path.stem + ".__p5t__.wav")
        sf.write(str(tmp_t), np.tile(np.clip(pcm, -0.99, 0.99), reps), SR, subtype="PCM_16")
        cur_lufs = measure_lufs(tmp_t)
        tmp_t.unlink(missing_ok=True)
    else:
        cur_lufs = measure_lufs(tmp_wav)

    gain_db = max(-24.0, min(28.0, target_lufs - cur_lufs))
    lim_lin = 10.0 ** ((max_tp_db - 1.5) / 20.0)
    filters = ["dcshift=shift=0", "highpass=f=28"]
    if extra_af:
        filters.append(extra_af)
    filters.append(f"volume={gain_db:.2f}dB")
    filters.append(f"alimiter=limit={lim_lin:.4f}:attack=2:release=35:level=disabled")

    subprocess.run(
        [
            FFMPEG, "-y", "-hide_banner", "-loglevel", "error",
            "-i", str(tmp_wav),
            "-af", ",".join(filters),
            "-ar", str(SR), "-ac", "1", "-c:a", "libvorbis", "-q:a", f"{q:.1f}",
            str(out_path),
        ],
        check=True,
    )
    tmp_wav.unlink(missing_ok=True)


def sub_drop(dur_s: float, f0: float = 78.0, f1: float = 31.0, mid_punch: float = 155.0) -> np.ndarray:
    n = int(dur_s * SR)
    t = np.arange(n, dtype=np.float32) / float(SR)
    # Exponential frequency sweep + 2nd harmonic warmth for mobile speakers (150-300 Hz)
    phase = 2.0 * np.pi * (f1 * t + (f0 - f1) * (dur_s / 3.5) * (1.0 - np.exp(-3.5 * t / dur_s)))
    env = np.exp(-3.2 * t / dur_s) * np.minimum(1.0, t / 0.008)
    sub = np.sin(phase) * 0.72 + np.sin(phase * 2.0 + 0.4) * 0.28
    punch = np.sin(2.0 * np.pi * mid_punch * t) * np.exp(-18.0 * t) * 0.42
    sig = (sub * env + punch).astype(np.float32)
    fade = int(0.12 * SR)
    sig[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return sig


def slice_peak(pcm: np.ndarray, dur_s: float) -> np.ndarray:
    n = int(dur_s * SR)
    if len(pcm) <= n:
        out = np.pad(pcm, (0, n - len(pcm)))
    else:
        pk = int(np.argmax(np.abs(pcm)))
        start = max(0, pk - int(0.02 * SR))
        if start + n > len(pcm):
            start = max(0, len(pcm) - n)
        out = pcm[start : start + n].copy()
    fade_in = min(int(0.004 * SR), max(1, len(out) // 10))
    fade_out = min(int(0.18 * SR), max(1, len(out) // 3))
    out[:fade_in] *= np.linspace(0.0, 1.0, fade_in, dtype=np.float32)
    out[-fade_out:] *= np.linspace(1.0, 0.0, fade_out, dtype=np.float32)
    return out.astype(np.float32)


def pad_to(pcm: np.ndarray, L: int) -> np.ndarray:
    if len(pcm) >= L:
        return pcm[:L].astype(np.float32)
    return np.pad(pcm, (0, L - len(pcm))).astype(np.float32)


def make_soft_variant(pcm: np.ndarray) -> np.ndarray:
    out = pcm.copy()
    ramp = min(int(0.028 * SR), len(out) // 4)
    out[:ramp] *= np.linspace(0.0, 1.0, ramp, dtype=np.float32) ** 1.5
    return out


def extract_best_burst(pcm: np.ndarray, dur_s: float, offset_rank: int = 0) -> np.ndarray:
    step = int(0.25 * SR)
    win = int(min(len(pcm), dur_s * SR))
    if len(pcm) <= win:
        seg = pcm.copy()
    else:
        scores = []
        for s in range(0, len(pcm) - win + 1, step):
            chunk = pcm[s : s + win]
            rms = float(np.sqrt(np.mean(chunk ** 2)))
            scores.append((rms, s))
        scores.sort(reverse=True)
        chosen_s = scores[min(offset_rank, len(scores) - 1)][1]
        seg = pcm[chosen_s : chosen_s + win].copy()
    fi = min(int(0.03 * SR), len(seg) // 6)
    fo = min(int(0.14 * SR), len(seg) // 4)
    seg[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
    seg[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
    return pad_to(seg, int(dur_s * SR))


def append_licenses(entries: list[tuple[str, str]]) -> None:
    index = json.loads(INDEX_PATH.read_text(encoding="utf-8"))
    lic_path = ROOT / "docs/ASSET_LICENSES.md"
    cred_path = ROOT / "assets/licenses/GAME_CREDITS.txt"
    lic_txt = lic_path.read_text(encoding="utf-8") if lic_path.exists() else ""
    cred_txt = cred_path.read_text(encoding="utf-8") if cred_path.exists() else ""

    new_lic = []
    new_cred = []
    for asset_rel, note in entries:
        if asset_rel not in lic_txt:
            new_lic.append(f"| `{asset_rel}` | {note} |")
        if asset_rel not in cred_txt:
            new_cred.append(f"- {asset_rel}: {note}")

    if new_lic:
        lic_txt = lic_txt.rstrip() + "\n" + "\n".join(new_lic) + "\n"
        lic_path.write_text(lic_txt, encoding="utf-8")
    if new_cred:
        cred_txt = cred_txt.rstrip() + "\n" + "\n".join(new_cred) + "\n"
        cred_path.write_text(cred_txt, encoding="utf-8")


def main() -> None:
    index = json.loads(INDEX_PATH.read_text(encoding="utf-8"))

    def cc0(sid: int) -> Path:
        return Path(index[str(sid)]["local_path"])

    def cc0_credit(sids: list[int], extra: str = "") -> str:
        parts = []
        for s in sids:
            m = index[str(s)]
            parts.append(f"Freesound #{s} ({m['name']}) by {m['author']} [CC0]")
        joined = " + ".join(parts)
        return f"{joined} ({extra})" if extra else joined

    # Decode CC0 + internal CC0 horror ingredients
    impact_cin = load_pcm(cc0(671375))
    accent_dark = load_pcm(cc0(869757))
    screech1 = load_pcm(cc0(735799))
    screech2 = load_pcm(cc0(735800))
    metal_imp = load_pcm(ROOT / "assets/audio/real/horror/fear_metal_impact.ogg")
    metal_scr = load_pcm(ROOT / "assets/audio/real/horror/fear_metal_scrape.ogg")
    glass_brk = load_pcm(ROOT / "assets/audio/real/impacts/glass_break.ogg")
    wood_imp = load_pcm(ROOT / "assets/audio/real/foley/wood_impact.ogg")
    pipe_grn = load_pcm(ROOT / "assets/audio/ambience/house/pipe_groan_01.ogg")
    tube_buzz = load_pcm(ROOT / "assets/audio/ambience/station/station_tube_buzz_loop.ogg")

    insect = load_pcm(cc0(800277))
    zombie = load_pcm(cc0(555425))
    dino = load_pcm(cc0(320345))
    cat = load_pcm(cc0(725181))
    guest_breath = load_pcm(ROOT / "assets/audio/real/horror/fear_breath_guest.ogg")
    scared_breath = load_pcm(cc0(554906))

    credits: list[tuple[str, str]] = []

    print("[1/2] Building Part 5 designed jump-scare hits + _soft variants (24 files)...")
    # Scare A (01..03): screech/scrape + transient slam + sub drop (1.55 - 1.75 s)
    sc1_a = slice_peak(pitch_shift_pcm(screech1, 2.0), 1.45)
    sc1_b = slice_peak(pitch_shift_pcm(screech2, -1.5), 1.50)
    sc1_c = slice_peak(pitch_shift_pcm(metal_scr, 3.0), 1.35)
    for idx, (top, dur, f0, punch) in enumerate([
        (sc1_a, 1.60, 82.0, 175.0),
        (sc1_b, 1.65, 76.0, 190.0),
        (sc1_c, 1.50, 88.0, 160.0),
    ], 1):
        imp = slice_peak(impact_cin, dur) * 0.85
        m_hit = slice_peak(pitch_shift_pcm(metal_imp, -3.0 + idx), dur) * 0.55
        sub = sub_drop(dur, f0=f0, f1=30.0, mid_punch=punch)
        L = len(sub)
        mix = sub + imp[:L] * 0.70 + m_hit[:L] + np.pad(top[:L], (0, max(0, L - len(top)))) * 0.65
        rel = f"assets/audio/real/scares/scare_a_{idx:02d}.ogg"
        soft_rel = f"assets/audio/real/scares/scare_a_{idx:02d}_soft.ogg"
        save_ogg(mix, ROOT / rel, -14.0, -2.0, 4.5, "equalizer=f=320:t=q:w=1.2:g=2.5")
        save_ogg(make_soft_variant(mix), ROOT / soft_rel, -20.0, -5.0, 4.0, "highpass=f=85,lowpass=f=2800")
        credits.append((rel, cc0_credit([671375, 735799, 735800], "layered w/ sub-drop")))
        credits.append((soft_rel, "Gentle-scares soft variant of " + rel))

    # Scare B (01..03): heavy impact slam + beast roar transient + deep dark accent (1.70 - 1.85 s)
    roar_t = slice_peak(pitch_shift_pcm(dino, -4.0), 1.55)
    roar_t2 = slice_peak(pitch_shift_pcm(zombie, -3.0), 1.55)
    for idx, (roar, shift) in enumerate([
        (roar_t, -5.0),
        (roar_t2, -3.5),
        (slice_peak(accent_dark, 1.60), -6.0),
    ], 1):
        dur = 1.75
        sub = sub_drop(dur, f0=72.0 - idx * 3.0, f1=28.0, mid_punch=145.0)
        L = len(sub)
        slam = slice_peak(pitch_shift_pcm(impact_cin, shift), dur)
        wood = slice_peak(pitch_shift_pcm(wood_imp, -5.0), dur)
        dark = slice_peak(accent_dark, dur)
        mix = sub * 0.90 + slam[:L] * 0.85 + wood[:L] * 0.45 + dark[:L] * 0.55 + np.pad(roar[:L], (0, max(0, L - len(roar)))) * 0.45
        rel = f"assets/audio/real/scares/scare_b_{idx:02d}.ogg"
        soft_rel = f"assets/audio/real/scares/scare_b_{idx:02d}_soft.ogg"
        save_ogg(mix, ROOT / rel, -14.0, -2.0, 4.5, "equalizer=f=240:t=q:w=1.0:g=2.5")
        save_ogg(make_soft_variant(mix), ROOT / soft_rel, -20.0, -5.0, 4.0, "highpass=f=90,lowpass=f=2600")
        credits.append((rel, cc0_credit([671375, 869757, 320345, 555425], "heavy slam + sub-drop")))
        credits.append((soft_rel, "Gentle-scares soft variant of " + rel))

    # Scare C (01..03): fracture / glass sting + string screech + sub drop (1.45 - 1.65 s)
    for idx, pshift in enumerate([0.0, -2.5, 1.8], 1):
        dur = 1.55
        sub = sub_drop(dur, f0=84.0, f1=32.0, mid_punch=210.0)
        L = len(sub)
        gl = slice_peak(pitch_shift_pcm(glass_brk, pshift), dur)
        scr = slice_peak(pitch_shift_pcm(screech2, pshift + 3.0), dur)
        imp = slice_peak(metal_imp, dur)
        mix = sub * 0.80 + gl[:L] * 0.85 + scr[:L] * 0.55 + imp[:L] * 0.50
        rel = f"assets/audio/real/scares/scare_c_{idx:02d}.ogg"
        soft_rel = f"assets/audio/real/scares/scare_c_{idx:02d}_soft.ogg"
        save_ogg(mix, ROOT / rel, -14.0, -2.0, 4.5, "equalizer=f=360:t=q:w=1.2:g=2.0")
        save_ogg(make_soft_variant(mix), ROOT / soft_rel, -20.0, -5.0, 4.0, "highpass=f=95,lowpass=f=2500")
        credits.append((rel, cc0_credit([735800], "layered w/ CC0 glass_break + metal_impact + sub")))
        credits.append((soft_rel, "Gentle-scares soft variant of " + rel))

    # Cellar Blow (01..03): breaker arc pop + pipe boom + cellar resonance shock (1.60 - 1.80 s)
    for idx, pshift in enumerate([0.0, -2.0, 2.0], 1):
        dur = 1.65
        sub = sub_drop(dur, f0=68.0, f1=29.0, mid_punch=135.0)
        L = len(sub)
        m_b = slice_peak(pitch_shift_pcm(metal_imp, -4.0 + idx), dur)
        buzz = extract_best_burst(tube_buzz, 0.70, idx - 1)
        buzz_pad = np.pad(buzz, (0, max(0, L - len(buzz))))[:L]
        pipe = slice_peak(pitch_shift_pcm(pipe_grn, pshift), dur)
        mix = sub * 0.95 + m_b[:L] * 0.80 + buzz_pad * 0.75 + pipe[:L] * 0.50
        rel = f"assets/audio/real/scares/cellar_blow_{idx:02d}.ogg"
        soft_rel = f"assets/audio/real/scares/cellar_blow_{idx:02d}_soft.ogg"
        save_ogg(mix, ROOT / rel, -14.0, -2.0, 4.5, "equalizer=f=220:t=q:w=1.0:g=3.0")
        save_ogg(make_soft_variant(mix), ROOT / soft_rel, -20.0, -5.0, 4.0, "highpass=f=90,lowpass=f=2400")
        credits.append((rel, "Cellar breaker/pipe blow built from CC0 #871465 + #648946 + fear_metal_impact + sub"))
        credits.append((soft_rel, "Gentle-scares soft variant of " + rel))

    print("[2/2] Building Part 5 doppelganger monster non-verbal 3D cues (12 files)...")
    # 1-2: Idle breath near
    ib1 = extract_best_burst(guest_breath, 1.35, 0) * 0.8 + pad_to(extract_best_burst(pitch_shift_pcm(zombie, -4.0), 1.35, 0), int(1.35 * SR)) * 0.28
    ib2 = pad_to(extract_best_burst(pitch_shift_pcm(scared_breath, -4.5), 1.45, 1), int(1.45 * SR)) * 0.85 + pad_to(extract_best_burst(guest_breath, 1.45, 0), int(1.45 * SR)) * 0.35
    save_ogg(ib1, ROOT / "assets/audio/real/monster/monster_idle_breath_01.ogg", -18.0, -2.0, 4.5, "lowpass=f=3600")
    save_ogg(ib2, ROOT / "assets/audio/real/monster/monster_idle_breath_02.ogg", -18.0, -2.0, 4.5, "lowpass=f=3400")
    credits.append(("assets/audio/real/monster/monster_idle_breath_01.ogg", cc0_credit([555425], "formant-shifted idle rasp")))
    credits.append(("assets/audio/real/monster/monster_idle_breath_02.ogg", cc0_credit([554906], "pitched cold idle rasp")))

    # 3-4: Wet clicking breath
    for idx in (1, 2):
        ch = extract_best_burst(pitch_shift_pcm(insect, -2.0 - idx), 1.15, idx - 1)
        br = extract_best_burst(guest_breath, 1.15, 0)
        L = min(len(ch), len(br))
        mix = ch[:L] * 0.72 + br[:L] * 0.58
        rel = f"assets/audio/real/monster/monster_click_breath_{idx:02d}.ogg"
        save_ogg(mix, ROOT / rel, -18.0, -2.0, 4.5, "bandpass=f=950:w=2200")
        credits.append((rel, cc0_credit([800277], "wet throat click + cold breath")))

    # 5-6: Searching mutter / throat growl
    sg1 = extract_best_burst(pitch_shift_pcm(zombie, -5.0), 1.70, 0)
    sg2 = extract_best_burst(pitch_shift_pcm(dino, -6.0), 1.75, 1) * 0.70 + extract_best_burst(pitch_shift_pcm(zombie, -4.0), 1.75, 1) * 0.45
    save_ogg(sg1, ROOT / "assets/audio/real/monster/monster_search_growl_01.ogg", -18.0, -2.0, 4.5, "lowpass=f=2400")
    save_ogg(sg2, ROOT / "assets/audio/real/monster/monster_search_growl_02.ogg", -18.0, -2.0, 4.5, "lowpass=f=2200")
    credits.append(("assets/audio/real/monster/monster_search_growl_01.ogg", cc0_credit([555425], "pitched -5st search growl")))
    credits.append(("assets/audio/real/monster/monster_search_growl_02.ogg", cc0_credit([320345, 555425], "pitched chest mutter")))

    # 7-8: Spotting the player
    sp1 = extract_best_burst(pitch_shift_pcm(dino, -2.5), 1.05, 0) * 0.75 + extract_best_burst(pitch_shift_pcm(cat, -5.0), 1.05, 0) * 0.40
    sp2 = extract_best_burst(pitch_shift_pcm(zombie, -1.5), 1.10, 0) * 0.75 + extract_best_burst(pitch_shift_pcm(dino, -3.5), 1.10, 2) * 0.45
    save_ogg(sp1, ROOT / "assets/audio/real/monster/monster_spot_01.ogg", -18.0, -2.0, 4.5)
    save_ogg(sp2, ROOT / "assets/audio/real/monster/monster_spot_02.ogg", -18.0, -2.0, 4.5)
    credits.append(("assets/audio/real/monster/monster_spot_01.ogg", cc0_credit([320345, 725181], "predatory spot snarl")))
    credits.append(("assets/audio/real/monster/monster_spot_02.ogg", cc0_credit([555425, 320345], "spot lunge bark")))

    # 9-10: Chase scream
    cs1 = extract_best_burst(pitch_shift_pcm(dino, 1.5), 1.45, 0) * 0.70 + extract_best_burst(pitch_shift_pcm(zombie, 1.0), 1.45, 0) * 0.50
    cs2 = extract_best_burst(pitch_shift_pcm(dino, -1.0), 1.50, 2) * 0.65 + extract_best_burst(pitch_shift_pcm(screech1, -2.0), 1.50, 0) * 0.30
    save_ogg(cs1, ROOT / "assets/audio/real/monster/monster_chase_scream_01.ogg", -18.0, -2.0, 4.5, "equalizer=f=900:t=q:w=1.2:g=3.0")
    save_ogg(cs2, ROOT / "assets/audio/real/monster/monster_chase_scream_02.ogg", -18.0, -2.0, 4.5, "equalizer=f=850:t=q:w=1.2:g=3.0")
    credits.append(("assets/audio/real/monster/monster_chase_scream_01.ogg", cc0_credit([320345, 555425], "chase scream")))
    credits.append(("assets/audio/real/monster/monster_chase_scream_02.ogg", cc0_credit([320345, 735799], "chase shriek")))

    # 11: Losing the player (frustrated hiss)
    lh1 = extract_best_burst(pitch_shift_pcm(cat, -6.5), 1.35, 0) * 0.72 + extract_best_burst(pitch_shift_pcm(insect, -3.5), 1.35, 0) * 0.45
    save_ogg(lh1, ROOT / "assets/audio/real/monster/monster_lose_hiss_01.ogg", -18.0, -2.0, 4.5, "highpass=f=220,lowpass=f=6000")
    credits.append(("assets/audio/real/monster/monster_lose_hiss_01.ogg", cc0_credit([725181, 800277], "pitched frustrated hiss")))

    # 12: Reveal / Catch — Chachu's uncle voice drops and fractures into inhuman growl
    uncle_src = ROOT / "assets/audio/voice_final/en/uncle_catch_whisper.ogg"
    if not uncle_src.exists():
        uncle_src = ROOT / "assets/audio/voice_final/en/catch.ogg"
    u_pcm = load_pcm(uncle_src)
    # First 0.65 s recognizable uncle breath/voice, crossfading into -7st pitch-broken formant + ring-mod & growl
    u_head = u_pcm[: min(len(u_pcm), int(0.95 * SR))].copy()
    u_low = pitch_shift_pcm(u_pcm[: min(len(u_pcm), int(1.4 * SR))], -7.5)
    t_ring = np.arange(len(u_low), dtype=np.float32) / float(SR)
    ring = (0.75 + 0.25 * np.sin(2.0 * np.pi * 43.0 * t_ring))
    u_broken = (u_low * ring).astype(np.float32)
    growl_tail = extract_best_burst(pitch_shift_pcm(dino, -5.5), 1.65, 0)
    total_len = int(2.15 * SR)
    out12 = np.zeros(total_len, dtype=np.float32)
    out12[: len(u_head)] += u_head * np.linspace(1.0, 0.0, len(u_head), dtype=np.float32)
    shift_start = int(0.32 * SR)
    b_len = min(len(u_broken), total_len - shift_start)
    fade_b = np.linspace(0.0, 1.0, min(int(0.25 * SR), b_len), dtype=np.float32)
    u_b_seg = u_broken[:b_len].copy()
    u_b_seg[: len(fade_b)] *= fade_b
    out12[shift_start : shift_start + b_len] += u_b_seg * 0.85
    g_start = int(0.42 * SR)
    g_len = min(len(growl_tail), total_len - g_start)
    out12[g_start : g_start + g_len] += growl_tail[:g_len] * 0.80
    out12[-int(0.20 * SR) :] *= np.linspace(1.0, 0.0, int(0.20 * SR), dtype=np.float32)
    save_ogg(out12, ROOT / "assets/audio/real/monster/monster_catch_shift_01.ogg", -18.0, -2.0, 4.5, "equalizer=f=180:t=q:w=1.0:g=2.5")
    credits.append((
        "assets/audio/real/monster/monster_catch_shift_01.ogg",
        "Processed Orus uncle voice (uncle_catch_whisper.ogg) pitch/formant-fractured + CC0 #320345 growl",
    ))

    append_licenses(credits)
    print(f"Part 5 scare & monster assets built: {len(credits)} files.")


if __name__ == "__main__":
    main()
