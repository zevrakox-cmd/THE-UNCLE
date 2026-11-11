extends RefCounted
## Set dressing (roadmap M2): turns the stock house into Chacha's home, one small change at a time, from
## docs/SET_DRESSING_PLAN.md (Luna) and docs/PAKISTANI_HOME_REFERENCE.md (Gemini). Every prop is placed by raycast on the
## real surface (counter, stove top, wall), never by a guessed height, so nothing floats or sinks.
##   SetDressing.apply(house_root)   # once, after the house model and its colliders exist (before LightingPass)

const P := "res://assets/interior/props/"
const HIDE_NAMES := ["Pizza"]   # Western leftovers that break the setting (pizza box on the kitchen counter)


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
	_place_on(dress, space, P + "plate2.glb", counter, 0.0, 1.1, st, "tea tray")
	_place_on(dress, space, P + "cup.glb", counter + Vector3(-0.07, 0.05, 0.02), 40.0, 1.0, st, "cup 1")
	_place_on(dress, space, P + "cup2.glb", counter + Vector3(0.08, 0.05, -0.04), 200.0, 1.0, st, "cup 2")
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
	return st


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


## Drop a prop onto whatever surface is under `near` (ray from 0.6 m above down 1.2 m); skipped if nothing is there.
static func _place_on(parent: Node3D, space: PhysicsDirectSpaceState3D, path: String, near: Vector3, yaw: float, scale: float, st: Dictionary, label: String) -> Node3D:
	var q := PhysicsRayQueryParameters3D.create(near + Vector3(0, 0.6, 0), near - Vector3(0, 1.2, 0), 1)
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
	var q := PhysicsRayQueryParameters3D.create(near, near + dir.normalized() * 2.5, 1)
	var h := space.intersect_ray(q)
	if h.is_empty() or absf((h["normal"] as Vector3).y) > 0.3:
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
