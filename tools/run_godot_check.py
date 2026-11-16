"""Bounded Godot check with console+log error gates and Windows low priority.

This wrapper intentionally treats runtime script errors as failures even when
Godot itself exits 0. Existing shutdown resource leaks are reported separately.
"""
import argparse
import hashlib
import json
import pathlib
import shutil
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]
ENGINE = pathlib.Path(r'C:\Users\error\godot_bin\Godot_v4.7.2-stable_win64_console.exe')

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('name')
    parser.add_argument('scene')
    parser.add_argument('--headless', action='store_true')
    parser.add_argument('--timeout', type=int, default=1200)
    parser.add_argument('--engine', type=pathlib.Path, default=ENGINE)
    parser.add_argument('--disable-vsync', action='store_true')
    parser.add_argument('--evidence-dir', type=pathlib.Path, default=ROOT/'evidence/shots')
    parser.add_argument('--allow-autosave', action='store_true')
    parser.add_argument('--args', nargs='*', default=[])
    parser.add_argument('--resolution', default='1280x720')
    parser.add_argument('--driver', default='', help='rendering driver, e.g. opengl3_angle (GLES3 like Android)')
    parser.add_argument('--method', default='', help='rendering method override: gl_compatibility (the phone path) / forward_plus')
    parser.add_argument('--movie', default='', help='record the run with Godot Movie Maker to this .avi path (fixed 30 fps)')
    opt = parser.parse_args()
    out = ROOT / opt.evidence_dir
    out.mkdir(exist_ok=True,parents=True)
    log = out / (opt.name + '.log')
    log.unlink(missing_ok=True)   # a stale log from an earlier failed run must not abort this one
    cmd = [str(opt.engine)]
    if opt.engine == ENGINE:
        cmd += ['--path', str(ROOT)]
    else:
        # Standard release templates forbid path overrides. Their adjacent
        # same-name PCK is selected automatically; run from the build folder.
        if not opt.engine.with_suffix('.pck').is_file():
            raise FileNotFoundError(opt.engine.with_suffix('.pck'))
    cmd += ['--log-file', str(log)]
    if opt.driver:
        cmd += ['--rendering-driver', opt.driver]
    if opt.method:
        cmd += ['--rendering-method', opt.method]
    cmd += ['--headless'] if opt.headless else ['--windowed', '--position', '-12000,-12000', '--resolution', opt.resolution]
    if opt.movie:
        cmd += ['--write-movie', str(pathlib.Path(opt.movie).resolve()), '--fixed-fps', '30']
    if opt.disable_vsync:
        cmd += ['--disable-vsync']
    if opt.scene != '@main':
        cmd += ['--script', opt.scene] if opt.scene.endswith('.gd') else [opt.scene]
    cmd += ['--', *opt.args, 'qa-background']
    if not opt.allow_autosave: cmd += ['qa-no-autosave']
    userdata = pathlib.Path.home() / 'AppData/Roaming/Godot/app_userdata/THE UNCLE'
    # Test menus may reset/rebind settings. Restore exact bytes after the child
    # exits, including failure/timeout; keep a reviewable backup outside export.
    pref_backup = out / ('preferences_' + opt.name)
    pref_backup.mkdir(exist_ok=True)
    preferences = {}
    filenames = ['settings.cfg', 'video.cfg']
    filenames += [f'saves/slot_{slot}.json{suffix}' for slot in range(4) for suffix in ('', '.bak', '.tmp')]
    for filename in filenames:
        file = userdata / filename
        preferences[file] = file.read_bytes() if file.exists() else None
        if file.exists():
            dest = pref_backup / filename
            dest.parent.mkdir(exist_ok=True, parents=True)
            shutil.copy2(file, dest)
    flags = subprocess.BELOW_NORMAL_PRIORITY_CLASS | subprocess.CREATE_NO_WINDOW if sys.platform == 'win32' else 0
    startup = None
    if sys.platform == 'win32':
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 4  # SW_SHOWNOACTIVATE: render without taking focus
    timed_out = False
    aborted = False
    with (out / (opt.name + '.console.txt')).open('w', encoding='utf8') as console:
        process = subprocess.Popen(cmd, cwd=ROOT if opt.engine == ENGINE else opt.engine.parent, stdout=console, stderr=subprocess.STDOUT, creationflags=flags, startupinfo=startup)
        try:
            deadline = time.monotonic() + opt.timeout
            while process.poll() is None:
                if time.monotonic() >= deadline:
                    raise subprocess.TimeoutExpired(cmd, opt.timeout)
                # A scene with a failed script can idle forever and exit 0.
                # Terminate this test immediately on fatal runtime diagnostics.
                tail = log.read_text(encoding='utf8', errors='replace') if log.exists() else ''
                if any(marker in tail for marker in ('SCRIPT ERROR:', 'SHADER ERROR:', 'ERROR: Failed to load')):
                    aborted = True
                    if sys.platform == 'win32':
                        subprocess.run(['taskkill', '/PID', str(process.pid), '/T', '/F'], capture_output=True)
                    else:
                        process.kill()
                    process.wait()
                    break
                time.sleep(1)
            code = 125 if aborted else process.returncode
        except subprocess.TimeoutExpired:
            timed_out = True
            # Kill this engine's process tree, not any user editor or other task.
            if sys.platform == 'win32':
                subprocess.run(['taskkill', '/PID', str(process.pid), '/T', '/F'], capture_output=True)
            else:
                process.kill()
            process.wait()
            code = 124
        finally:
            for file, data in preferences.items():
                if data is None:
                    file.unlink(missing_ok=True)
                else:
                    file.parent.mkdir(exist_ok=True, parents=True)
                    file.write_bytes(data)
    lines = log.read_text(encoding='utf8', errors='replace').splitlines() if log.exists() else []
    console_lines = (out / (opt.name + '.console.txt')).read_text(encoding='utf8', errors='replace').splitlines()
    lines = list(dict.fromkeys([*lines, *console_lines]))
    failures = [line for line in lines if ('SCRIPT ERROR:' in line or 'SHADER ERROR:' in line or 'ERROR:' in line)
                and 'resources still in use at exit' not in line]
    leaks = [line for line in lines if 'leaked at exit' in line or 'resources still in use at exit' in line]
    result = {'exit_code': code, 'timed_out': timed_out, 'aborted_on_error': aborted, 'runtime_errors': failures,
              'shutdown_leaks': leaks, 'passed': code == 0 and not failures and not timed_out}
    result['executable']=str(opt.engine)
    if opt.engine != ENGINE:
        pck=opt.engine.with_suffix('.pck')
        result['pck_sha256']=hashlib.sha256(pck.read_bytes()).hexdigest()
    (out / (opt.name + '.result.json')).write_text(json.dumps(result, indent=2), encoding='utf8')
    print(json.dumps(result, indent=2))
    return 0 if result['passed'] else 1

if __name__ == '__main__':
    raise SystemExit(main())
