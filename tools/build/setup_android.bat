@echo off
REM THE UNCLE - Android environment setup (Windows).
REM
REM - Detects Godot, Android SDK, JDK, and adb on PATH.
REM - Sets ANDROID_SDK_ROOT / ANDROID_HOME / JAVA_HOME for the current shell.
REM - Generates a debug keystore (idempotent) and places it where Godot
REM   resolves `user://` for this project.
REM - Updates export_presets.cfg to point at that keystore.
REM
REM Usage:
REM     tools\build\setup_android.bat

setlocal EnableDelayedExpansion

set "SCRIPT_DIR=%~dp0"
set "PROJECT_ROOT=%SCRIPT_DIR%..\.."
set "PRESETS_FILE=%PROJECT_ROOT%\export_presets.cfg"
set "VERSION_FILE=%SCRIPT_DIR%.android_version"

REM ---------- 1. Resolve Godot ----------
if "%GODOT_BIN%"=="" (
    if exist "C:\Users\error\Desktop\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" (
        set "GODOT_BIN=C:\Users\error\Desktop\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe"
    ) else (
        echo [setup] ERROR: Godot not found. Set GODOT_BIN or place godot on PATH.
        exit /b 1
    )
)
echo [setup] Godot: %GODOT_BIN%
for /f "delims=" %%v in ('"%GODOT_BIN%" --version 2^>^&1') do (
    set "GODOT_VERSION_RAW=%%v"
    goto :got_ver
)
:got_ver
echo [setup] Godot version: %GODOT_VERSION_RAW%

REM ---------- 2. Resolve user-data dir ----------
if "%APPDATA%"=="" (
    echo [setup] ERROR: %%APPDATA%% not set.
    exit /b 1
)
set "USERDATA_DIR=%APPDATA%\Godot"
echo [setup] User-data dir: %USERDATA_DIR%

REM ---------- 3. Resolve Android SDK ----------
set "SDK="
if not "%ANDROID_SDK_ROOT%"=="" if exist "%ANDROID_SDK_ROOT%\platform-tools" set "SDK=%ANDROID_SDK_ROOT%"
if "%SDK%"=="" if not "%ANDROID_HOME%"=="" if exist "%ANDROID_HOME%\platform-tools" set "SDK=%ANDROID_HOME%"
if "%SDK%"=="" if exist "%USERPROFILE%\AppData\Local\Android\Sdk\platform-tools" set "SDK=%USERPROFILE%\AppData\Local\Android\Sdk"
if "%SDK%"=="" if exist "C:\Android\Sdk\platform-tools" set "SDK=C:\Android\Sdk"
if not "%SDK%"=="" goto :sdk_ok

echo [setup] WARN: Android SDK not found.
echo.
echo   Install Android command-line tools, then run:
echo       sdkmanager "platform-tools" "platforms;android-34" "build-tools;34.0.0"
echo.
echo   Download: https://developer.android.com/studio#command-line-tools-only
echo.
goto :sdk_skip
:sdk_ok
set "ANDROID_SDK_ROOT=%SDK%"
set "ANDROID_HOME=%SDK%"
echo [setup] Android SDK: %SDK%
:sdk_skip

REM ---------- 4. Resolve JDK + keytool ----------
set "JDK="
if not "%JAVA_HOME%"=="" if exist "%JAVA_HOME%\bin\keytool.exe" set "JDK=%JAVA_HOME%"
where keytool >nul 2>nul
if "%JDK%"=="" if not errorlevel 1 (
    for /f "delims=" %%k in ('where keytool') do (
        for %%d in ("%%~dpk.") do set "JDK=%%~dpd"
        goto :jdk_ok
    )
)
if "%JDK%"=="" if exist "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" set "JDK=C:\Program Files\Android\Android Studio\jbr"
if "%JDK%"=="" if exist "C:\Program Files\Java\jdk-17\bin\keytool.exe" set "JDK=C:\Program Files\Java\jdk-17"
if not "%JDK%"=="" goto :jdk_ok

