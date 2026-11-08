extends Interactable

## Tape pickup: a VHS tape. Adds to tapes_found on the Game manager so the TV
## knows what content to play. Has a "label" (color/wear/hand) that determines
## the prompt flavor and the procedural texture generated for the TV.

@export var tape_id: String = "birthday"
@export var label: Dictionary = {}

## Drives the visible label strip from the same `label.color` the prompt already
## uses, so a tape that reads "red label" also looks like one.
const _LABEL_COLORS := {
	"plain": Color(0.78, 0.76, 0.70),
	"white": Color(0.86, 0.85, 0.80),
	"cream": Color(0.82, 0.77, 0.62),
	"yellow": Color(0.85, 0.78, 0.32),
	"red": Color(0.62, 0.20, 0.18),
	"blue": Color(0.24, 0.34, 0.55),
	"green": Color(0.28, 0.44, 0.28),
}

func _ready() -> void:
	super._ready()
	prompt = _build_prompt()
	_ensure_visual()


## Same gap as the notes: scene tapes are collision-only, so the collectible the
## whole TV chain depends on cannot be seen. Build a cassette from the tape's own
## hit shape; bail out if a visual is already parented here.
func _ensure_visual() -> void:
	for child in get_children():
		if child is MeshInstance3D or child.name == "TapeVisual":
			return
	var glb_path := "res://assets/items/vhs/vhs.glb"
	if not ResourceLoader.exists(glb_path):
		glb_path = "res://assets/props/interior/vhs.glb"
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed:
			var inst := packed.instantiate() as Node3D
			inst.name = "TapeVisual"
			inst.scale = Vector3(0.35, 0.35, 0.35)
			inst.position = Vector3(0.0, -0.02, 0.0)
			add_child(inst)
			return

	# Fallback box if model not found
	var box_path := "res://assets/interior/props/box3.glb"
	if ResourceLoader.exists(box_path):
		var packed_b := load(box_path) as PackedScene
		if packed_b:
			var inst_b := packed_b.instantiate() as Node3D
			inst_b.name = "TapeVisual"
			inst_b.scale = Vector3(0.22, 0.08, 0.14)
			inst_b.position = Vector3(0.0, -0.04, 0.0)
			add_child(inst_b)


## Same mid-air problem as the notes: the authored y assumes a surface that the
## procedural house may not have under this slot, and the daily item shuffle
## moves tapes between slots after the build anyway. Rest the cassette on the
## world surface that is actually below wherever it ends up.
func _snap_to_surface(holder: Node3D, size: Vector3) -> void:
	await get_tree().create_timer(2.0).timeout
	if not is_instance_valid(holder):
		return
	var world := get_world_3d()
	if world == null:
		return
	var here := global_position
	var query := PhysicsRayQueryParameters3D.create(
		here + Vector3(0.0, 0.05, 0.0), here - Vector3(0.0, 1.8, 0.0), 1)
	query.exclude = [self]
	var hit: Dictionary = world.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var surface_y: float = (hit["position"] as Vector3).y
	if here.y - surface_y <= 0.30:
		return
	# Sit the shell's underside on the surface rather than its centre.
	holder.position = Vector3(0.0, surface_y - here.y + size.y * 0.5 + 0.004, 0.0)


func _plastic_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.09, 0.10)
	mat.roughness = 0.55
	return mat


func _label_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.8
	var key := String(label.get("color", "plain")).to_lower()
	mat.albedo_color = _LABEL_COLORS[key] if _LABEL_COLORS.has(key) else _LABEL_COLORS["plain"]
	return mat


func _build_prompt() -> String:
	var color: String = label.get("color", "plain")
	var wear: String = label.get("wear", "")
	var hand: String = label.get("hand", "")
	var title: String = Game.tape_title(tape_id)
	var label_str := ""
	if color != "":
		label_str += color + " label"
	if wear != "":
		if label_str != "":
			label_str += ", " + wear
		else:
			label_str += wear
	if hand != "":
		if label_str != "":
			label_str += ", " + hand
		else:
			label_str += hand
	return "Pick up %s - *%s*" % [title, label_str]

func interact() -> void:
	Game.add_tape(tape_id)
	# First-moments: fire the "first time picking up a tape" VHS-insert beat.
	if Game and Game.has_method("get_first_moments"):
		var fm = Game.call("get_first_moments")
		if fm and fm.has_method("notify_tape_picked_up"):
			fm.call("notify_tape_picked_up", self)
	# Mark picked up so save_manager knows to skip / re-free this node on load.
	set_meta("picked_up", true)
	queue_free()
