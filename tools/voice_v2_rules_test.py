"""Automated verification suite for THE UNCLE Audio & Dialogue V2 rules.

Asserts:
1. Zero storm/rain/thunder/lightning repo overlap (keeps Claude's storm domain clean).
2. Manifested radio & non-storm real SFX files exist, use verified CC0 1.0 Freesound
   sources, match recorded SHA-256 digests, stay 44100 Hz / mono, 0 clipped samples,
   true peak <= -2.0 dBTP, and non-tonal radio static tail.
3. Consolidated data/voice_v2_script.json enforces Bilal=17 lore, cuts ghost clichés,
   tags silent HUD puzzle prompts, and covers stress tiers 0..3.
4. ZONOS3-Mini 10-clip stress audition summary passes 10/10 QA gates (WER=0, TP<=-2.0).
5. Key GDScripts contain zero random dialogue pitch-jitter or tonal switch/confirm fallbacks.
"""
from __future__ import annotations

import hashlib
import json
import subprocess
from pathlib import Path

import numpy as np
import soundfile as sf

ROOT = Path(__file__).resolve().parents[1]
ASSETS_STAGE = ROOT.parent / "TheUncle_Assets/voice_v2_2026-11-15"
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
FORBIDDEN_STORM_TOKENS = ("rain", "thunder", "lightning", "storm", "weather")


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def check_radio_manifest() -> None:
    manifest_path = ROOT / "docs/RADIO_SFX_MANIFEST.json"
    assert manifest_path.exists(), f"Missing {manifest_path}"
    data = json.loads(manifest_path.read_text(encoding="utf8"))
    out = ROOT / data["path"]
    assert out.exists(), f"Missing radio SFX {out}"
    assert sha256(out) == data["new_sha256"], "Radio SFX SHA-256 mismatch"
    assert float(data["true_peak_dbtp"]) <= -2.0, f"Radio TP too hot: {data}"
    assert float(data["static_tail_flatness"]) >= 0.45, f"Radio static too tonal: {data}"
    assert data["failures"] == [], f"Radio SFX had failures: {data['failures']}"
    for s in data["sources"]:
        assert "creativecommons.org/publicdomain/zero/1.0" in s["license"]


def check_nonstorm_real_sfx() -> None:
    manifest_path = ROOT / "docs/NONSTORM_REAL_SFX_MANIFEST.json"
    assert manifest_path.exists(), f"Missing {manifest_path}"
    rows = json.loads(manifest_path.read_text(encoding="utf8"))
    assert len(rows) == 16, f"Expected 16 non-storm real SFX assets, found {len(rows)}"
    for row in rows:
        rel = row["rel_out"]
        stem_lower = Path(rel).stem.lower()
        assert not any(tok in stem_lower for tok in FORBIDDEN_STORM_TOKENS), f"Claude storm overlap in {rel}"
        out = ROOT / rel
        assert out.exists(), f"Missing {out}"
        assert sha256(out) == row["out_sha256"], f"SHA-256 mismatch on {rel}"
        assert float(row["true_peak_dbtp"]) <= -2.0, f"TP > -2.0 dBTP on {rel}: {row}"
        assert int(row["clipping_samples"]) == 0, f"Clipping on {rel}"
        audio, sr = sf.read(out, dtype="float32", always_2d=False)
        assert sr == 44100 and audio.ndim == 1, f"Bad rate/channels on {rel}: sr={sr}"
        for src in row["sources"]:
            assert "creativecommons.org/publicdomain/zero/1.0" in src["license"]


