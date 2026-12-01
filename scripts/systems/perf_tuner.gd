extends RefCounted
## One-time performance pass for the house scene (2026-11-12). Measured before: 1306 visible meshes, all casting
## shadows; 42 lights, 11 with shadows; 1600-4300 draw calls and 14-30 fps on desktop. The GL Compatibility renderer
## draws an object again for every extra light that touches it and renders omni shadows as six views, so lights and
## shadow casters multiply the cost. Nothing here changes how things look up close:
##   - every light fades out with distance (and its shadow fades earlier)
##   - only a handful of lights keep real-time shadows (the important ones, by name, plus the player's torch)
##   - small props stop casting shadows and stop drawing when far away; mid-size props stop when very far
##   PerfTuner.apply(get_tree().root)

const LIGHT_FADE_BEGIN := 24.0   # lights popped in and out at 14 m (seen as "light glitches"): fade later and slower
const LIGHT_FADE_LENGTH := 12.0
const SHADOW_FADE_BEGIN := 16.0
const KEEP_SHADOW := ["cellarbulb", "flashlight", "torch", "spot", "tube", "lightning", "moon", "sun"]
const SMALL_PROP := 0.6      # metres (AABB diagonal): no shadow, hidden beyond SMALL_RANGE
const SMALL_RANGE := 18.0
const MID_PROP := 2.5        # hidden beyond MID_RANGE
const MID_RANGE := 40.0
const Slice := preload("res://scripts/systems/load_slice.gd")


