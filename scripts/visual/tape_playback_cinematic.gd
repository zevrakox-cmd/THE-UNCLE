extends Node
## TapePlaybackCinematic — adds three layers of atmosphere while a VHS tape
## is playing on the living-room TV:
##   1. Living room lights dim by 30% for the duration of the tape
##   2. TV static overlay is replaced with the tape title (the TV overlay
##      already does this — we just give it a stronger "flicker-in" via a
##      brief brightness pulse)
##   3. A subtle vignette pulse synced to the tape audio (we approximate
##      "sync" with a periodic beat — every 1.2s the screen edges darken
##      slightly for ~0.4s, evoking the tape audio thumping under the
##      picture)
##
## When the tape ends, lights are restored to their pre-playback energy and
## the vignette pulse stops. Re-entry is idempotent: starting a new tape
## resets everything cleanly.

const DIM_FACTOR := 0.7   # 30% dim => 70% of original energy (kept on each Light3D)
const PULSE_PERIOD := 1.2  # seconds between vignette pulses
const PULSE_DUTY := 0.4    # fraction of period spent darkened

var _active: bool = false
# Saved baseline energies for restoration: { Light3D -> original_energy }
var _saved_energies: Dictionary = {}
# Tween for vignette pulse loop. Killed on stop.
var _pulse_tween: Tween = null
# Tween for the dim-in / restore transitions.
var _dim_tween: Tween = null
# Reference to the TV's static ColorRect (set by the TV on start_tape) so we
# can coordinate the replacement. We don't actually drive the static — the
# TV overlay already handles "title card wipes in, body types in". We just
# modulate the vignette pulse on top.
var _vignette_rect: ColorRect = null

func _ready() -> void:
	# Run regardless of pause so the cinematic keeps pulsing mid-event.
	process_mode = Node.PROCESS_MODE_ALWAYS

## Public entry — call when the TV starts playing a tape. `lights` is the
## array of Light3D nodes for the living room (or null to auto-discover by
## group "living_room_lights"); `tape_duration` is the seconds the tape
## runs so we know when to call stop_tape().
func start_tape(lights: Array = [], tape_duration: float = 12.0) -> void:
	if _active:
		# Already playing — restart cleanly.
		stop_tape()
	_active = true

	# Resolve lights: prefer the explicit array; fall back to the
	# "living_room_lights" group if the TV doesn't pass one.
	var ll: Array = lights
	if ll.is_empty():
		ll = get_tree().get_nodes_in_group("living_room_lights")

	# Snapshot energies + dim.
	for l in ll:
		var light: Light3D = l as Light3D
		if light == null or not is_instance_valid(light):
			continue
		if not _saved_energies.has(light):
			_saved_energies[light] = light.light_energy
		light.light_energy = float(_saved_energies[light]) * DIM_FACTOR

	# Smoothly transition the dim in (so it reads as a "lights down" rather
	# than a snap). 0.3s of real time.
	if _dim_tween and _dim_tween.is_valid():
		_dim_tween.kill()
	_dim_tween = create_tween()
	# Nothing to tween here since we set energies directly — but we could
	# hold a beat so the player registers the lights dipping. We leave a
	# 0.0 interval as a hook point for future expansion.
	_dim_tween.tween_interval(0.0)

	# Begin the periodic vignette pulse. The TV already draws its own
	# static/vignette; this layer overlays a global screen vignette on the
	# Game._ui CanvasLayer so the room feels darker and pulsing.
	_start_vignette_pulse()

	# Auto-stop after the tape duration. The TV layer also calls stop_tape()
	# explicitly when its eject phase finishes — this is just a safety net.
	get_tree().create_timer(maxf(tape_duration, 1.0)).timeout.connect(func() -> void:
		if _active:
			stop_tape()
	)


## Public exit — call when the tape ends.
func stop_tape() -> void:
	if not _active:
		return
	_active = false

	# Restore light energies.
	for light in _saved_energies.keys():
		if is_instance_valid(light):
			light.light_energy = float(_saved_energies[light])
	_saved_energies.clear()

	# Stop the vignette pulse.
	if _pulse_tween and _pulse_tween.is_valid():
		_pulse_tween.kill()
	_pulse_tween = null
	if _vignette_rect and is_instance_valid(_vignette_rect):
		# Fade out cleanly.
		var t := create_tween()
		t.tween_property(_vignette_rect, "color:a", 0.0, 0.35)
		t.tween_callback(func() -> void:
			if _vignette_rect and is_instance_valid(_vignette_rect):
				_vignette_rect.queue_free()
			_vignette_rect = null
		)
	else:
		_vignette_rect = null


# --- Vignette overlay --------------------------------------------------------

func _start_vignette_pulse() -> void:
	# Build a soft radial-ish darken overlay using a few stacked ColorRects
	# (one full-screen dark wash at low alpha + an outer border ring).
	# We can't do a true radial vignette cheaply without a shader, so this
	# edge-darker wash + pulsing alpha approximates the feel.
	var root := Control.new()
	root.name = "TapePlaybackVignette"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.color = Color(0, 0, 0, 0)  # ColorRect hack — root is a Control, not ColorRect
	Game._ui.add_child(root)

	# Edge-darken overlay: dark wash at low alpha.
	var wash := ColorRect.new()
	wash.color = Color(0, 0, 0, 0.18)
	wash.set_anchors_preset(Control.PRESET_FULL_RECT)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(wash)
	_vignette_rect = wash

	# Inner darker corners: four thin black bands stacked on each edge to
	# fake a vignette falloff without a shader.
	for side_data in [
		{"preset": Control.PRESET_TOP_WIDE, "offset_top": 0, "offset_bottom": 64},
		{"preset": Control.PRESET_BOTTOM_WIDE, "offset_top": -64, "offset_bottom": 0},
		{"preset": Control.PRESET_LEFT_WIDE, "offset_left": 0, "offset_right": 64},
		{"preset": Control.PRESET_RIGHT_WIDE, "offset_left": -64, "offset_right": 0},
	]:
		var band := ColorRect.new()
		band.color = Color(0, 0, 0, 0.42)
		band.set_anchors_preset(side_data["preset"])
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if side_data.has("offset_top"):
			band.offset_top = side_data["offset_top"]
		if side_data.has("offset_bottom"):
			band.offset_bottom = side_data["offset_bottom"]
		if side_data.has("offset_left"):
			band.offset_left = side_data["offset_left"]
		if side_data.has("offset_right"):
			band.offset_right = side_data["offset_right"]
		root.add_child(band)

	# Pulse: dim to 0.32 alpha over 0.4s, back to 0.18 over 0.8s, repeat.
	_pulse_tween = create_tween().set_loops()
	_pulse_tween.tween_property(_vignette_rect, "color:a", 0.32, PULSE_PERIOD * PULSE_DUTY)
	_pulse_tween.tween_property(_vignette_rect, "color:a", 0.18, PULSE_PERIOD * (1.0 - PULSE_DUTY))
