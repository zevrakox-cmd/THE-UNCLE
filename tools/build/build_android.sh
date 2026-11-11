#!/usr/bin/env bash
# THE UNCLE — Android APK builder (bash / Git Bash).
#
# Pipeline:
#   1. Install Android export template (idempotent).
#   2. Set up env + generate/copy debug keystore.
#   3. (Re)generate launcher icons from icon.svg.
#   4. Run `godot --headless --export-release "Android" --path .`
#   5. Verify the output APK exists, print SHA256 and install command.
#
# Usage:
#   ./tools/build/build_android.sh [--godot /path/to/godot]
#                                     [--apk path/to/out.apk]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$PROJECT_ROOT"

GODOT_BIN=""
OUT_APK="$PROJECT_ROOT/build/the-uncle.apk"
SKIP_ICONS=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --godot) GODOT_BIN="$2"; shift 2 ;;
        --apk) OUT_APK="$2"; shift 2 ;;
        --skip-icons) SKIP_ICONS=1; shift ;;
        *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
done

# ---------- Step 1: template ----------
echo "==> [1/6] Ensuring Android export template is installed"
bash "$SCRIPT_DIR/install_android_template.sh" ${GODOT_BIN:+--godot "$GODOT_BIN"}

# ---------- Step 2: env + keystore ----------
echo "==> [2/6] Setting up Android environment + debug keystore"
# `source` so JAVA_HOME / PATH propagate to the Godot export below
# shellcheck disable=SC1091
source "$SCRIPT_DIR/setup_android.sh"

# ---------- Step 3: icons ----------
echo "==> [3/6] Generating launcher icons"
if [[ $SKIP_ICONS -eq 0 ]]; then
    "$GODOT_BIN" --headless --path "$PROJECT_ROOT" --script tools/build/gen_icons.gd
else
    echo "    skipped (--skip-icons)"
fi

# ---------- Step 4: export ----------
echo "==> [4/6] Exporting APK via Godot"
mkdir -p "$(dirname "$OUT_APK")"
"$GODOT_BIN" --headless --export-release "Android" --path "$PROJECT_ROOT" "$OUT_APK"

# ---------- Step 5: verify ----------
echo "==> [5/6] Verifying APK"
if [[ ! -f "$OUT_APK" ]]; then
    echo "ERROR: APK not produced at $OUT_APK" >&2
    exit 1
fi

# ---------- Step 6: report ----------
echo "==> [6/6] Build summary"
SIZE_BYTES=$(wc -c < "$OUT_APK" | tr -d '[:space:]')
echo "    APK:    $OUT_APK"
echo "    Size:   $SIZE_BYTES bytes"

if command -v sha256sum >/dev/null 2>&1; then
    SHA="$(sha256sum "$OUT_APK" | awk '{print $1}')"
elif command -v shasum >/dev/null 2>&1; then
    SHA="$(shasum -a 256 "$OUT_APK" | awk '{print $1}')"
else
    SHA="(no sha256 tool found)"
fi
echo "    SHA256: $SHA"

# Detect adb
ADB=""
if command -v adb >/dev/null 2>&1; then
    ADB="$(command -v adb)"
elif [[ -x "$ANDROID_SDK_ROOT/platform-tools/adb" ]]; then
    ADB="$ANDROID_SDK_ROOT/platform-tools/adb"
fi

echo
echo "================== INSTALL ON DEVICE =================="
if [[ -n "$ADB" ]]; then
    echo "$ADB install -r \"$OUT_APK\""
else
    echo "(adb not found - install Android platform-tools to use it)"
    echo "Transfer the APK to your phone and tap to install."
fi
echo "======================================================="
echo "Build complete."