echo [setup] WARN: JDK / keytool not found.
echo.
echo   Install JDK 17 (Android Studio ships one):
echo       https://developer.android.com/studio
echo.
goto :jdk_skip
:jdk_ok
set "JAVA_HOME=%JDK%"
set "PATH=%JDK%\bin;%PATH%"
if not "%ANDROID_SDK_ROOT%"=="" set "PATH=%ANDROID_SDK_ROOT%\platform-tools;%ANDROID_SDK_ROOT%\cmdline-tools\latest\bin;%PATH%"
echo [setup] JDK (keytool): %JDK%
:jdk_skip

REM ---------- 4b. Resolve JDK for Gradle (must be JDK 17 or 21) ----------
set "GRADLE_JDK="
if not "%GRADLE_JAVA_HOME%"=="" if exist "%GRADLE_JAVA_HOME%\bin\java.exe" set "GRADLE_JDK=%GRADLE_JAVA_HOME%"
if "%GRADLE_JDK%"=="" if exist "C:\Users\error\AppData\Local\jdk17\jdk-17.0.2\bin\java.exe" set "GRADLE_JDK=C:\Users\error\AppData\Local\jdk17\jdk-17.0.2"
if "%GRADLE_JDK%"=="" if exist "C:\Program Files\Microsoft\jdk-17\bin\java.exe" set "GRADLE_JDK=C:\Program Files\Microsoft\jdk-17"
if "%GRADLE_JDK%"=="" if exist "C:\Program Files\Eclipse Adoptium\jdk-17.0.10.7-hotspot\bin\java.exe" set "GRADLE_JDK=C:\Program Files\Eclipse Adoptium\jdk-17.0.10.7-hotspot"
if "%GRADLE_JDK%"=="" if exist "C:\Program Files\Java\jdk-17\bin\java.exe" set "GRADLE_JDK=C:\Program Files\Java\jdk-17"
if "%GRADLE_JDK%"=="" if not "%JDK%"=="" set "GRADLE_JDK=%JDK%"

if not "%GRADLE_JDK%"=="" goto :gradle_jdk_ok

echo [setup] WARN: No suitable JDK found for Gradle. Gradle 8.11.1 needs JDK 17 or 21.
echo [setup]        JDK 25 (Android Studio JBR) is too new and will fail with
echo [setup]        "Unsupported class file major version 69".
goto :gradle_jdk_skip

:gradle_jdk_ok
set "GRADLE_JAVA_HOME=%GRADLE_JDK%"
echo [setup] Gradle JDK: %GRADLE_JDK%

set "GRADLE_PROPS=%PROJECT_ROOT%\android\build\gradle.properties"
if exist "%GRADLE_PROPS%" (
    REM Strip existing org.gradle.java.home line(s), then append ours.
    REM Backslashes must be doubled — Gradle treats single '\' as escape.
    findstr /v /b "org.gradle.java.home=" "%GRADLE_PROPS%" > "%GRADLE_PROPS%.tmp" 2>nul
    >> "%GRADLE_PROPS%.tmp" echo.
    >> "%GRADLE_PROPS%.tmp" echo # Pinned by tools\build\setup_android.bat
    REM Use cmd variable substitution to double every backslash.
    set "GRADLE_JDK_PROPS=%GRADLE_JDK:\=\\%"
    >> "%GRADLE_PROPS%.tmp" echo org.gradle.java.home=%GRADLE_JDK_PROPS%
    move /y "%GRADLE_PROPS%.tmp" "%GRADLE_PROPS%" >nul
    echo [setup] Pinned Gradle JDK via gradle.properties -^> %GRADLE_JDK%
)
:gradle_jdk_skip

REM ---------- 5. Generate debug keystore ----------
set "KEYSTORE_ABS=%USERDATA_DIR%\keystores\debug.keystore"
set "PROJ_USERDATA=%USERDATA_DIR%\app_userdata\The Uncle"
set "PROJ_KEYSTORE=%PROJ_USERDATA%\debug.keystore"

