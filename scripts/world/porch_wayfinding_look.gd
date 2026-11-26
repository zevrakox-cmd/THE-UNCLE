extends Node3D
## Visual-only address number motivated by the existing warm porch practical.
## Draws nothing when the fixed threshold lacks a trustworthy wall surface.

const DOOR_X := 2.04
const MIN_DOOR_CLEAR_X := 0.98
const PLATE_SIZE := Vector2(0.32, 0.20)
const SAMPLE_POINTS := [
	Vector2(0.88, 1.82), Vector2(3.20, 1.82), Vector2(0.70, 1.75), Vector2(3.39, 1.75)
]
const PANEL_DEPTH := 0.009
const MAX_TRIES := 3

var _tried := 0


func _physics_process(_delta: float) -> void:
	_tried += 1
	var space := get_world_3d().direct_space_state
	if space != null:
		for point in SAMPLE_POINTS:
			if absf(point.x - DOOR_X) < MIN_DOOR_CLEAR_X + PLATE_SIZE.x * 0.5:
				continue
			var mount := _wall_mount(space, point)
			if not mount.is_empty():
				_attach_plate(mount["position"], mount["normal"])
				set_physics_process(false)
				print("[ThresholdDressing] address installed on authored wall support")
				return
	if _tried >= MAX_TRIES:
		set_physics_process(false)
		print("[ThresholdDressing] no full wall support; omitted address plate")


func _wall_hit(space: PhysicsDirectSpaceState3D, xy: Vector2) -> Dictionary:
	# Rays stay in the porch slab, away from the lower landing and upper rooms.
	var q := PhysicsRayQueryParameters3D.create(Vector3(xy.x, xy.y, 0.75), Vector3(xy.x, xy.y, -1.78), 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return {}
	var body := hit.get("collider") as StaticBody3D
	if body == null or body.name != &"HouseCollision":
		return {}
	var normal: Vector3 = hit.get("normal", Vector3.ZERO)
	if normal.dot(Vector3.BACK) < 0.98:
		return {}
	var owner_id := body.shape_find_owner(int(hit.get("shape", -1)))
	if owner_id < 0:
		return {}
	var source := body.shape_owner_get_owner(owner_id) as CollisionShape3D
	if source == null:
		return {}
	var surface := String(source.name).to_lower()
	if not (surface.begins_with("home") or surface.begins_with("plasterwhite") or surface.begins_with("concretebare")):
		return {}
	hit["wall_shape"] = source
	return hit


func _wall_mount(space: PhysicsDirectSpaceState3D, xy: Vector2) -> Dictionary:
	var center := _wall_hit(space, xy)
	if center.is_empty():
		return {}
	var half := PLATE_SIZE * 0.56
	var pts := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(-half.x, half.y), half]
	var pivot: Vector3 = center["position"]
	var normal: Vector3 = center["normal"]
	for offset in pts:
		var sample := _wall_hit(space, xy + offset)
		if sample.is_empty() or sample["wall_shape"] != center["wall_shape"]:
			return {}
		var p: Vector3 = sample["position"]
		var n: Vector3 = sample["normal"]
		if absf((p - pivot).dot(normal)) > 0.006 or n.dot(normal) < 0.995:
			return {}
	return center


func _attach_plate(surface: Vector3, wall_normal: Vector3) -> void:
	var back := MeshInstance3D.new()
	back.name = "BriarLaneAddressEnamel"
	var panel := BoxMesh.new()
	panel.size = Vector3(PLATE_SIZE.x, PLATE_SIZE.y, PANEL_DEPTH)
	back.mesh = panel
	var enamel := StandardMaterial3D.new()
	enamel.albedo_color = Color(0.12, 0.072, 0.058)
	enamel.roughness = 0.72
	enamel.metallic = 0.18
	back.material_override = enamel
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	back.visibility_range_end = 24.0
	back.set_meta("psx_disable", true)
	add_child(back)
	back.global_position = surface + wall_normal * (PANEL_DEPTH * 0.5 + 0.009)
	back.look_at(back.global_position + wall_normal, Vector3.UP, true)

	var numeral := Label3D.new()
	numeral.name = "BriarLaneAddressNumeral"
	numeral.text = "12"
	numeral.font_size = 80
	numeral.pixel_size = 0.00145
	numeral.outline_size = 0
	numeral.modulate = Color(0.82, 0.71, 0.56)
	numeral.shaded = true
	numeral.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	numeral.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	numeral.visibility_range_end = 24.0
	back.add_child(numeral)
	numeral.position = Vector3(0.0, 0.0, PANEL_DEPTH * 0.5 + 0.001)