def check_voice_script_v2() -> None:
    script_path = ROOT / "data/voice_v2_script.json"
    assert script_path.exists(), f"Missing {script_path}"
    doc = json.loads(script_path.read_text(encoding="utf8"))
    rows = doc["entries"]
    by_stem = {r["stem"]: r for r in rows if "stem" in r}
    assert "aarav_box_1_v3" in by_stem, "Missing aarav_box_1_v3"
    box1 = by_stem["aarav_box_1_v3"]
    assert "seventeen" in box1["en"].lower(), f"Lore regression in aarav_box_1_v3: {box1['en']}"
    assert "fourteen" not in box1["en"].lower(), f"Old lore 'fourteen' in aarav_box_1_v3: {box1['en']}"
    actions = {}
    tiers = set()
    for r in rows:
        actions[r.get("action", "")] = actions.get(r.get("action", ""), 0) + 1
        t = r.get("stress_tier")
        if isinstance(t, int):
            tiers.add(t)
    assert actions.get("CUT_GHOST_CLICHE", 0) >= 40, f"Ghost cliché cuts too low: {actions}"
    assert actions.get("HUD_SILENT_ONLY", 0) >= 5, f"Silent HUD tags missing: {actions}"
    assert {0, 1, 2, 3}.issubset(tiers), f"Missing stress tiers: {tiers}"
    missing_hi = [r["stem"] for r in rows if r.get("action") in ("KEEP", "FIX_LORE") and not (r.get("hi_spoken") or "").strip()]
    assert not missing_hi, f"Missing hi_spoken on active entries: {missing_hi}"


def check_real_music_manifest() -> None:
    manifest_path = ROOT / "docs/MUSIC_REAL_MANIFEST.json"
    assert manifest_path.exists(), f"Missing {manifest_path}"
    rows = json.loads(manifest_path.read_text(encoding="utf8"))
    assert len(rows) == 16, f"Expected 16 CC0 real music tracks, got {len(rows)}"
    for row in rows:
        rel = row["rel_out"]
        stem_lower = Path(rel).stem.lower()
        assert not any(tok in stem_lower for tok in FORBIDDEN_STORM_TOKENS), f"Claude storm overlap in {rel}"
        out = ROOT / rel
        assert out.exists(), f"Missing music track {out}"
        assert sha256(out) == row["out_sha256"], f"SHA-256 mismatch on {rel}"
        assert float(row["true_peak_dbtp"]) <= -2.0, f"Hot TP on music {rel}: {row}"
        assert int(row["clipping_samples"]) == 0, f"Clipping on music {rel}"
        audio, sr = sf.read(out, dtype="float32", always_2d=False)
        assert sr == 44100 and audio.ndim == 1, f"Bad music rate/channels on {rel}: sr={sr}"
        assert "creativecommons.org/publicdomain/zero/1.0" in row["license"], f"Non-CC0 music {rel}"


def check_voice_v2_production_report() -> None:
    report_path = ROOT / "docs/VOICE_V2_PRODUCTION_REPORT.json"
    assert report_path.exists(), f"Missing {report_path}"
    rep = json.loads(report_path.read_text(encoding="utf8"))
    assert int(rep["total_clips"]) == 158, f"Expected 158 clips, got {rep['total_clips']}"
    assert int(rep["passed"]) == 158, f"Not all clips passed: {rep.get('warned')}"
    assert rep.get("warned") == [], f"Unexpected warned clips: {rep.get('warned')}"
    per_char_lang: dict[tuple[str, str], set[str]] = {}
    for c in rep["clips"]:
        ogg = ROOT / c["rel_out"]
        assert ogg.exists(), f"Missing rendered voice {ogg}"
        assert sha256(ogg) == c["sha256"], f"SHA mismatch on {c['rel_out']}"
        assert float(c["true_peak_dbtp"]) <= -1.0, f"Hot TP on {c['rel_out']}"
        assert int(c["clipping_samples"]) == 0, f"Clipping on {c['rel_out']}"
        audio, sr = sf.read(ogg, dtype="float32", always_2d=False)
        assert sr == 44100 and audio.ndim == 1, f"Bad voice format on {c['rel_out']}: sr={sr}"
        per_char_lang.setdefault((c["speaker"], c["lang"]), set()).add(c["voice"])
    drifted = {k: sorted(v) for k, v in per_char_lang.items() if len(v) != 1}
    assert not drifted, f"Voice identity drift detected: {drifted}"


