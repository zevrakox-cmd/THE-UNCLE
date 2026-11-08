extends Node
class_name GameplayRecorder

## GameplayRecorder — verifies held-item pixel-art logos (Key, Cutters, Fuse, VHS),
## Uncle Ravi's procedural limb stride & two-tone shading, and the Granny-style
## "YOU ESCAPED" ending screen when run with --write-movie.

var player: CharacterBody3D = null
var guest: CharacterBody3D = null
var frame_count: int = 0
const TOTAL_FRAMES: int = 240  # 4 seconds @ 60fps

func _ready() -> void:
	if not OS.has_feature("movie"):
		set_physics_process(false)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS

func _physics_process(delta: float) -> void:
	if not OS.has_feature("movie"):
		return
	if player == null:
		player = get_node_or_null("../Player") as CharacterBody3D
		if player and player.has_method("set_flashlight"):
			player.call("set_flashlight", true)
	if guest == null:
		guest = get_node_or_null("../Guest") as CharacterBody3D

	frame_count += 1
	var t: float = float(frame_count) / 60.0

	if frame_count == 5:
		Game.add_tape("birthday")
		Game.add_item("house_key")
	elif frame_count == 65:
		Game.add_item("cutters")
	elif frame_count == 125:
		Game.add_item("fuse")
	elif frame_count == 160:
		Game.show_ending(
			"YOU ESCAPED — THE FRONT DOOR",
			"With the chain cut, the alarm disarmed, and the old brass deadbolt turned, the front door finally gives way.\n\nCold monsoon rain hits your face as you sprint down the porch steps into the empty street.\n\nBehind you, Uncle Ravi stands motionless in the doorway, watching you vanish into the fog."
		)

	if player != null and frame_count < 160:
		_animate_player_tour(t, delta)

	match frame_count:
		45:
			_save_screenshot("res://debug_frames/capture_9_held_key.png")
		105:
			_save_screenshot("res://debug_frames/capture_10_uncle_stride_and_cutters.png")
		145:
			_save_screenshot("res://debug_frames/capture_11_held_fuse.png")
		220:
			_save_screenshot("res://debug_frames/capture_12_you_escaped.png")

	if frame_count >= TOTAL_FRAMES:
		get_tree().quit(0)

func _save_screenshot(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img:
		img.save_png(ProjectSettings.globalize_path(path))

func _animate_player_tour(t: float, _delta: float) -> void:
	var head: Node3D = player.get_node_or_null("Head") as Node3D
	player.rotation = Vector3.ZERO
	player.velocity = Vector3.ZERO
	player.set("_mobile_input", Vector2.ZERO)

	if t < 1.0:
		# 1. Entry Hall with Old Brass Key held (gold key icon in HeldItemPanel)
		if head:
			head.rotation = Vector3(deg_to_rad(-6.0), deg_to_rad(22.0), 0.0)
		player.global_position = Vector3(6.6, 0.05, 3.1)
	elif t < 2.0:
		# 2. Dining Room watching Uncle Ravi stride + Bolt Cutters icon
		if head:
			head.rotation = Vector3(deg_to_rad(-8.0), deg_to_rad(-82.0), 0.0)
		player.global_position = Vector3(12.0, 0.05, 2.2)
		if guest:
			var walk_t: float = t - 1.0
			guest.state = 1  # State.PATROL (walks with stride without triggering catch)
			guest.velocity = Vector3(-1.8, 0.0, 0.45)
			guest.global_position = Vector3(14.8 - walk_t * 0.8, 0.05, 1.4 + walk_t * 0.2)
			guest.rotation.y = deg_to_rad(105.0)
	else:
		# 3. Kitchen with Replacement Fuse icon in HeldItemPanel
		if head:
			head.rotation = Vector3(deg_to_rad(-8.0), deg_to_rad(-145.0), 0.0)
		player.global_position = Vector3(14.5, 0.05, 4.8)
