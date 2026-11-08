extends Interactable

## The car (backyard, through kitchen back door). Only reachable at 5:50 AM+ (Act 4).
## Ending F trigger — "The Departure". When the player gets in the car, the
## house fades out, a montage plays, and the story ends anti-climactically:
## the player drove away before 6 AM.

var _triggered: bool = false

func _ready() -> void:
	super._ready()
	# Group "car_escape" is queried by guest_behavior.gd
	# (learned_escape_target) and referenced from scare_scheduler via the
	# legacy "car_interactable" alias below. Both names must exist for
	# inter-agent lookups to resolve.
	add_to_group("car_escape")
	add_to_group("car_interactable")
	prompt = "Get In Car"
	enabled = false  # only enabled in Act 4
	_ensure_visual()


func _ensure_visual() -> void:
	if find_child("CarVisual", false, false) != null:
		return
	var car_mesh := load("res://assets/models/vehicles/Suspicious Car.obj") as Mesh
	if car_mesh:
		var mi := MeshInstance3D.new()
		mi.name = "CarVisual"
		mi.mesh = car_mesh
		mi.scale = Vector3(1.65, 1.65, 1.65)
		mi.position = Vector3(0.0, -0.6, 0.0)
		var car_mat := StandardMaterial3D.new()
		car_mat.albedo_texture = load("res://assets/models/vehicles/Texture Black.png")
		car_mat.roughness = 0.4
		car_mat.metallic = 0.3
		mi.material_override = car_mat
		add_child(mi)

func _process(delta: float) -> void:
	if not _triggered and (Night.phase >= Night.Phase.ACT_4 or (Game.has_item("house_key") and Game.has_item("fuse"))):
		enabled = true

## Called by scare_scheduler.gd when Act 4 is reached.
func on_act4_reached() -> void:
	if not _triggered:
		enabled = true

func interact() -> void:
	if _triggered:
		return
	_triggered = true
	enabled = false
	# Ending F — the player chose to drive away. The original "you understand"
	# note is gone; in its place, the "you ran away" ending card. The player
	# gets in, the house gets smaller in the rearview mirror, and the night
	# ends with the voicemail playing one more time.
	# Trigger Ending F cinematic
	var seq: Node = null
	if is_instance_valid(Game):
		seq = Game.get("_ending_sequences")
	if seq and seq.has_method("play_ending_f"):
		seq.play_ending_f()

	if typeof(Game) != TYPE_NIL and Game != null and Game.has_method("queue_special_ending"):
		Game.queue_special_ending("F", "THE DEPARTURE", """You slide into the driver's seat. Keys in the ignition. You don't think about it. You just turn the key.

The engine catches.

Headlights cut the dark. The house shrinks in the rearview mirror — porch, kitchen window, the rocking chair on the porch — and then it's just dark road.

You don't look back.

A year passes.

New apartment. New number. New phone. The same voicemail, three missed calls from a number you stopped answering. You play it once more, on a Tuesday, because you can't remember the lullaby anymore.

The voice on the line is young, and kind, and sounds exactly like yours.

> "just come home."

You hang up.

The house is still there. You aren't.""")
	else:
		# Fallback — autoload not present (shouldn't happen in-game).
		Game.show_message("You drove away.", 3.0)
	Game.emit_noise(global_position, 1.0)
