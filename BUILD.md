# THE UNCLE — Build & Release Guide

This document covers everything required to take the project from a clean
checkout to a signed Android App Bundle (AAB) ready to upload to the Google
Play Console — and back to a debug APK for fast device iteration.

---

## 1. Quick start

If you already have Godot 4.7.2, JDK 17, and the Android SDK installed:

```bash
# Build a debug APK and install it on a connected device:
bash scripts/build/build_android.sh

# Result:
#   build/the-uncle.apk
#   SHA256 fingerprint printed for upload verification
#   adb install command printed for sideloading
```

[PLACEHOLDER: screenshot of `bash scripts/build/build_android.sh` running to completion in Git Bash, with the build summary block at the end highlighted.]

That single command does six things, in order:

1. Installs the Godot Android export template (idempotent — skips if already present).
2. Sets up `JAVA_HOME`, `ANDROID_SDK_ROOT`, and `PATH`.
3. Generates a debug keystore if one isn't already at `~/.config/godot/keystore/debug.keystore`.
4. Regenerates launcher icons from `icon.svg` via `gen_icons.gd`.
5. Runs `godot --headless --export-release "Android"` to produce the APK.
6. Verifies the APK exists, prints its size and SHA-256, and prints the
   `adb install` command for the connected device.

---

## 2. Prerequisites

| Tool                | Version           | Notes                                           |
|---------------------|-------------------|-------------------------------------------------|
| Godot               | 4.7.2-stable      | Engine + console binary; matches `project.godot`|
| Java JDK            | 17                | Required by Godot's Gradle export                |
| Android SDK         | API 34 / target 34| Platform-tools + platforms;android-34            |
| OpenSSL / keytool   | any               | To generate / inspect keystores                 |
| Git                 | any               | Repo management + CI                            |
| adb                 | any               | Sideload + verify on-device                     |

### Where to install each one

| Tool     | Linux                                  | macOS                                  | Windows                                  |
|----------|----------------------------------------|----------------------------------------|------------------------------------------|
| Godot    | download `.zip`, put on `PATH`         | download `.zip`, put on `PATH`         | unzip to a stable folder (e.g. `C:\Godot`) |
| JDK 17   | `apt install openjdk-17-jdk`           | `brew install openjdk@17`              | `choco install temurin17`                |
| Android SDK | [commandlinetools](https://developer.android.com/studio) + `sdkmanager "platform-tools" "platforms;android-34"` | `brew install android-commandlinetools` then `sdkmanager` | Android Studio or `choco install android-sdk` |

Set `GODOT_BIN` in your shell to point at the engine binary, or pass
`--godot /path/to/godot` to the build script.

[PLACEHOLDER: annotated screenshot of `godot --version` and `java -version` both printing the expected versions.]

---

## 3. Detailed build steps

These are the same steps `build_android.sh` runs internally. Run them by
hand if you want a finer-grained loop (e.g. iterate on icons without
re-exporting).

### Step 1 — Install the Godot Android export template

```bash
bash scripts/build/install_android_template.sh
# or, with a non-default Godot binary:
bash scripts/build/install_android_template.sh --godot /path/to/godot
```

The installer downloads
`android_export_template.tpz` for `4.7.2-stable` from the Godot release
mirror into the user's editor profile (`~/.local/share/godot/...` on
Linux, `~/Library/Application Support/Godot/...` on macOS,
`%APPDATA%\Godot\...` on Windows) and unzips it in place. The script is
**idempotent** — it re-runs cleanly on every build and only re-downloads
when the version pin doesn't match.

[PLACEHOLDER: screenshot of the template installer output ending in "Android template installed (or already present)."]

### Step 2 — Set up Android environment + debug keystore

```bash
bash scripts/build/setup_android.sh
```

This script:

- Detects or exports `JAVA_HOME` (JDK 17) and `ANDROID_SDK_ROOT`.
- Adds `platform-tools/` and `cmdline-tools/latest/bin/` to `PATH`.
- Creates a debug keystore at `~/.config/godot/keystore/debug.keystore`
  (auto-generated, password `android`) if it isn't already there. This is
  the keystore used for `build_android.sh` debug builds and for local
  on-device testing.

[PLACEHOLDER: screenshot of `setup_android.sh` printing the JAVA_HOME and ANDROID_SDK_ROOT paths it picked up.]

### Step 3 — (Optional) regenerate launcher icons

```bash
godot --headless --path . --script scripts/build/gen_icons.gd
```

Reads `icon.svg`, rasterizes every size Google Play + Android 8+ adaptive
icons need, and writes them to `assets/icons/`. Skip this step by passing
`--skip-icons` to `build_android.sh` if the icon hasn't changed.

[PLACEHOLDER: screenshot of `gen_icons.gd` writing the 192, 512, 1024 and adaptive-foreground/background/monochrome PNGs.]

### Step 4 — Export the APK

```bash
godot --headless --export-release "Android" --path . build/the-uncle.apk
```

