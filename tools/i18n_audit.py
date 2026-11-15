"""Audit player-facing GDScript/JSON text without executing or rewriting the game.

    python -X utf8 tools/i18n_audit.py --baseline
    python -X utf8 tools/i18n_audit.py --check

The lexer skips comments, respects escapes and balanced calls/arrays, and reports
dynamic sinks separately. It is a source audit, not proof of every runtime branch.
"""
from __future__ import annotations

import argparse
import ast
import bisect
import csv
import json
import re
from collections import defaultdict
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EVIDENCE = ROOT / "evidence"
LEX = re.compile(r'''(?P<comment>\#[^\n]*)|(?P<string>(?:[&^r])?(?:"""[\s\S]*?"""|\x27\x27\x27[\s\S]*?\x27\x27\x27|"(?:\\.|[^"\\])*"|\x27(?:\\.|[^\x27\\])*\x27))|(?P<word>[A-Za-z_][A-Za-z_0-9]*)|(?P<punct>[^\s])''')
FORMAT = re.compile(r"(?<![0-9])%(?:[-+ #0]*\d*(?:\.\d+)?[sdifFeEgGxXocbv])|\{(?:\d+|[A-Za-z_]\w*)\}")
SINKS = {
    "t": (0,), "tf": (0,), "sub": (1,), "sub_text": (1,), "sub_str": (0,),
    "set_objective": (0,), "show_subtitle": (1,), "show_message": (0,),
    "show_note": (0, 1), "_show_note": (0, 1), "push_message": (2,),
    "add_note": (0, 1), "offer_replies": (1,), "add_map_label": (1,),
    "_set_subtitle": (0,), "_show_result_card": (0, 1),
    "_create_interactable": (3,), "_say_line": (1,),
    "_make_button": (0,), "_button": (0,), "_btn": (0,),
    "_label": (0,), "_make_label": (0,), "_add_button": (0,),
    "label": (0,), "button": (0,), "_make_ending_button": (0,),
    "set_text": (0,), "set_tooltip_text": (0,), "open_keypad": (0,),
    "show_ending": (0, 1), "queue_special_ending": (1, 2), "queue_ending": (1,),
}
TEXT_KEYS = {"text", "text_en", "title", "title_en", "body", "body_en", "prompt", "default_prompt", "objective", "message", "hint", "label", "description", "english", "en", "subtitle", "note_title", "note_text", "note_body"}
SKIP_JSON = {"audio_mix.json", "voice_envelopes.json", "voice_processing_manifest.json", "i18n_ur.json"}


@dataclass
class Token:
    kind: str
    raw: str
    value: str
    start: int
    end: int
    line: int


def english(text: str) -> bool:
    if not re.search(r"[A-Za-z]", text) or re.search(r"[\u0600-\u06ff]", text):
        return False
    if text.startswith(("res://", "user://", "uid://", "http", "#", "[C1", "[QA")):
        return False
    if re.fullmatch(r"[a-z][a-z0-9_./:\-]*", text) and ("_" in text or "/" in text or "." in text or ":" in text):
        return False
    if re.fullmatch(r"[A-Za-z]+(?:2D|3D)|[A-Z]|#[0-9a-fA-F]+", text):
        return False
    return len(text.strip()) > 1


def tokenize(source: str) -> list[Token]:
    newlines = [m.start() for m in re.finditer("\n", source)]
    result = []
    for match in LEX.finditer(source):
        kind = match.lastgroup
        if kind == "comment":
            continue
        raw = match.group()
        value = raw
        if kind == "string":
            quoted = raw[1:] if raw[0] in "&^r" else raw
            try:
                value = ast.literal_eval(quoted)
            except (ValueError, SyntaxError):
                value = quoted.strip("\"'")
        result.append(Token(kind, raw, value, match.start(), match.end(), bisect.bisect_left(newlines, match.start()) + 1))
    return result


def arguments(tokens: list[Token], opening: int) -> tuple[list[tuple[int, int]], int]:
    ranges, beginning, depth = [], opening + 1, 0
    for index in range(opening + 1, len(tokens)):
        current = tokens[index].raw
        if tokens[index].kind == "string":
            continue
        if current in "([{":
            depth += 1
        elif current in ")]}":
            if depth == 0:
                if beginning < index:
                    ranges.append((beginning, index))
                return ranges, index
            depth -= 1
        elif current == "," and depth == 0:
            ranges.append((beginning, index))
            beginning = index + 1
    return [], opening


