"""Read-only sound inventory; writes the baseline audit and plan, never audio assets."""
from __future__ import annotations

import collections
import argparse
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DOC = ROOT / "docs/SOUND_AUDIT_AND_PLAN_2026-11-14.md"
MANIFEST = ROOT / "docs/sound_audit_baseline_2026-11-14.json"
PROTECTED = ("scripts/cinematics/", "scripts/vehicles/", "scripts/ui/phone_ui.gd")


def excluded(path: str) -> bool:
    if path.endswith(("/voice/ending_c_ring.tres", "/voice/ending_c_typeclick.tres")):
        return False  # Foley stored in a voice folder is still SFX.
    if "/vocal/" in path:
        return path.rsplit("/", 1)[-1] in {"hello_repeat.tres", "counting.tres", "mutter.tres", "whisper_sorry.tres", "whisper_miss.tres", "whisper_angry.tres", "whisper_fear.tres", "whisper_joy.tres"}
    return "/music/" in path or "/voice" in path or path.endswith("/chord.tres") or path.endswith("/whisper.tres")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-baseline", type=Path, default=ROOT)
    args = parser.parse_args()
    source_root = args.source_baseline
    if DOC.exists() and source_root.resolve() == ROOT:
        parser.error("Baseline already exists. Use --source-baseline with the exact pre-edit backup; do not overwrite it from the modified workspace.")
    uses: dict[str, set[str]] = collections.defaultdict(set)
    producers = []
    for script in sorted((source_root / "scripts").rglob("*.gd")):
        rel = script.relative_to(source_root).as_posix()
        source = script.read_text(encoding="utf-8-sig")
        constants = {}
        lines = source.splitlines()
        for number, line in enumerate(lines, 1):
            match = re.match(r'^const\s+(\w+)\s*(?::\s*\w+\s*)?:?=\s*(.+)', line)
            if match:
                expression = match[2].split("#", 1)[0].strip()
                terms = [term.strip() for term in expression.split("+")]
                value = ""
                for term in terms:
                    quoted = re.fullmatch(r'[\"\']([^\"\']*)[\"\']', term)
                    if quoted:
                        value += quoted[1]
                    elif term in constants:
                        value += constants[term]
                    else:
                        value = ""
                        break
                if value:
                    constants[match[1]] = value
                    if value.startswith("res://assets/audio/") and value.endswith((".tres", ".ogg", ".wav", ".mp3")):
                        uses[value].add(f"{rel}:{number}")
            for match in re.finditer(r'[\"\'](res://assets/audio/[^\"\']+\.(?:tres|ogg|wav|mp3))[\"\']', line):
                uses[match[1]].add(f"{rel}:{number}")
        methods = list(re.finditer(r'^(?:static )?func\s+(\w+)\([^\n]*', source, re.M))
        for index, match in enumerate(methods):
            body = source[match.start():methods[index + 1].start() if index + 1 < len(methods) else len(source)]
            if "AudioStreamWAV.new()" in body or "AudioStreamGenerator.new()" in body:
                method = match[1]
                category = "SFX/runtime producer"
                if any(word in method for word in ("music", "voice", "whisper", "hum", "song", "sing", "chord", "counting", "hello", "mutter")):
                    category = "music / vocal review (scope must be distinguished)"
                producers.append({"script": rel, "function": method, "line": source[:match.start()].count("\n") + 1,
                                  "protected": rel.startswith(PROTECTED), "category": category,
                                  "empty_generator": "AudioStreamGenerator.new()" in body and "push_frame" not in body and "push_buffer" not in body})
    for asset in sorted((ROOT / "assets/audio").rglob("*.tres")):
        path = "res://" + asset.relative_to(ROOT).as_posix()
        uses.setdefault(path, set())
    legacy = []
    for path, locations in sorted(uses.items()):
        if not path.endswith(".tres") or excluded(path):
            continue
        asset = ROOT / path.removeprefix("res://")
        dynamic = "%" in path
        legacy.append({"path": path, "exists": asset.is_file(), "dynamic": dynamic,
                       "status": "dynamic path template" if dynamic else "synthesized resource present; recorded replacement missing" if asset.is_file() else "file absent; generated lazily / missing packaged asset",
                       "uses": sorted(locations), "bytes": asset.stat().st_size if asset.is_file() else 0})
    recordings = []
    for folder in ["ambience", "foley", "sfx", "ui"]:
        for asset in sorted((ROOT / f"assets/audio/{folder}").rglob("*")):
            if asset.suffix.lower() not in (".wav", ".ogg", ".mp3"):
                continue
            rel = asset.relative_to(ROOT).as_posix()
            ai = "/sfx/doors/" in rel or "wind_outside_" in rel
            recordings.append({"path": rel, "bytes": asset.stat().st_size,
                               "assessment": "AI-generated pack: reject as a real recording" if ai else "existing licensed library / recording: retain or reuse after edit/measurement",
                               "direct_uses": sorted(uses.get("res://" + rel, []))})
    snapshot = {"date": "2026-11-14", "phase": "baseline, before production changes", "authority": "data/story.md v3; live scripts",
                "legacy_sfx": legacy, "runtime_producers": producers, "existing_audio": recordings}
    MANIFEST.write_text(json.dumps(snapshot, indent=2, ensure_ascii=False) + "\n", encoding="utf8")
    missing = [row for row in legacy if not row["exists"] and not row["dynamic"]]
    present = [row for row in legacy if row["exists"]]
    text = f"""# THE UNCLE — sound audit, sound identity and implementation plan

Date: **14 November 2026** (Asia/Karachi). **Baseline written before production audio/code changes.**
This document distinguishes verified source facts, the user's listening report, design decisions, and unverified listening judgments.
The complete machine-readable baseline is `docs/sound_audit_baseline_2026-11-14.json`.
The initial path-only count was 89 present / 27 missing SFX paths; the ledger was subsequently expanded from the exact pre-edit
source backup to include nonverbal vocal IDs and ending foley stored under voice directories. The user explicitly approved
wordless humming as SFX. All counts below use this expanded semantic scope, not the initial directory-only filter.

## 1. What this game is

The current authority is `data/story.md` **v3, “Family stays”**, corroborated by `README.md` and `StoryQuestDirector.StoryStage`.
Older v2 material (Uncle Ravi, survival-night structure, four endings and incidental supernatural effects) is retired story material,
although compatibility systems and their sound IDs still exist. Do not build the new sound identity around those obsolete beats.

THE UNCLE is a first-person PSX psychological horror game, Android first and PC, Godot 4.7.2 GL Compatibility, English and Urdu.
Arham visits his father's younger brother, Chacha Nadeem, at **12 Briar Lane, Gulshan Enclave**, for one night. Hospitality gradually
becomes confinement: petrol station/drive, porch and dinner, TV bulletin, food preparation and police visit, sleep and blackout,
the rain-soaked garden, the cellar and its box of victims' belongings, abduction, then escape from the abandoned family house.
The captive-house pursuit is the authored chase. There are two current endings. This pass changes no narrative, catch thresholds,
objectives, character dialogue, musical compositions, bus layout or gameplay rules.

The emotional arc is **ordinary and intimate → slightly wrong → isolated → discovered → hunted → bitter aftermath**.
Premium sound here means believable materials, clear perspective, precise timing, variation, and disciplined silence. Loudness,
constant drones and extra jump scares cannot substitute for those things. PSX visuals do not require crude or synthetic audio.

## 2. Evidence and limits

- The user reports the generated effects sound synthetic and cheap. Source inspection confirms sine/noise synthesis and empty
  AudioStreamGenerator placeholders; this is a verified implementation issue, not an invented listening review.
- Baseline: **{len(present)} present synthesized SFX resource paths**, **{len(missing)} absent literal SFX paths**, plus dynamic templates.
  The per-path ledger below includes every discovered legacy SFX path, rather than only commonly used ones.
- **{len(producers)} producer functions** construct AudioStreamWAV or AudioStreamGenerator in the inspected scripts (including music,
  voices, shared writers and protected scripts). Their individual ledger is below; a producer count is not a count of unique sounds.
- Existing `docs/AUDIO_REBUILD.md` explicitly says its earlier DSP rebuild was measured but not listened to. Its old measurements
  and the 12 November audio-tour numbers are historical evidence, not measurements of this replacement pass.
- No listening test of every shipped take or Android output has yet been established in this pass. Assets called “good” below
  have a useful verified source or architecture; that does not assert that every take has already passed subjective audition.
- Search metadata is preliminary. A candidate is not approved merely because its filename matches: verify licence, description,
  actual recording provenance, event content, edit, loudness and loop boundaries before integration.

## 3. What is good and should be preserved

1. The v3 story's scare budget, silence windows, slow domestic opening and restrained ending are a strong sound structure.
2. Recorded Freesound CC0 kitchen foley, real old-man breathing, dogs, clock, rain, lock, stick swing and body impact already exist.
3. Kenney CC0 material impacts and surface footsteps are explicitly reusable in this task. Keep surface distinction and take rotation.
4. `ambience_beds.gd` already crossfades outside/inside/cellar perspectives and ducks under dialogue. Improve its source material,
   preserving the existing area transitions instead of starting a second always-on ambient stack.
5. Actor footsteps already use travelled distance, five takes and no immediate repeat. Preserve synchronization and small pitch variation.
6. Appliances and TV have positional sources; use real mesh locations and existing action timing.
7. The existing bus and mix infrastructure is useful. The bus resource is protected; no duplicate compressors, EQ stacks or music layers.

## 4. What is bad, missing, or uncertain

| Finding | Evidence / impact | Required treatment |
|---|---|---|
| Synthetic footsteps, wood, water, heart, stingers, Guest breath/weep and ambient beds | PCM generators and legacy resource paths in the ledgers | Replace the source with real field/foley recordings; retain caller timing and spatial behavior. |
| Read-only package writes and expensive first-use generation | Audio._ensure_audio_files and lazy generators call DirAccess/ResourceSaver inside res:// | Every disk generator must be editor-only; exported/Android startup uses packaged assets and never generates missing fallbacks. |
| Missing lazy-generated resources | Every absent literal path listed below | Supply a packaged recorded alias; do not rely on a writable package or first encounter synthesis. |
| Empty stream-generator placeholders | Interactable producer rows marked empty | Replace silent placeholder streams with real action-specific clips and proper loop/stop lifecycle. |
| AI-generated “recorded” doors and wind | Liminal pack page explicitly says AI-generated; existing comments/licence ledger call these recorded | Do not use these as the new recordings. Replace active uses, retain originals, and add a dated correction to the licence ledger. |
| Legacy scripts bypass Audio registries | Cinematics, tube light, traps and sleep sequence load .tres directly | A whitelist resource redirect must also cover direct loads without editing protected scripts. Prove this in a loader test. |
| Runtime in-memory synthesis outside AudioManager | Producer ledger: gun, flashlight, jumpscares, cutscenes, effects and interactables | Replace allowed functions with recorded streams. Document protected producers that cannot be changed in this task. |
| Short repeated loops / monotonous repetition | Old 2–6 second synthesized weather and repetitive one-shot IDs | Use longer recorded ambience, crossfaded seams, discrete take pools and small pitch variation; never change intelligible speech pitch. |
| Harsh or oversized stingers | User report; historical limiter-ceiling measurement | Normalize source peaks with headroom, use physical impact/metal/air events, preserve authored silence and accessibility intensity. |
| Loop/non-loop flags can leak through shared resources | Callers duplicate or mutate loop flags with mixed stream types | Return independent alias resources and distinguish loop edits from one-shot edits. |
| Possible score-policy mismatch | story_soundscape currently layers stems outside the captive-house chase; older brief limits score | Document as a music-policy issue. Musical policy/content is outside this task, so do not silently rewrite it. |
| Pakistani-neighbourhood specificity incomplete | Existing audio design marks generator/UPS, motorbike and azaan unconfirmed | Generator/motorbike are optional grounded detail only after verification. No invented azaan or extra vocal/music content in this SFX pass. |
| Subjective quality not yet proven | No complete new listening tour exists | Keep the final report explicit about what was measured, smoke-tested, and still needs headphone/speaker/Android audition. |

Current Liminal source: https://liminal-space-dev.itch.io/free-horror-sfx-sounds (checked 14 November 2026; AI-generated disclosure,
CC0 sidebar plus custom pack redistribution wording). New replacements will not use this pack.

## 5. Sound direction by beat

| Beat | Required sound | Perspective, restraint and quality rule |
|---|---|---|
| Petrol station / fuel | Real transformer/fridge motor, pump-like motor, liquid flow, nozzle/latch; distant outdoor bed | Mechanical sources stay at their props. No added music. Existing protected interaction timing is retained. |
| Drive / arrival | Cabin engine, door seal/latch/slam, exterior engine and road | Keep cabin/exterior distinction. Vehicle implementation is protected; reuse usable recordings without editing vehicle scripts. |
| Porch / front door | Fingertip knuckles, latch, weighty wood hinge and subdued closing thud | A human-sized door, not a dungeon gate. Three deliberate police knocks remain distinct from a random impact. |
| Dinner | Small ceramic/cutlery contacts, chair scrape, cloth | Intimate and sparse; no chewing loop, no unrelated kitchen clang, no intrusion into Chacha's pauses. |
| TV / clock | Recorded CRT noise and mechanical clock tick | Localize to set/clock, soften through walls, never mask the bulletin. |
| Kitchen | Fridge door/compressor, microwave button/run/ping, container and dish handling, water | Each sound corresponds to an actual action. Stop loops when the device turns off. |
| Sleep / blackout | Bedding cloth, small switch/relay, loss of electrical beds | The removal of sound is the event. Preserve near-silence on waking. |
| Upstairs / garden | Dry timber steps/creaks inside; rain, wind, distant dogs outside | Quiet stretches and direction carry threat. No child screams/wolves/doll laughs added to authored scenes. |
| Cellar / box | Stone/wood steps, lock/chain, box, paper/photo, sparse drip; stick air and bodily impact | Extremely quiet room, precise close foley. Preserve silence at the photograph and the hard cut after the blow. |
| Captive house | Stalker footfalls, real strained breath, handle rattle, distant settlement, real gate/lock/winch | Threat has a real location. The player's own breath is close and restrained; never give false enemy-location cues. |
| Shotgun / dry fire | Real recorded blast and mechanical empty trigger | One physical report per shot with safe headroom; preserve ammunition, stagger and animation timing. |
| Scare cue | Short physical impact / scrape / glass / breath recording selected for the beat | No meme stings, oscillating bleeps, permanently looping hits or expanded scare budget. |
| Ending / UI | Real small typewriter/switch/confirmation foley where already used | Leave composed music and spoken lines unchanged. Final text must have room to land. |

## 6. Implementation plan (written before execution)

1. **Freeze the baseline:** inventory every legacy path, producer and existing library file; retain exact backups of touched source.
2. **Source deliberately:** prefer existing fit-for-purpose CC0 assets. Fill gaps with individually verified Freesound CC0 recordings;
   reject synthesized/AI-labelled candidates and unclear additional restrictions. Do not print or copy the API key.
3. **Build a compact recorded library:** `assets/audio/real/<category>/`, mono positional sources, 44.1 kHz Vorbis q5. Trim silence
   without cutting attacks/tails. One-shots target about -3 dBFS peak; sustained loops target about -20 LUFS. Use overlapping recorded
   end/start material for seamless loop edits. Measure the encoded result and keep sources/processing history in a manifest.
4. **Redirect safely:** introduce a whitelist AudioStream loader/catalog registered by AudioManager. Explicit legacy paths, including
   direct cinematic loads, resolve to recordings. Keep old .tres files byte-for-byte. Preserve public APIs and independent loop flags.
5. **Remove live SFX synthesis:** replace allowed in-memory constructors and silent placeholder generators; make all residual file
   generation editor-only. Retain music, dialogue, buses, narrative and protected files. Never turn dormant legacy effects into new scares.
6. **Integrate quality:** real doors/wind replace AI-generated active sources; retain current area crossfades, bus routing, action timing,
   per-material footsteps, no-repeat sampling and existing silence windows. Check that changing source loudness does not add clipping.
7. **Verify:** check no Godot_v4.7.2 process before each engine run; import, parse changed scripts, prove every alias resolves to an OGG
   recording with correct loop flags, and run the requested porch smoke test. Distinguish source-level checks from listening quality.
8. **Deliver:** per-file author/source/licence rows in ASSET_LICENSES; exhaustive old → new → source/licence → usage table, changed code,
   import/parse/smoke evidence, APK-size increase and explicit remaining protected/out-of-scope/audition gaps.

Acceptance: no synthesized SFX returned by a replaced ID, no package writes/generation in exported paths, no SCRIPT ERROR in the
required smoke test, old files preserved, all new files individually logged, no protected-file edits and no commit. A claim of
“impressive” also needs real listening on headphones, a small speaker and Android; a passing parser alone cannot establish that.

## 7. Exhaustive legacy SFX path ledger (baseline)

Music and dialogue are excluded from the replacement ledger; nonverbal vocal families are separately identified in the producer
ledger and remain subject to the original scope. Lullaby is listed because the task names that legacy cue explicitly.

| Legacy sound/resource | Baseline state | Where defined / loaded |
|---|---|---|
"""
    for row in legacy:
        locations = "; ".join(f"`{loc}`" for loc in row["uses"]) or "Packaged compatibility asset; no literal caller found"
        text += f"| `{row['path'].removeprefix('res://')}` | {row['status']} | {locations} |\n"
    text += "\n## 8. Exhaustive runtime producer ledger (baseline)\n\n| Script/function | Scope | Finding / action |\n|---|---|---|\n"
    for row in producers:
        scope = "PROTECTED — no edit" if row["protected"] else row["category"]
        finding = "Empty generator in this function; real playback required" if row["empty_generator"] else "PCM constructor; replace SFX or guard editor-only, distinguish music/dialogue"
        text += f"| `{row['script']}:{row['line']}` — `{row['function']}` | {scope} | {finding} |\n"
    text += "\n## 9. Existing library, every file (baseline)\n\nThese are reusable candidates, not a blanket subjective approval. Every newly processed output gets its own licence entry.\n\n| Existing file | Bytes | Finding |\n|---|---|---|\n"
    for row in recordings:
        text += f"| `{row['path']}` | {row['bytes']} | {row['assessment']} |\n"
    text += "\n## 10. Execution record\n\nAudit and plan complete before production implementation. Replacement and validation results will be recorded in `docs/REAL_SFX_REPLACEMENT_2026-11-14.md`.\n"
    DOC.write_text(text, encoding="utf8")
    print(json.dumps({"audit": str(DOC), "manifest": str(MANIFEST), "present_synth_paths": len(present), "missing_literal_paths": len(missing),
                      "runtime_producers": len(producers), "existing_library_files": len(recordings)}, indent=2))


if __name__ == "__main__":
    main()
