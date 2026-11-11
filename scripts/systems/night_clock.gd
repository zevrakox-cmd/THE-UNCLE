extends Node

## Night Clock (autoload: "Night")
## The whole game is one night: 2:13 AM -> 6:00 AM over ~45 real minutes.
## Tracks elapsed time and story phase (Acts), exposes the display time,
## and fires signals when the act changes.

signal phase_changed(phase: int, name: String)

enum Phase { ACT_1, ACT_2, ACT_3, ACT_4, MORNING }

const PHASE_NAMES := {
	Phase.ACT_1: "ACT 1 — ARRIVAL",
	Phase.ACT_2: "ACT 2 — THE HOUSE",
	Phase.ACT_3: "HE KNOWS",
	Phase.ACT_4: "THE DOOR",
	Phase.MORNING: "6:00 AM",
}

## Real seconds for the full night (2:13 -> 6:00 = 3h47m in-game)
@export var night_length_real: float = 2700.0  # 45 minutes
## Override applied at run start by Hard Mode (Challenge.select_mode).
## When non-zero, reset_night() resets night_length_real to this value.
var night_length_override: float = 0.0

var running: bool = true
var elapsed: float = 0.0
var phase: Phase = Phase.ACT_1
var survived: bool = false
var survived_handled: bool = false

func _process(delta: float) -> void:
	if not running or survived:
		return
	if get_tree().get_first_node_in_group("story_director") != null:
		return
	# NG+3 — clocks tick backwards from the start
	# Reverse Mode (Challenge Mode "reverse") — same backward-clock effect
	# but flag-driven so it survives without NG+ being at level 3.
	var backwards: bool = false
	if NGPlus and NGPlus.get_modifier("clock_backwards") > 0.0:
		backwards = true
	# Reverse Mode (Challenge Mode) — clock runs in reverse from 6:00 AM down to 2:13 AM.
	if Challenge and Challenge.has_method("is_clock_reversed"):
		if bool(Challenge.is_clock_reversed()):
			backwards = true
	if backwards:
		elapsed -= delta
		if elapsed <= 0.0:
			elapsed = 0.0
			# When we hit the bottom of a backwards night, we're "done" too —
			# the Guest has eaten the morning.
			_survive_night()
			return
	else:
		elapsed += delta
		if elapsed >= night_length_real:
			_survive_night()
			return
	_update_phase()

func _update_phase() -> void:
	var t := elapsed / night_length_real
	var new_phase: Phase = phase
	if t < 0.15:
		new_phase = Phase.ACT_1
	elif t < 0.55:
		new_phase = Phase.ACT_2
	elif t < 0.85:
		new_phase = Phase.ACT_3
	else:
		new_phase = Phase.ACT_4
	if new_phase != phase:
		phase = new_phase
		phase_changed.emit(phase, PHASE_NAMES[phase])

func _survive_night() -> void:
	survived = true
	running = false
	phase = Phase.MORNING
	phase_changed.emit(phase, PHASE_NAMES[phase])

## In-game clock string, from 2:13 AM to 6:00 AM.
func time_string() -> String:
	var start_minutes := 2 * 60 + 13          # 2:13 AM
	var total_minutes := 3 * 60 + 47          # span to 6:00 AM
	# NG+3: clock runs in reverse (2:13 -> ... -> 2:13 again, mirrored)
	var t: float = clampf(elapsed / night_length_real, 0.0, 1.0)
	if NGPlus and NGPlus.get_modifier("clock_backwards") > 0.0:
		t = 1.0 - t
	# Reverse Mode: clock counts backwards — 6:00 AM at start, 2:13 AM at the end.
	if Challenge and Challenge.has_method("is_clock_reversed"):
		if bool(Challenge.is_clock_reversed()):
			t = 1.0 - t
	var minutes := int(start_minutes + t * total_minutes)
	@warning_ignore("integer_division")
	var h := minutes / 60
	var m := minutes % 60
	var ampm := "AM"
	if h >= 12:
		ampm = "PM"
	if h > 12:
		h -= 12
	return "%d:%02d %s" % [h, m, ampm]

func phase_name() -> String:
	return PHASE_NAMES[phase]

## Full reset for a new run (called from the main menu).
func reset_night() -> void:
	elapsed = 0.0
	running = true
	survived = false
	survived_handled = false
	phase = Phase.ACT_1
	# Apply Hard Mode override if Challenge set one for this run.
	if night_length_override > 0.0:
		night_length_real = night_length_override

## Force the displayed clock to a specific hour:minute. Used by endings
## (Ending D — Forgiveness) to put the clock at 11:00 AM in the morning
## light. `running` is left alone so further time updates would still tick
## from the new anchored value; callers can pass running=false to freeze.
func force_time(hour: int, minute: int, freeze: bool = true) -> void:
	var target_minutes := hour * 60 + minute
	var start_minutes := 2 * 60 + 13
	var total_minutes := 3 * 60 + 47
	# Map target -> elapsed via the standard formula:
	#   minutes = start_minutes + t * total_minutes
	var t: float = clampf(float(target_minutes - start_minutes) / float(total_minutes), 0.0, 1.0)
	elapsed = t * night_length_real
	if freeze:
		running = false
		survived = true
