@echo off
REM THE UNCLE - release build script (Windows).
REM
REM Pipeline:
REM   1. Bump patch version, write into project.godot + export_presets.cfg
REM   2. Regenerate PNG launcher icons from icon.svg
REM   3. Headless Godot export of the "Android" preset as AAB
REM   4. Emit SHA256 for the build artifact
REM
REM Usage:
REM   tools\build\build.bat                          patch bump + AAB
REM   tools\build\build.bat --feature                minor bump
REM   tools\build\build.bat --breaking               major bump
REM   tools\build\build.bat --skip-version           don't bump
REM
REM Required env (for signed AAB):
REM   THE_UNCLE_KEYSTORE_PATH         absolute path to keystore.jks
REM   THE_UNCLE_KEYSTORE_PASSWORD     store password
REM   THE_UNCLE_KEY_PASSWORD          key password
REM   THE_UNCLE_KEY_ALIAS             key alias (defaults to "theuncle")

setlocal EnableDelayedExpansion

set "PROJECT_ROOT=%~dp0..\.."
cd /d "%PROJECT_ROOT%"

set "GODOT_BIN=%GODOT_BIN%"
if "%GODOT_BIN%"=="" set "GODOT_BIN=C:\Users\error\Desktop\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe"

set "PRESET=Android"
set "EXPORT_DIR=%PROJECT_ROOT%\build"
set "SKIP_VERSION=0"
set "BUMP=patch"

:parse_args
if "%~1"=="" goto after_parse
if /I "%~1"=="--feature" ( set "BUMP=feature" & shift & goto parse_args )
if /I "%~1"=="--breaking" ( set "BUMP=breaking" & shift & goto parse_args )
if /I "%~1"=="--skip-version" ( set "SKIP_VERSION=1" & shift & goto parse_args )
if /I "%~1"=="--godot" ( set "GODOT_BIN=%~2" & shift & shift & goto parse_args )
echo Unknown arg: %~1
exit /b 2

:after_parse

if not exist "%EXPORT_DIR%" mkdir "%EXPORT_DIR%"

if "%THE_UNCLE_KEYSTORE_PATH%"=="" (
    echo WARNING: THE_UNCLE_KEYSTORE_PATH not set - exporting unsigned AAB.
)

echo ==^> [1/4] Bumping version (%BUMP%)
if "%SKIP_VERSION%"=="0" (
    "%GODOT_BIN%" --headless --path "%PROJECT_ROOT%" --script tools\build\version.gd --bump %BUMP%
) else (
    echo     skipped ^(--skip-version^)
)

echo ==^> [2/4] Generating launcher icons
"%GODOT_BIN%" --headless --path "%PROJECT_ROOT%" --script tools\build\gen_icons.gd

set /p VERSION_RAW=<"%PROJECT_ROOT%\version.txt"
for /f "tokens=* delims= " %%a in ("%VERSION_RAW%") do set "VERSION_RAW=%%a"
set "OUT_AAB=%EXPORT_DIR%\the-uncle-v%VERSION_RAW%.aab"

echo ==^> [3/4] Exporting AAB (%OUT_AAB%)
"%GODOT_BIN%" --headless --path "%PROJECT_ROOT%" --export-release "%PRESET%" "%OUT_AAB%"
if errorlevel 1 (
    echo ERROR: Godot export returned non-zero.
    exit /b 1
)

echo ==^> [4/4] SHA256
if exist "%OUT_AAB%" (
    certutil -hashfile "%OUT_AAB%" SHA256
    echo Build complete: %OUT_AAB%
) else (
    echo ERROR: AAB not produced at %OUT_AAB%
    exit /b 1
)

endlocal