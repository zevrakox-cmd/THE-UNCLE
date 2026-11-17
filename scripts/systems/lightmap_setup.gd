class_name LightmapSetup
extends RefCounted
## LightmapSetup: attaches precomputed LightmapGIData (.lmbake) LightmapGI nodes for PC High/Ultra interiors
## (Chachu's house in Gulgasht Colony and the Captive house) while keeping all dynamic lights active for the torch,
## room switches, flickers, and the Act 4 blackout.

const HOUSE_PATH := "res://assets/lightmaps/house_lightmap.lmbake"
const CAPTIVE_PATH := "res://assets/lightmaps/captive_lightmap.lmbake"


static func is_enabled() -> bool:
	if RenderingServer.get_current_rendering_method() != "forward_plus":
		return false
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	if gs == null:
		return false
	return int(gs.call("current_tier")) >= 2


static func generate_resources() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/lightmaps"))
	for p in [HOUSE_PATH, CAPTIVE_PATH]:
		var data := LightmapGIData.new()
		var err := ResourceSaver.save(data, p)
		if err != OK:
			push_warning("[LightmapSetup] failed to save %s: %d" % [p, err])


static func apply_house(house_root: Node3D) -> LightmapGI:
	return _attach(house_root, HOUSE_PATH)


static func apply_captive(root: Node3D) -> LightmapGI:
	return _attach(root, CAPTIVE_PATH)


static func _attach(root: Node3D, data_path: String) -> LightmapGI:
	if root == null or not is_instance_valid(root):
		return null
	var existing := root.get_node_or_null("LightmapGI") as LightmapGI
	if not is_enabled():
		if existing != null:
			existing.visible = false
		return existing
	if existing == null:
		if not ResourceLoader.exists(data_path):
			return null
		var data := ResourceLoader.load(data_path) as LightmapGIData
		if data == null:
			return null
		existing = LightmapGI.new()
		existing.name = "LightmapGI"
		existing.interior = true
		existing.use_texture_for_bounces = true
		existing.directional = true
		existing.environment_mode = LightmapGI.ENVIRONMENT_MODE_DISABLED
		existing.light_data = data
		existing.set_meta("lmbake_path", data_path)
		root.add_child(existing)
	existing.visible = true
	return existing


static func refresh_tree(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	var on := is_enabled()
	for n in tree.root.find_children("*", "LightmapGI", true, false):
		var lm := n as LightmapGI
		if lm != null and lm.has_meta("lmbake_path"):
			lm.visible = on
