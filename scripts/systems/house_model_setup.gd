@tool
extends Node3D

## HouseModelSetup — attached to the HouseModel node in house.tscn.
## Disables any colliders that came with the FBX import (the "magnet" bug)
## and lets the HouseCollisionBuilder create fresh trimesh colliders
## from the visible meshes at runtime.
## Also overrides TV green screens with realistic CRT glass,
## and applies transparent glass to all windows so outdoor colony/trees are visible.

func _ready() -> void:
	print("[LoadPart] t=%d house model setup _ready" % Time.get_ticks_msec())
	visible = true
	# [P0-01] the material and collider passes may have run already, outside the tree, under the loading screen
	# (prepare_off_tree); then the scene's first frame only does the rest, in the same order
	var pre := has_meta("prepared_off_tree")
	if not pre:
		_disable_imported_colliders()
		_fix_tv_green_screens()
		_fix_window_transparency()
		_fix_juicer_jar()
		_material_touchups()
	# [Enter House stutter] after the (now time-sliced) static batch grouping, which it followed when that took one frame
	get_tree().create_timer(0.2).timeout.connect(func() -> void:
		await BATCHER.until_grouped(self)
		if is_inside_tree():
			_material_touchups())
	_reposition_table_obstructions()
	if not Engine.is_editor_hint():
		_place_kitchen_island()
		# Western leftovers removed before batching (a hidden node inside the static batch would still draw).
		for n in find_children("*Pizza*", "Node3D", true, false):
			(n as Node3D).visible = false
			n.queue_free()
		# The colony's "Background" is a 16 m high flat shell around the whole map (cheap skyline cards that read as a huge
		# grey box at night). Distance fog that melts into the sky's horizon colour ends the world instead (GTA-style).
		for n in find_children("Background*", "MeshInstance3D", true, false):
			(n as MeshInstance3D).visible = false
			n.queue_free()
		# The menu owns a dedicated camera, indoor key/fill lights and its own rain mix.
		# Do not start gameplay weather, zone lighting or street lights in its private world.
		var title_diorama := has_meta("title_diorama_only") and bool(get_meta("title_diorama_only"))
		if not title_diorama:
			_horizon_fog()
		# sky, fog by area, bloom, grade, SSAO, volumetric fog, fireflies / dust / mist - by quality tier (atmosphere.gd)
		# [P0-01] these were three call_deferred()s in the scene's first frame (its _ready chain); each now gets a frame of
		# its own, same order, and the static batch starts after them as before (_staged_start)
		var staged: Array[Callable] = []
		if not title_diorama and get_parent() != null and get_parent().get_node_or_null("Atmosphere") == null:
			staged.append(func() -> void: get_parent().add_child((load("res://scripts/systems/atmosphere.gd") as GDScript).new()))
		# the monsoon storm over the whole night: rain, ripples, puddles, lightning, thunder (storm.gd)
		if not title_diorama and get_parent() != null and get_parent().get_node_or_null("Storm") == null:
			staged.append(func() -> void: get_parent().add_child((load("res://scripts/world/storm.gd") as GDScript).new()))
		# Gulgasht Colony's lamp posts light up (one dying, buzzing) + the house's reflection probes (street_lights.gd)
		if not title_diorama and get_parent() != null and get_parent().get_node_or_null("StreetLights") == null:
			staged.append(func() -> void:
				var sl := (load("res://scripts/world/street_lights.gd") as GDScript).new() as Node3D
				get_parent().add_child(sl)
				sl.call("setup", self))
		if not pre:
			_mark_flat_ground()
			# (16 Nov) no rain shields: the rain is shader sheets now, hidden under roofs by rain_sheets.gd
			_cutout_foliage()
			_neighbour_glass()
		(load("res://scripts/systems/lightmap_setup.gd") as GDScript).call("apply_house", self)
		# [Enter House stutter] the batcher is time-sliced: the start-up passes that ran between its grouping and its commit
		# wait for the grouping (until_grouped), and the story director holds the commit until they are done
		set_meta("static_batch_pending", true)
		if not title_diorama and get_parent() != null and get_parent().get_node_or_null("StoryQuestDirector") != null:
			set_meta("static_batch_hold", true)
		_staged_start.call_deferred(staged)


