extends Node

## TensionManager (autoload: "Tension")
##
## Hidden 0..1 tension value that drives the entire Chilla's Art pacing rhythm.
## The meter is NEVER shown to the player; everything else (scare_scheduler,
## guest_ai aggressiveness, flicker frequency, breathing/heartbeat) responds
## to threshold crossings instead.
##
## Sources of tension:
##   - Time passing (slow base drift while you live in the house)
##   - Noise (Game.emit_noise hooks here)
##   - Flashlight on
##   - Being seen by / seeing the Guest
##   - Reading tapes (small bump; each tape = a memory re-surfacing)
##
## Tension-relief:
##   - Hiding successfully
##   - Flashlight off in the dark
##   - Standing still for 30s
##   - Reading a written note (brief mental pause)
##
## Tension bands (continuous regions used by gameplay systems):
##   - MICRO     0.00-0.20  -> ambient moments (Act 1 calm)
##   - MID       0.20-0.50  -> setup (exploration with hints of dread)
##   - HIGH      0.50-0.80  -> chase (Guest close, lights unreliable)
##   - CLIMAX    0.80-1.00  -> end-game (the Guest knows, runaway pressure)
##
## Thresholds (crossed = signals fired):
##   - 0.2  -> micro -> mid band entered (subtle dread layer: breathing sound + heartbeat)
##   - 0.5  -> mid  -> high band entered (Guest patrols more aggressively; flicker up)
##   - 0.8  -> high -> climax band entered (Guest "knows" where you are; blackout x2)
##
## API:
##   - Tension.get_tension()         -> float [0..1]
##   - Tension.modify_tension(d)     -> void   (clamped 0..1)
##   - Tension.add_noise(loudness)   -> void   (called from Game.emit_noise)
##   - Tension.notify_hiding(b)      -> void
##   - Tension.notify_flashlight(b)  -> void
##   - Tension.notify_saw_guest()    -> void
##   - Tension.notify_tape_read()    -> void
##   - Tension.notify_note_read()    -> void
##   - Tension.request_quiet(seconds)-> void   (the "breaths")
##   - Tension.is_quiet()            -> bool
##   - Tension.crossed_threshold(t)  -> bool   (single-shot query for FX layers)
##   - Tension.get_tension_band()    -> int    (TensionBand.MICRO/MID/HIGH/CLIMAX)
##   - Tension.get_band_progress()   -> float  0..1 inside current band
##   - Tension.get_smoothed_tension()-> float  0..1 with slow-start/sharp-end easing
##   - Tension.is_micro_tension()    -> bool
##   - Tension.is_mid_tension()      -> bool
##   - Tension.is_high_tension()     -> bool
##   - Tension.is_climax_tension()   -> bool

signal band_micro          ## tension first enters MICRO band (0.0-0.2)  ambient
signal band_mid            ## tension first crosses >= 0.2  -> setup (breathing, heartbeat)
signal band_high           ## tension first crosses >= 0.5  -> chase (Guest aggressive, flicker up)
signal band_climax          ## tension first crosses >= 0.8  -> end-game (Guest knows you, blackout x2)
signal band_released_climax  ## dropped back below 0.75 from climax
# Legacy signals (kept for backwards compatibility with existing listeners).
signal threshold_low       ## alias of band_mid (tension crosses >= 0.2)
signal threshold_mid       ## alias of band_high (tension crosses >= 0.5)
signal threshold_high      ## alias of band_climax (tension crosses >= 0.8)
signal threshold_released_high  ## alias of band_released_climax (dropped below 0.75)
signal quiet_started(duration: float)
signal quiet_ended
signal endgame_ramp_started   ## last 10 min of Act 4 -- spike pressure

const MAX_TENSION: float = 1.0
const MIN_TENSION: float = 0.0

# --- Tension bands (continuous regions) ---------------------------------
enum TensionBand {
	MICRO   = 0, ## 0.00-0.20 ambient moments
	MID     = 1, ## 0.20-0.50 setup (breathing, heartbeat)
	HIGH    = 2, ## 0.50-0.80 chase (Guest aggressive, flicker up)
	CLIMAX  = 3, ## 0.80-1.00 end-game (Guest knows you, blackout x2)
}

const BAND_MICRO_MAX:  float = 0.20
const BAND_MID_MAX:    float = 0.50
const BAND_HIGH_MAX:   float = 0.80
const BAND_CLIMAX_RELEASE: float = 0.75  # drop back below this releases climax band

