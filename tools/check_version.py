#!/usr/bin/env python3
"""RB-8 / RB-9 version-code guard for the Android export presets.

Fails (exit 1) when:
  - the Android presets in export_presets.cfg disagree on version/code, or
  - the shared version/code did not increase versus the previous commit (HEAD~).

Exit 0 when the check passes or there is no previous commit to compare with.
Usage: python tools/check_version.py [path/to/export_presets.cfg]
"""
import os
import re
import subprocess
import sys

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PRESETS = os.path.join(REPO, "export_presets.cfg")
SECTION_RE = re.compile(r"^\[(preset\.\d+)(\.options)?\]\s*$")
KV_RE = re.compile(r'^([A-Za-z0-9_/]+)\s*=\s*(.*?)\s*$')


def parse_android_codes(text):
    """Return {preset_section: (name, code)} for every Android preset."""
    platforms, names, codes = {}, {}, {}
    section = None
    is_options = False
    for raw in text.splitlines():
        line = raw.strip()
        m = SECTION_RE.match(line)
        if m:
            section = m.group(1)
            is_options = bool(m.group(2))
            continue
        if line.startswith("[") and line.endswith("]"):
            section = None
            continue
        if section is None:
            continue
        kv = KV_RE.match(line)
        if not kv:
            continue
        key, val = kv.group(1), kv.group(2).strip('"')
        if not is_options:
            if key == "platform":
                platforms[section] = val
            elif key == "name":
                names[section] = val
        elif key == "version/code":
            try:
                codes[section] = int(val)
            except ValueError:
                codes[section] = None
    out = {}
    for sec, plat in platforms.items():
        if plat == "Android" and sec in codes:
            out[sec] = (names.get(sec, sec), codes[sec])
    return out


def previous_text():
    rel = os.path.relpath(PRESETS, REPO).replace(os.sep, "/")
    try:
        res = subprocess.run(["git", "-C", REPO, "show", "HEAD~:" + rel],
                             capture_output=True, text=True, check=False)
    except OSError:
        return None
    return res.stdout if res.returncode == 0 else None


def main(argv):
    path = argv[1] if len(argv) > 1 else PRESETS
    with open(path, "r", encoding="utf-8") as fh:
        current = parse_android_codes(fh.read())
    if not current:
        print("[check_version] FAIL: no Android preset with version/code found in %s" % path)
        return 1
    failures = []
    codes = {v[1] for v in current.values()}
    if None in codes:
        failures.append("version/code is not an integer in: %s" % ", ".join(
            n for n, (_, c) in current.items() if c is None))
    elif len(codes) > 1:
        failures.append("Android presets disagree on version/code: %s" % ", ".join(
            "%s=%s" % (n, c) for n, (_, c) in current.items()))
    prev_text = previous_text()
    if prev_text is None:
        print("[check_version] no HEAD~ export_presets.cfg to compare; increase check skipped")
    else:
        prev = parse_android_codes(prev_text)
        if prev:
            prev_max = max(c for _, c in prev.values() if c is not None)
            cur_code = max(c for _, c in current.values() if c is not None)
            if cur_code <= prev_max:
                failures.append("version/code %d did not increase over HEAD~ (%d)" % (cur_code, prev_max))
        else:
            print("[check_version] HEAD~ has no Android preset; increase check skipped")
    if failures:
        for f in failures:
            print("[check_version] FAIL: " + f)
        return 1
    print("[check_version] OK: Android version/code = %s" % sorted(codes)[0])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