if not exist "%KEYSTORE_ABS%" (
    where keytool >nul 2>nul
    if errorlevel 1 (
        echo [setup] ERROR: keytool not found - cannot generate debug keystore.
        exit /b 1
    )
    echo [setup] Generating debug keystore at %KEYSTORE_ABS%
    if not exist "%USERDATA_DIR%\keystores" mkdir "%USERDATA_DIR%\keystores"
    keytool -genkey -keystore "%KEYSTORE_ABS%" -storepass android -keypass android ^
        -alias androiddebugkey -dname "CN=Android Debug,O=Android,C=US" ^
        -keyalg RSA -validity 10000
) else (
    echo [setup] Debug keystore already present: %KEYSTORE_ABS%
)

if not exist "%PROJ_USERDATA%" mkdir "%PROJ_USERDATA%"
copy /Y "%KEYSTORE_ABS%" "%PROJ_KEYSTORE%" >nul
echo [setup] Project keystore copy: %PROJ_KEYSTORE%

REM ---------- 6. Patch export_presets.cfg ----------
if exist "%PRESETS_FILE%" (
    echo [setup] Patching %PRESETS_FILE% with keystore paths
    REM Use a tiny inline PowerShell replacement for safe in-place edit.
    powershell -NoProfile -Command ^
        "$p = '%PRESETS_FILE%';" ^
        "$lines = Get-Content $p;" ^
        "$out = foreach ($l in $lines) {" ^
        "  if ($l -match '^package/keystore=') { 'package/keystore=\"user://debug.keystore\"' }" ^
        "  elseif ($l -match '^package/keystore_password=') { 'package/keystore_password=\"android\"' }" ^
        "  elseif ($l -match '^package/key_password=') { 'package/key_password=\"android\"' }" ^
        "  elseif ($l -match '^package/key_alias=') { 'package/key_alias=\"androiddebugkey\"' }" ^
        "  elseif ($l -match '^keystore/debug=') { 'keystore/debug=\"user://debug.keystore\"' }" ^
        "  elseif ($l -match '^keystore/debug_user=') { 'keystore/debug_user=\"androiddebugkey\"' }" ^
        "  elseif ($l -match '^keystore/debug_password=') { 'keystore/debug_password=\"android\"' }" ^
        "  else { $l }" ^
        "};" ^
        "Set-Content -Path $p -Value $out -Encoding UTF8"
) else (
    echo [setup] WARN: export_presets.cfg not found at %PRESETS_FILE%
)

REM ---------- 7. Summary ----------
echo.
echo ================ ANDROID BUILD ENVIRONMENT ================
echo Godot binary    : %GODOT_BIN%
echo Godot version   : %GODOT_VERSION_RAW%
echo User-data dir   : %USERDATA_DIR%
echo Android SDK     : %ANDROID_SDK_ROOT%NOT FOUND
echo JDK / keytool   : %JAVA_HOME%NOT FOUND
echo Debug keystore  : %KEYSTORE_ABS%
echo Project keystore: %PROJ_KEYSTORE%
echo.
echo Run the export with:
echo     "%GODOT_BIN%" --headless --export-release "Android" --path "%PROJECT_ROOT%"
echo.
echo Or use the build script:
echo     tools\build\build_android.bat
echo ============================================================

REM ---------- Write version file ----------
> "%VERSION_FILE%" echo godot=%GODOT_BIN%
>>"%VERSION_FILE%" echo sdk=%ANDROID_SDK_ROOT%
>>"%VERSION_FILE%" echo jdk=%JAVA_HOME%
>>"%VERSION_FILE%" echo keystore=%KEYSTORE_ABS%
>>"%VERSION_FILE%" echo userdata=%USERDATA_DIR%
echo [setup] Wrote %VERSION_FILE%