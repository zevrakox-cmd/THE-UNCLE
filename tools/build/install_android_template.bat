@echo off
REM THE UNCLE - Android export-template installer (Windows).
REM
REM 1. Downloads the official Godot Android export template via the built-in
REM    --download-android-template command.
REM 2. Extracts the Gradle build template (android_source.zip) into the
REM    project's `android\build\` directory - Godot 4.7 needs this to build.
REM    Idempotent on both steps.
REM
REM Usage:
REM   tools\build\install_android_template.bat [--godot path\to\godot.exe]
REM                                               [--project path\to\project]

setlocal EnableDelayedExpansion

set "SCRIPT_DIR=%~dp0"
set "PROJECT_ROOT=%SCRIPT_DIR%..\.."

set "GODOT_BIN="
:parse_args
if "%~1"=="" goto after_parse
if /I "%~1"=="--godot" (
    set "GODOT_BIN=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--project" (
    set "PROJECT_ROOT=%~2"
    shift
    shift
    goto parse_args
)
echo Unknown arg: %~1
exit /b 2

:after_parse
if "%GODOT_BIN%"=="" (
    if exist "C:\Users\error\Desktop\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe" (
        set "GODOT_BIN=C:\Users\error\Desktop\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe"
    ) else (
        echo ERROR: Godot binary not found. Pass --godot C:\path\to\godot.exe.
        exit /b 1
    )
)

echo ==^> Using Godot: %GODOT_BIN%

REM Capture version line
for /f "delims=" %%v in ('"%GODOT_BIN%" --version 2^>^&1') do (
    set "GODOT_VERSION_RAW=%%v"
    goto :got_version
)
:got_version
echo ==^> Godot version: %GODOT_VERSION_RAW%

REM Parse e.g. "4.7.2.stable.official.ed1daf0bf" -^> "4.7.2"
for /f "tokens=1-3 delims=." %%a in ("%GODOT_VERSION_RAW%") do (
    set "GODOT_VERSION=%%a.%%b.%%c"
)
echo ==^> Resolved template version: %GODOT_VERSION%

if "%APPDATA%"=="" (
    echo ERROR: %%APPDATA%% not set.
    exit /b 1
)
set "USERDATA_DIR=%APPDATA%\Godot"
set "TEMPLATES_DIR=%USERDATA_DIR%\export_templates\%GODOT_VERSION%.stable"
echo ==^> Templates dir: %TEMPLATES_DIR%

REM ---------------------------------------------------------------------------
REM Step 1: download / verify the Android export template (.apk files)
REM ---------------------------------------------------------------------------
if exist "%TEMPLATES_DIR%\android_release.apk" if exist "%TEMPLATES_DIR%\android_debug.apk" (
    echo ==^> Android template already installed - skipping download.
    dir "%TEMPLATES_DIR%\android_release.apk" "%TEMPLATES_DIR%\android_debug.apk"
    goto :step2
)

echo ==^> Downloading Android export template ^(this can take a while^)...
if not exist "%USERDATA_DIR%" mkdir "%USERDATA_DIR%"
cd /d "%USERDATA_DIR%"
"%GODOT_BIN%" --headless --quit --download-android-template
cd /d "%PROJECT_ROOT%"

if not exist "%TEMPLATES_DIR%\android_release.apk" goto :dl_fail
if not exist "%TEMPLATES_DIR%\android_debug.apk" goto :dl_fail
echo ==^> SUCCESS: Android template installed at %TEMPLATES_DIR%
dir "%TEMPLATES_DIR%\android_release.apk" "%TEMPLATES_DIR%\android_debug.apk"
goto :step2

:dl_fail
echo ERROR: Template install failed - files missing in %TEMPLATES_DIR%
echo        Try opening Godot -^> Editor -^> Manage Export Templates -^> Download
exit /b 1

REM ---------------------------------------------------------------------------
REM Step 2: extract the Gradle build template into <project>\android\build\
REM ---------------------------------------------------------------------------
:step2
set "SOURCE_ZIP=%TEMPLATES_DIR%\android_source.zip"
set "GRADLE_DIR=%PROJECT_ROOT%\android\build"

if not exist "%SOURCE_ZIP%" (
    echo ERROR: %SOURCE_ZIP% missing - cannot extract gradle build template.
    exit /b 1
)

if exist "%GRADLE_DIR%\build.gradle" if exist "%GRADLE_DIR%\.gdignore" (
    echo ==^> Gradle build template already present at %GRADLE_DIR% - skipping extract.
    goto :write_build_version
)

echo ==^> Extracting gradle build template into %GRADLE_DIR%
if not exist "%GRADLE_DIR%" mkdir "%GRADLE_DIR%"

powershell -NoProfile -Command "Expand-Archive -Path '%SOURCE_ZIP%' -DestinationPath '%GRADLE_DIR%' -Force"
if errorlevel 1 (
    echo ERROR: Expand-Archive failed for %SOURCE_ZIP%.
    exit /b 1
)

if not exist "%GRADLE_DIR%\build.gradle" (
    echo ERROR: extract failed - build.gradle not in %GRADLE_DIR%
    exit /b 1
)
REM Marker so Godot does not try to import android\build\ as project resources.
type nul > "%GRADLE_DIR%\.gdignore"
echo ==^> Gradle build template extracted + .gdignore written.

REM ---------------------------------------------------------------------------
REM Step 3: write <project>\android\.build_version so the editor accepts the
REM gradle template. Identifier is Godot's VERSION_FULL_CONFIG (first line
REM of `godot --version`) for the default template.
REM ---------------------------------------------------------------------------
:write_build_version
for %%D in ("%GRADLE_DIR%") do set "PARENT_DIR=%%~dpD"
REM Strip trailing backslash
if "%PARENT_DIR:~-1%"=="\" set "PARENT_DIR=%PARENT_DIR:~0,-1%"

set "NEED_WRITE=1"
if exist "%PARENT_DIR%\.build_version" (
    findstr /r "^[0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\." "%PARENT_DIR%\.build_version" >nul 2>&1
    if not errorlevel 1 set "NEED_WRITE=0"
)

if "%NEED_WRITE%"=="1" (
    echo ==^> Writing template identifier to %PARENT_DIR%\.build_version
    REM Parse "4.7.2.stable.official.ed1daf0bf" -^> "4.7.2.stable"
    for /f "tokens=1-4 delims=." %%a in ('"%GODOT_BIN%" --version 2^>^&1') do (
        > "%PARENT_DIR%\.build_version" echo %%a.%%b.%%c.%%d
        echo     identifier: %%a.%%b.%%c.%%d
        goto :done
    )
)

:done
exit /b 0