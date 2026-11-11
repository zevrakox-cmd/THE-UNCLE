#!/usr/bin/env bash
# THE UNCLE — Android export-template installer (bash / Git Bash).
#
# 1. Downloads the official Godot Android export template for the running
#    Godot version (via Godot's built-in --download-android-template command).
# 2. Extracts the Gradle build template (android_source.zip) into the
#    project's `android/build/` directory — Godot 4.7 needs this to build.
#    Idempotent on both steps.
#
# Usage:
#   ./tools/build/install_android_template.sh [--godot /path/to/godot]
#                                                [--project /path/to/project]
#
# Output:
#   Windows: %APPDATA%/Godot/export_templates/<version>/android_*.apk
#   Linux:   ~/.local/share/godot/export_templates/<version>/android_*.apk
#   Project: <project>/android/build/{build.gradle, gradle/, gradlew, ...}

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

# Resolve args
GODOT_BIN=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --godot) GODOT_BIN="$2"; shift 2 ;;
        --project) PROJECT_ROOT="$2"; shift 2 ;;
        *) echo "Unknown arg: $1" >&2; exit 2 ;;
    esac
done

# Resolve Godot binary
if [[ -z "$GODOT_BIN" ]]; then
    if [[ -x "/c/Users/error/Desktop/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe" ]]; then
        GODOT_BIN="/c/Users/error/Desktop/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
    elif command -v godot >/dev/null 2>&1; then
        GODOT_BIN="$(command -v godot)"
    elif [[ -x "/c/Users/error/Desktop/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64.exe" ]]; then
        GODOT_BIN="/c/Users/error/Desktop/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64.exe"
    else
        echo "ERROR: Godot binary not found. Pass --godot /path/to/godot." >&2
        exit 1
    fi
fi

echo "==> Using Godot: $GODOT_BIN"

# Detect version + user-data dir
GODOT_VERSION_RAW="$("$GODOT_BIN" --version 2>&1 | head -n1)"
echo "==> Godot version: $GODOT_VERSION_RAW"
GODOT_VERSION="$(echo "$GODOT_VERSION_RAW" | grep -oE '[0-9]+\.[0-9]+(\.[0-9]+)?' | head -n1)"
if [[ -z "$GODOT_VERSION" ]]; then
    echo "ERROR: Could not parse Godot version from: $GODOT_VERSION_RAW" >&2
    exit 1
fi
echo "==> Resolved template version: $GODOT_VERSION"

if [[ -n "${APPDATA:-}" ]]; then
    USERDATA_DIR="$APPDATA/Godot"
else
    USERDATA_DIR="$HOME/.local/share/godot"
fi
TEMPLATES_DIR="$USERDATA_DIR/export_templates/$GODOT_VERSION.stable"
echo "==> Templates dir: $TEMPLATES_DIR"

# ---------------------------------------------------------------------------
# Step 1: download / verify the Android export template (.apk files)
# ---------------------------------------------------------------------------
if [[ -f "$TEMPLATES_DIR/android_release.apk" && -f "$TEMPLATES_DIR/android_debug.apk" ]]; then
    echo "==> Android template already installed — skipping download."
    ls -la "$TEMPLATES_DIR/android_release.apk" "$TEMPLATES_DIR/android_debug.apk"
else
    echo "==> Downloading Android export template (this can take a while)..."
    mkdir -p "$USERDATA_DIR"
    pushd "$USERDATA_DIR" >/dev/null
    "$GODOT_BIN" --headless --quit --download-android-template
    popd >/dev/null

    if [[ ! -f "$TEMPLATES_DIR/android_release.apk" ]] || [[ ! -f "$TEMPLATES_DIR/android_debug.apk" ]]; then
        echo "ERROR: Template install failed — files missing in $TEMPLATES_DIR" >&2
        echo "       Try opening Godot -> Editor -> Manage Export Templates -> Download" >&2
        exit 1
    fi
    echo "==> SUCCESS: Android template installed at $TEMPLATES_DIR"
    ls -la "$TEMPLATES_DIR/android_release.apk" "$TEMPLATES_DIR/android_debug.apk"