This is what `build_android.sh` runs under the hood. The export preset
"Android" lives in `export_presets.cfg` and reads keystore credentials
from `THE_UNCLE_KEYSTORE_*` environment variables (see §5 for signing a
Play Store AAB).

[PLACEHOLDER: screenshot of the Godot export log scrolling, ending with `build/the-uncle.apk` written.]

### Step 5 — Verify + install

```bash
# Verify
ls -la build/the-uncle.apk
sha256sum build/the-uncle.apk

# Sideload
adb install -r build/the-uncle.apk
```

`build_android.sh` does steps 1–5 in one shot.

---

## 4. The auto-template-installer

`scripts/build/install_android_template.sh` is what makes this repo buildable
on a fresh machine with **no manual Godot editor interaction**. Without it,
you'd have to open the Godot editor → Project → Manage Export Templates →
Download, every time you re-provision a CI runner or a new dev machine.

What it does:

1. Pins the template version to the Godot version in `project.godot`
   (`config/features` → `"4.7"`). The current pin is `4.7.2-stable`.
2. Reads the local editor profile path from the OS:
   - Linux:   `$HOME/.local/share/godot/export_templates/<ver>/`
   - macOS:   `$HOME/Library/Application Support/Godot/export_templates/<ver>/`
   - Windows: `%APPDATA%\Godot\export_templates\<ver>\`
3. Downloads the matching `android_export_template.tpz` from
   `https://github.com/godotengine/godot-builds/releases/download/<ver>/`
   if the destination folder doesn't already contain the expected files.
4. Unpacks in place. **Never** downloads again unless the version pin moves.

You can pre-warm the cache by running it once on a clean CI image; subsequent
runs are zero-network.

---

## 5. The auto-debug-keystore generation

`scripts/build/setup_android.sh` (called from `build_android.sh` step 2)
auto-generates a **debug keystore** at
`~/.config/godot/keystore/debug.keystore` if one is missing. The credentials
are:

```
alias:    androiddebugkey
storepw:  android
keypw:    android
```

This is the standard Android debug keystore contract — the same one Android
Studio creates. **It is fine for local installs and personal device
testing.** It is **not** valid for Play Store submission: Google rejects
AABs signed with the well-known debug keystore.

[PLACEHOLDER: screenshot of the keystore generation line, e.g. `keytool -genkey ...` running silently and producing `debug.keystore`.]

### Signing your own APK for Play Store

For a real Play Store submission you need a **production** keystore that you
keep outside the repo, with a 10000-day validity and a unique alias. The
process is one-time per project:

```bash
keytool -genkey -v \
  -keystore keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias theuncle
```

Put `keystore.jks` somewhere **outside the repo** (e.g. `~/secrets/the-uncle/`)
and set:

```bash
export THE_UNCLE_KEYSTORE_PATH="$HOME/secrets/the-uncle/keystore.jks"
export THE_UNCLE_KEYSTORE_PASSWORD="<store-pass>"
export THE_UNCLE_KEY_PASSWORD="<key-pass>"
export THE_UNCLE_KEY_ALIAS="theuncle"
```

The Godot Android exporter reads the keystore from the **absolute path** in
`THE_UNCLE_KEYSTORE_PATH`. The placeholder values inside `export_presets.cfg`
are placeholders only — the build pipeline (and CI) override them at export
time. **Never commit the keystore or its passwords.** They are already
excluded by `.gitignore`.

For Windows PowerShell:

```powershell
$env:THE_UNCLE_KEYSTORE_PATH = "C:\secrets\the-uncle\keystore.jks"
$env:THE_UNCLE_KEYSTORE_PASSWORD = "<store-pass>"
$env:THE_UNCLE_KEY_PASSWORD     = "<key-pass>"
$env:THE_UNCLE_KEY_ALIAS        = "theuncle"
```

---

## 6. CI/CD

`.github/workflows/godot-export.yml` runs on every push to `main`, every
PR targeting `main`, and on manual `workflow_dispatch`:

1. Installs Godot 4.7.2-stable (cached at `/opt/godot/Godot` keyed by
   `$GODOT_VERSION`).
2. Runs a headless import (`--import` with `--quit` fallback) as a smoke
   test — catches parse errors and missing resources before the slower
   export step.
3. Restores the keystore from the `KEYSTORE_BASE64` GitHub secret.
4. Bumps the patch version (`scripts/build/version.gd --bump patch`) so
   each CI build has a fresh, monotonically increasing `version/code`.
5. Regenerates launcher icons.
6. Exports the signed AAB via `scripts/build/build.sh --skip-version`.
7. Uploads `build/*.aab` as a workflow artifact (`the-uncle-aab`, retained
   14 days).
8. Uploads Godot log files as a separate artifact (`godot-export-logs`,
   retained 3 days).

[PLACEHOLDER: screenshot of a green GitHub Actions run with the `Export AAB` job checked.]

### Required GitHub secrets

| Secret                      | Description                          |
|-----------------------------|--------------------------------------|
| `KEYSTORE_BASE64`           | Base64 of the production keystore JKS |
| `KEYSTORE_PASSWORD`         | Store password                       |
| `KEY_PASSWORD`              | Key password                         |
| `KEY_ALIAS`                 | Alias (default `theuncle`)           |

