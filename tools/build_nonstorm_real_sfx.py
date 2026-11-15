"""Build real internet CC0 non-storm SFX & horror drones into assets/audio/real/.

Zero overlap with storm/rain/thunder/lightning (reserved for Claude's parallel work).
All inputs come strictly from verified CC0 1.0 Freesound recordings staged externally in
TheUncle_Assets/voice_v2_2026-11-15/sources_real_sfx/catalog.json.
No procedural synthesis, no pitch shifting, no time stretching.
"""
from __future__ import annotations

import hashlib
import html
import json
import shutil
import subprocess
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
ASSETS_ROOT = ROOT.parent / "TheUncle_Assets/voice_v2_2026-11-15"
SOURCES_DIR = ASSETS_ROOT / "sources_real_sfx"
CATALOG_PATH = SOURCES_DIR / "catalog.json"
BACKUP_DIR = ASSETS_ROOT / "backups"
MANIFEST_PATH = ROOT / "docs/NONSTORM_REAL_SFX_MANIFEST.json"
REVIEW_HTML = ROOT / "evidence/voice_v2/nonstorm_real_sfx_compare.html"
GAME_CREDITS = ROOT / "assets/licenses/GAME_CREDITS.txt"
ASSET_LICENSES = ROOT / "docs/ASSET_LICENSES.md"

FFMPEG = Path(
    "C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe"
)
SR = 44100
FORBIDDEN_STEM_TOKENS = ("rain", "thunder", "lightning", "storm", "weather")