## Lawns, roads, pavements and floors are marked (meta "psx_disable", the historical name static_geometry_batcher.gd
## and the station still use): the batcher merges them apart from the props and never fades them out at distance.
func _mark_flat_ground() -> void:
	var n_flat := 0
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb: AABB = _world_xf(mi) * mi.mesh.get_aabb()
		if bb.size.y < 0.35 and maxf(bb.size.x, bb.size.z) > 3.0:
			mi.set_meta("psx_disable", true)
			n_flat += 1
	print("[Ground] %d flat ground meshes marked" % n_flat)


## Depth fog: clear for the first 22 m, then thickening into the sky's horizon colour, fully opaque by ~105 m, so the edges of
## the colony (and the far ends of its roads) fade out instead of ending in a wall. The invisible outer limits stay.
func _horizon_fog() -> void:
	var we := get_parent().get_node_or_null("Environment") as WorldEnvironment if get_parent() != null else null
	if we == null or we.environment == null:
		return
	var env := we.environment
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.06, 0.085, 0.155)   # night_sky.gdshader horizon_color, a touch darker
	env.fog_light_energy = 1.0
	env.fog_density = 1.0
	env.fog_depth_begin = 22.0
	env.fog_depth_end = 105.0
	env.fog_depth_curve = 1.6
	env.fog_sky_affect = 0.0
	env.fog_height_density = 0.0


## Trees, plants and fences were imported as "alpha + depth pre-pass": the costliest transparency mode (two passes, sorted,
## never batched). Hard alpha cut-outs look the same at PS1 resolution (and are period-correct), draw in the opaque pass and
## can be merged by the static batcher. Real see-through surfaces (glass, mode ALPHA) are left alone.
## The neighbours' windows: not see-through (their empty, unlit interiors broke the illusion) but dark, glossy glass
## that catches the street lamps, the moon and the sky. Only Chachu's house keeps real transparent glass.
const CHACHU_HOUSE := AABB(Vector3(-4.5, -3.0, -17.0), Vector3(18.5, 14.0, 22.0))   # Argon 18 Nov: x from -4.5 so his west window Glass_003 (x -3.86) is his own clear glass, not a neighbour's black mirror

func _neighbour_glass() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.035, 0.045, 0.06)
	glass.metallic = 0.85
	glass.metallic_specular = 0.9
	glass.roughness = 0.07
	glass.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	var n := 0
	for node in find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null:
			continue
		var bb: AABB = _world_xf(mi) * mi.mesh.get_aabb()
		if CHACHU_HOUSE.has_point(bb.get_center()):
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.get_active_material(si) as BaseMaterial3D
			if m == null or m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var nm := (String(mi.name) + " " + String(m.resource_name)).to_lower()
			if m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or not (nm.contains("glass") or nm.contains("window") or nm.contains("vidrio") or nm.contains("cristal") or m.albedo_color.a < 0.75):
				continue   # foliage cut-outs and anything that is not glass
			mi.set_surface_override_material(si, glass)
			n += 1
	print("[Glass] %d neighbour window surfaces made opaque + reflective" % n)