fi

# ---------------------------------------------------------------------------
# Step 2: extract the Gradle build template into <project>/android/build/
# ---------------------------------------------------------------------------
SOURCE_ZIP="$TEMPLATES_DIR/android_source.zip"
GRADLE_DIR="$PROJECT_ROOT/android/build"

if [[ ! -f "$SOURCE_ZIP" ]]; then
    echo "ERROR: $SOURCE_ZIP missing — cannot extract gradle build template." >&2
    exit 1
fi

if [[ -f "$GRADLE_DIR/build.gradle" && -f "$GRADLE_DIR/.gdignore" ]]; then
    echo "==> Gradle build template already present at $GRADLE_DIR — skipping extract."
else
    echo "==> Extracting gradle build template into $GRADLE_DIR"
    mkdir -p "$GRADLE_DIR"
    if command -v unzip >/dev/null 2>&1; then
        unzip -q -o "$SOURCE_ZIP" -d "$GRADLE_DIR"
    else
        python - "$SOURCE_ZIP" "$GRADLE_DIR" <<'PY'
import sys, zipfile, os
src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
with zipfile.ZipFile(src) as z:
    z.extractall(dst)
PY
    fi
    if [[ ! -f "$GRADLE_DIR/build.gradle" ]]; then
        echo "ERROR: extract failed — build.gradle not in $GRADLE_DIR" >&2
        exit 1
    fi
    # Mark build dir so the editor doesn't try to import its contents.
    : > "$GRADLE_DIR/.gdignore"
    echo "==> Gradle build template extracted + .gdignore written."
fi

# Godot 4.7 reads <project>/android/.build_version before exporting.
# It must contain the template identifier — Godot VERSION_FULL_CONFIG for
# the default template, or "<path> [<md5>]" for custom templates.
# VERSION_FULL_CONFIG = "<number>.<number>.<number>.<status>[.module]" — e.g.
# "4.7.2.stable". The --version CLI string includes the git hash (e.g.
# "4.7.2.stable.official.ed1daf0bf") which is GODOT_VERSION_FULL_BUILD, NOT
# what we need here.
PARENT_DIR="$(dirname "$GRADLE_DIR")"
NEEDS_WRITE=1
if [[ -f "$PARENT_DIR/.build_version" ]]; then
    EXISTING="$(tr -d '\r\n' < "$PARENT_DIR/.build_version")"
    # Accept exactly MAJOR.MINOR.PATCH.STATUS (e.g. "4.7.2.stable").
    # Reject anything with extra fields like ".official.<hash>".
    if [[ "$EXISTING" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.(stable|dev|beta|rc|alpha)([\.-].*)?$ ]]; then
        # Also reject if there are trailing extra fields beyond status
        if [[ "$EXISTING" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.(stable|dev|beta|rc|alpha)$ ]]; then
            NEEDS_WRITE=0
        fi
    fi
fi

if [[ $NEEDS_WRITE -eq 1 ]]; then
    echo "==> Writing template identifier to $PARENT_DIR/.build_version"
    # Reconstruct VERSION_FULL_CONFIG from the Godot binary's major.minor.patch
    # status fields. The first line of --version looks like:
    #   4.7.2.stable.official.ed1daf0bf
    # Take the first 4 dot-separated fields: "4.7.2.stable".
    VER_LINE="$("$GODOT_BIN" --version 2>&1 | head -n1 | tr -d '\r')"
    GODOT_VER_FULL="$(echo "$VER_LINE" | awk -F. '{ printf "%s.%s.%s.%s\n",$1,$2,$3,$4 }')"
    printf '%s\n' "$GODOT_VER_FULL" > "$PARENT_DIR/.build_version"
    echo "    identifier: $GODOT_VER_FULL (from '$VER_LINE')"
fi

exit 0