# --- Smooth tension curve (ease-in / ease-out) ---------------------------
# slow ramp at the start, sharp ramp at the end.
#   x in [0,1] (raw tension) -> curve in [0,1]
#   ease-in exponent > 1  -> gentle at start, steep at end
const CURVE_EASE_POWER: float = 2.2
const CURVE_MICRO_SCALE: float = 0.35  # band max in eased space (micro stays calm)
const CURVE_MID_SCALE:   float = 0.65  # band max in eased space (setup builds slowly)

# Drift (real seconds). Tuned so a passive player still feels the world close in
# but does not saturate before Act 3.
const DRIFT_PER_MINUTE: float = 0.001     # base, scaled by act
const DRIFT_PER_MINUTE_NG: float = 0.0018 # New Game+ base is higher (already corrupted)

# Per-source modifiers. Apply once per call.
const NOISE_FACTOR: float = 0.05         # per noise pulse (loudness scaled)
const FLASHLIGHT_FACTOR: float = 0.0015  # per second while on
const FLASHLIGHT_OFF_DARK_FACTOR: float = -0.001  # per second while off in dark areas
const SAW_GUEST_FACTOR: float = 0.08
const TAPE_READ_FACTOR: float = 0.025
const NOTE_READ_FACTOR: float = -0.02

const HIDING_FACTOR: float = -0.01        # per second while hiding successfully
const STILL_FACTOR: float = -0.0005      # per second while standing still
const STILL_REQUIRED: float = 30.0       # seconds of stillness required

# Endgame (Act 4 last 10 min): tension is force-ramped
const ENDGAME_RAMP_PER_SECOND: float = (1.0 - 0.85) / (10.0 * 60.0)  # -> ~1.0 over 10m

# State
var _tension: float = 0.0
var _initial_tension: float = 0.0   # captured at run start (NG+ uses 0.3)
var _new_game_plus: bool = false

# Player-aware tracking
var _flashlight_on: bool = false
var _in_hiding_spot: bool = false
var _still_timer: float = 0.0
var _last_player_pos: Vector3 = Vector3.ZERO
var _has_player_pos: bool = false
var _quiet_until: float = 0.0
var _quiet_duration: float = 0.0

# Endgame ramp
var _endgame_active: bool = false
var _night_length_cache: float = 0.0

# Threshold latches (must be declared before reset_run() uses them).
var _has_fired_low: bool = false
var _has_fired_mid: bool = false
var _has_fired_high: bool = false
var _has_fired_released_high: bool = false

# Band latches (each band also tracks when it was first entered)
var _has_fired_band_mid: bool = false
var _has_fired_band_high: bool = false
var _has_fired_band_climax: bool = false
var _has_fired_band_released_climax: bool = false
var _current_band: int = TensionBand.MICRO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_capture_night_length()
	_initial_tension = _tension

func _capture_night_length() -> void:
	# Read once at startup. Game/Night autoloads are already loaded.
	if Night and "night_length_real" in Night:
		_night_length_cache = float(Night.night_length_real)

func _process(delta: float) -> void:
	_drift(delta)
	_player_idle_drain(delta)
	_check_endgame(delta)
	_check_thresholds()

# -------------------------------------------------------------------------
# Public API
# -------------------------------------------------------------------------
func get_tension() -> float:
	return _tension

func modify_tension(delta: float) -> void:
	if delta == 0.0:
		return
	_tension = clampf(_tension + delta, MIN_TENSION, MAX_TENSION)

func reset_run(new_game_plus: bool = false) -> void:
	_new_game_plus = new_game_plus
	_tension = 0.3 if _new_game_plus else 0.0
	_initial_tension = _tension
	_flashlight_on = false
	_in_hiding_spot = false
	_still_timer = 0.0
	_last_player_pos = Vector3.ZERO
	_has_player_pos = false
	_quiet_until = 0.0
	_quiet_duration = 0.0
	_endgame_active = false
	_has_fired_low = false
	_has_fired_mid = false
	_has_fired_high = false
	_has_fired_released_high = false
	_has_fired_band_mid = false
	_has_fired_band_high = false
	_has_fired_band_climax = false
	_has_fired_band_released_climax = false
	_current_band = TensionBand.MICRO

func is_new_game_plus() -> bool:
	return _new_game_plus

# Called by Game.emit_noise (forwarded from game_manager). Loudness is the
# same 0..1+ scale Game uses for the Guest AI.
func add_noise(loudness: float) -> void:
	if loudness <= 0.0:
		return
	# Slightly amplified so each heavy step / sprint visibly nudges the meter.
	modify_tension(NOISE_FACTOR * loudness)

func notify_flashlight(on: bool) -> void:
	_flashlight_on = on

func notify_hiding(in_hiding: bool) -> void:
	_in_hiding_spot = in_hiding

