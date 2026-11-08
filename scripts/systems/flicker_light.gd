extends OmniLight3D

## Flickering light bulb. Random chance of dimming / strobing.
## (Attachment script, applied by RoomBuilder.)

@export var flicker_strength: float = 0.4
@export var min_energy: float = 0.1
@export var flicker_chance: float = 0.04  # per frame at 60fps
## Dropout event interval bounds (seconds). Periodically the bulb dies for a
## brief 0.2s window then recovers with rapid flicker.
@export var dropout_interval_min: float = 8.0
@export var dropout_interval_max: float = 20.0

var _base_energy: float
var _flicker_timer: float = 0.0
var _flicker_duration: float = 0.0
var _strobe: bool = false

# Dropout state machine: WAITING -> DROPPING (0.2s near-zero) -> RECOVERING
# (rapid flicker back to normal). Cheap dread layered on top of base flicker.
enum DropoutState { WAITING, DROPPING, RECOVERING }
var _dropout_state: int = DropoutState.WAITING
var _dropout_timer: float = 0.0
var _next_dropout_at: float = 0.0
var _recover_subtimer: float = 0.0

func _ready() -> void:
	_base_energy = light_energy
	# Random "off" cycles for some lights
	if randf() < 0.3:
		_strobe = true
	_next_dropout_at = randf_range(dropout_interval_min, dropout_interval_max)

func _process(delta: float) -> void:
	# --- Base per-frame flicker (preserved original behavior) ----------------
	if _flicker_duration > 0:
		_flicker_duration -= delta
		light_energy = _base_energy * 0.15
		return
	if randf() < flicker_chance:
		_flicker_duration = randf_range(0.05, 0.25)
		# Sometimes a longer blackout
		if _strobe and randf() < 0.05:
			_flicker_duration = randf_range(0.4, 1.2)

	# --- Dropout event state machine ----------------------------------------
	_dropout_timer += delta
	match _dropout_state:
		DropoutState.WAITING:
			if _dropout_timer >= _next_dropout_at:
				_dropout_state = DropoutState.DROPPING
				_dropout_timer = 0.0
		DropoutState.DROPPING:
			# ~0.2s of near-zero energy (cheap dread stutter).
			light_energy = _base_energy * randf_range(0.0, 0.05)
			if _dropout_timer >= 0.2:
				_dropout_state = DropoutState.RECOVERING
				_dropout_timer = 0.0
				_recover_subtimer = 0.0
		DropoutState.RECOVERING:
			# Rapid ~50ms flicker chunks for ~0.8s while climbing back to base.
			_recover_subtimer += delta
			if _recover_subtimer >= 0.05:
				_recover_subtimer = 0.0
				flicker_chance = 0.6  # boost per-frame chance during recovery
			if _dropout_timer >= 0.8:
				flicker_chance = 0.04  # restore default
				_dropout_state = DropoutState.WAITING
				_dropout_timer = 0.0
				_next_dropout_at = randf_range(dropout_interval_min, dropout_interval_max)
			# During recovery fall through to ambient drift below for visible flicker.
			light_energy = _base_energy * (1.0 - randf() * flicker_strength * 0.9)
			return

	# Slight ambient drift
	light_energy = _base_energy * (1.0 - randf() * flicker_strength * 0.1)
