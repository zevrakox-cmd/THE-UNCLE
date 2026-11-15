extends RefCounted
## Set dressing (roadmap M2): turns the stock house into Chacha's home, one small change at a time, from
## docs/SET_DRESSING_PLAN.md (Luna) and docs/PAKISTANI_HOME_REFERENCE.md (Gemini). Every prop is placed by raycast on the
## real surface (counter, stove top, wall), never by a guessed height, so nothing floats or sinks.
##   SetDressing.apply(house_root)   # once, after the house model and its colliders exist (before LightingPass)

const P := "res://assets/interior/props/"
const HIDE_NAMES := ["Pizza"]
## Package D1 wall pictures (Antigravity/Gemini). Each is placed only when its file exists; until then the stock art stays.
const D1 := "res://assets/textures/props/house/"
## Harness only: maps a D1 file name to a stand-in image so the placement can be checked before the art arrives.
static var picture_override := {}
## The painting2 frame's recessed canvas in its texture sheet (u0, v0, u1, v1), read from the model's UVs.
const CANVAS_UV := Rect2(0.063, 0.028, 0.629, 0.704)   # Western leftovers that break the setting (pizza box on the kitchen counter)


static func apply(root: Node) -> Dictionary:
	var st := {"hidden": 0, "placed": 0, "skipped": [], "at": {}}
	if root == null or not root.is_inside_tree():
		return st
	var space: PhysicsDirectSpaceState3D = (root as Node3D).get_world_3d().direct_space_state if root is Node3D else root.get_viewport().world_3d.direct_space_state
	var house := root.get_node_or_null("HouseModel")
	if house != null:
		for n in house.find_children("*", "Node3D", true, false):
			for h in HIDE_NAMES:
				if String(n.name).contains(h) and (n as Node3D).visible:
					(n as Node3D).visible = false
					st.hidden += 1
	var dress := Node3D.new()
	dress.name = "SetDressing"
	root.add_child(dress)
	# --- kitchen: Chacha's routine: the pot on the stove, tea for two beside it ---
	var stove: Node3D = house.find_child("Stove", true, false) as Node3D if house != null else null
	var stove_top := Vector3(8.4, 1.3, -10.6)
	if stove != null:
		var bb := _aabb(stove)
		if bb.size != Vector3.ZERO:
			stove_top = Vector3(bb.get_center().x, bb.end.y, bb.get_center().z)
	_place_on(dress, space, P + "pot.glb", stove_top, 25.0, 0.85, st, "pot on stove")
	var counter := stove_top + Vector3(-0.55, 0.0, 0.25)
	var tray := _place_on(dress, space, P + "plate2.glb", counter, 0.0, 1.3, st, "tea tray")
	# two cups side by side on the tray, apart (they used to sit inside each other), handles turned outwards
	var cup1 := _place_on(dress, space, P + "cup.glb", counter + Vector3(-0.11, 0.05, 0.0), 270.0, 0.8, st, "cup 1")
	var cup2 := _place_on(dress, space, P + "cup2.glb", counter + Vector3(0.11, 0.05, 0.0), 90.0, 0.8, st, "cup 2")
	# collision tops are not the painted counter top: drop the tray onto the visible surface, the cups onto the tray
	var DS := load("res://scripts/props/dinner_serving.gd")
	if house != null and tray != null:
		DS.call("_settle", house, tray)
		var tray_b: AABB = DS.call("_world_aabb", tray)
		for cup in [cup1, cup2]:
			if cup != null:
				var cb: AABB = DS.call("_world_aabb", cup)
				(cup as Node3D).global_position.y += (tray_b.position.y + 0.012) - cb.position.y
	# --- stair landing: one warm wall lamp makes a light pool at the turn and a dark reveal beyond ---
	var lamp := _place_on_wall(dress, space, P + "wallLight.glb", Vector3(1.9, 4.1, -5.8), Vector3(-1, 0, 0), st, "landing wall lamp")
	if lamp != null:
		var l := OmniLight3D.new()
		l.name = "LandingWallLamp"
		l.light_color = Color(1.0, 0.8, 0.55)
		l.light_energy = 0.55
		l.omni_range = 4.0
		lamp.add_child(l)
		l.position = Vector3(0.25, 0.0, 0.0)
	# --- living room: the wall clock the tick sound comes from (LivingRoomClock at 9.0, 2.0, -4.6), a rug ---
	var clock := _place_on_wall(dress, space, P + "clock.glb", Vector3(8.2, 2.62, -5.4), Vector3(1, 0, 0), st, "living wall clock")   # above head height (it sat behind Chachu's head at dinner)
	var tick := root.get_node_or_null("LivingRoomClock") as Node3D
	if clock != null and tick != null:
		tick.global_position = clock.global_position   # the ticking comes from the clock you can see
	# Rays start low (inside sofa/ottoman colliders they are ignored) so the rug lands on the floor, not on furniture.
	_place_on(dress, space, P + "carpet.glb", Vector3(7.6, 0.75, -3.0), 90.0, 1.0, st, "living rug", 0.0)
	var rug := dress.get_child(dress.get_child_count() - 1) as Node3D
	if rug != null and rug.scene_file_path.ends_with("carpet.glb"):
		rug.position.y += 0.015   # clear of the floor surface (avoids z-fighting)
	# --- porch: a worn doormat at the front door ---
	_place_on(dress, space, P + "doormat.glb", Vector3(2.04, 0.6, 0.35), 0.0, 1.0, st, "porch doormat")
	# --- framed picture on the upstairs hall wall: Dadi's family photo once it exists, stock art until then ---
	var hall := _place_on_wall(dress, space, P + "painting2.glb", Vector3(5.0, 5.4, -8.0), Vector3(-1, 0, 0), st, "hall painting")
	if hall != null:
		_set_picture(hall, _d1("family_dadi.png"))
	# --- D1: Ayat-ul-Kursi high on the foyer wall by the front door, young Chacha below and further in, the Urdu calendar on the
	# kitchen's west wall (the east wall is behind the fridge). (The dining room has no free wall; the foyer end "wall" is the louvred closet; nothing above the door.) ---
	_framed(dress, space, "ayat_ul_kursi.png", Vector3(2.04, 2.25, -2.6), Vector3(-1, 0, 0), 0.6, st, "ayat-ul-kursi")
	_framed(dress, space, "family_chacha_young.png", Vector3(2.04, 1.8, -3.3), Vector3(-1, 0, 0), 0.55, st, "foyer photo")
	_paper_on_wall(dress, space, "calendar_urdu.png", Vector3(7.5, 1.9, -10.0), Vector3(-1, 0, 0), Vector2(0.3, 0.42), st, "kitchen calendar")
	return st