func notify_saw_guest() -> void:
	modify_tension(SAW_GUEST_FACTOR)

func notify_tape_read() -> void:
	# Tapes spike (a memory surfaced) but don't quite run away.
	modify_tension(TAPE_READ_FACTOR)
	# Reward feedback: the player just did something and we want them to
	# notice. A short "memory saved" whisper gives the action a positive
	# signature so reading tapes doesn't feel like pure penalty.
	if Game and Game.has_method("show_message"):
		Game.show_message("A memory surfaces.", 2.0)

func notify_note_read() -> void:
	# Reading a note is a moment of focus, brief relief.
	modify_tension(NOTE_READ_FACTOR)

# Force a "breath": the scheduler must NOT pick any new event for `seconds`.
# Used after chair-turn, blackout, flashlight-die, and player_caught.
func request_quiet(seconds: float) -> void:
	if seconds <= 0.0:
		return
	_quiet_duration = seconds
	_quiet_until = Time.get_ticks_msec() / 1000.0 + seconds
	quiet_started.emit(seconds)

func is_quiet() -> bool:
	var now: float = Time.get_ticks_msec() / 1000.0
	return now < _quiet_until

func quiet_remaining() -> float:
	var now: float = Time.get_ticks_msec() / 1000.0
	return maxf(0.0, _quiet_until - now)

func is_endgame() -> bool:
	return _endgame_active

# --- Tension band queries ------------------------------------------------
# Returns which named TensionBand the current _tension value lies in.
func get_tension_band() -> int:
	if _tension < BAND_MID_MAX:
		if _tension < BAND_MICRO_MAX:
			return TensionBand.MICRO
		return TensionBand.MID
	if _tension < BAND_HIGH_MAX:
		return TensionBand.HIGH
	return TensionBand.CLIMAX

# 0..1 progress within the *current* band (useful for FX that should fade
# across a band, not jump at the threshold).
func get_band_progress() -> float:
	var b: int = get_tension_band()
	match b:
		TensionBand.MICRO:
			return _tension / BAND_MICRO_MAX
		TensionBand.MID:
			return (_tension - BAND_MICRO_MAX) / (BAND_MID_MAX - BAND_MICRO_MAX)
		TensionBand.HIGH:
			return (_tension - BAND_MID_MAX) / (BAND_HIGH_MAX - BAND_MID_MAX)
		TensionBand.CLIMAX:
			return (_tension - BAND_HIGH_MAX) / (1.0 - BAND_HIGH_MAX)
		_:
			return 0.0

# Smoothed tension: slow ramp at the start, sharp ramp at the end.
# Internally a power-curve remap that keeps MICRO region flat and lets the
# CLIMAX region grow quickly. Returned value is in [0,1].
func get_smoothed_tension() -> float:
	if _tension <= 0.0:
		return 0.0
	if _tension >= 1.0:
		return 1.0
	# piecewise-eased: each band eases independently so micro stays calm
	# and climax ramps sharply.
	var b: int = get_tension_band()
	var local: float = clampf(get_band_progress(), 0.0, 1.0)
	var eased_local: float = pow(local, CURVE_EASE_POWER)
	match b:
		TensionBand.MICRO:
			return eased_local * CURVE_MICRO_SCALE
		TensionBand.MID:
			return CURVE_MICRO_SCALE + eased_local * (CURVE_MID_SCALE - CURVE_MICRO_SCALE)
		TensionBand.HIGH:
			return CURVE_MID_SCALE + eased_local * (1.0 - CURVE_MID_SCALE)
		TensionBand.CLIMAX:
			return 1.0  # already at the cap; ramp is full
		_:
			return _tension

# Convenience bools used by gameplay systems (instead of raw band ints).
func is_micro_tension() -> bool:   return _current_band == TensionBand.MICRO
func is_mid_tension() -> bool:     return _current_band == TensionBand.MID
func is_high_tension() -> bool:    return _current_band == TensionBand.HIGH
func is_climax_tension() -> bool:  return _current_band == TensionBand.CLIMAX

# Single-shot "has this threshold been crossed this run?" — used by FX layers
# that want to start a sound and keep it playing (breathing loop, heartbeat).
# Backwards-compatible: 0.3/0.6/0.9 still map to low/mid/high as before.
func crossed_threshold(t: float) -> bool:
	if t <= 0.3:
		return _has_fired_low
	if t <= 0.6:
		return _has_fired_mid
	if t <= 0.9:
		return _has_fired_high
	return false

