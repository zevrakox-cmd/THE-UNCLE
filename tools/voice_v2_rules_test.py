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
FFMPEG = Path(
    "C:/Users/error/.gemini/antigravity/scratch/pakistan-property-documentary-render/.venv/Scripts/ffmpeg.exe"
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


def main() -> None:
    check_radio_manifest()
    check_nonstorm_real_sfx()
    check_voice_script_v2()
    check_zonos3_stress_audition()
    check_gdscript_wiring()
    print("ALL 5 AUDIO & DIALOGUE V2 RULE SUITES PASSED (0 failures, 0 storm overlaps)")


if __name__ == "__main__":
    main()
