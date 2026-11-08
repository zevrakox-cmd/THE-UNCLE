extends Node3D
class_name WindowBreath

## WindowBreath — every window gets a small ColorRect overlay that fades
## in/out as condensation "breath" appears on the glass. Modulated by a
## slow sine + occasional random pulses.
##
## Implementation: we place QuadMesh-based "frosted glass" overlays in front
## of each window. We don't need real UI Camera/SubViewport — we just use
## transparent unlit MeshInstance3D quads on the window's outer face.
##
## Cheap because the per-frame work is just `n` sine evaluations; the
## meshes are static and only their modulate changes.

const WINDOW_DEFS: Array = [
	# [position, normal (rotation_y in degrees so quad faces inward)]
	{"pos": Vector3(8.0, 2.0, 0.1),  "rot_y": 0.0,   "size": Vector2(2.4, 1.4)},  # entry hall north
	{"pos": Vector3(12.0, 2.0, 0.1), "rot_y": 0.0,   "size": Vector2(2.4, 1.4)},  # entry hall north 2
	{"pos": Vector3(12.0, 2.0, 7.9), "rot_y": PI,   "size": Vector2(2.4, 1.4)},  # entry hall south
	{"pos": Vector3(16.0, 2.0, 7.9), "rot_y": PI,   "size": Vector2(2.4, 1.4)},  # dining south
	{"pos": Vector3(8.0, 6.0, 0.1),  "rot_y": 0.0,   "size": Vector2(2.4, 1.4)},  # upstairs north
	{"pos": Vector3(12.0, 6.0, 7.9), "rot_y": PI,   "size": Vector2(2.4, 1.4)},  # upstairs south
]
# Slow "breath" envelope — a sine wave with a 60s period, base alpha 0.18,
# amplitude 0.12. The MAX_ALPHA clamps the combined base + random pulse.
const BREATH_BASE := 0.18
const BREATH_AMPLITUDE := 0.12
const BREATH_PERIOD_S := 60.0
const BREATH_MAX_ALPHA := 0.55
# Per-window random pulse boost scheduling.
const PULSE_DECAY_PER_SEC := 0.3
const PULSE_FIRST_MIN_S := 15.0
const PULSE_FIRST_MAX_S := 60.0
const PULSE_NEXT_MIN_S := 20.0
const PULSE_NEXT_MAX_S := 60.0
const PULSE_PEAK_MIN := 0.3
const PULSE_PEAK_MAX := 0.5
# Z-offset for the overlay so it hovers just in front of the glass.
const OVERLAY_Z_OFFSET := -0.02

var _overlays: Array[MeshInstance3D] = []
var _pulses: Array[float] = []  # per-window random pulse boost (0..1)
var _next_pulse: Array[float] = []

func _ready() -> void:
	set_process(false)

func _build_overlays() -> void:
	for d in WINDOW_DEFS:
		var mi := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = d["size"]
		mi.mesh = q
		mi.position = d["pos"]
		mi.rotation.y = d["rot_y"]
		# Push 2cm in front of the glass (offset along local -Z so the quad
		# hovers just in front of the window surface regardless of rotation).
		mi.position += Vector3(0, 0, OVERLAY_Z_OFFSET)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.7, 0.75, 0.85, 0.0)  # starts invisible
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mi.material_override = mat
		add_child(mi)
		_overlays.append(mi)
		_pulses.append(0.0)
		_next_pulse.append(randf_range(PULSE_FIRST_MIN_S, PULSE_FIRST_MAX_S))

func _process(delta: float) -> void:
	if Night and Night.survived:
		# Fade everything out cleanly.
		for mi in _overlays:
			if mi.material_override is StandardMaterial3D:
				var m := mi.material_override as StandardMaterial3D
				m.albedo_color.a = 0.0
		return
	var t := Time.get_ticks_msec() / 1000.0
	for i in _overlays.size():
		# Slow 60s-period sin wave + small random pulse, modulated.
		var base: float = BREATH_BASE + BREATH_AMPLITUDE * sin(t * (TAU / BREATH_PERIOD_S) + float(i) * 1.3)
		# Decay pulse boost and possibly schedule a new one.
		_pulses[i] = maxf(0.0, _pulses[i] - delta * PULSE_DECAY_PER_SEC)
		_next_pulse[i] -= delta
		if _next_pulse[i] <= 0.0:
			_pulses[i] = randf_range(PULSE_PEAK_MIN, PULSE_PEAK_MAX)
			_next_pulse[i] = randf_range(PULSE_NEXT_MIN_S, PULSE_NEXT_MAX_S)
		var alpha: float = clampf(base + _pulses[i], 0.0, BREATH_MAX_ALPHA)
		var m: StandardMaterial3D = _overlays[i].material_override as StandardMaterial3D
		m.albedo_color.a = alpha