static func _d1(file: String) -> String:
	if picture_override.has(file):
		return String(picture_override[file])
	var path := D1 + file
	return path if ResourceLoader.exists(path) else ""


## A framed D1 picture on a wall (skipped while the picture file does not exist).
static func _framed(parent: Node3D, space: PhysicsDirectSpaceState3D, file: String, near: Vector3, dir: Vector3, scale: float, st: Dictionary, label: String) -> Node3D:
	var pic := _d1(file)
	if pic == "":
		(st.skipped as Array).append(label + " (art not delivered)")
		return null
	var f := _place_on_wall(parent, space, P + "painting2.glb", near, dir, st, label)
	if f != null:
		f.scale = Vector3.ONE * scale
		_set_picture(f, pic)
	return f


## Put `pic` into the frame's canvas: the frame's texture sheet is upscaled to 512 px (nearest, so the wood stays crisp) and the
## picture is fitted into the canvas rectangle, cropped to its aspect so nothing is stretched.
static func _set_picture(frame: Node3D, pic: String) -> void:
	if pic == "" or not ResourceLoader.exists(pic):
		return
	var src := (load(pic) as Texture2D).get_image()
	if src == null:
		return
	src = src.duplicate() as Image
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	for n in frame.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		# the PS1 look converts every new mesh as it enters the tree: undo it here, swap the picture in, convert again below
		var psx := load("res://scripts/fx/psx_materials.gd") as GDScript
		var was_psx := mi.has_meta("psx_orig_mats") or mi.get_active_material(0) is ShaderMaterial
		psx.call("revert_node", mi)
		var m := mi.get_active_material(0) as StandardMaterial3D
		if m == null or m.albedo_texture == null:
			continue
		var sheet := m.albedo_texture.get_image().duplicate() as Image
		if sheet.is_compressed():
			sheet.decompress()
		sheet.convert(Image.FORMAT_RGBA8)
		sheet.resize(512, 512, Image.INTERPOLATE_NEAREST)
		var r := Rect2i(int(CANVAS_UV.position.x * 512) - 3, int(CANVAS_UV.position.y * 512) - 3, int(CANVAS_UV.size.x * 512) + 6, int(CANVAS_UV.size.y * 512) + 6)
		var want := float(r.size.x) / float(r.size.y)
		var crop := Rect2i(0, 0, src.get_width(), src.get_height())
		if float(crop.size.x) / float(crop.size.y) > want:
			crop.size.x = int(crop.size.y * want)
			crop.position.x = (src.get_width() - crop.size.x) / 2
		else:
			crop.size.y = int(crop.size.x / want)
			crop.position.y = (src.get_height() - crop.size.y) / 2
		var fit := src.get_region(crop)
		fit.resize(r.size.x, r.size.y, Image.INTERPOLATE_BILINEAR)
		sheet.blend_rect(fit, Rect2i(Vector2i.ZERO, r.size), r.position)
		var c := m.duplicate() as StandardMaterial3D
		sheet.generate_mipmaps()   # the PS1 world shader samples with mipmaps: a texture without them is never shown
		c.albedo_texture = ImageTexture.create_from_image(sheet)
		c.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mi.set_surface_override_material(0, c)
		if was_psx:
			psx.call("apply_node", mi)