Generate `KEYSTORE_BASE64` with `base64 -w 0 keystore.jks` and paste the
output as the secret value. The workflow decodes it to `/tmp/secrets/keystore.jks`,
exports the `THE_UNCLE_*` env vars, and invokes the build.

### Optional: trigger a one-off build

From the GitHub UI: **Actions** tab → `godot-export` → **Run workflow**.
Useful for a Play Store release candidate without pushing a commit.

---

## 7. Versioning

`version.txt` is the single source of truth. Format: `MAJOR.MINOR.PATCH`.

```text
1.0.0
```

`scripts/build/version.gd` propagates the version to:

- `project.godot` → `config/version`
- `export_presets.cfg` → `version/code` (Play Store monotonic int) and
  `version/name` (display string)

`version/code` is computed as `MAJOR*10000 + MINOR*100 + PATCH`, which keeps
it monotonic and Play-Store-safe.

| Bump        | When                                 | Result             |
|-------------|--------------------------------------|--------------------|
| `patch`     | Every routine release                | `1.0.0` → `1.0.1`  |
| `feature`   | New chapter / new mechanic           | `1.0.1` → `1.1.0`  |
| `breaking`  | Save format change, drop legacy data | `1.1.0` → `2.0.0`  |

```bash
godot --headless --script scripts/build/version.gd            # patch bump
godot --headless --script scripts/build/version.gd --bump feature
godot --headless --script scripts/build/version.gd --get      # print current
godot --headless --script scripts/build/version.gd --set 2.3.4
```

---

## 8. Icons

`icon.svg` is the master artwork. `scripts/build/gen_icons.gd` rasterizes it
into every size Google Play expects:

| File                                         | Use                                |
|----------------------------------------------|------------------------------------|
| `assets/icons/main_192x192.png`              | Legacy launcher icon               |
| `assets/icons/main_512x512.png`              | Play store hi-res marketing asset  |
| `assets/icons/main_1024x1024.png`            | Master hi-res export               |
| `assets/icons/adaptive_foreground_432x432.png` | Android 8+ adaptive foreground   |
| `assets/icons/adaptive_background_432x432.png` | Solid backdrop tile (dark plum)  |
| `assets/icons/adaptive_monochrome_432x432.png` | Themed icon (white silhouette)  |

```bash
godot --headless --script scripts/build/gen_icons.gd
```

---

## 9. Troubleshooting

### "godot: command not found"

Either install Godot and put it on `PATH`, or pass
`--godot /full/path/to/godot` to `build_android.sh`.

### "ERROR: Could not install Android export template"

Check outbound network access — the template is downloaded from
`github.com/godotengine/godot-builds/releases`. On a corporate network, set
`HTTPS_PROXY` before running the installer.

### "Unable to find Java runtime" or `JAVA_HOME not set`

JDK 17 is required. `setup_android.sh` tries to find it on the standard
search paths, but if you installed somewhere exotic, export `JAVA_HOME`
manually:

```bash
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
```

### "BUILD FAILED: package androidx... not found"

The Android SDK is missing `platforms;android-34`. Install it via
`sdkmanager "platforms;android-34"`.

### `adb install -r build/the-uncle.apk` fails with `INSTALL_FAILED_UPDATE_INCOMPATIBLE`

Your previously installed APK was signed with a different keystore
(probably the auto-generated debug one). Uninstall first:

```bash
adb uninstall com.theuncle.game
adb install -r build/the-uncle.apk
```

### `godot --headless --export-release "Android"` hangs at "Building Android..."

Either `JAVA_HOME` is missing (set it), or the Android Gradle plugin needs
network access on first run to download the AndroidX dependencies. After the
first successful build, subsequent exports are fast and offline.

### "Parser Error: Couldn't find class ..."

You almost certainly have a `class_name X` somewhere that collides with an
autoload or another `class_name`. Run the headless import (`--headless
--quit --path .`) to surface the exact line.

### CI: "Upload AAB" step fails with `if-no-files-found: error`

The build step before it produced no `.aab`. Check the **Export signed AAB**
step's log — usually it's a missing keystore secret or a Gradle build
failure. The `godot-export-logs` artifact has the Godot-side log.

---

## 10. Submission checklist

Before uploading to the Play Console, confirm:

- [ ] `version/code` increased from previous submission (Play rejects duplicates)
- [ ] AAB was signed with the **same production keystore** as the prior published build
- [ ] `targetSdk` / `minSdk` in `export_presets.cfg` match the Play Console form
- [ ] Privacy policy URL is filled in `STORE_ASSETS.md` and the Play Console
- [ ] Data safety form answers are accurate (this game stores no personal data;
      it does read/write a local save file under `user://`)
- [ ] Store listing graphics and screenshots exist (see `STORE_ASSETS.md`)
- [ ] Content rating questionnaire filled in (PEGI / ESRB)

Once everything above is green, the build is **ready for Play Store submission**.