extends RefCounted
## Put an actual meal on the imported model's dishes, measured in world space.
## Instanced rice/ingredients cost a handful of draws and share simple materials.

static func _material(tint: Color, gloss: float = 0.85) -> StandardMaterial3D:
	var surface: StandardMaterial3D = StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = gloss
	return surface

static func _food_material(texture_file: String, gloss: float = 0.85) -> StandardMaterial3D:
	var surface: StandardMaterial3D = _material(Color.WHITE, gloss)
	surface.albedo_texture = load("res://assets/story_art/" + texture_file) as Texture2D
	surface.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	surface.uv1_scale = Vector3(2.0, 2.0, 1.0)
	return surface

static func _instances(host: Node3D, label: String, geometry: Mesh, transforms: Array[Transform3D], surface: Material) -> void:
	var instances: MultiMesh = MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = geometry
	instances.instance_count = transforms.size()
	for ordinal: int in transforms.size():
		instances.set_instance_transform(ordinal, transforms[ordinal])
	var batch: MultiMeshInstance3D = MultiMeshInstance3D.new()
	batch.name = label
	batch.multimesh = instances
	batch.material_override = surface
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(batch)

static func _meal(host: Node3D, seed_value: int) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = seed_value
	var grain: SphereMesh = SphereMesh.new()
	grain.radius = 0.5
	grain.height = 1.0
	grain.radial_segments = 6
	grain.rings = 2
	var rice_mound: MeshInstance3D = MeshInstance3D.new()
	rice_mound.name = "RiceMound"
	var mound_mesh: SphereMesh = SphereMesh.new()
	mound_mesh.radius = 0.5
	mound_mesh.height = 1.0
	mound_mesh.radial_segments = 12
	mound_mesh.rings = 4
	rice_mound.mesh = mound_mesh
	rice_mound.scale = Vector3(0.22, 0.028, 0.20)
	rice_mound.position = Vector3(-0.026, 0.014, 0.0)
	rice_mound.material_override = _food_material("basmati_rice_tile.png")
	rice_mound.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(rice_mound)
	var gravy: MeshInstance3D = MeshInstance3D.new()
	gravy.name = "MuttonSalan"
	gravy.mesh = grain
	gravy.scale = Vector3(0.16, 0.024, 0.20)
	gravy.position = Vector3(0.065, 0.013, 0.0)
	gravy.material_override = _food_material("mutton_salan_tile.png", 0.45)
	gravy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(gravy)
	var meat: Array[Transform3D] = []
	var herbs: Array[Transform3D] = []
	for ordinal: int in 7:
		var chunk_basis: Basis = Basis.from_euler(Vector3(random.randf(), random.randf(), random.randf())).scaled(Vector3(0.035, 0.024, 0.032))
		meat.append(Transform3D(chunk_basis, Vector3(random.randf_range(0.025, 0.11), 0.029, random.randf_range(-0.06, 0.06))))
	for ordinal: int in 12:
		herbs.append(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3(0.014, 0.003, 0.007)), Vector3(random.randf_range(0.01, 0.12), 0.043, random.randf_range(-0.065, 0.065))))
	_instances(host, "MuttonPieces", grain, meat, _food_material("mutton_salan_tile.png", 0.6))
	_instances(host, "Coriander", grain, herbs, _material(Color(0.13, 0.23, 0.055)))

static func apply(house_root: Node, dressing: Node3D) -> void:
	var house_model: Node = house_root.get_node_or_null("HouseModel")
	if house_model == null:
		return
	for ordinal: int in range(1, 4):
		var dish: MeshInstance3D = house_model.find_child("Dish_%03d" % ordinal, true, false) as MeshInstance3D
		if dish == null:
			continue
		var bounds: AABB = dish.global_transform * dish.get_aabb()
		var portion: Node3D = Node3D.new()
		portion.name = "ServedDinner%d" % ordinal
		dressing.add_child(portion)
		# The rim is higher than the plate's bowl; food sits above its inner well.
		portion.global_position = Vector3(bounds.get_center().x, bounds.end.y - 0.018, bounds.get_center().z)
		_meal(portion, 931 + ordinal)
	# Chachu's plate: the supplied ceramic plate (retro interior pack), not a cylinder
	var plate_scene := load("res://assets/interior/props/plate2.glb") as PackedScene
	if plate_scene != null:
		var chachu_plate := plate_scene.instantiate() as Node3D
		chachu_plate.name = "ChachuDinnerPlate"
		dressing.add_child(chachu_plate)
		chachu_plate.scale = Vector3.ONE * 0.95
		chachu_plate.global_position = Vector3(6.88, 1.525, -6.89)
	var chachu_portion: Node3D = Node3D.new()
	chachu_portion.name = "ServedDinnerChachu"
	dressing.add_child(chachu_portion)
	chachu_portion.global_position = Vector3(6.88, 1.55, -6.89)
	_meal(chachu_portion, 941)
	# Move the oversized imported cereal bowl out of the seated sight line.
	var bowl: MeshInstance3D = house_model.find_child("Cereal_bowl_001", true, false) as MeshInstance3D
	if bowl != null:
		var bowl_was := bowl.position
		bowl.position += bowl.get_parent_node_3d().global_basis.inverse() * Vector3(0.45, 0.0, 0.12)
		if _support_top(house_model, bowl) == -INF:   # moved off the table edge: keep it where it was
			bowl.position = bowl_was
		var bowl_bounds: AABB = bowl.global_transform * bowl.get_aabb()
		var curry: MeshInstance3D = MeshInstance3D.new()
		curry.name = "ServingBowlSalan"
		var curry_surface: CylinderMesh = CylinderMesh.new()
		curry_surface.top_radius = 0.085   # inside the bowl's rim (0.138 spilled over it)
		curry_surface.bottom_radius = 0.085
		curry_surface.height = 0.012
		curry_surface.radial_segments = 16
		curry.mesh = curry_surface
		curry.material_override = _food_material("mutton_salan_tile.png", 0.48)
		dressing.add_child(curry)
		curry.global_position = Vector3(bowl_bounds.get_center().x, bowl_bounds.end.y + 0.002, bowl_bounds.get_center().z)
		var pieces: Array[Transform3D] = []
		var garnish: Array[Transform3D] = []
		var chunk: SphereMesh = SphereMesh.new()
		chunk.radius = 0.5
		chunk.height = 1.0
		chunk.radial_segments = 7
		chunk.rings = 3
		for ordinal: int in 9:
			var angle: float = float(ordinal) * 2.4
			var radius: float = 0.012 + 0.0065 * float(ordinal)
			pieces.append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3(0.026, 0.018, 0.024)), Vector3(cos(angle) * radius, 0.012, sin(angle) * radius)))
			garnish.append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3(0.012, 0.002, 0.006)), Vector3(sin(angle) * radius, 0.022, cos(angle) * radius)))
		_instances(curry, "SalanPieces", chunk, pieces, _food_material("mutton_salan_tile.png", 0.55))
		_instances(curry, "SalanHerbs", chunk, garnish, _material(Color(0.13, 0.23, 0.055)))

	settle_tableware(house_model, dressing)


