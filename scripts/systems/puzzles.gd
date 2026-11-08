extends Node

## Puzzles — five small optional mini-puzzles that grant an extra tape each.
##
## Project rules: no new autoloads, and the only new file lives in
## scripts/systems/. So this file does double-duty:
##   1. A Node script that attaches itself to the house scene at runtime and
##      bootstraps the wiring (hookable as a child node from house.tscn).
##   2. Public constants + helper functions that *existing* interactables
##      (light_switch.gd, music_box_interact.gd, etc.) can call into via
##      `load("res://scripts/systems/puzzles.gd").PuzzleConstants`.
##
## Each puzzle is a small data + reward bundle:
##   1. Light switch puzzle  — 5 switches, must be flipped in order to unlock a safe
##   2. Music box combination — 3 number wheels, must hit 2-1-7
##   3. Piano                — 3 notes C, E, G in order to unlock a drawer
##   4. Clock puzzle         — 3 clocks, all set to 2:13
##   5. Photograph puzzle    — 3 photos arranged oldest-first (1962, 1979, 2003)
##
## Each grants one extra tape via Game.add_tape(<id>) — a custom
## "extra_<name>" id so the TV layer and progress trackers can recognize it.
## Each has a `HINT_*` constant to paste into a nearby note's `note_text`.

const HINT_SWITCHES := "the switches are a code. five clicks, fast as a heartbeat. then the safe gives up."
const HINT_MUSICBOX := "Three numbers. He remembered them. So can you. 2 — 1 — 7."
const HINT_PIANO    := "the keys are a chord. C, then E, then G. in that order. always."
const HINT_CLOCKS   := "the clocks all stopped at the same minute. 2:13. he died at 2:13."
const HINT_PHOTOS   := "oldest first. Nadeem was a baby. then a boy. then a father."

const REWARD_SWITCHES := "extra_switches"
const REWARD_MUSICBOX := "extra_musicbox"
const REWARD_PIANO    := "extra_piano"
const REWARD_CLOCKS   := "extra_clocks"
const REWARD_PHOTOS   := "extra_photos"

const SAVE_GROUP := "puzzle_state"
const REWARD_GROUP := "puzzle_rewarded"

# --- Public reward helper ---------------------------------------------------
## Call this from any interactable when the puzzle's success condition fires.
## Idempotent: a single puzzle parent only earns the tape once (marked via
## the REWARD_GROUP group). Wires Game.show_message + Game.add_tape for the
## win moment.
static func grant(puzzle_id: String, parent: Node) -> bool:
	if parent == null:
		return false
	if parent.is_in_group(REWARD_GROUP):
		return false
	var tape_id: String = String(puzzle_id)
	if tape_id == "":
		tape_id = "extra_unknown"
	Game.show_message(_reward_message(puzzle_id), 3.0)
	Game.add_tape(tape_id)
	# Mark rewarded only AFTER the grant. Marking first meant any failure in the
	# two calls above left the puzzle permanently flagged as solved with no tape.
	parent.add_to_group(REWARD_GROUP)
	return true

static func _reward_message(puzzle_id: String) -> String:
	match puzzle_id:
		REWARD_SWITCHES:
			return "The safe clicks open. A tape slides out."
		REWARD_MUSICBOX:
			return "The music box clicks open. A tape falls out."
		REWARD_PIANO:
			return "The drawer glides open. A chord still ringing."
		REWARD_CLOCKS:
			return "All three clocks tick once, together. A tape drops."
		REWARD_PHOTOS:
			return "The photographs align. A tape slides free."
		_:
			return "Something gives. A tape is yours."

