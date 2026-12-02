class_name LightmapSetup
extends RefCounted
## LightmapSetup: attaches precomputed LightmapGIData (.lmbake) LightmapGI nodes for the interiors (Chachu's house in
## Gulgasht Colony and the Captive house) while keeping all dynamic lights active for the torch, room switches, flickers,
## and the Act 4 blackout.
##
## [P1-01 prep] Phones (GL Compatibility) may use a bake too: research 06 lists LightmapGI as supported there. A bake is only
## used once the file holds real data (the generate_resources() placeholders are about 385 bytes), so nothing changes until
## the owner bakes the houses in the editor (headless cannot bake; the steps are in the W3 report). Once both houses are
## baked, the fill lamps in story_quest_director.gd are not needed: keep_fill_lights() says so, behind REMOVE_FILL_WHEN_BAKED.

const HOUSE_PATH := "res://assets/lightmaps/house_lightmap.lmbake"
const CAPTIVE_PATH := "res://assets/lightmaps/captive_lightmap.lmbake"
## A real bake is many kilobytes; the placeholder written by generate_resources() is 385 bytes.
const MIN_BAKED_BYTES := 4096
## Phones (GL Compatibility) use a bake from the Medium tier up; Forward+ keeps its old High tier threshold.
const COMPAT_ALLOWED := true
const COMPAT_MIN_TIER := 1
const FORWARD_MIN_TIER := 2
## Flip to false to keep the story's fill lamps even with a bake (no code change needed for the look check).
const REMOVE_FILL_WHEN_BAKED := true


static func is_enabled() -> bool:
	var method := RenderingServer.get_current_rendering_method()
	var fplus := method == "forward_plus"
	if not fplus and not (COMPAT_ALLOWED and method == "gl_compatibility"):
		return false
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	if gs == null:
		return false
	var min_tier := FORWARD_MIN_TIER if fplus else COMPAT_MIN_TIER
	return int(gs.call("current_tier")) >= min_tier


## True when the file at path holds a real bake (not the generate_resources() placeholder).
static func bake_ready(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var n := f.get_length()
	f.close()
	return n >= MIN_BAKED_BYTES


## The story's warm fill lights are only needed while the houses are not baked. Callers (story_quest_director.gd, owned
## by W6) ask this before adding fills.
static func keep_fill_lights() -> bool:
	if not REMOVE_FILL_WHEN_BAKED:
		return true
	return not (is_enabled() and bake_ready(HOUSE_PATH) and bake_ready(CAPTIVE_PATH))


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
	if not is_enabled() or not bake_ready(data_path):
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
			lm.visible = on and bake_ready(String(lm.get_meta("lmbake_path")))
