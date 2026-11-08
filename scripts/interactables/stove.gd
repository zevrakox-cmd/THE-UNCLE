extends Interactable

## Kitchen stove — "Turn On" prompt. Adds a small visible flame mesh
## (orange flickering cylinder), plays a brief sizzle/cooking sound, and
## adds a warm PointLight above the burners. Press again to turn off.

var _on: bool = false
var _flame: MeshInstance3D = null
var _light: OmniLight3D = null
var _flicker_timer: float = 0.0

## Registers the stove group and sets the default interact prompt.
func _ready() -> void:
	super._ready()
	add_to_group("stove")
	prompt = "Turn On"

## Animates the flame mesh and warm light while the burner is on.
func _process(delta: float) -> void:
	if not _on or _flame == null:
		return
	# Flame flicker: small scale + y-position wobble every frame.
	_flicker_timer += delta
	var wobble: float = sin(_flicker_timer * 14.0) * 0.5 + cos(_flicker_timer * 21.0) * 0.5
	_flame.scale = Vector3(1.0 + wobble * 0.15, 1.0 + wobble * 0.25, 1.0 + wobble * 0.15)
	if _light:
		_light.light_energy = 0.7 + wobble * 0.3

## Toggles the stove on/off: lights the burner and plays a sizzle, or tears down the visuals.
func interact() -> void:
	if _on:
		_turn_off()
		return
	_turn_on()

## Builds the flame mesh + warm light, plays a sizzle sound, and announces the burner.
func _turn_on() -> void:
	_on = true
	prompt = "Turn Off"
	# Build the flame visual if not present.
	if _flame == null:
		_flame = MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.10
		cone.height = 0.18
		_flame.mesh = cone
		_flame.position = Vector3(0, 0.95, 0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.55, 0.15)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.4, 0.1)
		mat.emission_energy_multiplier = 2.0
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flame.material_override = mat
		add_child(_flame)
	# Warm point light hovering above the flame.
	if _light == null:
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.55, 0.2)
		_light.light_energy = 0.8
		_light.omni_range = 3.0
		_light.position = Vector3(0, 1.05, 0)
		add_child(_light)
	# Cooking sizzle: a 0.8s burst.
	_play_cooking()
	Game.show_message("The burner clicks on. Old gas, but it still lights.", 2.0)
	Game.emit_noise(global_position, 0.3)

## Removes the flame mesh and warm light, restoring the "Turn On" prompt.
func _turn_off() -> void:
	_on = false
	prompt = "Turn On"
	if _flame:
		_flame.queue_free()
		_flame = null
	if _light:
		_light.queue_free()
		_light = null
	Game.show_message("The burner goes quiet.", 1.5)

## Generates and plays a short procedural sizzle SFX via the Audio autoload.
func _play_cooking() -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio == null or not audio.has_method("play_sfx"):
		return
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = 22050.0
	stream.buffer_length = 0.8
	audio.call("play_sfx", stream, -8.0)