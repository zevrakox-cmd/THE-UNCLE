#!/usr/bin/env bash
# THE UNCLE — Android environment setup (bash / Git Bash).
#
# - Detects Godot, Android SDK, JDK, and adb on PATH.
# - Exports ANDROID_SDK_ROOT / ANDROID_HOME / JAVA_HOME for the current shell.
# - Generates a debug keystore (idempotent) and places it where Godot
#   resolves `user://` for this project.
# - Updates export_presets.cfg to point at that keystore.
#
# Source it (don't execute) to inherit the env vars:
#     source ./tools/build/setup_android.sh
# Or run it standalone — it will print a summary.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
PRESETS_FILE="$PROJECT_ROOT/export_presets.cfg"
VERSION_FILE="$PROJECT_ROOT/tools/build/.android_version"

# ---------- Helpers ----------
log() { echo "[setup] $*"; }
warn() { echo "[setup] WARN: $*" >&2; }
fail() { echo "[setup] ERROR: $*" >&2; exit 1; }

write_version() {
    cat > "$VERSION_FILE" <<EOF
godot=${GODOT_BIN:-}
sdk=${ANDROID_SDK_ROOT:-}
jdk=${JAVA_HOME:-}
keystore=${KEYSTORE_ABS:-}
userdata=${USERDATA_DIR:-}
generated_at=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
EOF
}

# ---------- 1. Resolve Godot ----------
if [[ -z "${GODOT_BIN:-}" ]]; then
    if [[ -x "/c/Users/error/Desktop/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe" ]]; then
        GODOT_BIN="/c/Users/error/Desktop/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
    elif command -v godot >/dev/null 2>&1; then
        GODOT_BIN="$(command -v godot)"
    else
        fail "Godot not found. Set GODOT_BIN or place godot on PATH."
    fi
fi
log "Godot: $GODOT_BIN"
GODOT_VERSION_RAW="$("$GODOT_BIN" --version 2>&1 | head -n1)"
log "Godot version: $GODOT_VERSION_RAW"

# ---------- 2. Resolve user-data dir ----------
if [[ -n "${APPDATA:-}" ]]; then
    USERDATA_DIR="$APPDATA/Godot"
else
    USERDATA_DIR="$HOME/.local/share/godot"
fi
log "User-data dir: $USERDATA_DIR"

# ---------- 3. Resolve Android SDK ----------
detect_sdk() {
    if [[ -n "${ANDROID_SDK_ROOT:-}" ]] && [[ -d "${ANDROID_SDK_ROOT}" ]]; then
        echo "$ANDROID_SDK_ROOT"; return 0
    fi
    if [[ -n "${ANDROID_HOME:-}" ]] && [[ -d "${ANDROID_HOME}" ]]; then
        echo "$ANDROID_HOME"; return 0
    fi
    # Common candidates
    local cands=(
        "/c/Users/error/AppData/Local/Android/Sdk"
        "$HOME/AppData/Local/Android/Sdk"
        "/c/Android/Sdk"
        "$HOME/Library/Android/sdk"
        "$HOME/Android/Sdk"
        "/opt/android-sdk"
        "/usr/lib/android-sdk"
    )
    for c in "${cands[@]}"; do
        if [[ -d "$c/platform-tools" ]]; then
            echo "$c"; return 0
        fi
    done
    return 1
}

if SDK="$(detect_sdk)"; then
    export ANDROID_SDK_ROOT="$SDK"
    export ANDROID_HOME="$SDK"
    log "Android SDK: $SDK"
    if [[ ! -d "$SDK/platforms" ]] || [[ ! -d "$SDK/build-tools" ]]; then
        warn "Android SDK found but missing platforms/ or build-tools/. Run SDK Manager."
    fi
else
    warn "Android SDK not found."
    cat >&2 <<'EOF'

  Install Android command-line tools to get sdkmanager, then run:
      sdkmanager "platform-tools" "platforms;android-34" "build-tools;34.0.0"

  Download: https://developer.android.com/studio#command-line-tools-only
EOF
fi

# ---------- 4. Resolve JDK + keytool ----------
detect_java() {
    if [[ -n "${JAVA_HOME:-}" ]] && [[ -x "${JAVA_HOME}/bin/keytool" ]]; then
        echo "$JAVA_HOME"; return 0
    fi
    if command -v keytool >/dev/null 2>&1; then
        local k; k="$(command -v keytool)"
        # Resolve symlink and walk up to JAVA_HOME (bin/..)
        local resolved; resolved="$(cd "$(dirname "$k")/.." && pwd)"
        echo "$resolved"; return 0
    fi
    local cands=(
        "/c/Users/error/AppData/Local/jdk17/jdk-17.0.2"
        "/c/Program Files/Microsoft/jdk-17"
        "/c/Program Files/Eclipse Adoptium/jdk-17.0.10.7-hotspot"
        "/c/Program Files/Java/jdk-17"
        "/usr/lib/jvm/java-17-openjdk-amd64"
    )
    for c in "${cands[@]}"; do
        if [[ -x "$c/bin/keytool.exe" ]] || [[ -x "$c/bin/keytool" ]]; then
            echo "$c"; return 0
        fi
    done
    return 1
}