## GPU rain stops at the roof through the heightfield, but drops slipped through between its cells and the indoor
## curtain thinning (faint streaks in the living room, ripple rings upstairs). One particle collision box per storey,
## just under that storey's ceilings, kills any drop inside the house. Built from the house's own ceiling meshes, so the
## porch, the canopy and the yard stay outside.
func _rain_shields() -> void:
	var levels := {}   # ceiling height (0.5 m steps) -> AABB of the ceilings at that height
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not String(mi.name).to_lower().begins_with("ceiling"):
			continue
		var bb: AABB = mi.global_transform * mi.mesh.get_aabb()
		if not CHACHU_HOUSE.has_point(bb.get_center()) or bb.size.x * bb.size.z < 2.0:
			continue
		var key := int(round(bb.position.y * 2.0))
		levels[key] = (levels[key] as AABB).merge(bb) if levels.has(key) else bb
	var made := 0
	for key: int in levels:
		var bb: AABB = levels[key]
		var shield := GPUParticlesCollisionBox3D.new()
		shield.name = "RainShield_%d" % made
		var h := 3.1
		shield.size = Vector3(bb.size.x - 0.3, h, bb.size.z - 0.3)   # just inside the outer walls
		add_child(shield)
		shield.global_position = Vector3(bb.get_center().x, bb.position.y - h * 0.5 + 0.02, bb.get_center().z)
		made += 1
		if made >= 4:
			break
	print("[RainShield] Chachu house: %d storey boxes" % made)


func _cutout_foliage() -> void:
	var seen := {}
	var wind_shader := load("res://assets/shaders/foliage_wind.gdshader") as Shader
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		# Only outdoor plants sway. Books, magazines, phones and paper inside the house also use this blend mode,
		# and the wind shader made them slide and shear (playtest 16 Nov).
		var lname := String(mi.name).to_lower()
		var indoors := CHACHU_HOUSE.has_point((_world_xf(mi) * mi.mesh.get_aabb()).get_center())
		var plant := false
		for w in ["tree", "bush", "plant", "leaf", "leaves", "fern", "grass", "hedge", "palm", "ivy", "flower", "shrub", "arbol", "planta", "hoja"]:
			if lname.contains(w):
				plant = true
				break
		var sway := plant and not indoors
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s) as BaseMaterial3D
			if m == null or m.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				continue
			var mid := m.get_instance_id()
			if wind_shader != null and sway:
				if not seen.has(mid):
					var sm := ShaderMaterial.new()
					sm.shader = wind_shader
					sm.set_shader_parameter("albedo_color", m.albedo_color)
					sm.set_shader_parameter("has_albedo_tex", m.albedo_texture != null)
					if m.albedo_texture != null:
						sm.set_shader_parameter("albedo_tex", m.albedo_texture)
					sm.set_shader_parameter("uv_scale", m.uv1_scale)
					sm.set_shader_parameter("uv_offset", m.uv1_offset)
					sm.set_shader_parameter("alpha_cut", 0.5)
					sm.set_shader_parameter("wind_strength", 0.035)
					seen[mid] = sm
				mi.set_surface_override_material(s, seen[mid])
			elif not seen.has(-mid):
				seen[-mid] = true   # negative key: "made a still cut-out" (the positive key holds the wind material)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.5

## Kitchen island: one assembly (table + radio, blender, cutlery, pizza box standing on it) moved as a unit BEFORE collision generation and
## static batching run. The imported position left only ~0.4 m between the island and the counter run (the player capsule is 0.56 m);
## ISLAND_SHIFT_X moves it toward the west wall so the walkway to the counters / fridge / microwave is ~0.95 m wide.
const BATCHER := preload("res://scripts/systems/static_geometry_batcher.gd")
const Slice := preload("res://scripts/systems/load_slice.gd")
const ISLAND_PARTS := ["Kitchen_01", "Box_Pizza_002", "Blender", "Radio_01_001", "Cutlery"]
const ISLAND_SHIFT_X := 0.0   # the island stays at its real, imported position (no shift, no tilt)

func _place_kitchen_island() -> void:
	for nm in ISLAND_PARTS:
		var n := find_child(nm, true, false) as Node3D
		if n == null or n.has_meta("island_shifted"):
			continue
		n.global_position.x += ISLAND_SHIFT_X   # children (e.g. the blender jar) move with their parent
		n.set_meta("island_shifted", true)


