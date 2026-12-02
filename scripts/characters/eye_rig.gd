extends RefCounted
## [P2-09] Eye gaze maths for the Uncle: the eyes lead the head (a short time constant, so they reach a target before
## the neck and head do), add a small saccade (a 2-3 deg dart every 0.4-1.2 s) and clamp to 25 deg, like a real eye.
## Pure maths: no nodes and no bones. The Mixamo rig has no eye bones, so the output is read by whatever draws the eyes
## (a bone on Medium and up, or a UV-offset eye decal; nothing on Low). Reduce Motion turns the saccades off; the lead stays.
##   var eyes := EyeRig.new(7); eyes.reduce_motion = A11y.reduce_motion
##   var gaze: Vector2 = eyes.update(delta, want_yaw_deg, want_pitch_deg)   # degrees, x = yaw, y = pitch

const MAX_DEG := 25.0
const LEAD_S := 0.15           # time constant of the lead towards the target
const SACCADE_DEG := 2.5       # largest dart from the centre of the gaze
const SACCADE_SNAP := 30.0     # how fast a dart lands (per second)

var reduce_motion := false

var _rng := RandomNumberGenerator.new()
var _yaw := 0.0
var _pitch := 0.0
var _sac := Vector2.ZERO
var _sac_target := Vector2.ZERO
var _sac_timer := 0.0


func _init(seed: int = 1) -> void:
	_rng.seed = seed


## Forget the current gaze (a cut, a new scene); the next update starts from the centre.
func reset() -> void:
	_yaw = 0.0
	_pitch = 0.0
	_sac = Vector2.ZERO
	_sac_target = Vector2.ZERO
	_sac_timer = 0.0


## Advance by `delta` seconds towards the gaze `want_yaw` / `want_pitch` (degrees). Returns the eye gaze in degrees.
func update(delta: float, want_yaw: float, want_pitch: float) -> Vector2:
	var k := 1.0 - exp(-delta / LEAD_S)
	_yaw = lerpf(_yaw, clampf(want_yaw, -MAX_DEG, MAX_DEG), k)
	_pitch = lerpf(_pitch, clampf(want_pitch, -MAX_DEG, MAX_DEG), k)
	if reduce_motion:
		_sac = Vector2.ZERO
	else:
		_sac_timer -= delta
		if _sac_timer <= 0.0:
			var a := _rng.randf_range(0.0, TAU)
			var r := _rng.randf_range(0.4, 1.0) * SACCADE_DEG
			_sac_target = Vector2(cos(a), sin(a)) * r
			_sac_timer = _rng.randf_range(0.4, 1.2)
		_sac = _sac.lerp(_sac_target, 1.0 - exp(-SACCADE_SNAP * delta))
	return Vector2(
		clampf(_yaw + _sac.x, -MAX_DEG, MAX_DEG),
		clampf(_pitch + _sac.y, -MAX_DEG, MAX_DEG))