## A flat printed sheet (wall calendar) pinned to the wall: a quad with the picture's own transparency, 3 mm off the wall.
static func _paper_on_wall(parent: Node3D, space: PhysicsDirectSpaceState3D, file: String, near: Vector3, dir: Vector3, size: Vector2, st: Dictionary, label: String) -> Node3D:
	var pic := _d1(file)
	if pic == "":
		(st.skipped as Array).append(label + " (art not delivered)")
		return null
	var h := _wall_hit(space, near, dir)
	if h.is_empty():
		(st.skipped as Array).append(label)
		return null
	var n: Vector3 = (h["normal"] as Vector3).normalized()
	var holder := Node3D.new()
	holder.name = "WallPaper_" + file.get_basename()
	parent.add_child(holder)
	holder.global_transform = Transform3D(Basis(n, Vector3.UP, n.cross(Vector3.UP)), (h["position"] as Vector3) + n * 0.003)
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(pic) as Texture2D
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.roughness = 0.95
	mi.material_override = m
	holder.add_child(mi)
	mi.rotation_degrees.y = 90.0   # quad faces +Z; the holder's +X points out of the wall
	st.placed += 1
	st.at[label] = holder.global_position.snapped(Vector3.ONE * 0.01)
	return holder


static func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var geos: Array = n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D:
		geos.append(n)
	for g in geos:
		var gi := g as GeometryInstance3D
		var b: AABB = gi.global_transform * gi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


static func _load(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	return (load(path) as PackedScene).instantiate() as Node3D


## Drop a prop onto whatever surface is under `near` (ray from `up` m above down to 1.2 m below); skipped if nothing is there.
static func _place_on(parent: Node3D, space: PhysicsDirectSpaceState3D, path: String, near: Vector3, yaw: float, scale: float, st: Dictionary, label: String, up: float = 0.6) -> Node3D:
	var q := PhysicsRayQueryParameters3D.create(near + Vector3(0, up, 0), near - Vector3(0, 1.2, 0), 1)
	var h := space.intersect_ray(q)
	if h.is_empty() or (h["normal"] as Vector3).y < 0.85:
		(st.skipped as Array).append(label)
		return null
	var p := _load(path)
	if p == null:
		(st.skipped as Array).append(label + " (missing file)")
		return null
	parent.add_child(p)
	p.global_position = (h["position"] as Vector3) + Vector3(0, 0.002, 0)
	p.rotation_degrees.y = yaw
	p.scale = Vector3.ONE * scale
	st.placed += 1
	st.at[label] = p.global_position.snapped(Vector3.ONE * 0.01)
	return p


## Mount a prop on the wall found from `near` along `dir`; the prop's +X axis is turned to face out of the wall.
static func _place_on_wall(parent: Node3D, space: PhysicsDirectSpaceState3D, path: String, near: Vector3, dir: Vector3, st: Dictionary, label: String) -> Node3D:
	var h := _wall_hit(space, near, dir)
	if h.is_empty():
		(st.skipped as Array).append(label)
		return null
	var p := _load(path)
	if p == null:
		(st.skipped as Array).append(label + " (missing file)")
		return null
	parent.add_child(p)
	var n: Vector3 = (h["normal"] as Vector3).normalized()
	p.global_transform = Transform3D(Basis(n, Vector3.UP, n.cross(Vector3.UP)), (h["position"] as Vector3) + n * 0.005)
	st.placed += 1
	st.at[label] = p.global_position.snapped(Vector3.ONE * 0.01)
	return p


## The given direction first; if it finds no wall within 4 m, the nearest flat wall in any of the four directions.
static func _wall_hit(space: PhysicsDirectSpaceState3D, near: Vector3, dir: Vector3) -> Dictionary:
	var h := {}
	for d in [dir, Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(near, near + (d as Vector3).normalized() * 4.0, 1))
		if r.is_empty() or absf((r["normal"] as Vector3).y) > 0.3 or not _flat_wall(space, near, d as Vector3, r):
			continue
		if d == dir:
			return r
		if h.is_empty() or near.distance_to(r["position"]) < near.distance_to(h["position"]):
			h = r
	return h


## True when the hit is a real wall: rays 0.4 m to each side and 0.3 m up/down hit the same flat plane (rejects chair backs,
## door frames, plants and other small surfaces that a single ray can find).
static func _flat_wall(space: PhysicsDirectSpaceState3D, near: Vector3, dir: Vector3, hit: Dictionary) -> bool:
	var n: Vector3 = (hit["normal"] as Vector3).normalized()
	var side := n.cross(Vector3.UP).normalized()
	var plane := Plane(n, hit["position"] as Vector3)
	for o in [side * 0.4, -side * 0.4, Vector3.UP * 0.3, Vector3.DOWN * 0.3]:
		var from: Vector3 = near + (o as Vector3)
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * 4.0, 1))
		if r.is_empty() or absf(plane.distance_to(r["position"] as Vector3)) > 0.03:
			return false
	return true