if JDK="$(detect_java)"; then
    export JAVA_HOME="$JDK"
    # Prepend JDK bin + SDK tools to PATH for this session
    PATH="$JDK/bin:$PATH"
    if [[ -n "${ANDROID_SDK_ROOT:-}" ]]; then
        PATH="$ANDROID_SDK_ROOT/platform-tools:$ANDROID_SDK_ROOT/cmdline-tools/latest/bin:$ANDROID_SDK_ROOT/build-tools/34.0.0:$PATH"
    fi
    export PATH
    log "JDK (keytool): $JDK"
else
    warn "JDK / keytool not found on PATH or in common install dirs."
    cat >&2 <<'EOF'

  Install JDK 17 (Android Studio ships one):
      https://developer.android.com/studio
  Or set JAVA_HOME to an existing JDK 17 installation.
EOF
fi

# ---------- 4b. Resolve JDK for Gradle (must be JDK 17 or 21) ----------
detect_java_for_gradle() {
    # Godot's gradle wrapper (currently 8.11.1) requires JDK 17 or 21.
    # JDK 25+ is not supported. Prefer a JDK 17/21 if we have one.
    if [[ -n "${GRADLE_JAVA_HOME:-}" ]] && [[ -x "${GRADLE_JAVA_HOME}/bin/java" ]]; then
        echo "$GRADLE_JAVA_HOME"; return 0
    fi
    local cands=(
        "/c/Users/error/AppData/Local/jdk17/jdk-17.0.2"
        "/c/Program Files/Microsoft/jdk-17"
        "/c/Program Files/Eclipse Adoptium/jdk-17.0.10.7-hotspot"
        "/c/Program Files/Java/jdk-17"
        "/usr/lib/jvm/java-17-openjdk-amd64"
        "$JAVA_HOME"  # fall back to whatever we found for keytool
    )
    for c in "${cands[@]}"; do
        if [[ -x "$c/bin/java.exe" ]] || [[ -x "$c/bin/java" ]]; then
            # Confirm it's actually 17 or 21 (or older but >=11)
            local vout; vout="$("$c/bin/java" -version 2>&1 | head -n1 | sed -E 's/.*"([0-9]+)\.([0-9]+).*/\1.\2/')"
            local major="${vout%%.*}"
            if [[ "$major" =~ ^[0-9]+$ ]] && [[ "$major" -ge 11 ]] && [[ "$major" -le 21 ]]; then
                echo "$c"; return 0
            fi
        fi
    done
    return 1
}