## [P0-01] the passes of _ready that only touch this model's own materials, colliders and metas, run by the loading
## screen on the instanced scene before it enters the tree, a frame or more apart (load_slice.gd budget), so they leave
## the scene's first frame. Nothing outside this subtree can see the model before it is in the tree, so for every
## other node the order is unchanged. Positions here come from _world_xf (the scene root sits at the origin).
## Sets meta "prepared_off_tree" when done; _ready then skips these passes.
func prepare_off_tree(tree: SceneTree) -> void:
	if is_inside_tree() or has_meta("prepared_off_tree"):
		return
	var passes: Array[Callable] = [_disable_imported_colliders, _fix_tv_green_screens, _fix_window_transparency,
			_fix_juicer_jar, _material_touchups, _mark_flat_ground, _cutout_foliage, _neighbour_glass]
	for c in passes:
		await Slice.step(tree)
		if is_inside_tree():
			return   # entered meanwhile (the loader timed out): _ready does the rest
		var t := Time.get_ticks_usec()
		c.call()
		Slice.lap("house model off-tree " + c.get_method(), t)
	set_meta("prepared_off_tree", true)


## The global transform in the tree; outside it, the transform up to the scene root (which sits at the origin).
func _world_xf(n: Node3D) -> Transform3D:
	if n.is_inside_tree():
		return n.global_transform
	var xf := n.transform
	var p := n.get_parent()
	while p != null:
		if p is Node3D:
			xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf


## [P0-01] the deferred start-up adds, one per frame from the frame after the scene's first, in their old order, then the
## static batch (which followed them).
func _staged_start(steps: Array[Callable]) -> void:
	for i in steps.size():
		await get_tree().process_frame   # the first one too: not in the scene's first frame
		if i == 0:
			await Slice.step(get_tree())   # [P0-01] nor in the frame after it, which the loading screen keeps quiet
		if not is_inside_tree():
			return
		var t := Time.get_ticks_usec()
		steps[i].call()
		Slice.lap("house start-up add %d" % i, t)
	_batch_static()


func _batch_static() -> void:
	# Collision/door builders and the narrative prop edits must complete first. (The house collision may still be
	# time-slicing: it only reads the source meshes, which the batcher keeps; it hides them, the collision ignores that.)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var t0 := Time.get_ticks_msec()
	await (load("res://scripts/systems/static_geometry_batcher.gd") as GDScript).call("build", self)
	set_meta("static_batch_grouped", true)   # also when build() returned early
	print("[Timing] static batch %d ms" % (Time.get_ticks_msec() - t0))
	# every material once under every light kind, off-screen (no hitch at the first torch-on / blackout / scare)
	get_tree().create_timer(0.5).timeout.connect(func() -> void:
		if is_inside_tree():
			(load("res://scripts/fx/shader_warmup.gd") as GDScript).call("run", get_parent() if get_parent() != null else self))

