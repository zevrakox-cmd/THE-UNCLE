"""Write the exhaustive recording/licence/usage handoff from the actual build manifest."""
from __future__ import annotations
import hashlib
import json
import math
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TITLE = "## Recorded SFX replacement — 14 November 2026"

DIRECT = {
    "light_click": "runtime flashlight, remote/TV/microwave buttons, light switch, radio and UI click",
    "finger_tap": "runtime tutorial hint and menu hover; Guest finger-tapping IDs",
    "type_click": "runtime menu back and ending typewriter",
    "phone_vibrate": "protected PhoneUI._buzz: AudioManager's insertion bridge skips synthesis and substitutes the recording",
    "lock_turn": "StoryQuestDirector latch and deadbolt actions",
    "oven_ping": "StoryQuestDirector oven/microwave completion cue",
    "plate_clink": "StoryQuestDirector dinner cutlery and DiningTable._play_clink",
    "chair_scrape": "StoryQuestDirector._play_chair_slide_sfx",
    "door_slam": "GuestNavigation door break and StoryQuestDirector door shut",
    "door_knock": "StoryQuestDirector police/firm knocks; existing three-knock timing retained",
    "thunder": "StoryQuestDirector lightning and weather thunder",
    "wood_impact": "StoryQuestDirector downstairs crash",
    "tv_static_burst": "StoryQuestDirector TV power and LandlineCinematic crackle",
    "breath_guest": "cutscene flashlight-off and ScareScheduler breath-behind SFX",
    "breath_player": "PlayerController recovery breath and cutscene hiding breath",
    "room_tone_loop": "AudioManager proximity-dread ambience builder",
    "rain_outside_loop": "AmbienceBeds primary outside rain; -6 dB source compensation preserves the existing quiet bed balance",
    "water_loop": "Sink._play_water_loop; localized player stops and frees at end of wash",
    "gas_burner_loop": "Stove._play_cooking; localized player stops and frees when switched off",
    "shotgun": "GunSystem._make_shot(true), preserving shots/ammunition/animation",
    "dry_fire": "GunSystem._make_shot(false)",
    "metal_impact": "JumpscareVariants fallback and JumpScareFX fallback; recorded main layers retained",
    "clock_tick": "Cutscenes._play_clock_tick",
}


