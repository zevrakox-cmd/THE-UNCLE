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
	# the tray goes on the counter run beside the stove where all of it rests on the top (developer, 16 Nov: it hung over
	# the edge - the kitchen is turned, so a fixed world offset ran off the counter)
	var counter := _supported_spot(space, stove_top, 0.2)
	var tray := _place_on(dress, space, P + "plate2.glb", counter, 0.0, 1.3, st, "tea tray", 0.4)
	# two cups side by side on the tray, apart (they used to sit inside each other), handles turned outwards
	var cup1 := _place_on(dress, space, P + "cup.glb", counter + Vector3(-0.11, 0.05, 0.0), 270.0, 0.8, st, "cup 1", 0.4)
	var cup2 := _place_on(dress, space, P + "cup2.glb", counter + Vector3(0.11, 0.05, 0.0), 90.0, 0.8, st, "cup 2", 0.4)
	for piece in [tray, cup1, cup2]:
		if piece != null:
			piece.add_to_group("blackout_tea")
			if piece != tray:
				piece.add_to_group("blackout_tea_cups")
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
		_tag_blackout_photo(hall)
	# --- D1: Ayat-ul-Kursi high on the foyer wall by the front door, young Chacha below and further in, the Urdu calendar on the
	# kitchen's west wall (the east wall is behind the fridge). (The dining room has no free wall; the foyer end "wall" is the louvred closet; nothing above the door.) ---
	_framed(dress, space, "ayat_ul_kursi.png", Vector3(2.04, 2.25, -2.6), Vector3(-1, 0, 0), 0.6, st, "ayat-ul-kursi")
	var foyer := _framed(dress, space, "family_chacha_young.png", Vector3(2.04, 1.8, -3.3), Vector3(-1, 0, 0), 0.55, st, "foyer photo")
	_tag_blackout_photo(foyer)
	_paper_on_wall(dress, space, "calendar_urdu.png", Vector3(7.5, 1.9, -10.0), Vector3(-1, 0, 0), Vector2(0.3, 0.42), st, "kitchen calendar")
	return st


static func _tag_blackout_photo(frame: Node3D) -> void:
	if frame != null and frame.has_node("Picture"):
		frame.get_node("Picture").add_to_group("blackout_photos")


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


## Put `pic` into the frame (developer, 16 Nov: the pictures were not fitted to their frames). The canvas is found from the
## model itself - the vertices whose UVs lie in the painted canvas of the texture sheet give its exact rectangle - and the
## picture is a quad 2 mm in front of it, cropped to the canvas's aspect (nothing stretched, nothing over the wood).
static func _set_picture(frame: Node3D, pic: String) -> void:
	if pic == "" or not ResourceLoader.exists(pic):
		return
	var tex := load(pic) as Texture2D
	if tex == null:
		return
	for n in frame.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0 or frame.has_node("Picture"):
			continue
		var arr := mi.mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		if uvs.size() != verts.size():
			continue
		var inner := CANVAS_UV.grow(-0.01)
		var rel := frame.global_transform.affine_inverse() * mi.global_transform   # frame space: +X out of the wall
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for i in verts.size():
			if inner.has_point(uvs[i]):
				lo = lo.min(rel * verts[i])
				hi = hi.max(rel * verts[i])
		if lo.x == INF:
			# no vertex inside the canvas UVs: fall back to the mesh bounds with a 12 % border
			var bb := rel * mi.mesh.get_aabb()
			lo = bb.position + Vector3(0, bb.size.y * 0.12, bb.size.z * 0.12)
			hi = bb.end - Vector3(0, bb.size.y * 0.12, bb.size.z * 0.12)
		var w := hi.z - lo.z
		var h := hi.y - lo.y
		if w < 0.01 or h < 0.01:
			continue
		var q := QuadMesh.new()
		q.size = Vector2(w, h)
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.roughness = 0.55
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		# crop to the canvas aspect, centred
		var a := float(tex.get_width()) / maxf(float(tex.get_height()), 1.0)
		var want := w / h
		var sc := Vector2.ONE
		if a > want:
			sc.x = want / a
		else:
			sc.y = a / want
		m.uv1_scale = Vector3(sc.x, sc.y, 1.0)
		m.uv1_offset = Vector3((1.0 - sc.x) * 0.5, (1.0 - sc.y) * 0.5, 0.0)
		var quad := MeshInstance3D.new()
		quad.name = "Picture"
		quad.mesh = q
		quad.material_override = m
		quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		quad.set_meta("psx_disable", true)   # a printed photo: no PS1 wobble or texture snapping
		frame.add_child(quad)
		quad.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(hi.x + 0.002, (lo.y + hi.y) * 0.5, (lo.z + hi.z) * 0.5))
		return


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
## A spot on the counter beside `near` (the stove top) where a disc of `radius` lies flat on one surface: all rays hit
## within 1 cm, at counter height (from 0.4 m below the stove top to just above it), not on the stove itself. The
## nearest such spot within 1.4 m; the old fixed offset ran off the counter onto the floor.
static func _supported_spot(space: PhysicsDirectSpaceState3D, near: Vector3, radius: float) -> Vector3:
	var best := Vector3.INF
	var best_d := INF
	for ix in range(-14, 15):
		for iz in range(-14, 15):
			var c := near + Vector3(ix * 0.1, 0.0, iz * 0.1)
			var d := Vector2(c.x - near.x, c.z - near.z).length()
			if d < 0.45 or d > 1.4 or d >= best_d:
				continue
			var top := INF
			var ok := true
			for off in [Vector3.ZERO, Vector3(radius, 0, 0), Vector3(-radius, 0, 0), Vector3(0, 0, radius), Vector3(0, 0, -radius)]:
				var from: Vector3 = c + (off as Vector3) + Vector3(0, 0.5, 0)
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - Vector3(0, 1.2, 0), 1))
				if h.is_empty() or (h["normal"] as Vector3).y < 0.9:
					ok = false
					break
				var y := (h["position"] as Vector3).y
				if top == INF:
					top = y
				elif absf(y - top) > 0.01:
					ok = false
					break
			if ok and top > near.y - 0.4 and top < near.y + 0.05:
				best = Vector3(c.x, top, c.z)
				best_d = d
	return best if best != Vector3.INF else near + Vector3(-0.55, 0.0, 0.25)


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
