"""Download verified CC0 1.0 Freesound music tracks and build real .ogg loops/stingers
to replace ALL procedural sine-wave .tres tracks required by AudioManager.

Zero procedural synthesis, zero pitch/rate stretching, zero storm/weather overlap.
"""
from __future__ import annotations

import hashlib
import json
import os
import subprocess
import urllib.request
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
ASSETS_STAGE = ROOT.parent / "TheUncle_Assets/voice_v2_2026-11-15"
SRC_DIR = ASSETS_STAGE / "sources_music_cc0"
SRC_DIR.mkdir(parents=True, exist_ok=True)
OUT_DIR = ROOT / "assets/audio/real/music"
OUT_DIR.mkdir(parents=True, exist_ok=True)
MANIFEST = ROOT / "docs/MUSIC_REAL_MANIFEST.json"
GAME_CREDITS = ROOT / "assets/licenses/GAME_CREDITS.txt"
ASSET_LICENSES = ROOT / "docs/ASSET_LICENSES.md"

FREESOUND_KEY = (ROOT / ".freesound_key").read_text(encoding="utf8").strip()
import shutil
FFMPEG = Path(
    next(
        (
            p
            for p in [
                r"C:\Users\error\.gemini\antigravity\scratch\tts_gpu_env\Scripts\ffmpeg.exe",
                r"C:\Users\error\.gemini\antigravity\scratch\pakistan-property-documentary-render\.venv\Scripts\ffmpeg.exe",
                shutil.which("ffmpeg") or "",
            ]
            if p and Path(p).exists()
        ),
        "ffmpeg",
    )
)
SR = 44100

TRACKS = [
    {"id": "intro", "fs_id": 859607, "out": "intro_piano.ogg", "kind": "loop", "max_s": 42.0, "lufs": -21.0, "role": "Mournful upright piano theme for arrival & home memories"},
    {"id": "act1", "fs_id": 507741, "out": "act1_lonely.ogg", "kind": "loop", "max_s": 48.0, "lufs": -21.0, "role": "Act 1 dark lonely strings underscore"},
    {"id": "act2", "fs_id": 387223, "out": "act2_dread.ogg", "kind": "loop", "max_s": 48.0, "lufs": -20.5, "role": "Act 2 creeping orchestral suspense"},
    {"id": "act3", "fs_id": 387221, "out": "act3_chase.ogg", "kind": "loop", "max_s": 48.0, "lufs": -19.5, "role": "Act 3 urgent pursuit suspense"},
    {"id": "act4", "fs_id": 387222, "out": "act4_climax.ogg", "kind": "loop", "max_s": 48.0, "lufs": -19.5, "role": "Act 4 dark orchestral climax"},
    {"id": "ending_a", "fs_id": 547381, "out": "ending_a_sunrise.ogg", "kind": "loop", "max_s": 36.0, "lufs": -20.0, "role": "Ending A dawn acoustic strings & piano"},
    {"id": "ending_b", "fs_id": 844461, "out": "ending_b_sad.ogg", "kind": "loop", "max_s": 32.0, "lufs": -21.0, "role": "Ending B tragic dark emotional theme"},
    {"id": "ending_c", "fs_id": 813038, "out": "ending_c_revelation.ogg", "kind": "loop", "max_s": 34.0, "lufs": -20.5, "role": "Ending C brooding piano revelation theme"},
    {"id": "ending_d", "fs_id": 844459, "out": "ending_d_bittersweet.ogg", "kind": "loop", "max_s": 34.0, "lufs": -20.5, "role": "Ending D bittersweet piano & viola aftermath"},
    {"id": "calm_drone", "fs_id": 700511, "out": "calm_drone.ogg", "kind": "loop", "max_s": 30.0, "lufs": -22.0, "role": "Tension Layer <0.30 eerie flowing pad"},
    {"id": "tense_hum", "fs_id": 448216, "out": "tense_hum.ogg", "kind": "loop", "max_s": 36.0, "lufs": -20.5, "role": "Tension Layer 0.30..0.70 dark low strings"},
    {"id": "panic_strings", "fs_id": 642313, "out": "panic_strings.ogg", "kind": "loop", "max_s": 36.0, "lufs": -19.0, "role": "Tension Layer >0.70 intense heartbeat chase bed"},
    {"id": "stinger_music", "fs_id": 271945, "out": "stinger_music.ogg", "kind": "oneshot", "max_s": 3.5, "lufs": -16.0, "role": "Scare spike real orchestral stinger"},
    {"id": "pulse_pad", "fs_id": 700512, "out": "dyn_pulse_pad.ogg", "kind": "loop", "max_s": 30.0, "lufs": -21.0, "role": "Dynamic layer mid-tension anharmonic pad"},
    {"id": "breath_drone", "fs_id": 685680, "out": "dyn_breath_drone.ogg", "kind": "loop", "max_s": 16.0, "lufs": -22.0, "role": "Dynamic layer eerie F# minor choir hum"},
    {"id": "glass_choir", "fs_id": 437475, "out": "dyn_glass_choir.ogg", "kind": "loop", "max_s": 32.0, "lufs": -20.5, "role": "Dynamic layer high-tension unsettling choir"},
]