static func apply(root: Node) -> Dictionary:
	var stats := _cameras_and_occluder(root)
	_lights(root, root.find_children("*", "Light3D", true, false), stats)
	var _phone := bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile"))
	var vs := float((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("view_scale"))
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		_geometry(n as GeometryInstance3D, stats, vs, _phone)
	return stats


## [P0-01] apply() over several frames for the house start-up (story_quest_director._late_passes): the occluder, the
## lights and the props each in a frame of their own, the props on the shared start-up budget (load_slice.gd). The same
## steps in the same order on the same nodes (the light and prop lists are taken in the first frame, where apply() took
## them), so the same result.
static func apply_sliced(root: Node, tree: SceneTree) -> Dictionary:
	var lights := root.find_children("*", "Light3D", true, false)
	var props := root.find_children("*", "GeometryInstance3D", true, false)
	var stats := _cameras_and_occluder(root)
	await tree.process_frame
	if not is_instance_valid(root) or not root.is_inside_tree():
		return stats
	_lights(root, lights.filter(func(l: Node) -> bool: return is_instance_valid(l)), stats)
	await tree.process_frame
	if not is_instance_valid(root) or not root.is_inside_tree():
		return stats
	var _phone := bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile"))
	var vs := float((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("view_scale"))
	for n in props:
		if Slice.due():
			await tree.process_frame
			if not is_instance_valid(root) or not root.is_inside_tree():
				return stats
		if is_instance_valid(n):
			_geometry(n as GeometryInstance3D, stats, vs, _phone)
	return stats


static func _cameras_and_occluder(root: Node) -> Dictionary:
	var _phone := bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile"))
	if _phone:
		# the fog is opaque by ~105 m in the colony: on phones nothing past 85 m is drawn (far houses, trees: draw calls)
		for c in root.find_children("*", "Camera3D", true, false):
			(c as Camera3D).far = minf((c as Camera3D).far, 85.0)
	var stats := {"lights_faded": 0, "shadows_off": 0, "props_culled": 0, "casters_off": 0}
	var house := root.get_node_or_null("HouseModel") as Node3D
	if house == null:
		house = root.find_child("HouseModel", true, false) as Node3D
	stats["occluder"] = (load("res://scripts/systems/occluder_builder.gd") as GDScript).call("apply", house)
	return stats


static func _lights(root: Node, lights: Array, stats: Dictionary) -> void:
	var _phone := bool((load("res://scripts/systems/graphics_settings.gd") as GDScript).call("is_mobile"))
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	var fplus := RenderingServer.get_current_rendering_method() == "forward_plus"
	var cfg: Dictionary = gs.call("load_cfg") if gs != null else {}
	var tier := int(cfg.get("preset", 2))
	if tier > 3:
		tier = clampi(int(cfg.get("tier", 2)), 0, 3)
	var mobile := bool(gs.call("is_mobile")) if gs != null else false
	for n in lights:
		var l := n as Light3D
		if l is DirectionalLight3D:
			var dname := String(l.name).to_lower()
			if dname == "sunlight":
				# Moonlight shadows run outdoors on PC Forward+ High/Ultra; disabled on Low/Medium/Phones/Compatibility.
				var allow_sun := fplus and not mobile and tier >= 2 and int(cfg.get("shadows", 2)) > 0
				l.set_meta("gs_shadow_orig", allow_sun)
				if not allow_sun and l.shadow_enabled:
					l.shadow_enabled = false
					stats.shadows_off += 1
			elif l.shadow_enabled and not dname.contains("lightning"):
				l.shadow_enabled = false
				stats.shadows_off += 1
			continue
		var p_name := String(l.get_parent().name).to_lower() if l.get_parent() != null else ""
		var name := String(l.name).to_lower() + " " + p_name
		var important := false
		for k in KEEP_SHADOW:
			if name.contains(k):
				important = true
		if l.has_meta("exterior_light"):
			# outdoor beacons (the petrol station, street lamps, a patrol car): full reach, visible from far away
			l.distance_fade_enabled = true
			l.distance_fade_begin = 110.0
			l.distance_fade_length = 40.0
			continue
		if l is OmniLight3D and not name.contains("street") and not name.contains("sodium") and not name.contains("lightning"):
			var ol := l as OmniLight3D
			ol.omni_range = minf(ol.omni_range, 9.0 if important else 7.5)
		l.distance_fade_enabled = true
		# phones: every lamp in range is one more pass over each mesh it touches (GL Compatibility) - fade them sooner
		l.distance_fade_begin = LIGHT_FADE_BEGIN * (0.55 if _phone else 1.0)
		l.distance_fade_length = LIGHT_FADE_LENGTH * (0.6 if _phone else 1.0)
		l.distance_fade_shadow = SHADOW_FADE_BEGIN
		stats.lights_faded += 1
		if not l.has_meta("gs_shadow_orig"):
			l.set_meta("gs_shadow_orig", l.shadow_enabled and important)
		if l.shadow_enabled and not important:
			l.shadow_enabled = false
			l.set_meta("gs_shadow_orig", false)   # GraphicsSettings.apply_lights must not switch it back on
			stats.shadows_off += 1
	if gs != null and root.get_tree() != null:
		gs.call("apply_lights", root.get_tree())


static func _geometry(gi: GeometryInstance3D, stats: Dictionary, vs: float, _phone: bool) -> void:
	if gi is MeshInstance3D and (gi as MeshInstance3D).mesh == null:
		return
	if gi.has_meta("perf_keep"):
		return
	var size := gi.get_aabb().size.length() * gi.global_transform.basis.get_scale().length() / 1.732
	if size <= 0.0:
		return
	if size < SMALL_PROP:
		if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stats.casters_off += 1
		if gi.visibility_range_end == 0.0:
			gi.visibility_range_end = SMALL_RANGE * vs * (0.65 if _phone else 1.0)
			gi.visibility_range_end_margin = 3.0
			gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF   # dither out, no pop
			stats.props_culled += 1
	elif size < MID_PROP and gi.visibility_range_end == 0.0:
		gi.visibility_range_end = MID_RANGE * vs * (0.7 if _phone else 1.0)   # phones: ~28 m (draw calls)
		gi.visibility_range_end_margin = 6.0
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		stats.props_culled += 1
