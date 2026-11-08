import subprocess
import time

cmd = [
    r"G:\Softwares\Godot_v4.7.2-stable_win64\Godot_v4.7.2-stable_win64_console.exe",
    "--path", r"G:\Games For Playstore\the-uncle",
    "--headless",
    "res://scenes/house.tscn"
]

print("Launching Godot with house.tscn...")
p = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace")
time.sleep(5)
print("Terminating process...")
p.terminate()
try:
    stdout, _ = p.communicate(timeout=3)
except subprocess.TimeoutExpired:
    p.kill()
    stdout, _ = p.communicate()

print("--- GODOT OUTPUT ---")
errors = []
for line in stdout.splitlines():
    if "ERROR" in line or "SCRIPT" in line or "FAILED" in line or "WARNING" in line:
        errors.append(line)
        print("ERR: " + line)

print(f"Total error/warning lines: {len(errors)}")
print("Sample output lines:")
for line in stdout.splitlines()[:25]:
    print("OUT: " + line)
