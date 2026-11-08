extends Interactable

## Generic pickup: chain cutters, fuse, keys, etc. Goes into Game.inventory.
## If key_id is set, it also unlocks any Door whose required_key_id matches.

## Identifier for the inventory slot this pickup populates (e.g. "cutters", "fuse", "key_basement").
@export var item_id: String = "cutters"
## Player-facing display name shown in the pickup prompt and pickup message.
@export var item_name: String = "Chain Cutters"
## When non-empty, the matching Door.required_key_id will be auto-unlocked on pickup.
@export var key_for: String = ""  # set for keys: matches Door.required_key_id

## Sets the default prompt text based on the configured item_name.
func _ready() -> void:
	super._ready()
	prompt = "Pick up " + item_name
	_ensure_visual()

## Pickups ship as collision-only volumes, and these three gate the escape
## chain — an unfindable fuse, key or cutter blocks an ending outright.
const _ITEM_COLORS := {
	"fuse": Color(0.30, 0.28, 0.24),
	"house_key": Color(0.66, 0.52, 0.22),
	"cutters": Color(0.45, 0.18, 0.16),
}

## Build a solid sized to the pickup's own hit shape; bail out if a prop
## builder already parented a visual here.
func _ensure_visual() -> void:
	for child in get_children():
		if child is MeshInstance3D or child.name == "PropVisual":
			return

	# 1. Keys: authentic vintage brass key model
	if "key" in item_id.to_lower():
		var key_mesh := load("res://assets/items/key/key.obj") as Mesh
		if key_mesh:
			var mi := MeshInstance3D.new()
			mi.name = "PropVisual"
			mi.mesh = key_mesh
			mi.scale = Vector3(0.18, 0.18, 0.18)
			mi.rotation_degrees = Vector3(90, 0, 45)
			mi.position = Vector3(0.0, -0.05, 0.0)
			var key_mat := StandardMaterial3D.new()
			key_mat.albedo_texture = load("res://assets/items/key/KeyBake-V2.0_512.png")
			key_mat.roughness = 0.35
			key_mat.metallic = 0.85
			mi.material_override = key_mat
			add_child(mi)
			return

	# 2. Fuse: cylindrical ceramic electrical cartridge with brass endcaps
	if item_id == "fuse":
		var mi := MeshInstance3D.new()
		mi.name = "PropVisual"
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.035
		cyl.bottom_radius = 0.035
		cyl.height = 0.12
		mi.mesh = cyl
		mi.rotation_degrees = Vector3(0, 0, 90)
		mi.position = Vector3(0.0, -0.02, 0.0)
		var fuse_mat := StandardMaterial3D.new()
		fuse_mat.albedo_color = Color(0.85, 0.82, 0.72)
		fuse_mat.metallic = 0.4
		fuse_mat.roughness = 0.3
		mi.material_override = fuse_mat
		add_child(mi)
		return

	# 3. Cutters / Tools: fallback to prop box
	var glb_path := "res://assets/interior/props/box2.glb" if item_id == "cutters" else "res://assets/interior/props/box3.glb"
	if ResourceLoader.exists(glb_path):
		var packed := load(glb_path) as PackedScene
		if packed:
			var inst := packed.instantiate() as Node3D
			inst.name = "PropVisual"
			inst.scale = Vector3(0.28, 0.22, 0.28) if item_id == "cutters" else Vector3(0.20, 0.16, 0.20)
			inst.position = Vector3(0.0, -0.06, 0.0)
			add_child(inst)


## Same mid-air problem as notes and tapes: the authored y assumes a surface the
## procedural house may not have under this slot, and the daily item shuffle
## moves these between slots after the build. Rest it on the real surface below.
func _snap_to_surface(mi: MeshInstance3D, size: Vector3) -> void:
	await get_tree().create_timer(2.0).timeout
	if not is_instance_valid(mi):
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
	mi.position = Vector3(0.0, surface_y - here.y + size.y * 0.5 + 0.004, 0.0)

## Picks up the item, adds it to Game.inventory, and queue_frees this node.
func interact() -> void:
	if typeof(Game) != TYPE_NIL and Game != null:
		Game.add_item(item_id)
		Game.show_message("Acquired: " + item_name, 2.5)
		var p = Game.player if "player" in Game else null
		if p != null and p.has_method("hold_item"):
			p.call("hold_item", item_id)
	if key_for != "":
		get_tree().call_group("door", "try_unlock", key_for)
	# Mark picked up so save_manager knows to skip / re-free this node on load.
	set_meta("picked_up", true)
	queue_free()
