extends Interactable
const RecordedSFX := preload("res://scripts/audio/recorded_sfx.gd")

## TV Remote - granny-style walk-up interaction on the coffee table.
## Clicking the remote powers on the TV / cycles through all 4 channels,
## flashes the screen, and emits a sound lure that draws Uncle Nadeem to investigate.

func _ready() -> void:
	super._ready()
	add_to_group("tv_remote")
	_ensure_visual()
	_update_prompt()


func _ensure_visual() -> void:
	if find_child("RemoteVisual", false, false) != null:
		return
	var mi := MeshInstance3D.new()
	mi.name = "RemoteVisual"
	var box := BoxMesh.new()
	box.size = Vector3(0.12, 0.03, 0.22)
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.12, 0.12, 0.14)
	mat.roughness = 0.6
	mat.metallic = 0.2
	mi.material_override = mat

	# Infrared LED on the front tip
	var led := MeshInstance3D.new()
	led.name = "InfraredLED"
	var led_box := BoxMesh.new()
	led_box.size = Vector3(0.02, 0.015, 0.02)
	led.mesh = led_box
	led.position = Vector3(0.0, 0.01, -0.11)
	var led_mat := StandardMaterial3D.new()
	led_mat.albedo_color = Color(0.7, 0.08, 0.08)
	led_mat.emission_enabled = true
	led_mat.emission = Color(0.8, 0.1, 0.1)
	led.material_override = led_mat
	mi.add_child(led)

	# Button pad surface
	var pad := MeshInstance3D.new()
	pad.name = "ButtonPad"
	var pad_box := BoxMesh.new()
	pad_box.size = Vector3(0.08, 0.01, 0.14)
	pad.mesh = pad_box
	pad.position = Vector3(0.0, 0.016, 0.01)
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.24, 0.25, 0.28)
	pad_mat.roughness = 0.8
	pad.material_override = pad_mat
	mi.add_child(pad)

	add_child(mi)


func _process(_delta: float) -> void:
	# Keep prompt synchronized with TV channel state
	_update_prompt()


func _update_prompt() -> void:
	var tv := get_tree().get_first_node_in_group("tv")
	if tv != null and is_instance_valid(tv) and tv.has_method("get_next_channel_name"):
		var next_name: String = str(tv.call("get_next_channel_name"))
		prompt = "Use Remote: Switch to %s" % next_name
	else:
		prompt = "Use Remote: Next Channel"


func interact() -> void:
	var tv := get_tree().get_first_node_in_group("tv")
	if tv == null or not is_instance_valid(tv):
		Game.show_message("The TV is too far away.", 1.5)
		return

	# Infrared click sound
	if Audio != null and Audio.has_method("play_sfx"):
		Audio.play_sfx(RecordedSFX.stream("remote_button"), -10.0)   # was a missing id: the remote was silent

	if tv.has_method("remote_cycle_channel"):
		tv.call("remote_cycle_channel")
	elif tv.has_method("change_channel"):
		tv.call("change_channel", 1)

	_update_prompt()