def check_hydrogen_noor_station() -> None:
    rep_path = ROOT / "docs/HYDROGEN_NOOR_STATION_REPORT.json"
    assert rep_path.exists(), f"Missing {rep_path}"
    rep = json.loads(rep_path.read_text(encoding="utf8"))
    assert int(rep["total_clips"]) == 58 and int(rep["passed"]) == 58, f"Noor+Station failures: {rep.get('warned')}"
    for c in rep["clips"]:
        ogg = ROOT / c["rel_out"]
        assert ogg.exists() and sha256(ogg) == c["sha256"]
        if c["lang"] == "en" and (ROOT / "assets/audio/voice_final/en_dg").is_dir():
            assert (ROOT / f"assets/audio/voice_final/en_dg/{c['stem']}.ogg").exists()
        assert float(c["true_peak_dbtp"]) <= -1.0 and int(c["clipping_samples"]) == 0
        assert float(c["lead_silence_s"]) <= 0.15 and float(c["trail_silence_s"]) <= 0.15


def check_hydrogen_nov16_batch() -> None:
    import csv
    csv_path = ROOT / "docs/HYDROGEN_LINES_2026-11-16.csv"
    rep_path = ROOT / "docs/HYDROGEN_NOV16_REPORT.json"
    i18n_path = ROOT / "data/i18n_ur.json"
    assert csv_path.exists() and rep_path.exists() and i18n_path.exists()
    rows = list(csv.DictReader(csv_path.open("r", encoding="utf8", newline="")))
    assert len(rows) == 50, f"Expected 50 rows in Nov16 CSV, got {len(rows)}"
    untranslated = [r["stem"] for r in rows if r["ur"].startswith("(translate")]
    assert not untranslated, f"Untranslated Nov16 rows: {untranslated}"
    i18n_strings = json.loads(i18n_path.read_text(encoding="utf8")).get("strings", {})
    missing_sub = [r["stem"] for r in rows if r["where"] in ("escape chain (new)", "escape_house.gd") and r["en"] not in i18n_strings]
    assert not missing_sub, f"Missing i18n_ur strings keys: {missing_sub}"

    rep = json.loads(rep_path.read_text(encoding="utf8"))
    assert int(rep["total_clips"]) == 100 and int(rep["passed"]) == 100, f"Nov16 report failures: {rep.get('warned')}"
    for c in rep["clips"]:
        ogg = ROOT / c["rel_out"]
        assert ogg.exists(), f"Missing Nov16 voice {ogg}"
        assert sha256(ogg) == c["sha256"], f"SHA mismatch on {c['rel_out']}"
        if c["lang"] == "en" and (ROOT / "assets/audio/voice_final/en_dg").is_dir():
            assert (ROOT / f"assets/audio/voice_final/en_dg/{c['stem']}.ogg").exists(), f"Missing en_dg mirror for {c['stem']}"
        assert float(c["true_peak_dbtp"]) <= -1.0, f"Hot TP on {c['rel_out']}: {c['true_peak_dbtp']}"
        assert int(c["clipping_samples"]) == 0, f"Clipping on {c['rel_out']}"
        assert float(c["lead_silence_s"]) <= 0.15 and float(c["trail_silence_s"]) <= 0.15, f"Long silence on {c['rel_out']}"
        if c["stem"] == "nadeem_diary_read":
            assert 44.0 <= float(c["duration_s"]) <= 62.0 and c["voice"] == "Charon", f"Bad diary clip: {c}"


def check_footsteps_and_sfx() -> None:
    rep_path = ROOT / "docs/FOOTSTEPS_AND_SFX_REPORT.json"
    assert rep_path.exists(), f"Missing {rep_path}"
    rep = json.loads(rep_path.read_text(encoding="utf8"))
    assert int(rep["footsteps_total"]) == 48 and int(rep["sfx_total"]) == 6
    surfaces = {"wood", "tile", "carpet", "concrete", "grass", "wet"}
    found_steps = set()
    for f in rep["footsteps"]:
        ogg = ROOT / f["rel_out"]
        assert ogg.exists() and sha256(ogg) == f["sha256"], f"Footstep mismatch {f['rel_out']}"
        assert float(f["duration_s"]) <= 0.35, f"Footstep too long ({f['duration_s']}s): {f['rel_out']}"
        assert int(f["clipping_samples"]) == 0 and float(f["true_peak_dbtp"]) <= -1.0
        audio, sr = sf.read(ogg, dtype="float32", always_2d=False)
        assert sr == 44100 and audio.ndim == 1
        found_steps.add((f["surface"], ogg.name))
    for surf in surfaces:
        for i in range(1, 6):
            assert (surf, f"step_0{i}.ogg") in found_steps
        for i in range(1, 4):
            assert (surf, f"crouch_0{i}.ogg") in found_steps
    for s in rep["sfx"]:
        ogg = ROOT / s["rel_out"]
        assert ogg.exists() and sha256(ogg) == s["sha256"], f"SFX mismatch {s['rel_out']}"
        assert int(s["clipping_samples"]) == 0 and float(s["true_peak_dbtp"]) <= -1.0
        audio, sr = sf.read(ogg, dtype="float32", always_2d=False)
        assert sr == 44100 and audio.ndim == 1


