#!/usr/bin/env bash
# THE UNCLE — release build script (bash).
#
# Pipeline:
#   1. Bump patch version, write into project.godot + export_presets.cfg
#   2. Regenerate PNG launcher icons from icon.svg
#   3. Headless Godot export of the "Android" preset as AAB
#   4. Emit SHA256 for the build artifact
#
# Usage:
#   ./tools/build/build.sh                          # patch bump + AAB
#   ./tools/build/build.sh --feature                # minor bump
#   ./tools/build/build.sh --breaking               # major bump
#   ./tools/build/build.sh --skip-version           # don't bump
#   ./tools/build/build.sh --godot /path/to/godot   # custom Godot binary
#
# Required env (for signed AAB):
#   THE_UNCLE_KEYSTORE_PATH         absolute path to keystore.jks
#   THE_UNCLE_KEYSTORE_PASSWORD     store password
#   THE_UNCLE_KEY_PASSWORD          key password
#   THE_UNCLE_KEY_ALIAS             key alias (defaults to "theuncle")

set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$PROJECT_ROOT"

GODOT_BIN="${GODOT_BIN:-/opt/godot/Godot}"
PRESET="Android"
EXPORT_DIR="$PROJECT_ROOT/build"
SKIP_VERSION=0
BUMP="patch"

while [[ $# -gt 0 ]]; do
    case "$1" in
        --feature) BUMP="feature"; shift ;;
        --breaking) BUMP="breaking"; shift ;;
        --skip-version) SKIP_VERSION=1; shift ;;
        --godot) GODOT_BIN="$2"; shift 2 ;;
        *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
done

mkdir -p "$EXPORT_DIR"

if [[ -z "${THE_UNCLE_KEYSTORE_PATH:-}" ]]; then
    echo "WARNING: THE_UNCLE_KEYSTORE_PATH not set — exporting unsigned AAB (debug-signed)." >&2
fi

echo "==> [1/4] Bumping version ($BUMP)"
if [[ $SKIP_VERSION -eq 0 ]]; then
    "$GODOT_BIN" --headless --path "$PROJECT_ROOT" --script tools/build/version.gd --bump "$BUMP"
else
    echo "    skipped (--skip-version)"
fi

echo "==> [2/4] Generating launcher icons"
"$GODOT_BIN" --headless --path "$PROJECT_ROOT" --script tools/build/gen_icons.gd

VERSION_RAW="$(cat "$PROJECT_ROOT/version.txt" | tr -d '[:space:]')"
VERSION_DOTS="${VERSION_RAW//./-}"
OUT_AAB="$EXPORT_DIR/the-uncle-v${VERSION_RAW}.aab"
echo "==> [3/4] Exporting AAB ($OUT_AAB)"
"$GODOT_BIN" --headless --path "$PROJECT_ROOT" --export-release "$PRESET" "$OUT_AAB"

echo "==> [4/4] SHA256"
if [[ -f "$OUT_AAB" ]]; then
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$OUT_AAB"
    else
        shasum -a 256 "$OUT_AAB"
    fi
    echo "Build complete: $OUT_AAB"
else
    echo "ERROR: AAB not produced at $OUT_AAB" >&2
    exit 1
fi