TARGETS = [
    # Smartphone UI (Foley & genuine vibration)
    {
        "rel_out": "assets/audio/real/ui/phone_notif_ping.ogg",
        "kind": "oneshot",
        "source_ids": [782969],
        "mode": "trim_clean",
        "trim_max_s": 0.65,
        "target_lufs": -18.0,
        "hp_hz": 120,
        "lp_hz": 16000,
        "role": "Smartphone message notification ping (replaces Kenney switch pitch=1.25)",
    },
    {
        "rel_out": "assets/audio/real/ui/phone_ping_alt.ogg",
        "kind": "oneshot",
        "source_ids": [536748],
        "mode": "trim_clean",
        "trim_max_s": 0.55,
        "target_lufs": -18.0,
        "hp_hz": 120,
        "lp_hz": 16000,
        "role": "Smartphone subtle incoming tone alternate",
    },
    {
        "rel_out": "assets/audio/real/ui/phone_vibrate.ogg",
        "kind": "oneshot",
        "source_ids": [688629, 384485],
        "mode": "blend_vibrate",
        "trim_max_s": 0.90,
        "target_lufs": -16.0,
        "hp_hz": 55,
        "lp_hz": 8500,
        "role": "Smartphone vibration motor + subtle wooden table resonance",
    },
    # HUD & Menu mechanical foley + dark drones
    {
        "rel_out": "assets/audio/real/ui/hud_mech_click.ogg",
        "kind": "oneshot",
        "source_ids": [615059],
        "mode": "trim_clean",
        "trim_max_s": 0.35,
        "target_lufs": -18.0,
        "hp_hz": 100,
        "lp_hz": 16000,
        "role": "HUD / item tactile button click (replaces tonal confirmation_001.wav)",
    },
    {
        "rel_out": "assets/audio/real/ui/hud_switch_flip.ogg",
        "kind": "oneshot",
        "source_ids": [278204],
        "mode": "trim_clean",
        "trim_max_s": 0.45,
        "target_lufs": -18.0,
        "hp_hz": 90,
        "lp_hz": 16000,
        "role": "HUD / heavy toggle mechanical switch flip (replaces tonal back_002.wav)",
    },
    {
        "rel_out": "assets/audio/real/music/menu_horror_drone.ogg",
        "kind": "loop",
        "source_ids": [33796],
        "mode": "seamless_loop",
        "loop_s": 28.0,
        "target_lufs": -21.0,
        "hp_hz": 28,
        "lp_hz": 14000,
        "role": "Psychological dread main menu drone (replaces procedural menu_theme.tres)",
    },
    {
        "rel_out": "assets/audio/real/music/tension_dark_drone.ogg",
        "kind": "loop",
        "source_ids": [155139],
        "mode": "seamless_loop",
        "loop_s": 22.0,
        "target_lufs": -20.0,
        "hp_hz": 28,
        "lp_hz": 14000,
        "role": "Stealth & chase low dark ambient tension drone",
    },
    # Visceral gore & horror action foley
    {
        "rel_out": "assets/audio/real/gore/knife_stab.ogg",
        "kind": "oneshot",
        "source_ids": [179222],
        "mode": "trim_clean",
        "trim_max_s": 1.65,
        "target_lufs": -16.0,
        "hp_hz": 40,
        "lp_hz": 17500,
        "role": "Visceral knife stab impact for capture / violence beats",
    },
    {
        "rel_out": "assets/audio/real/gore/flesh_gush.ogg",
        "kind": "oneshot",
        "source_ids": [563315],
        "mode": "trim_clean",
        "trim_max_s": 0.85,
        "target_lufs": -17.0,
        "hp_hz": 45,
        "lp_hz": 17500,
        "role": "Wet gore slash / blood gush layer",
    },
    {
        "rel_out": "assets/audio/real/gore/bone_rip.ogg",
        "kind": "oneshot",
        "source_ids": [385965],
        "mode": "trim_clean",
        "trim_max_s": 1.75,
        "target_lufs": -16.5,
        "hp_hz": 45,
        "lp_hz": 17500,
        "role": "Brutal bone crunch / body rip horror sting",
    },
    {
        "rel_out": "assets/audio/real/gore/meat_splosh.ogg",
        "kind": "oneshot",
        "source_ids": [528834],
        "mode": "trim_clean",
        "trim_max_s": 1.10,
        "target_lufs": -17.0,
        "hp_hz": 45,
        "lp_hz": 17500,
        "role": "Heavy gore thud / corpse impact",
    },
    {
        "rel_out": "assets/audio/real/gore/body_drag_dirt.ogg",
        "kind": "oneshot",
        "source_ids": [380699],
        "mode": "trim_clean",
        "trim_max_s": 3.20,
        "target_lufs": -18.0,
        "hp_hz": 45,
        "lp_hz": 16500,
        "role": "Heavy body dragged on dirt / courtyard floor",
    },
    {
        "rel_out": "assets/audio/real/gore/metal_drag.ogg",
        "kind": "oneshot",
        "source_ids": [453347],
        "mode": "trim_clean",
        "trim_max_s": 2.25,
        "target_lufs": -17.5,
        "hp_hz": 45,
        "lp_hz": 17500,
        "role": "Heavy blade / metal scrape drag across concrete",
    },
    # Non-storm rural Pakistani district night beds & cues
    {
        "rel_out": "assets/audio/real/ambience/district_dog_bark.ogg",
        "kind": "oneshot",
        "source_ids": [828526],
        "mode": "trim_clean",
        "trim_max_s": 1.10,
        "target_lufs": -18.5,
        "hp_hz": 90,
        "lp_hz": 15000,
        "role": "Distant stray dog bark across dark compound walls (non-storm)",
    },
    {
        "rel_out": "assets/audio/real/ambience/district_dogs_rural.ogg",
        "kind": "oneshot",
        "source_ids": [581478],
        "mode": "trim_clean",
        "trim_max_s": 2.60,
        "target_lufs": -19.0,
        "hp_hz": 90,
        "lp_hz": 15000,
        "role": "Multiple distant rural dogs barking in fields (non-storm)",
    },
    {
        "rel_out": "assets/audio/real/ambience/district_wind_tonal.ogg",
        "kind": "loop",
        "source_ids": [397091],
        "mode": "seamless_loop",
        "loop_s": 28.0,
        "target_lufs": -22.0,
        "hp_hz": 35,
        "lp_hz": 13500,
        "role": "Eerie tonal alley wind howl bed (non-storm dry/corridor bed)",
    },
]


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run_ff(args: list[str]) -> subprocess.CompletedProcess:
    res = subprocess.run([str(FFMPEG), "-hide_banner", "-nostdin", *args], capture_output=True)
    if res.returncode:
        raise RuntimeError(res.stderr.decode(errors="replace")[-1200:])
    return res


def load_mono_44k(src: Path) -> np.ndarray:
    tmp = SOURCES_DIR / f"_tmp_{src.stem}.wav"
    run_ff(["-v", "error", "-y", "-i", str(src), "-ar", str(SR), "-ac", "1", "-c:a", "pcm_f32le", str(tmp)])
    data, sr = sf.read(tmp, dtype="float32", always_2d=False)
    tmp.unlink(missing_ok=True)
    assert sr == SR
    return np.asarray(data, dtype=np.float32)