# ---- nothing hangs in the air -----------------------------------------------------------------------------------------
# Plates, cups, bowls and the food on them sit on the visible top of the table / counter under them (collision boxes are
# often taller or lower than the painted surface, and a hard-coded height drifts as soon as the model changes).
const TABLEWARE := ["plate", "cup", "mug", "dish", "bowl", "glass", "tray", "saucer", "kettle", "teapot", "spoon", "fork", "pot"]


static func _world_aabb(n: Node) -> AABB:
	var out := AABB()
	var first := true
	var list: Array = [n] if n is MeshInstance3D else []
	list.append_array(n.find_children("*", "MeshInstance3D", true, false))
	for m in list:
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var b := mi.global_transform * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


## Highest flat-ish visible surface (tables, counters, shelves as separate meshes) under the prop's footprint, within
## 0.30 m below its bottom; -INF if none.
static func _support_top(house_model: Node, prop: Node) -> float:
	var b := _world_aabb(prop)
	if b.size == Vector3.ZERO:
		return -INF
	var c := b.get_center()
	var best := -INF
	for m in house_model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == prop or prop.is_ancestor_of(mi) or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var s := mi.global_transform * mi.get_aabb()
		if s.size.x < 0.3 or s.size.z < 0.3:   # other small props are not a table
			continue
		if c.x < s.position.x or c.x > s.end.x or c.z < s.position.z or c.z > s.end.z:
			continue
		var top := s.end.y
		if top <= b.position.y + 0.02 and top >= b.position.y - 0.30 and top > best:
			best = top
	return best


static func _settle(house_model: Node, prop: Node3D) -> void:
	var b := _world_aabb(prop)
	if b.size == Vector3.ZERO:
		return
	var top := _support_top(house_model, prop)
	if top == -INF:
		return
	var gap := b.position.y - top
	if gap > 0.004:
		prop.global_position.y -= gap - 0.002


static func settle_tableware(house_model: Node, dressing: Node3D) -> void:
	if house_model == null:
		return
	var props: Array[Node3D] = []
	for m in house_model.find_children("*", "MeshInstance3D", true, false):
		var nm := String((m as Node).name).to_lower()
		for k in TABLEWARE:
			if nm.contains(k):
				var b := (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
				if b.size.x < 0.45 and b.size.z < 0.45:
					props.append(m as Node3D)
				break
	if dressing != null:
		for c in dressing.get_children():
			if c is Node3D and not String(c.name).begins_with("ServedDinner") and String(c.name) != "ServingBowlSalan":
				props.append(c as Node3D)
	for p in props:
		_settle(house_model, p)
	# the food follows its plate / bowl: the portions are laid on the settled dishes again
	if dressing != null:
		for ordinal: int in range(1, 4):
			var dish := house_model.find_child("Dish_%03d" % ordinal, true, false) as MeshInstance3D
			var portion := dressing.get_node_or_null("ServedDinner%d" % ordinal) as Node3D
			if dish != null and portion != null:
				var db := dish.global_transform * dish.get_aabb()
				portion.global_position.y = db.end.y - 0.018
		var cp := dressing.get_node_or_null("ChachuDinnerPlate") as Node3D
		var cpo := dressing.get_node_or_null("ServedDinnerChachu") as Node3D
		if cp != null and cpo != null:
			cpo.global_position.y = _world_aabb(cp).position.y + 0.025
		var bowl := house_model.find_child("Cereal_bowl_001", true, false) as MeshInstance3D
		var curry := dressing.get_node_or_null("ServingBowlSalan") as Node3D
		if bowl != null and curry != null:
			var bb := bowl.global_transform * bowl.get_aabb()
			curry.global_position = Vector3(bb.get_center().x, bb.position.y + bb.size.y * 0.7, bb.get_center().z)