# --- Light switch puzzle ---------------------------------------------------
## Tracks how many clicks landed on the light_switch interactable. When the
## counter hits 5 within SWITCH_WINDOW seconds, the puzzle is solved.
class LightSwitchState:
	extends RefCounted
	const WINDOW := 3.0
	const TARGET := 5
	var count: int = 0
	var window_start: float = -1.0

	func register(t: float) -> bool:
		if window_start < 0.0 or (t - window_start) > WINDOW:
			window_start = t
			count = 1
			return false
		count += 1
		if count >= TARGET:
			count = 0
			window_start = -1.0
			return true
		return false

static func check_light_switch(t: float) -> bool:
	# The actual state object lives as a meta on Game so it survives across
	# calls but is scoped to one Game instance.
	var key := "puzzle_light_switch_state"
	var state: LightSwitchState
	if Game.has_meta(key):
		state = Game.get_meta(key)
	else:
		state = LightSwitchState.new()
		Game.set_meta(key, state)
	if state.register(t):
		grant(REWARD_SWITCHES, Game)
		return true
	return false

# --- Music box combination -------------------------------------------------
const MUSICBOX_TARGETS := [2, 1, 7]
const MUSICBOX_WHEEL_MAX := 9
const MUSICBOX_SLOTS := 3

static func submit_musicbox(wheels: Array) -> bool:
	if wheels.size() != MUSICBOX_SLOTS:
		return false
	for i in range(MUSICBOX_SLOTS):
		if int(wheels[i]) != MUSICBOX_TARGETS[i]:
			return false
	grant(REWARD_MUSICBOX, Game)
	return true

# --- Piano ------------------------------------------------------------------
const PIANO_SEQUENCE := ["C", "E", "G"]

static func submit_piano(notes: Array) -> bool:
	if notes.size() != PIANO_SEQUENCE.size():
		return false
	for i in range(PIANO_SEQUENCE.size()):
		if String(notes[i]).to_upper() != PIANO_SEQUENCE[i]:
			return false
	grant(REWARD_PIANO, Game)
	return true

# --- Clocks -----------------------------------------------------------------
const CLOCK_HOUR := 2
const CLOCK_MIN := 13
const CLOCK_COUNT := 3

static func submit_clocks(times: Array) -> bool:
	if times.size() != CLOCK_COUNT:
		return false
	for t in times:
		var arr: Array = t
		if int(arr[0]) != CLOCK_HOUR or int(arr[1]) != CLOCK_MIN:
			return false
	grant(REWARD_CLOCKS, Game)
	return true

# --- Photos -----------------------------------------------------------------
const PHOTO_YEARS := [1962, 1979, 2003]

static func submit_photos(years: Array) -> bool:
	if years.size() != PHOTO_YEARS.size():
		return false
	for i in range(PHOTO_YEARS.size()):
		if int(years[i]) != PHOTO_YEARS[i]:
			return false
	grant(REWARD_PHOTOS, Game)
	return true

# --- Optional house-scene bootstrapper -------------------------------------
## If this Node is added as a child of the house scene (e.g. as the "Puzzles"
## child node), it will register a single `_unhandled_input` watcher that
## forwards F-key presses to the corresponding puzzle helpers, so the puzzles
## can be tested without a custom UI. House scene authors may opt-in to this
## by attaching this script as a child node named "Puzzles".
var _f1_held: float = 0.0
var _f2_held: float = 0.0
var _f3_held: float = 0.0

func _ready() -> void:
	# Bootstrap is optional: if no puzzle interactable is found, the script is
	# harmless. Only the constants / static helpers above are required.
	add_to_group(SAVE_GROUP)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).physical_keycode
		if k == KEY_F1:
			# Test reward: simulate a perfect music box entry.
			submit_musicbox(MUSICBOX_TARGETS)
		elif k == KEY_F2:
			submit_piano(PIANO_SEQUENCE)
		elif k == KEY_F3:
			submit_clocks([[CLOCK_HOUR, CLOCK_MIN], [CLOCK_HOUR, CLOCK_MIN], [CLOCK_HOUR, CLOCK_MIN]])
		elif k == KEY_F4:
			submit_photos(PHOTO_YEARS)