#!/usr/bin/env bash
# run_demo.sh — capture the 8 marketing screenshots headlessly.
#
# Pipeline:
#   1. Cleans marketing/screenshots/ + user://demo_captures/
#   2. Launches Godot headless with THE_UNCLE_DEMO=1 so game_manager auto-
#      triggers demo_runner.run_demo() on its next _ready() tick.
#   3. Recorder advances through 8 deterministic states, saving each PNG
#      to both user://demo_captures/ AND marketing/screenshots/.
#   4. Verifies each PNG is non-blank (>50 KB).
#   5. Prints "demo captured X / 8".
#
# Exit codes:
#   0 — all 8 captured
#   1 — one or more captures failed size check
#   2 — recorder never started or scene failed to load

set -u

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SCREEN_DIR="${ROOT_DIR}/marketing/screenshots"
CAPTURE_DIR="${ROOT_DIR}/marketing/screenshots"  # mirror of user://

# Locate the Godot binary.
if [[ -n "${GODOT_BIN:-}" ]]; then
	GODOT="${GODOT_BIN}"
elif [[ -x "C:/Users/error/Desktop/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe" ]]; then
	GODOT="C:/Users/error/Desktop/Godot_v4.7.2-stable_win64/Godot_v4.7.2-stable_win64_console.exe"
elif command -v godot >/dev/null 2>&1; then
	GODOT="$(command -v godot)"
elif command -v godot4 >/dev/null 2>&1; then
	GODOT="$(command -v godot4)"
else
	echo "[run_demo] FATAL: cannot find Godot binary (set GODOT_BIN env var)" >&2
	exit 2
fi

echo "[run_demo] using Godot: ${GODOT}"
echo "[run_demo] project root: ${ROOT_DIR}"
echo "[run_demo] output dir: ${SCREEN_DIR}"

mkdir -p "${SCREEN_DIR}"
# Wipe previous captures so size check is honest.
rm -f "${SCREEN_DIR}"/[0-9][0-9]_*.png 2>/dev/null || true

export THE_UNCLE_DEMO=1
# 60s budget — 8 states * ~3s + boot. We add headroom for slow CI.
TIMEOUT_BUDGET=60

cd "${ROOT_DIR}"

# Run headless against the house scene. Game's _ready() picks up the env
# var and spins up the demo runner. We give it ~45s wall-clock budget
# (8 states * 2.5s pause + per-state wait + boot overhead).
"${GODOT}" \
	--headless \
	--path "${ROOT_DIR}" \
	res://scenes/environment/house.tscn \
	2>&1 &
GODOT_PID=$!

# Wall-clock watchdog — kill Godot if it runs longer than the budget.
elapsed=0
while kill -0 "${GODOT_PID}" 2>/dev/null; do
	if [[ "${elapsed}" -ge "${TIMEOUT_BUDGET}" ]]; then
		echo "[run_demo] watchdog: killing Godot after ${TIMEOUT_BUDGET}s" >&2
		kill "${GODOT_PID}" 2>/dev/null || true
		sleep 1
		kill -9 "${GODOT_PID}" 2>/dev/null || true
		break
	fi
	sleep 1
	elapsed=$((elapsed + 1))
done

wait "${GODOT_PID}" 2>/dev/null
RC=$?

echo ""
echo "[run_demo] ---- verification ----"

OK=0
MISSING=0
BLANK=0

for n in 1 2 3 4 5 6 7 8; do
	# Filenames are NN_<state>.png; we glob to find them since the
	# "state" portion varies per run.
	file=$(ls "${SCREEN_DIR}"/$(printf '%02d' "${n}")_*.png 2>/dev/null | head -n 1 || true)
	if [[ -z "${file}" ]]; then
		echo "  state ${n}: MISSING"
		MISSING=$((MISSING + 1))
		continue
	fi
	size=$(stat -c %s "${file}" 2>/dev/null || stat -f %z "${file}" 2>/dev/null || echo 0)
	if [[ "${size}" -le 51200 ]]; then
		echo "  state ${n}: BLANK (${size} bytes) -> ${file}"
		BLANK=$((BLANK + 1))
	else
		echo "  state ${n}: OK (${size} bytes) -> ${file}"
		OK=$((OK + 1))
	fi
done

TOTAL=$((OK + MISSING + BLANK))
echo "demo captured ${OK} / 8"

if [[ "${OK}" -ge 8 ]]; then
	echo "marketing capture ready"
	exit 0
fi

if [[ "${MISSING}" -gt 0 ]]; then
	echo "[run_demo] ${MISSING} captures missing — check that demo_runner ran (env THE_UNCLE_DEMO=1)" >&2
	exit 1
fi

echo "[run_demo] ${BLANK} captures below 50KB threshold" >&2
exit 1