def trim_energy(audio: np.ndarray, max_s: float) -> np.ndarray:
    frame = int(SR * 0.01)
    pad_len = (-len(audio)) % frame
    rms = np.sqrt(np.mean(np.pad(audio, (0, pad_len)).reshape(-1, frame) ** 2, axis=1))
    peak = float(np.max(rms)) if len(rms) else 0.0
    active = np.flatnonzero(rms > max(0.0005, peak * 0.015))
    if len(active):
        start = max(0, int(active[0] * frame) - int(SR * 0.008))
        end = min(len(audio), int((active[-1] + 1) * frame) + int(SR * 0.04))
        audio = audio[start:end]
    max_samples = int(SR * max_s)
    if len(audio) > max_samples:
        audio = audio[:max_samples]
    fade_in = min(int(SR * 0.006), max(1, len(audio) // 10))
    fade_out = min(int(SR * 0.035), max(1, len(audio) // 4))
    audio = audio.copy()
    audio[:fade_in] *= np.linspace(0.0, 1.0, fade_in, dtype=np.float32)
    audio[-fade_out:] *= np.linspace(1.0, 0.0, fade_out, dtype=np.float32)
    return audio


def seamless_loop(audio: np.ndarray, loop_s: float) -> np.ndarray:
    xf = int(SR * 2.0)
    target_n = int(SR * loop_s)
    if len(audio) < target_n + xf:
        # Take longest possible loop with 1.5s crossfade cleanly
        xf = min(int(SR * 1.5), len(audio) // 4)
        target_n = len(audio) - xf
    else:
        # Skip initial 1.0s transient if enough audio exists
        offset = min(int(SR * 1.0), len(audio) - (target_n + xf))
        audio = audio[offset : offset + target_n + xf]
    body = audio[:target_n].copy()
    tail = audio[target_n : target_n + xf]
    fade_in = np.linspace(0.0, 1.0, xf, dtype=np.float32)
    fade_out = 1.0 - fade_in
    # Equal-power crossfade overlap at loop seam (start of loop blends smoothly from end tail)
    body[:xf] = body[:xf] * np.sqrt(fade_in) + tail * np.sqrt(fade_out)
    return body


def measure_loudness(path: Path) -> dict:
    res = run_ff(["-i", str(path), "-af", "loudnorm=I=-18:TP=-2.5:LRA=11:print_format=json", "-f", "null", "-"])
    txt = res.stderr.decode(errors="replace")
    return json.loads(txt[txt.rfind("{") : txt.rfind("}") + 1])


def normalize_and_encode(audio: np.ndarray, out_path: Path, target_lufs: float, hp_hz: int, lp_hz: int, is_loop: bool) -> dict:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    raw_wav = out_path.with_suffix(".raw.wav")
    sf.write(raw_wav, audio, SR, subtype="PCM_24")
    # Pad short one-shots during BS.1770 analysis so gated loudness window (<400ms) is accurate
    if not is_loop and len(audio) < SR:
        pad_wav = out_path.with_suffix(".pad.wav")
        pad_audio = np.pad(audio, (0, SR - len(audio)))
        sf.write(pad_wav, pad_audio, SR, subtype="PCM_24")
        stats = measure_loudness(pad_wav)
        pad_wav.unlink(missing_ok=True)
    else:
        stats = measure_loudness(raw_wav)

    desired_gain_db = target_lufs - float(stats["input_i"])
    # Never let true peak exceed -3.6 dBTP before Vorbis so transients stay <= -2.4 dBTP
    max_safe_gain_db = -3.6 - float(stats["input_tp"])
    gain_db = min(desired_gain_db, max_safe_gain_db)

    filt = f"highpass=f={hp_hz},lowpass=f={lp_hz},volume={gain_db:.2f}dB"
    run_ff([
        "-v", "error", "-y", "-i", str(raw_wav),
        "-af", filt, "-ar", str(SR), "-ac", "1",
        "-c:a", "libvorbis", "-q:a", "6", str(out_path),
    ])

    decoded, _ = sf.read(out_path, dtype="float32", always_2d=False)
    out_check_wav = out_path.with_suffix(".chk.wav")
    chk_buf = np.pad(decoded, (0, SR - len(decoded))) if (not is_loop and len(decoded) < SR) else decoded
    sf.write(out_check_wav, chk_buf, SR, subtype="PCM_24")
    out_stats = measure_loudness(out_check_wav)
    if float(out_stats["input_tp"]) > -2.3:
        backoff = float(out_stats["input_tp"]) - (-2.8)
        gain_db -= backoff
        filt = f"highpass=f={hp_hz},lowpass=f={lp_hz},volume={gain_db:.2f}dB"
        run_ff([
            "-v", "error", "-y", "-i", str(raw_wav),
            "-af", filt, "-ar", str(SR), "-ac", "1",
            "-c:a", "libvorbis", "-q:a", "6", str(out_path),
        ])
        decoded, _ = sf.read(out_path, dtype="float32", always_2d=False)
        chk_buf = np.pad(decoded, (0, SR - len(decoded))) if (not is_loop and len(decoded) < SR) else decoded
        sf.write(out_check_wav, chk_buf, SR, subtype="PCM_24")
        out_stats = measure_loudness(out_check_wav)
    out_check_wav.unlink(missing_ok=True)
    raw_wav.unlink(missing_ok=True)

    # Spectral flatness via numpy FFT
    spec = np.abs(np.fft.rfft(decoded[: min(len(decoded), SR * 2)])) + 1e-12
    gmean = float(np.exp(np.mean(np.log(spec))))
    amean = float(np.mean(spec))
    flatness = gmean / max(1e-12, amean)

    return {
        "duration_s": round(len(decoded) / SR, 3),
        "lufs": float(out_stats["input_i"]),
        "true_peak_dbtp": float(out_stats["input_tp"]),
        "clipping_samples": int(np.sum(np.abs(decoded) >= 0.999)),
        "spectral_flatness": round(flatness, 3),
        "applied_gain_db": round(gain_db, 2),
    }


def append_credits(manifest_rows: list[dict], by_id: dict[int, dict]) -> None:
    used_ids: list[int] = []
    for row in manifest_rows:
        for sid in row["source_ids"]:
            if sid not in used_ids:
                used_ids.append(sid)

    credit_block_header = "# Real CC0 Non-Storm Foley, Gore, UI & Dark Horror Drones (2026-11-15)"
    existing_txt = GAME_CREDITS.read_text(encoding="utf8") if GAME_CREDITS.exists() else ""
    if credit_block_header not in existing_txt:
        lines = ["", credit_block_header]
        for sid in used_ids:
            c = by_id[sid]
            lines.append(
                f"Freesound #{sid} \"{c['name']}\" by {c['username']} — CC0 1.0 ({c['url']})"
            )
        GAME_CREDITS.write_text(existing_txt.rstrip() + "\n" + "\n".join(lines) + "\n", encoding="utf8")

    md_header = "## Non-Storm Real CC0 Foley, UI, Gore & Dark Drones (2026-11-15)"
    existing_md = ASSET_LICENSES.read_text(encoding="utf8") if ASSET_LICENSES.exists() else ""
    if md_header not in existing_md:
        md_lines = [
            "",
            md_header,
            "",
            "| Output Asset | Freesound Source(s) | Author(s) | License | URL(s) |",
            "|---|---|---|---|---|",
        ]
        for row in manifest_rows:
            srcs = [by_id[s] for s in row["source_ids"]]
            names = ", ".join(f"`{s['id']}` {s['name']}" for s in srcs)
            authors = ", ".join(s["username"] for s in srcs)
            urls = ", ".join(s["url"] for s in srcs)
            md_lines.append(f"| `{row['rel_out']}` | {names} | {authors} | CC0 1.0 | {urls} |")
        ASSET_LICENSES.write_text(existing_md.rstrip() + "\n" + "\n".join(md_lines) + "\n", encoding="utf8")


def main() -> None:
    catalog = json.loads(CATALOG_PATH.read_text(encoding="utf8"))
    by_id = {int(c["id"]): c for c in catalog}

    manifest_rows = []
    for t in TARGETS:
        rel_out = t["rel_out"]
        stem_lower = Path(rel_out).stem.lower()
        assert not any(tok in stem_lower for tok in FORBIDDEN_STEM_TOKENS), f"Storm overlap forbidden: {rel_out}"
        out_path = ROOT / rel_out

        # Back up any pre-existing repo asset cleanly outside repo before replacing
        if out_path.exists() and not (BACKUP_DIR / rel_out).exists():
            bk = BACKUP_DIR / rel_out
            bk.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(out_path, bk)

        srcs = [by_id[sid] for sid in t["source_ids"]]
        for s in srcs:
            assert "creativecommons.org/publicdomain/zero/1.0" in s["license"]
            src_path = Path(s["source_file"])
            assert src_path.exists() and sha256(src_path) == s["sha256"], f"SHA mismatch {src_path}"

        if t["mode"] == "blend_vibrate":
            a_motor = trim_energy(load_mono_44k(Path(srcs[0]["source_file"])), t["trim_max_s"])
            b_wood = trim_energy(load_mono_44k(Path(srcs[1]["source_file"])), t["trim_max_s"])
            n = min(len(a_motor), len(b_wood))
            audio = a_motor[:n] * 0.72 + b_wood[:n] * 0.42
        elif t["mode"] == "seamless_loop":
            raw = load_mono_44k(Path(srcs[0]["source_file"]))
            audio = seamless_loop(raw, float(t["loop_s"]))
        else:
            raw = load_mono_44k(Path(srcs[0]["source_file"]))
            audio = trim_energy(raw, float(t["trim_max_s"]))

        stats = normalize_and_encode(
            audio,
            out_path,
            target_lufs=float(t["target_lufs"]),
            hp_hz=int(t["hp_hz"]),
            lp_hz=int(t["lp_hz"]),
            is_loop=(t["kind"] == "loop"),
        )
        assert stats["true_peak_dbtp"] <= -2.0, f"True peak too hot: {rel_out} -> {stats}"
        assert stats["clipping_samples"] == 0, f"Clipping in {rel_out}"

        row = {
            "rel_out": rel_out,
            "kind": t["kind"],
            "role": t["role"],
            "source_ids": t["source_ids"],
            "sources": [
                {
                    "id": s["id"],
                    "name": s["name"],
                    "username": s["username"],
                    "url": s["url"],
                    "license": s["license"],
                    "source_sha256": s["sha256"],
                }
                for s in srcs
            ],
            "out_sha256": sha256(out_path),
            **stats,
        }
        manifest_rows.append(row)
        print(
            f"PASS {rel_out:50s} dur={row['duration_s']:5.2f}s lufs={row['lufs']:6.1f} "
            f"tp={row['true_peak_dbtp']:5.1f} flat={row['spectral_flatness']:.3f}"
        )

    MANIFEST_PATH.write_text(json.dumps(manifest_rows, ensure_ascii=False, indent=2), encoding="utf8")
    append_credits(manifest_rows, by_id)

    cards = []
    for r in manifest_rows:
        src_desc = " + ".join(f"Freesound #{s['id']} ({s['username']})" for s in r["sources"])
        cards.append(
            f"<div class='card'><div><b>{html.escape(r['rel_out'])}</b> · {html.escape(r['kind'])}</div>"
            f"<div class='sub'>{html.escape(r['role'])} | {html.escape(src_desc)}</div>"
            f"<audio controls src='../../{html.escape(r['rel_out'])}'></audio>"
            f"<div class='stats'>{r['duration_s']:.2f}s | {r['lufs']:.1f} LUFS | {r['true_peak_dbtp']:.1f} dBTP | clip={r['clipping_samples']}</div></div>"
        )
    REVIEW_HTML.parent.mkdir(parents=True, exist_ok=True)
    REVIEW_HTML.write_text(
        "<!doctype html><meta charset='utf-8'><title>Non-Storm Real CC0 SFX Audition</title>"
        "<style>body{background:#111;color:#e7e2d8;font:15px/1.5 system-ui;max-width:920px;margin:28px auto;padding:16px}"
        ".card{background:#1a1917;border:1px solid #332f29;border-radius:8px;padding:12px 14px;margin:10px 0}"
        ".sub{font-size:13px;color:#bfb6a8;margin:4px 0}.stats{font-size:12px;color:#8e8679;margin-top:4px}audio{width:100%}</style>"
        "<h1>THE UNCLE — Real CC0 Non-Storm UI, Phone, Gore, Drone & District SFX</h1>"
        "<p>100% Freesound CC0 1.0 recordings, pitch/speed 1.0, zero code synthesis, zero storm overlap with Claude.</p>"
        + "".join(cards),
        encoding="utf8",
    )
    print(f"Manifest: {MANIFEST_PATH}\nReview HTML: {REVIEW_HTML}")


if __name__ == "__main__":
    main()