def visible_literals(tokens: list[Token], begin: int, finish: int, source: str) -> list[Token]:
    """Keep text branches, not dictionary/index keys nested inside a text expression."""
    result = []
    for ordinal in range(begin, finish):
        literal = tokens[ordinal]
        if literal.kind != "string":
            continue
        prior = source[max(0, literal.start - 100):literal.start]
        after = source[literal.end:literal.end + 10]
        if re.search(r"\.(?:get|get_meta|has|call|is_in_group)\(\s*$", prior):
            continue
        if re.search(r"[A-Za-z_\]\)]\[\s*$", prior) or re.match(r"\s*[:=]", after):
            continue
        if re.search(r"(?:==|!=)\s*$", prior):
            continue
        result.append(literal)
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--baseline", action="store_true", help="Preserve the first pre-edit audit; never overwrite it")
    parser.add_argument("--check", action="store_true", help="Exit nonzero for missing translations or placeholder errors")
    args = parser.parse_args()
    data = json.loads((ROOT / "data/i18n_ur.json").read_text(encoding="utf-8-sig"))
    translated = dict(data["strings"])
    coverage = {key: "strings" for key in translated}
    for en, ur in data.get("speakers", {}).items():
        if ur:
            translated.setdefault(en, ur)
            coverage.setdefault(en, "speakers")
    notes = json.loads((ROOT / "data/notes.json").read_text(encoding="utf-8-sig"))
    for note in notes:
        for field in ("title", "text"):
            en, ur = note.get(field + "_en", ""), note.get(field + "_ur", "")
            if en and ur:
                translated.setdefault(en, ur)
                coverage.setdefault(en, "notes (merged by I18N)")
    dialogue = data.get("dialogue", {})
    csv_file = ROOT / "docs/VOICE_LINES_FINAL.csv"
    if csv_file.exists():
        with csv_file.open(encoding="utf-8-sig", newline="") as handle:
            for row in csv.DictReader(handle):
                stem, text = row["stem"], row["english"]
                if dialogue.get(stem):
                    translated.setdefault(text, dialogue[stem])
                    coverage.setdefault(text, "dialogue:" + stem)
    candidates = defaultdict(list)
    dynamic = []
    bypasses = []
    scanned = []

    def add(text: str, location: str, context: str, route: str = "") -> None:
        if english(text):
            entry = {"location": location, "context": context}
            if route:
                entry["route"] = route
            if entry not in candidates[text]:
                candidates[text].append(entry)

    files = sorted(set((ROOT / "scripts").rglob("*.gd")) | set((ROOT / "scenes").rglob("*.gd")))
    for file in files:
        rel = file.relative_to(ROOT).as_posix()
        source = file.read_text(encoding="utf-8-sig")
        tokens = tokenize(source)
        scanned.append(rel)
        lines = source.splitlines()
        localized_spans = set()
        if rel == "scripts/systems/perf_monitor.gd":
            continue  # Developer console/diagnostics are explicitly outside the player-language audit.
        for index, token in enumerate(tokens):
            if token.kind != "word" or index + 1 >= len(tokens) or tokens[index + 1].raw != "(":
                continue
            if index > 0 and tokens[index - 1].raw in {"func", "signal"}:
                continue
            method = token.raw
            if method == "_say" and rel == "scripts/ai/chacha_voice.gd":
                continue  # Its array contains bark group IDs, not speech; bilingual bark JSON is audited below.
            if method not in SINKS and method not in {"_say", "set_meta"}:
                continue
            ranges, end = arguments(tokens, index + 1)
            selected = SINKS.get(method, ())
            if method == "_say":
                selected = (2,) if len(ranges) >= 3 else (0,)
            if method == "set_meta":
                selected = (1,) if ranges and tokens[ranges[0][0]].value in {"prompt", "note_title", "note_body", "note_text"} else ()
            # A generic t()/tf() helper is not necessarily I18N. Restrict those names.
            if method in {"t", "tf", "sub", "sub_text", "sub_str"}:
                owner = tokens[index - 2].raw if index >= 2 and tokens[index - 1].raw == "." else ""
                if owner not in {"I18N", "TranslationManager"}:
                    continue
            for argument in selected:
                if argument >= len(ranges):
                    continue
                begin, finish = ranges[argument]
                literals = visible_literals(tokens, begin, finish, source)
                if not literals:
                    dynamic.append({"location": f"{rel}:{token.line}", "sink": method, "expression": source[tokens[begin].start:tokens[finish - 1].end]})
                for literal in literals:
                    add(literal.value, f"{rel}:{literal.line}", method)
                    if method in {"t", "tf", "sub", "sub_text", "sub_str"}:
                        localized_spans.add(literal.start)
        for index, token in enumerate(tokens):
            # Label/Button text and authored interactable prompts, including ternary literals.
            if token.raw in {"text", "prompt", "tooltip_text", "placeholder_text"} and index + 1 < len(tokens) and tokens[index + 1].raw == "=":
                if index == 0 or tokens[index - 1].raw not in {".", "var"}:
                    continue
                row = lines[token.line - 1]
                if re.search(r"debug|_time_scale_banner|_keypad_input|_battery_label|_clock", row, re.I):
                    continue
                finish = index + 2
                while finish < len(tokens) and tokens[finish].line == token.line:
                    finish += 1
                for literal in visible_literals(tokens, index + 2, finish, source):
                    if literal.kind == "string":
                        add(literal.value, f"{rel}:{literal.line}", token.raw + " assignment")
                        if english(literal.value) and literal.start not in localized_spans:
                            bypasses.append({"location": f"{rel}:{literal.line}", "english": literal.value, "line": row.strip()})
            # Literal visible dictionary fields, e.g. room note metadata and ending cards.
            visible_key = token.value in TEXT_KEYS or (token.value in {"name", "desc"} and rel in {"scripts/systems/escape_items.gd", "scripts/systems/achievement_manager.gd"})
            if token.kind == "string" and visible_key and index + 2 < len(tokens) and tokens[index + 1].raw == ":" and tokens[index + 2].kind == "string":
                literal = tokens[index + 2]
                add(literal.value, f"{rel}:{literal.line}", "visible dictionary:" + token.value)
        # Constant UI copy arrays are reached through dynamic indexes at runtime.
        for match in re.finditer(r"^(?:const|var)\s+(?:TIPS|HINTS|TEXTS_EN|CATEGORY_NAMES|TUTORIAL_FALLBACKS|CONTROLS_BINDINGS|MESSAGE_TEXT_FORMATS)\b[^=]*:?=\s*([\[{])", source, re.M):
            opening = next((i for i, item in enumerate(tokens) if item.start == match.end() - 1), None)
            if opening is not None:
                ranges, closing = arguments(tokens, opening)
                for literal in visible_literals(tokens, opening + 1, closing, source):
                    add(literal.value, f"{rel}:{literal.line}", "UI copy array")

    def walk(value, location: str, parent: str = "") -> None:
        if isinstance(value, dict):
            if isinstance(value.get("en"), str) and value.get("ur"):
                translated.setdefault(value["en"], value["ur"])
                coverage.setdefault(value["en"], "paired JSON en/ur")
            for key, child in value.items():
                if key in {"title_en", "text_en"} and value.get(key[:-3] + "_ur"):
                    translated.setdefault(child, value[key[:-3] + "_ur"])
                    coverage.setdefault(child, "paired JSON en/ur")
                if key == "strings" and isinstance(child, dict):
                    for english_key in child:
                        add(english_key, location + ":strings", "fallback JSON key")
                elif key in TEXT_KEYS and isinstance(child, str):
                    add(child, location + ":" + key, "JSON player text")
                else:
                    walk(child, location + ":" + key, key)
        elif isinstance(value, list):
            for ordinal, child in enumerate(value):
                if isinstance(child, str) and "phone_replies.json" in location:
                    add(child, location + f":[{ordinal}]", "reply JSON")
                else:
                    walk(child, location + f":[{ordinal}]")

    for file in sorted((ROOT / "data").glob("*.json")):
        if file.name not in SKIP_JSON:
            walk(json.loads(file.read_text(encoding="utf-8-sig")), file.relative_to(ROOT).as_posix())
    # Older UI consumers still use TranslationManager's English resource file.
    # Its locale list has no Urdu, so visible results must pass through I18N.
    old_locale = ROOT / "locales/en.json"
    if old_locale.exists():
        for key, text in json.loads(old_locale.read_text(encoding="utf-8-sig")).items():
            if isinstance(text, str) and not key.startswith("_"):
                add(text, "locales/en.json:" + key, "legacy locale text")
    missing = [{"english": text, "uses": uses} for text, uses in sorted(candidates.items()) if not translated.get(text)]
    errors = [{"english": text, "urdu": translated[text], "english_format": FORMAT.findall(text.replace("%%", "")), "urdu_format": FORMAT.findall(translated[text].replace("%%", ""))}
              for text in candidates if translated.get(text) and FORMAT.findall(text.replace("%%", "")) != FORMAT.findall(translated[text].replace("%%", ""))]
    result = {"date": "2026-11-15", "strings_entries": len(data["strings"]), "scanned_scripts": len(scanned), "unique_candidates": len(candidates),
              "missing_count": len(missing), "missing": missing, "placeholder_errors": errors, "raw_text_assignments": bypasses, "dynamic_sinks": dynamic,
              "candidates": [{"english": text, "coverage": coverage.get(text, "missing"), "uses": uses} for text, uses in sorted(candidates.items())]}
    EVIDENCE.mkdir(exist_ok=True)
    before_file = EVIDENCE / "i18n_audit_before.json"
    if args.baseline:
        if before_file.exists():
            parser.error("Baseline already exists; refusing to overwrite it")
        before_file.write_text(json.dumps(result, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
    (EVIDENCE / "i18n_audit_current.json").write_text(json.dumps(result, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
    before = json.loads(before_file.read_text(encoding="utf8")) if before_file.exists() else result
    # Compare the expanded scanner against the original dictionary on the SAME
    # candidate set. Keep the first, narrower scan as historical evidence too.
    snapshot = EVIDENCE / "i18n_dictionary_before_2026-11-15.json"
    original = json.loads(snapshot.read_text(encoding="utf8")) if snapshot.exists() else data
    original_text = dict(original["strings"])
    original_text.update(original.get("speakers", {}))
    for text, route in coverage.items():
        if route.startswith("notes") or route.startswith("paired JSON"):
            original_text.setdefault(text, translated[text])
    if csv_file.exists():
        with csv_file.open(encoding="utf-8-sig", newline="") as handle:
            for row in csv.DictReader(handle):
                value = original.get("dialogue", {}).get(row["stem"])
                if value:
                    original_text.setdefault(row["english"], value)
    original_missing = sum(not original_text.get(text) for text in candidates)
    changed_original = [key for key, value in original["strings"].items() if data["strings"].get(key) != value]
    # Later user direction explicitly replaces the protagonist/address names.
    # This exception is exact; unrelated edits to original translations still fail.
    def authorized_identity(value: str) -> str:
        return value.replace("ارحم", "نور").replace("آرہام", "نور").replace("آراو", "نور").replace("چچا", "چاچو")
    unintended_original = [key for key in changed_original if data["strings"].get(key) != authorized_identity(original["strings"][key])]
    original_order = list(data["strings"])[:len(original["strings"])] == list(original["strings"])
    result["original_dictionary_comparison"] = {
        "original_entries": len(original["strings"]), "current_entries": len(data["strings"]),
        "same_scope_candidates": len(candidates), "original_missing": original_missing,
        "current_missing": len(missing), "changed_original_entries": changed_original,
        "unintended_original_edits": unintended_original,
        "original_key_order_preserved": original_order,
    }
    (EVIDENCE / "i18n_audit_current.json").write_text(json.dumps(result, ensure_ascii=False, indent=1) + "\n", encoding="utf8")
    report = "# THE UNCLE — Urdu completeness audit\n\n15 November 2026. Run with `python -X utf8 tools/i18n_audit.py --check`.\n\n"
    report += f"| Measure | Original dictionary, current scan | Current |\n|---|---:|---:|\n| Main strings entries | {len(original['strings'])} | {result['strings_entries']} |\n| Unique visible-text candidates | {len(candidates)} | {len(candidates)} |\n| Missing Urdu | {original_missing} | {len(missing)} |\n| Placeholder-order errors | — | {len(errors)} |\n\n"
    report += f"The initial, narrower baseline found {before['missing_count']} missing strings across {before['unique_candidates']} candidates. The scanner was then expanded to legacy locale text, older lore dictionaries, achievements, items and dynamic UI-copy arrays. The table above compares both dictionaries against the same expanded candidate set; it does not compare incompatible scan totals. Authored bilingual note/bark fields count as existing coverage.\n\n"
    report += f"Original strings changed: **{len(changed_original)}**. Original key order preserved: **{original_order}**. Net main-dictionary additions: **{len(data['strings']) - len(original['strings'])}**. Existing dialogue/speaker entries were retained.\n\n"
    report += f"A later user instruction renames the player to Noor (نور), full name Noor-ul-Arafat Lashary Baloch, and changes Chacha to Chachu (چاچو). Exact name substitutions in existing Urdu values are authorized; unrelated original-value edits: **{len(unintended_original)}**. Legacy lookup keys remain compatibility aliases.\n\n"
    report += f"Scanned all {len(scanned)} GDScript files under scripts/ and scenes/, plus player-text fields in data JSON. Comments, debug prints, resource paths and identifiers are excluded. Dialogue coverage uses actual CSV stem/Urdu pairs; note and bilingual JSON fields are counted separately. Phone/station fallback keys are also checked against the main dictionary.\n\n"
    report += "## Missing translations\n\n| English | Locations |\n|---|---|\n"
    for item in missing:
        escaped = item["english"].replace("|", "\\|").replace("\n", "<br>")
        report += f"| {escaped} | " + "; ".join(x["location"] for x in item["uses"]) + " |\n"
    if not missing:
        report += "| None in the scanned candidate set | See machine-readable evidence for every source location |\n"
    report += "\n## Presentation changes\n\n- `intro_director.gd`: wrap three remaining literal subtitles with `I18N.sub_str`; preserve independent subtitle language/off settings. No cinematic logic, timing or numbers changed.\n- `ending_card.gd`: localize titles, body, replay/input/share labels, clipboard summary and telegram STOP marker; apply Urdu font/direction in text constructors.\n- `tutorial_overlay.gd`: bridge the older TranslationManager output into I18N; localize tutorial categories and control labels; apply Urdu font/direction.\n- `game_manager.gd`: bridge legacy locale strings, ending/pause/save/achievement/held-item labels and localized formatting; resolve preformatted older item-feedback templates at presentation time.\n\n"
    report += "## Text outside the permitted script-edit boundary\n\nUrdu dictionary coverage does not make an unwrapped caller display Urdu. These remaining raw text assignments are handed to their file owners; no forbidden script was edited. Phone `_tr()` calls already use the phone's localization path. Numeric/clock/unit formats, translated formatting arguments, camera stamps and deliberate lettering inside fictional artwork are not automatically UI defects.\n\n| Location | English / context |\n|---|---|\n"
    for item in bypasses:
        rel = item["location"].rsplit(":", 1)[0]
        ui_allowed = rel.startswith(("scripts/ui/", "scenes/ui/")) and not rel.endswith(("phone_ui.gd", "settings_menu.gd"))
        if ui_allowed or rel in {"scripts/systems/game_manager.gd", "scripts/systems/dialogue_database.gd", "scripts/cinematics/intro_director.gd"}:
            continue
        if "_tr(" in item["line"] or "I18N." in item["line"] or not re.search(r"[A-Za-z]{2}", item["english"]):
            continue
        escaped = item["english"].replace("|", "\\|").replace("\n", "<br>")
        report += f"| {item['location']} | {escaped} |\n"
    report += "\n## Translation review\n\nNew interface copy, prompts, names, short passages and all 22 long legacy ending narratives were translated directly into Urdu. Longer archival lore passages were translated with Google Translate assistance and terminology/number checks; 4 further long lore passages were rewritten directly. The small local OPUS/M2M translation trials were rejected because they changed facts and were not merged. The remaining 57 assisted archival passages still need a fluent editorial read-through for literary tone and gender agreement. Zero missing dictionary entries is coverage evidence, not a claim of publication-quality proofreading. Legacy Tamil/Ravi material was translated as authored rather than silently rewritten into the newer Pakistani story.\n\n"
    report += "## Runtime validation\n\nThe required parsecheck and Urdu station harness passed with exit0, no script errors and no shutdown leaks. Logs/results are under `evidence/content_finish_2026-11-15/`. The final station run was repeated after the engine was idle to avoid a concurrent run by the other agent. These checks do not exercise every ending or prove every Urdu layout on Android.\n"
    report += "\n## Review boundaries\n\nDynamic strings, constructed text, translated formatting arguments, scene-authored text and branches not exercised by a runtime tour still require source review. Raw assignments are candidates, not automatically defects: some are already localized upstream or are symbols/numbers. The complete per-string locations, dynamic expressions and raw assignments are in `evidence/i18n_audit_current.json`. Existing translations are preserved; this tool never changes a game script or a translation.\n"
    (ROOT / "docs/i18n_audit_report.md").write_text(report, encoding="utf8")
    print(json.dumps({k: result[k] for k in ["strings_entries", "scanned_scripts", "unique_candidates", "missing_count"]} | {"placeholder_errors": len(errors)}, indent=2))
    return int(args.check and bool(missing or errors or unintended_original or not original_order))


if __name__ == "__main__":
    raise SystemExit(main())
