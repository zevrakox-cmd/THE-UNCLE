#!/usr/bin/env python3
"""Hash-scan assets/ for byte-identical images and duplicate animation clips (P1-14).

Read-only. Deletes and rewires nothing. Prints a report and exits 0 whatever the result;
pass --fail-on-dupes to exit 1 when any duplicate group exists (for CI once P1-14 lands).

Usage:
    python tools/dedupe_textures.py                  # text report to stdout
    python tools/dedupe_textures.py --json           # machine-readable report
    python tools/dedupe_textures.py --root assets    # scan another root
"""
import argparse
import hashlib
import json
import os
import sys

IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".tga", ".bmp", ".exr", ".hdr", ".svg"}
ANIM_EXTS = {".fbx", ".glb", ".gltf", ".anim", ".res", ".tres"}
ANIM_HINT_DIRS = ("animations", "raw_animations")
SKIP_DIRS = {".godot", "build", "__pycache__"}


def sha256_of(path, chunk=1 << 20):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while True:
            b = f.read(chunk)
            if not b:
                break
            h.update(b)
    return h.hexdigest()


def walk(root):
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for name in filenames:
            if name.endswith(".import"):
                continue
            yield os.path.join(dirpath, name)


def classify(path):
    ext = os.path.splitext(path)[1].lower()
    norm = path.replace("\\", "/").lower()
    if ext in IMAGE_EXTS:
        return "image"
    if ext in ANIM_EXTS and any(f"/{d}/" in norm for d in ANIM_HINT_DIRS):
        return "anim"
    return None


def scan(root):
    groups = {"image": {}, "anim": {}}
    sizes = {"image": 0, "anim": 0}
    for path in walk(root):
        kind = classify(path)
        if kind is None:
            continue
        size = os.path.getsize(path)
        digest = sha256_of(path)
        groups[kind].setdefault(digest, []).append({"path": path.replace("\\", "/"), "bytes": size})
    report = {"root": root, "kinds": {}}
    for kind, by_hash in groups.items():
        dupes = []
        wasted = 0
        for digest, files in by_hash.items():
            if len(files) < 2:
                continue
            files.sort(key=lambda f: f["path"])
            extra = sum(f["bytes"] for f in files[1:])
            wasted += extra
            dupes.append({"sha256": digest, "count": len(files), "wasted_bytes": extra,
                          "canonical": files[0]["path"], "copies": [f["path"] for f in files[1:]]})
        dupes.sort(key=lambda g: -g["wasted_bytes"])
        total_files = sum(len(v) for v in by_hash.values())
        report["kinds"][kind] = {
            "files_scanned": total_files,
            "duplicate_groups": len(dupes),
            "duplicate_copies": sum(g["count"] - 1 for g in dupes),
            "wasted_bytes": wasted,
            "groups": dupes,
        }
    return report


def print_text(report):
    for kind, data in report["kinds"].items():
        print(f"== {kind}: {data['files_scanned']} files, {data['duplicate_groups']} duplicate groups, "
              f"{data['duplicate_copies']} extra copies, {data['wasted_bytes'] / 1048576:.2f} MiB wasted")
        for g in data["groups"]:
            print(f"  [{g['count']}x, {g['wasted_bytes'] / 1024:.1f} KiB] canonical: {g['canonical']}")
            for c in g["copies"]:
                print(f"      copy: {c}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--root", default="assets", help="directory to scan (default: assets)")
    ap.add_argument("--json", action="store_true", help="print JSON instead of text")
    ap.add_argument("--fail-on-dupes", action="store_true", help="exit 1 if any duplicate group exists")
    args = ap.parse_args()
    if not os.path.isdir(args.root):
        print(f"error: root not found: {args.root}", file=sys.stderr)
        return 2
    report = scan(args.root)
    if args.json:
        print(json.dumps(report, indent=2))
    else:
        print_text(report)
    total = sum(k["duplicate_groups"] for k in report["kinds"].values())
    if args.fail_on_dupes and total:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