def main():
    items = json.loads((ROOT / "docs/real_sfx_manifest_2026-11-14.json").read_text(encoding="utf8"))
    audit = json.loads((ROOT / "docs/sound_audit_baseline_2026-11-14.json").read_text(encoding="utf8"))
    baseline = {row["path"]: row for row in audit["legacy_sfx"]}
    aliases = {alias: item for item in items for alias in item["aliases"]}
    unmapped = [row["path"] for row in audit["legacy_sfx"] if not row["dynamic"] and row["path"] not in aliases]
    assert not unmapped, unmapped
    for item in items:
        assert item["metadata"]["licence"] == "CC0 1.0"
        assert hashlib.sha256((ROOT / item["path"]).read_bytes()).hexdigest() == item["sha256"]
    rows = []
    for item in items:
        old = ["`" + path.removeprefix("res://") + "`" for path in item["aliases"]]
        if item["key"] in DIRECT:
            old.append(DIRECT[item["key"]])
        usage = set()
        for alias in item["aliases"]:
            for location in baseline.get(alias, {}).get("uses", []):
                usage.add(location.rsplit(":", 1)[0])
        if item["category"] == "footsteps":
            usage.update(["scripts/audio/actor_footsteps.gd", "scripts/player/player_controller.gd", "scripts/systems/audio_manager.gd"])
        if item["key"].startswith("door_creak_"):
            usage.update(["scripts/interactables/house_door.gd", "scripts/systems/horror_ambience.gd"])
        if item["key"] in ("wind_soft_loop", "wind_gust_loop"):
            usage.update(["scripts/audio/ambience_beds.gd", "scripts/ambient/captive_ambience.gd"])
        if item["key"] in DIRECT:
            usage.add(DIRECT[item["key"]])
        meta = item["metadata"]
        rows.append({"old": "; ".join(old) or "Recorded cue available in catalog", "new": item["path"],
                     "source": f"[{meta['author']}]({meta['url']}) — CC0 1.0", "usage": "; ".join(sorted(usage)) or "Compatibility catalog / material registry"})
    section = f"\n\n{TITLE}\n\n"
    section += "Each row is one shipped processed recording. All are CC0 1.0, verified against source metadata or the already retained Kenney/Freesound licence evidence. Public HQ Vorbis previews were used for new Freesound sources; original sources and API metadata are cached outside the export tree. No API credential is recorded here.\n\n"
    section += "**Correction to older source descriptions:** the current Liminal Games pack page explicitly says its sounds are AI-generated. Its old wind/door files are retained, but active legacy loads are redirected to field/foley recordings. None of this section's outputs use Liminal material. The OpenGameArt rain source also describes plugin-generated thunder; the new outdoor-rain replacement uses a direct field recording.\n\n"
    section += "Processing: 44.1 kHz mono, Vorbis q5, silence/tail edits, short anti-click fades on one-shots, crossfaded loop boundaries (native timing retained for the already loopable clock), about -3 dBFS one-shot peaks / about -20 LUFS loops. Exact measured values, processing offsets, author descriptions and SHA-256 hashes: `docs/real_sfx_manifest_2026-11-14.json`.\n\n"
    section += "| New file | Author | Source recording / pack | Licence | Treatment |\n|---|---|---|---|---|\n"
    notices = ["THE UNCLE — recorded SFX source notices", "All following processed recordings: CC0 1.0 Universal.", "https://creativecommons.org/publicdomain/zero/1.0/", "Recordings edited to mono 44.1 kHz Vorbis q5. Sources credited voluntarily.", ""]
    for item in items:
        meta = item["metadata"]
        treatment = "loop / seamless edit" if item["loop"] else "one-shot / trimmed"
        section += f"| `{item['path']}` | {meta['author']} | [{meta['title'].replace('|', '/')} ]({meta['url']}) | CC0 1.0 | {treatment}; {item['duration']:.2f} s |\n"
        notices.append(f"{item['path']} — {meta['author']} — {meta['url']} — CC0 1.0")
    ledger = ROOT / "docs/ASSET_LICENSES.md"
    if TITLE not in ledger.read_text(encoding="utf8"):
        with ledger.open("a", encoding="utf8") as handle:
            handle.write(section)
    (ROOT / "assets/licenses").mkdir(exist_ok=True)
    (ROOT / "assets/licenses/recorded_sfx_CC0.txt").write_text("\n".join(notices) + "\n", encoding="utf8")
    changes = json.loads((ROOT / "docs/real_sfx_code_changes_2026-11-14.json").read_text(encoding="utf8"))
    loops = [item for item in items if item["loop"]]
    shots = [item for item in items if not item["loop"]]
    total = sum(item["bytes"] for item in items)
    report = f"""# THE UNCLE — recorded SFX implementation and handoff

Baseline and sourcing: 14 November 2026. Implementation and final checks: 15 November 2026 (Asia/Karachi). Follows `docs/SOUND_AUDIT_AND_PLAN_2026-11-14.md`, written before implementation and expanded from exact pre-edit backups after the user approved wordless humming as SFX. Dated artifact filenames retain the baseline date.

## Result and boundaries

- **{len(items)} processed recording files**, **{len(aliases)} compatibility aliases**, **{len(baseline)} audited literal SFX resources**, **zero unmapped audited SFX paths**.
- New compressed audio: **{total:,} bytes ({total / 1024 / 1024:.2f} MiB)**. All 44.1 kHz mono Vorbis q5. This is the new audio payload, not a measured final APK-size difference; old .tres files were required to remain.
- **{len(loops)} loop edits**: measured integrated loudness {min(float(x['integrated_lufs']) for x in loops):.2f} to {max(float(x['integrated_lufs']) for x in loops):.2f} LUFS, centred around -20. The roof/outdoor rain's dynamics constrain its exact value.
- **{len(shots)} one-shots**: decoded sample peaks {min(x['peak_dbfs'] for x in shots):.2f} to {max(x['peak_dbfs'] for x in shots):.2f} dBFS, around -3; Vorbis transient overshoot is measured after encoding, not assumed from PCM input.
- All new recordings are individually credited in `docs/ASSET_LICENSES.md`. A compact source-notice file is packaged at `assets/licenses/recorded_sfx_CC0.txt`; no Sonniss/non-CC0 source was needed.
- Old resources are retained. Protected cinematic, vehicle, phone, scene and project/export/bus source files were not edited by this work. Composed music and spoken dialogue were not replaced. No commit.

## Implementation

1. `scripts/audio/recorded_sfx.gd` lazily loads a finite, mutex-protected recording cache, returns independent stream instances/loop flags, exposes actual source metadata, and selects five real footstep takes without immediate repeats.
2. `scripts/audio/recorded_sfx_loader.gd` redirects only explicit legacy paths. This includes direct loads in protected cinematics, the prior AI door/wind assets, and missing packaged SFX aliases. It reads export `.remap` files and project remap pairs so converted binary `.res` paths are recognized before loader selection. A real binary-resource/remap fixture verifies this behavior without writing to the game package. Unrelated resources use Godot's normal loader. API contract: [Godot ResourceFormatLoader](https://docs.godotengine.org/en/stable/classes/class_resourceformatloader.html); remap-before-loader selection: [Godot resource loader source](https://github.com/godotengine/godot/blob/4.4/core/io/resource_loader.cpp).
3. AudioManager registers that loader before scene playback. Its boot/lazy generators and writers require **both** `OS.has_feature("editor")` and `Engine.is_editor_hint()`. Normal game runs from the editor executable also skip generation and package-directory creation. Exported/Android builds cannot enter those authoring paths.
4. Allowed live PCM constructors and empty generator placeholders now play recordings: footsteps/materials, Guest nonverbal cues, flashlight/recovery breath, gunshot/dry fire, jumpscares, story feedback, typewriter/phone ring, weather, water, kitchen actions, tutorial/UI, cutscene breath/wind/clock and landline crackle.
5. Sink and stove loops have dedicated positional players with explicit stop/free lifecycle. Dinner uses actual plate/spoon foley, chairs scrape, latches turn and shutting doors thud. Existing interaction/scare timing and noise/gameplay events remain.
6. PhoneUI's protected typed WAV field is given an empty compatibility sentinel **before** its ready/playback path. This skips its old waveform generator; its audio player's stream is replaced with the actual vibration recording before play. Imported notification audio and haptics retain their existing behavior. The actual PhoneUI path is exercised by the integration check.
7. Fixed an existing stinger fallback bug: a supplied stream was discarded in favour of the default. Explicit recordings now survive. Source-normalized scare playback has additional headroom; accessibility reduction and authored silence gates remain.
8. Known nonverbal vocal IDs prefer the curated CC0 catalog before old custom voice-folder overrides. Spoken override IDs retain their existing behavior. This avoids accidentally retaining an older breathing/cough/sigh source behind the replacement.
9. The primary outdoor wind and rain beds use real field recordings. The existing area crossfades and dialogue duck remain; the normalized rain has a -6 dB source trim to preserve its background balance. Chair scrape playback also has explicit headroom.

## Exhaustive old sound → recording → source/licence → usage table

Legacy identifiers, folders and caller references are kept explicit. These include compatibility-only effects; replacing their assets does not enable new random scares in the v3 story.

| Old synthesized sound / previous source | New recording file | Source / licence | Where it is used |
|---|---|---|---|
"""
    for row in rows:
        report += f"| {row['old']} | `{row['new']}` | {row['source']} | {row['usage']} |\n"
    report += "\n## Changed game code\n\n" + "\n".join(f"- `{file}`" for file in changes)
    report += "\n\nAuthoring/audit tools: `tools/audit_soundscape.py`, `tools/build_recorded_sfx.py`, `tools/integrate_recorded_sfx.py`, `tools/report_recorded_sfx.py`. The integration script edits named functions; it is a migration aid, not a game startup step. Do not rerun a migration over later owner changes without reviewing its diff. Sources and exact source backups: `G:/Games For Playstore/_task_backups/real_sfx_20261114/`.\n"
    report += "\n## Verification\n\n"
    for label, filename in [("Project-aware compile/resource test", "recorded_sfx"), ("Required porch smoke", "sfx")]:
        result = ROOT / f"evidence/shots/{filename}.result.json"
        if result.exists():
            data = json.loads(result.read_text(encoding="utf8"))
            fresh = filename != "sfx" or result.stat().st_mtime >= (ROOT / "evidence/real_sfx_pre_smoke_hashes.json").stat().st_mtime
            if fresh:
                report += f"- {label}: **{'PASS' if data['passed'] else 'FAIL'}**, exit {data['exit_code']}, runtime errors {len(data['runtime_errors'])}, timeout {data['timed_out']}; `{result.relative_to(ROOT).as_posix()}`.\n"
                if data.get("shutdown_leaks"):
                    report += "  Shutdown diagnostics (reported separately by the test wrapper): " + "; ".join(data["shutdown_leaks"]) + "\n"
                if filename == "sfx":
                    smoke_lines = (ROOT / "evidence/shots/sfx.log").read_text(encoding="utf8", errors="replace").splitlines()
                    stuck = [line for line in smoke_lines if "walk_to FAILED/stuck" in line]
                    report += f"  The harness also logged {len(stuck)} stuck walking waypoints, then reached the front-door threshold. Performance/draw warnings are present. Its runtime-error PASS does not establish flawless navigation, Android performance or full-game completion; those are outside this SFX pass.\n"
                continue
        report += f"- {label}: pending current run.\n"
    report += """
- Import: permitted headless --import, exit 0; `evidence/recorded_sfx_import.log`. It also reported an existing non-audio house texture case warning; no protected texture/scene repair was attempted.
- The project-aware test proves every alias's source metadata (not just stream class), cached/uncached loads, binary export remaps, independent loop flags, no immediate step repeat, explicit stinger preservation, curated nonverbal precedence, actual protected PhoneUI playback and compilation of all changed game scripts.
- The targeted test's verbose shutdown diagnostics identify the six retained resources as existing music WAV streams (pulse_pad, breath_drone, glass_choir, calm_drone, tense_hum, panic_strings); these are outside the SFX source replacement. See `evidence/recorded_sfx_verbose_console.txt`. The porch smoke is reported independently above.
- A standalone --check-only of the autoload script could not resolve the project autoload identifier Tension. Compilation was therefore verified inside the initialized project; no unrelated autoload declaration was changed to mask that standalone-context limitation.
- One Godot instance at a time: task list checked before every import/check/smoke launch. The requested smoke uses the existing save/preferences-restoring wrapper.
- Reproducible commands: `python tools/run_godot_check.py recorded_sfx res://debug_tools/recorded_sfx_check.tscn --headless --timeout 120` and `python tools/run_godot_check.py sfx res://debug_tools/c1_harness.tscn --timeout 400 --args porch`. Check the Godot process list before either command.
- Preservation checks compare the 138 legacy audio resources/protected source and configuration files in `evidence/real_sfx_pre_smoke_hashes.json`; none changed during the checks. Protected scripts also match their task-start source backup. Pre-existing workspace modifications belong to their original owners and were not reverted. New audio hashes, channel/rate, unique footstep takes and credential absence were checked separately.

## Not replaced / remaining review

- **No targeted SFX path remains unmapped.** Retired generators remain as editor-only compatibility/authoring code in several scripts; keeping them is not a runtime synthetic fallback.
- Spoken voice families (`hello_repeat`, counting, muttered/whispered dialogue, character/TTS lines), musical scores, ending chords and musical dream beds remain outside scope. Their file-generation fallbacks are guarded where encountered; their content/rights were not reworked.
- Additional generator/UPS, motorcycle and azaan hooks are design gaps documented in the audit, not synthesized SFX substitutions. This pass did not add unsolicited scene sounds, new dialogue/religious performance, new scares or a second ambient stack.
- **Subjective listening/Android device acceptance remains unverified.** Numerical normalization, import, alias coverage and a desktop smoke test do not prove every take's dramatic fit, speaker intelligibility or absence of an audible loop seam. A proper headphones/speaker/Android tour remains the acceptance step before describing the sound as impressive or release-ready.

## Listening tour / exact review targets

1. Station: pump/motor/flow and fridge remain localized; phone vibration is brief, actual recorded, and does not mask a notification.
2. Porch/police: each knock is physical; door hinge, latch and shut are different; no prolonged creak after a completed door close.
3. Dinner/kitchen: chair scrape and plate/spoon foley are intimate; appliance/water loops stop cleanly and leave dialogue readable.
4. Blackout/garden/cellar: compare outside/inside/cellar perspectives, respect silence around reveals, avoid new bird/voice/music intrusions.
5. Captive chase: five material takes, stop-on-stop footsteps, believable breath position, no identical immediate sample, gate/chain clarity.
6. Scares/gun: impact has contrast without limiter-dependent loudness; test reduced scare intensity and small speakers.
7. Check every loop over at least three repetitions, in headphones and on Android, and every row's complete tail. Reject an unsuitable take rather than disguising it with more DSP.

Per-file measurements, durations, source descriptions and hashes: `docs/real_sfx_manifest_2026-11-14.json`.
"""
    (ROOT / "docs/REAL_SFX_REPLACEMENT_2026-11-14.md").write_text(report, encoding="utf8")
    print(json.dumps({"recordings": len(items), "aliases": len(aliases), "unmapped": unmapped,
                      "report": "docs/REAL_SFX_REPLACEMENT_2026-11-14.md", "licence_rows": len(items)}, indent=2))


if __name__ == "__main__":
    main()