def check_zonos3_stress_audition() -> None:
    summary_path = ASSETS_STAGE / "auditions/zonos3_stress_2026-11-15/summary.json"
    html_path = ROOT / "evidence/voice_v2/zonos3_stress_compare.html"
    assert summary_path.exists(), f"Missing {summary_path}"
    assert html_path.exists(), f"Missing {html_path}"
    rows = json.loads(summary_path.read_text(encoding="utf8"))
    assert len(rows) == 10, f"Expected 10 ZONOS3 audition rows, got {len(rows)}"
    for r in rows:
        ogg = ROOT / r["ogg_file"]
        assert ogg.exists(), f"Missing audition file {ogg}"
        assert r["failures"] == [], f"Failed QA on {r['id']}: {r['failures']}"
        assert float(r["wer"]) == 0.0, f"Non-zero WER on {r['id']}: {r['wer']}"
        assert float(r["true_peak_dbtp"]) <= -2.0, f"Hot true peak on {r['id']}: {r['true_peak_dbtp']}"


def check_gdscript_wiring() -> None:
    phone = (ROOT / "scripts/ui/phone_ui.gd").read_text(encoding="utf8")
    assert 'const PING := "res://assets/audio/real/ui/phone_notif_ping.ogg"' in phone
    assert "_play(load(PING), -17.0, 1.25)" not in phone

    item_sfx = (ROOT / "scripts/systems/item_sfx.gd").read_text(encoding="utf8")
    assert "confirmation_001.wav" not in item_sfx
    assert "back_002.wav" not in item_sfx
    assert "hud_mech_click.ogg" in item_sfx and "hud_switch_flip.ogg" in item_sfx

    chacha_voice = (ROOT / "scripts/ai/chacha_voice.gd").read_text(encoding="utf8")
    assert "_voice.pitch_scale = 1.0" in chacha_voice
    assert "randf_range(0.96, 1.02)" not in chacha_voice

    am = (ROOT / "scripts/systems/audio_manager.gd").read_text(encoding="utf8")
    assert 'const MUSIC_MENU := "res://assets/audio/real/music/menu_horror_drone.ogg"' in am
    assert "const VOICE_PITCH_JITTER_RANGE := 0.0" in am
    for const_name in (
        "MUSIC_INTRO", "MUSIC_ACT1", "MUSIC_ACT2", "MUSIC_ACT3", "MUSIC_ACT4",
        "MUSIC_ENDING_A", "MUSIC_ENDING_B", "MUSIC_ENDING_C", "MUSIC_ENDING_D",
        "MUSIC_CALM_DRONE_PATH", "MUSIC_TENSE_HUM_PATH", "MUSIC_PANIC_STRINGS_PATH", "MUSIC_STINGER_SPIKE_PATH",
        "DYN_MUSIC_PULSE_PAD_PATH", "DYN_MUSIC_BREATH_DRONE_PATH", "DYN_MUSIC_GLASS_CHOIR_PATH",
    ):
        line = next((l for l in am.splitlines() if f"const {const_name} :=" in l), "")
        assert line and ".tres" not in line and ".ogg" in line, f"{const_name} still procedural .tres: {line}"


def main() -> None:
    check_radio_manifest()
    check_nonstorm_real_sfx()
    check_real_music_manifest()
    check_voice_script_v2()
    check_voice_v2_production_report()
    check_hydrogen_nov16_batch()
    check_hydrogen_noor_station()
    check_footsteps_and_sfx()
    check_zonos3_stress_audition()
    check_gdscript_wiring()
    print("ALL 10 AUDIO & DIALOGUE V2 RULE SUITES PASSED (0 failures, 0 storm overlaps)")


if __name__ == "__main__":
    main()