func _reposition_table_obstructions() -> void:
	# Chachu's chair at the west end of the dining table was pushed right under it: its back cut through him when he
	# sat (playtest 16 Nov). Pull it 18 cm back from the table, before collision and static batching run.
	for n in find_children("Chair*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var c: Vector3 = (mi.global_transform * mi.mesh.get_aabb()).get_center()
		if Vector2(c.x - 6.25, c.z + 6.89).length() < 0.6 and c.y < 2.0:
			mi.global_position.x -= 0.18
			print("[HouseModelSetup] Chachu's dinner chair %s pulled back 18 cm" % mi.name)
	for child in get_children():
		if "flower" in child.name.to_lower() and "table" in child.name.to_lower():
			child.position.z = -7.75
			child.scale = child.scale * 0.25
			print("[HouseModelSetup] Repositioned: ", child.name, " to Z=-7.75 scale=", child.scale)
	# Clear the left porch cypress slightly west so it doesn't pinch the front porch steps sightline.
	var front_bush := find_child("Bush", true, false) as Node3D
	if front_bush != null:
		front_bush.global_position.x -= 0.72
		front_bush.scale *= 0.80

func _disable_imported_colliders() -> void:
	for child in get_children():
		_strip_colliders(child)

func _strip_colliders(node: Node) -> void:
	if node is StaticBody3D:
		(node as StaticBody3D).collision_layer = 0
		(node as StaticBody3D).collision_mask = 0
		# Also disable any CollisionShape3D children
		for col in (node as StaticBody3D).get_children():
			if col is CollisionShape3D:
				col.disabled = true
	for child in node.get_children():
		_strip_colliders(child)

## Replaces bright green emissive screen materials from the FBX import
## on TV meshes (TV_03, TV_03_001, TV_04) with dark CRT screen glass.
func _fix_tv_green_screens() -> void:
	var dark_glass := StandardMaterial3D.new()
	dark_glass.resource_name = "TVScreenOff"
	dark_glass.albedo_color = Color(0.02, 0.02, 0.03, 1.0)
	dark_glass.roughness = 0.2
	dark_glass.metallic = 0.1
	dark_glass.emission_enabled = false

	for child in get_children():
		_check_and_fix_tv_mesh(child, dark_glass)

func _check_and_fix_tv_mesh(node: Node, dark_glass: Material) -> void:
	if node is MeshInstance3D and "tv" in node.name.to_lower():
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_surface_override_material(s)
				if mat == null:
					mat = mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					if sm.resource_name == "Emissor" or (sm.emission_enabled and sm.emission.g > 0.5 and sm.emission.r < 0.3):
						mi.set_surface_override_material(s, dark_glass)
						if not mi.is_in_group("tv_screens"):
							mi.add_to_group("tv_screens")
	for child in node.get_children():
		_check_and_fix_tv_mesh(child, dark_glass)

## Argon's screenshot audit, 16 Nov: the sofa set was flat bright white (Fabric_15), the garage doors near-black and
## glossy. Tint / matte them on whichever material they carry (StandardMaterial before the PS1 conversion, its shader
## material after it). Runs now and again two frames later so both cases are covered.
const MAT_TOUCH := {
	"Fabric_15": {"color": Color(1, 1, 1), "rough": 1.0, "tex": "res://assets/textures/house/sofa_fabric/", "uv": 4.0},   # Argon: woven cotton (was flat beige)
	"Garage_Door": {"color": Color(0.62, 0.62, 0.6), "rough": 0.9},  # painted steel, matte
	"RooftilesSlate": {"color": Color(1, 1, 1), "rough": 0.92, "tex": "res://assets/textures/house/roof/", "uv": 4.0},   # Argon: sharp slate (the 256 px source was mud)
}

func _material_touchups() -> void:
	var done := {}
	for n in find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if m == null or not MAT_TOUCH.has(String(m.resource_name)) or done.has(m):
				continue
			done[m] = true
			var t: Dictionary = MAT_TOUCH[String(m.resource_name)]
			var dir := String(t.get("tex", ""))
			var col: Texture2D = load(dir + "Color.jpg") as Texture2D if dir != "" and ResourceLoader.exists(dir + "Color.jpg") else null
			var nrm: Texture2D = load(dir + "NormalGL.jpg") as Texture2D if col != null else null
			var rgh: Texture2D = load(dir + "Roughness.jpg") as Texture2D if col != null else null
			var uv := float(t.get("uv", 1.0))
			if m is BaseMaterial3D:
				var b := m as BaseMaterial3D
				b.albedo_color = Color(t.color)
				b.roughness = float(t.rough)
				b.metallic = 0.0
				if col != null:
					b.albedo_texture = col
					b.normal_enabled = nrm != null
					b.normal_texture = nrm
					b.roughness_texture = rgh
					b.uv1_scale = Vector3(uv, uv, uv)
			elif m is ShaderMaterial:
				var sm := m as ShaderMaterial
				sm.set_shader_parameter("albedo_color", Color(t.color))
				sm.set_shader_parameter("roughness_v", float(t.rough))
				if col != null:
					for k in ["albedo_tex", "albedo_tex_smooth"]:
						sm.set_shader_parameter(k, col)
					sm.set_shader_parameter("has_albedo_tex", true)
					sm.set_shader_parameter("uv_scale", Vector3(uv, uv, uv))
					sm.set_shader_parameter("roughness_tex", rgh)
					sm.set_shader_parameter("has_roughness_tex", rgh != null)
					sm.set_shader_parameter("normal_tex", nrm)
					sm.set_shader_parameter("has_normal_tex", nrm != null)


## The juicer's jar used the near-invisible window glass (developer, 16 Nov: "the juicer is missing its plastic"):
## clear, slightly milky plastic you can see.
func _fix_juicer_jar() -> void:
	var jar := find_child("Blender_Vaso", true, false) as MeshInstance3D
	if jar == null or jar.mesh == null:
		return
	var plastic := StandardMaterial3D.new()
	plastic.resource_name = "JuicerJar"
	plastic.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	plastic.cull_mode = BaseMaterial3D.CULL_DISABLED
	plastic.albedo_color = Color(0.86, 0.89, 0.92, 0.45)
	plastic.roughness = 0.22
	plastic.metallic_specular = 0.7
	plastic.rim_enabled = true
	plastic.rim = 0.35
	for s in jar.mesh.get_surface_count():
		var m := jar.get_active_material(s)
		if m != null and String(m.resource_name).to_lower().contains("glass"):
			jar.set_surface_override_material(s, plastic)
	jar.set_meta("psx_disable", true)


## Replaces opaque window materials from the FBX import with realistic transparent glass.
func _fix_window_transparency() -> void:
	var glass_mat: Material = null
	var glass_path := "res://assets/materials/glass_window.tres"
	if ResourceLoader.exists(glass_path):
		glass_mat = load(glass_path)
	if glass_mat == null:
		var sm := StandardMaterial3D.new()
		sm.resource_name = "glass_window"
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.cull_mode = BaseMaterial3D.CULL_DISABLED
		sm.albedo_color = Color(0.70, 0.78, 0.86, 0.35)
		sm.roughness = 0.08
		sm.metallic = 0.1
		glass_mat = sm

	# window panes get rain running down them (assets/shaders/window_rain_glass.gdshader); other glass stays plain
	var rain_glass: Material = glass_mat
	var sh := load("res://assets/shaders/window_rain_glass.gdshader") as Shader
	# [20 Nov perf] phones keep the plain glass: blended, double-sided drop panes on every window cost fill rate on Mali
	if bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile")):
		sh = null
	if sh != null:
		var rg := ShaderMaterial.new()
		rg.shader = sh
		rg.resource_name = "glass_window_rain"
		rain_glass = rg
	for child in get_children():
		_apply_glass_materials(child, glass_mat, rain_glass)

## A window pane (not a drinking glass or a cabinet door): a big, flat piece of glass.
func _is_pane(mi: MeshInstance3D) -> bool:
	if mi.mesh == null:
		return false
	var s := (_world_xf(mi).basis * mi.mesh.get_aabb().size).abs()
	var big := maxf(s.x, maxf(s.y, s.z))
	var thin := minf(s.x, minf(s.y, s.z))
	return big > 0.5 and thin < 0.12


func _apply_glass_materials(node: Node, glass_mat: Material, rain_glass: Material = null) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var node_name_lower := mi.name.to_lower()
			for s in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_surface_override_material(s)
				if mat == null:
					mat = mi.mesh.surface_get_material(s)
				if mat != null:
					var m_name := mat.resource_name.to_lower()
					if m_name == "windows":
						mi.set_surface_override_material(s, rain_glass if rain_glass != null else glass_mat)
					elif m_name == "glass":
						mi.set_surface_override_material(s, rain_glass if (rain_glass != null and _is_pane(mi)) else glass_mat)
				elif node_name_lower.begins_with("glass"):
					mi.set_surface_override_material(s, rain_glass if (rain_glass != null and _is_pane(mi)) else glass_mat)
	for child in node.get_children():
		_apply_glass_materials(child, glass_mat, rain_glass)
