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


static func apply(root: Node) -> Dictionary:
	var stats := {"lights_faded": 0, "shadows_off": 0, "props_culled": 0, "casters_off": 0}
	var house := root.get_node_or_null("HouseModel") as Node3D
	if house == null:
		house = root.find_child("HouseModel", true, false) as Node3D
	stats["occluder"] = (load("res://scripts/systems/occluder_builder.gd") as GDScript).call("apply", house)
	for n in root.find_children("*", "Light3D", true, false):
		var l := n as Light3D
		if l is DirectionalLight3D:
			# Night moonlight at 0.2 energy: its shadow is barely visible but its cascades re-drew the whole map
			# (about 500 of 750 draw calls in the dining room). Lightning flashes keep theirs.
			if l.shadow_enabled and not String(l.name).to_lower().contains("lightning"):
				l.shadow_enabled = false
				stats.shadows_off += 1
			continue
		var p_name := String(l.get_parent().name).to_lower() if l.get_parent() != null else ""
		var name := String(l.name).to_lower() + " " + p_name
		var important := false
		for k in KEEP_SHADOW:
			if name.contains(k):
				important = true
		l.distance_fade_enabled = true
		l.distance_fade_begin = LIGHT_FADE_BEGIN
		l.distance_fade_length = LIGHT_FADE_LENGTH
		l.distance_fade_shadow = SHADOW_FADE_BEGIN
		stats.lights_faded += 1
		if l.shadow_enabled and not important:
			l.shadow_enabled = false
			l.set_meta("gs_shadow_orig", false)   # GraphicsSettings.apply_lights must not switch it back on
			stats.shadows_off += 1
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := n as GeometryInstance3D
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh == null:
			continue
		if gi.has_meta("perf_keep"):
			continue
		var size := gi.get_aabb().size.length() * gi.global_transform.basis.get_scale().length() / 1.732
		if size <= 0.0:
			continue
		if size < SMALL_PROP:
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				stats.casters_off += 1
			if gi.visibility_range_end == 0.0:
				gi.visibility_range_end = SMALL_RANGE
				gi.visibility_range_end_margin = 2.0
				stats.props_culled += 1
		elif size < MID_PROP and gi.visibility_range_end == 0.0:
			gi.visibility_range_end = MID_RANGE
			gi.visibility_range_end_margin = 4.0
			stats.props_culled += 1
	return stats