def sha256(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def run_ff(args: list[str]) -> subprocess.CompletedProcess:
    res = subprocess.run([str(FFMPEG), "-hide_banner", "-nostdin", *args], capture_output=True)
    if res.returncode:
        raise RuntimeError(res.stderr.decode(errors="replace")[-1000:])
    return res


def measure_loudness(p: Path) -> dict:
    res = run_ff(["-i", str(p), "-af", "loudnorm=I=-20:TP=-2.5:LRA=11:print_format=json", "-f", "null", "-"])
    txt = res.stderr.decode(errors="replace")
    return json.loads(txt[txt.rfind("{") : txt.rfind("}") + 1])


def fetch_freesound(fs_id: int) -> tuple[dict, Path]:
    meta_file = SRC_DIR / f"{fs_id}.json"
    ogg_file = SRC_DIR / f"{fs_id}.ogg"
    if not meta_file.exists():
        url = f"https://freesound.org/apiv2/sounds/{fs_id}/?fields=id,name,username,duration,url,license,previews&token={FREESOUND_KEY}"
        with urllib.request.urlopen(url, timeout=25) as r:
            meta = json.load(r)
        assert "creativecommons.org/publicdomain/zero/1.0" in meta["license"], f"Not CC0: {meta}"
        meta_file.write_text(json.dumps(meta, indent=2), encoding="utf8")
    else:
        meta = json.loads(meta_file.read_text(encoding="utf8"))
    if not ogg_file.exists() or ogg_file.stat().st_size < 1000:
        dl_url = meta["previews"]["preview-hq-ogg"]
        req = urllib.request.Request(dl_url, headers={"User-Agent": "TheUncleGameAudio/1.0"})
        with urllib.request.urlopen(req, timeout=30) as r:
            ogg_file.write_bytes(r.read())
    return meta, ogg_file


def make_loop(audio: np.ndarray, max_s: float) -> np.ndarray:
    xf = int(SR * 2.0)
    target = int(SR * max_s)
    if len(audio) < target + xf:
        xf = min(int(SR * 1.5), max(1, len(audio) // 5))
        target = len(audio) - xf
    else:
        off = min(int(SR * 0.5), len(audio) - (target + xf))
        audio = audio[off : off + target + xf]
    body = audio[:target].copy()
    tail = audio[target : target + xf]
    fade = np.linspace(0.0, 1.0, xf, dtype=np.float32)
    body[:xf] = body[:xf] * np.sqrt(fade) + tail * np.sqrt(1.0 - fade)
    return body


def make_oneshot(audio: np.ndarray, max_s: float) -> np.ndarray:
    frame = int(SR * 0.01)
    pad = (-len(audio)) % frame
    rms = np.sqrt(np.mean(np.pad(audio, (0, pad)).reshape(-1, frame) ** 2, axis=1))
    act = np.flatnonzero(rms > max(0.0005, float(np.max(rms)) * 0.015))
    if len(act):
        audio = audio[max(0, int(act[0] * frame) - int(SR * 0.01)) : min(len(audio), int((act[-1] + 1) * frame) + int(SR * 0.05))]
    if len(audio) > int(SR * max_s):
        audio = audio[: int(SR * max_s)]
    fi = min(int(SR * 0.008), len(audio) // 10)
    fo = min(int(SR * 0.05), len(audio) // 4)
    audio = audio.copy()
    audio[:fi] *= np.linspace(0.0, 1.0, fi, dtype=np.float32)
    audio[-fo:] *= np.linspace(1.0, 0.0, fo, dtype=np.float32)
    return audio


def main() -> None:
    rows = []
    for t in TRACKS:
        meta, src_ogg = fetch_freesound(t["fs_id"])
        tmp_wav = SRC_DIR / f"_tmp_{t['fs_id']}.wav"
        run_ff(["-v", "error", "-y", "-i", str(src_ogg), "-ar", str(SR), "-ac", "1", "-c:a", "pcm_f32le", str(tmp_wav)])
        data, _ = sf.read(tmp_wav, dtype="float32", always_2d=False)
        tmp_wav.unlink(missing_ok=True)
        audio = make_loop(data, t["max_s"]) if t["kind"] == "loop" else make_oneshot(data, t["max_s"])

        out_path = OUT_DIR / t["out"]
        raw_wav = out_path.with_suffix(".raw.wav")
        sf.write(raw_wav, audio, SR, subtype="PCM_24")
        stats = measure_loudness(raw_wav)
        gain_db = min(t["lufs"] - float(stats["input_i"]), -3.5 - float(stats["input_tp"]))
        run_ff(["-v", "error", "-y", "-i", str(raw_wav), "-af", f"highpass=f=28,volume={gain_db:.2f}dB", "-ar", str(SR), "-ac", "1", "-c:a", "libvorbis", "-q:a", "6", str(out_path)])
        out_stats = measure_loudness(out_path)
        if float(out_stats["input_tp"]) > -2.2:
            gain_db -= (float(out_stats["input_tp"]) - (-2.8))
            run_ff(["-v", "error", "-y", "-i", str(raw_wav), "-af", f"highpass=f=28,volume={gain_db:.2f}dB", "-ar", str(SR), "-ac", "1", "-c:a", "libvorbis", "-q:a", "6", str(out_path)])
            out_stats = measure_loudness(out_path)
        raw_wav.unlink(missing_ok=True)

        dec, _ = sf.read(out_path, dtype="float32", always_2d=False)
        clips = int(np.sum(np.abs(dec) >= 0.999))
        assert float(out_stats["input_tp"]) <= -2.0 and clips == 0

        row = {
            "id": t["id"],
            "rel_out": out_path.relative_to(ROOT).as_posix(),
            "kind": t["kind"],
            "role": t["role"],
            "freesound_id": t["fs_id"],
            "name": meta["name"],
            "username": meta["username"],
            "url": meta["url"],
            "license": meta["license"],
            "source_sha256": sha256(src_ogg),
            "out_sha256": sha256(out_path),
            "duration_s": round(len(dec) / SR, 2),
            "lufs": float(out_stats["input_i"]),
            "true_peak_dbtp": float(out_stats["input_tp"]),
            "clipping_samples": clips,
        }
        rows.append(row)
        print(f"PASS {t['id']:15s} <- FS#{t['fs_id']:6d} ({meta['username'][:14]:14s}) dur={row['duration_s']:5.1f}s lufs={row['lufs']:5.1f} tp={row['true_peak_dbtp']:5.1f}", flush=True)

    MANIFEST.write_text(json.dumps(rows, ensure_ascii=False, indent=2), encoding="utf8")

    # Credits update
    hdr = "# Real CC0 Music & Tension Layers (2026-11-15)"
    cur_txt = GAME_CREDITS.read_text(encoding="utf8")
    if hdr not in cur_txt:
        lines = ["", hdr] + [f"Freesound #{r['freesound_id']} \"{r['name']}\" by {r['username']} — CC0 1.0 ({r['url']})" for r in rows]
        GAME_CREDITS.write_text(cur_txt.rstrip() + "\n" + "\n".join(lines) + "\n", encoding="utf8")
    md_hdr = "## Real CC0 Music, Tension & Stinger Layers (2026-11-15)"
    cur_md = ASSET_LICENSES.read_text(encoding="utf8")
    if md_hdr not in cur_md:
        md_lines = ["", md_hdr, "", "| Track ID | Output | Freesound | Author | License | URL |", "|---|---|---|---|---|---|"]
        for r in rows:
            md_lines.append(f"| `{r['id']}` | `{r['rel_out']}` | `{r['freesound_id']}` {r['name']} | {r['username']} | CC0 1.0 | {r['url']} |")
        ASSET_LICENSES.write_text(cur_md.rstrip() + "\n" + "\n".join(md_lines) + "\n", encoding="utf8")


if __name__ == "__main__":
    main()