if GRADLE_JDK="$(detect_java_for_gradle)"; then
    export GRADLE_JAVA_HOME="$GRADLE_JDK"
    # Write a per-project gradle.properties override so the Gradle daemon
    # picks the right JVM even when JAVA_HOME isn't propagated cleanly.
    # Use a Windows-native path because Gradle rejects POSIX-style paths.
    GRADLE_JDK_WIN="$GRADLE_JDK"
    if command -v cygpath >/dev/null 2>&1; then
        GRADLE_JDK_WIN="$(cygpath -w "$GRADLE_JDK")"
    elif [[ "$GRADLE_JDK" == /c/* ]]; then
        GRADLE_JDK_WIN="C:${GRADLE_JDK#/c}"
        GRADLE_JDK_WIN="${GRADLE_JDK_WIN//\//\\}"
    fi
    # Gradle treats '\' as an escape character in properties files.
    # Double every backslash so the on-disk path is preserved.
    GRADLE_JDK_PROPS="${GRADLE_JDK_WIN//\\/\\\\}"
    GRADLE_PROPS="$PROJECT_ROOT/android/build/gradle.properties"
    if [[ -f "$GRADLE_PROPS" ]]; then
        # Strip existing org.gradle.java.home line(s) and append ours.
        TMP_GRADLE_PROPS="$(mktemp)"
        grep -v '^org\.gradle\.java\.home=' "$GRADLE_PROPS" > "$TMP_GRADLE_PROPS" || true
        echo "" >> "$TMP_GRADLE_PROPS"
        echo "# Pinned by tools/build/setup_android.sh on $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$TMP_GRADLE_PROPS"
        echo "org.gradle.java.home=$GRADLE_JDK_PROPS" >> "$TMP_GRADLE_PROPS"
        mv "$TMP_GRADLE_PROPS" "$GRADLE_PROPS"
        log "Pinned Gradle JDK via gradle.properties -> $GRADLE_JDK_WIN"
    fi
    log "Gradle JDK: $GRADLE_JDK_WIN"
else
    warn "No JDK 11-21 found for Gradle. Gradle 8.11.1 needs JDK 17 or 21."
    warn "JDK 25 (the Android Studio JBR) is too new and will fail with"
    warn "'Unsupported class file major version 69'."
fi

# ---------- 5. Generate debug keystore ----------
KEYSTORE_ABS="$USERDATA_DIR/keystores/debug.keystore"
PROJ_USERDATA="$USERDATA_DIR/app_userdata/The Uncle"
PROJ_KEYSTORE="$PROJ_USERDATA/debug.keystore"

if [[ ! -f "$KEYSTORE_ABS" ]]; then
    if ! command -v keytool >/dev/null 2>&1; then
        fail "keytool not found — cannot generate debug keystore. Install JDK 17 and re-run."
    fi
    log "Generating debug keystore at $KEYSTORE_ABS"
    mkdir -p "$(dirname "$KEYSTORE_ABS")"
    keytool -genkey \
        -keystore "$KEYSTORE_ABS" \
        -storepass android \
        -keypass android \
        -alias androiddebugkey \
        -dname "CN=Android Debug,O=Android,C=US" \
        -keyalg RSA \
        -validity 10000
else
    log "Debug keystore already present: $KEYSTORE_ABS"
fi

# Copy keystore into the project's user:// dir (Godot resolves `user://`
# to %APPDATA%/Godot/app_userdata/<project_name>/).
mkdir -p "$PROJ_USERDATA"
if command -v cp >/dev/null 2>&1; then
    cp -f "$KEYSTORE_ABS" "$PROJ_KEYSTORE"
else
    cat "$KEYSTORE_ABS" > "$PROJ_KEYSTORE"
fi
log "Project keystore copy: $PROJ_KEYSTORE"

# ---------- 6. Patch export_presets.cfg ----------
if [[ -f "$PRESETS_FILE" ]]; then
    log "Patching $PRESETS_FILE with keystore paths"
    # Python is broadly available on Windows; use it for safe in-place edit.
    if command -v python >/dev/null 2>&1; then
        python - "$PRESETS_FILE" <<'PY'
import sys, re
p = sys.argv[1]
with open(p, 'r', encoding='utf-8') as f:
    text = f.read()
repl = {
    'package/keystore=':                  'package/keystore="user://debug.keystore"\npackage/keystore_release=',
    'package/keystore_password=':         'package/keystore_password="android"',
    'package/key_password=':              'package/key_password="android"',
    'package/key_alias=':                 'package/key_alias="androiddebugkey"',
}
# Only run replacement if 'package/keystore=' line exists and is still a real key
new = text
def fix_keyalias(m):
    return 'package/key_alias="androiddebugkey"'
new = re.sub(r'^package/key_alias=.*$', fix_keyalias, new, flags=re.M)
def fix_keypass(m):
    return 'package/key_password="android"'
new = re.sub(r'^package/key_password=.*$', fix_keypass, new, flags=re.M)
def fix_storepass(m):
    return 'package/keystore_password="android"'
new = re.sub(r'^package/keystore_password=.*$', fix_storepass, new, flags=re.M)
def fix_keystore(m):
    return 'package/keystore="user://debug.keystore"'
new = re.sub(r'^package/keystore=.*$', fix_keystore, new, flags=re.M)
# Godot 4.7+ keys (used by sign_apk)
def fix_kdebug(m):
    return 'keystore/debug="user://debug.keystore"'
new = re.sub(r'^keystore/debug=.*$', fix_kdebug, new, flags=re.M)
def fix_kdebug_user(m):
    return 'keystore/debug_user="androiddebugkey"'
new = re.sub(r'^keystore/debug_user=.*$', fix_kdebug_user, new, flags=re.M)
def fix_kdebug_pass(m):
    return 'keystore/debug_password="android"'
new = re.sub(r'^keystore/debug_password=.*$', fix_kdebug_pass, new, flags=re.M)
if new != text:
    with open(p, 'w', encoding='utf-8') as f:
        f.write(new)
    print("  patched.")
else:
    print("  already up to date.")
PY
    else
        warn "python not available — skipping automated export_presets.cfg edit."
        warn "Ensure package/keystore points at a valid keystore."
    fi
else
    warn "export_presets.cfg not found at $PRESETS_FILE"
fi

# ---------- 7. Summary ----------
cat <<EOF

================ ANDROID BUILD ENVIRONMENT ================
Godot binary    : $GODOT_BIN
Godot version   : $GODOT_VERSION_RAW
User-data dir   : $USERDATA_DIR
Android SDK     : ${ANDROID_SDK_ROOT:-NOT FOUND}
JDK / keytool   : ${JAVA_HOME:-NOT FOUND}
Debug keystore  : $KEYSTORE_ABS
Project keystore: $PROJ_KEYSTORE

Run the export with:
    $GODOT_BIN --headless --export-release "Android" --path "$PROJECT_ROOT"

Or use the build script:
    bash $PROJECT_ROOT/tools/build/build_android.sh
============================================================
EOF

write_version
log "Wrote $VERSION_FILE"