# -------------------------------------------------------------------------
# Internals
# -------------------------------------------------------------------------
func _drift(delta: float) -> void:
	if _tension >= MAX_TENSION:
		return
	# Base drift scaled by phase: Act 1 low, Act 4 high
	var phase_mul: float = _phase_drift_multiplier()
	var per_sec: float = (DRIFT_PER_MINUTE if not _new_game_plus else DRIFT_PER_MINUTE_NG) / 60.0
	var d: float = per_sec * phase_mul * delta
	# Flashlight on while in dark adds slight extra (unseen area amplifies fear)
	if _flashlight_on and not _in_hiding_spot:
		d += FLASHLIGHT_FACTOR * delta
	# Hiding successfully drains a tiny bit
	if _in_hiding_spot:
		d += HIDING_FACTOR * delta
	modify_tension(d)

func _phase_drift_multiplier() -> float:
	if Night == null:
		return 1.0
	match Night.phase:
		Night.Phase.ACT_1:
			return 0.6
		Night.Phase.ACT_2:
			return 1.0
		Night.Phase.ACT_3:
			return 1.8
		Night.Phase.ACT_4:
			return 2.5
		_:
			return 0.0

func _player_idle_drain(delta: float) -> void:
	if Game == null or Game.player == null or not is_instance_valid(Game.player) or not Game.player.is_inside_tree():
		_has_player_pos = false
		return
	var p: Node3D = Game.player
	var pos: Vector3 = p.global_position
	if not _has_player_pos:
		_last_player_pos = pos
		_has_player_pos = true
		_still_timer = 0.0
		return
	var moved: float = pos.distance_to(_last_player_pos)
	_last_player_pos = pos
	if moved < 0.05:
		_still_timer += delta
	else:
		_still_timer = 0.0
	if _still_timer >= STILL_REQUIRED:
		# Standing still in a hostile house: small steady drain (the house
		# forgets about you, briefly).
		modify_tension(STILL_FACTOR * delta)

func _check_endgame(delta: float) -> void:
	if _endgame_active:
		modify_tension(ENDGAME_RAMP_PER_SECOND * delta)
		return
	# Last 10 minutes of Act 4 -> engage
	if Night == null:
		return
	if Night.phase != Night.Phase.ACT_4:
		return
	var total: float = _night_length_cache if _night_length_cache > 0.0 else 2700.0
	# Act 4 starts at 85% of total. Last 10 min = total - 600s. We pick the
	# LATER of the two so on long nights (default 45m) we get the full 10
	# minutes of endgame, and on short nights (Hard 25m) the 85% rule kicks
	# in earlier to preserve the endgame arc.
	var endgame_start: float = minf(total - 600.0, total * 0.85)
	if Night.elapsed >= endgame_start:
		_endgame_active = true
		endgame_ramp_started.emit()

func _check_thresholds() -> void:
	# Rising crossings (legacy 0.3/0.6/0.9 thresholds preserved for back-compat)
	if not _has_fired_low and _tension >= 0.3:
		_has_fired_low = true
		threshold_low.emit()
	if not _has_fired_mid and _tension >= 0.6:
		_has_fired_mid = true
		threshold_mid.emit()
	if not _has_fired_high and _tension >= 0.9:
		_has_fired_high = true
		threshold_high.emit()
	# Recovery (only meaningful after high)
	if _has_fired_high and not _has_fired_released_high and _tension < 0.85:
		_has_fired_released_high = true
		threshold_released_high.emit()

	# --- New band transitions -----------------------------------------
	# Each band edge fires once when first crossed upward.
	if not _has_fired_band_mid and _tension >= BAND_MICRO_MAX:
		_has_fired_band_mid = true
		band_mid.emit()
	if not _has_fired_band_high and _tension >= BAND_MID_MAX:
		_has_fired_band_high = true
		band_high.emit()
	if not _has_fired_band_climax and _tension >= BAND_HIGH_MAX:
		_has_fired_band_climax = true
		band_climax.emit()
	# Recovery: only meaningful after climax.
	if _has_fired_band_climax and not _has_fired_band_released_climax \
			and _tension < BAND_CLIMAX_RELEASE:
		_has_fired_band_released_climax = true
		band_released_climax.emit()

	# Always-on "current band" tracker for cheap per-frame queries.
	var b: int = get_tension_band()
	if b != _current_band:
		_current_band = b
		if b == TensionBand.MICRO:
			band_micro.emit()

	# Quiet end detection
	if _quiet_duration > 0.0:
		var now: float = Time.get_ticks_msec() / 1000.0
		if now >= _quiet_until:
			_quiet_duration = 0.0
			quiet_ended.emit()

# -------------------------------------------------------------------------
# NG+ helpers (called by game_manager after Ending A close)
# -------------------------------------------------------------------------
func enable_new_game_plus() -> void:
	_new_game_plus = true
