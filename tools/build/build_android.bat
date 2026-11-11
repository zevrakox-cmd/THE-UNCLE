@echo off
REM THE UNCLE - Android APK builder (Windows).
REM
REM Pipeline:
REM   1. Install Android export template (idempotent).
REM   2. Set up env + generate/copy debug keystore.
REM   3. (Re)generate launcher icons from icon.svg.
REM   4. Run `godot --headless --export-release "Android"`
REM   5. Verify the output APK exists, print SHA256 and install command.
REM
REM Usage:
REM   tools\build\build_android.bat [--godot path\to\godot.exe]
REM                                  [--apk path\to\out.apk]

setlocal EnableDelayedExpansion

set "SCRIPT_DIR=%~dp0"
set "PROJECT_ROOT=%SCRIPT_DIR%..\.."
cd /d "%PROJECT_ROOT%"

set "GODOT_BIN="
set "OUT_APK=%PROJECT_ROOT%\build\the-uncle.apk"
set "SKIP_ICONS=0"

:parse_args
if "%~1"=="" goto after_parse
if /I "%~1"=="--godot" (
    set "GODOT_BIN=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--apk" (
    set "OUT_APK=%~2"
    shift
    shift
    goto parse_args
)
if /I "%~1"=="--skip-icons" (
    set "SKIP_ICONS=1"
    shift
    goto parse_args
)
echo Unknown arg: %~1
exit /b 2

:after_parse

echo ==^> [1/6] Ensuring Android export template is installed
call "%SCRIPT_DIR%install_android_template.bat" %GODOT_BIN:--godot "%GODOT_BIN%"%
if errorlevel 1 exit /b 1

echo ==^> [2/6] Setting up Android environment + debug keystore
call "%SCRIPT_DIR%setup_android.bat"
if errorlevel 1 exit /b 1

echo ==^> [3/6] Generating launcher icons
if "%SKIP_ICONS%"=="0" (
    "%GODOT_BIN%" --headless --path "%PROJECT_ROOT%" --script tools\build\gen_icons.gd
) else (
    echo     skipped ^(--skip-icons^)
)

echo ==^> [4/6] Exporting APK via Godot
for %%D in ("%OUT_APK%") do if not exist "%%~dpD" mkdir "%%~dpD"
"%GODOT_BIN%" --headless --export-release "Android" --path "%PROJECT_ROOT%" "%OUT_APK%"
if errorlevel 1 (
    echo ERROR: Godot export returned non-zero.
    exit /b 1
)

echo ==^> [5/6] Verifying APK
if not exist "%OUT_APK%" (
    echo ERROR: APK not produced at %OUT_APK%
    exit /b 1
)

echo ==^> [6/6] Build summary
for %%A in ("%OUT_APK%") do set "SIZE_BYTES=%%~zA"
echo     APK:    %OUT_APK%
echo     Size:   %SIZE_BYTES% bytes

REM certutil ships with Windows; fall back if missing
set "SHA=unavailable"
where certutil >nul 2>nul
if not errorlevel 1 (
    for /f "skip=1 tokens=*" %%H in ('certutil -hashfile "%OUT_APK%" SHA256') do (
        if not "%%H"=="" if not "%%H"=="CertUtil" (
            set "SHA=%%H"
            goto :got_sha
        )
    )
)
:got_sha
echo     SHA256: %SHA%

REM Detect adb
set "ADB="
where adb >nul 2>nul
if not errorlevel 1 (
    for /f "delims=" %%b in ('where adb') do (
        set "ADB=%%b"
        goto :got_adb
    )
)
:got_adb

echo.
echo ================== INSTALL ON DEVICE ==================
if not "%ADB%"=="" (
    echo "%ADB%" install -r "%OUT_APK%"
) else (
    echo ^(.adb not found - install Android platform-tools to use it^)
    echo Transfer the APK to your phone and tap to install.
)
echo ========================================================
echo Build complete.