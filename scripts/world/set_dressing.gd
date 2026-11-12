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
	# --- living room: the wall clock the tick sound comes from (LivingRoomClock at 9.0, 2.0, -4.6), a rug ---
	var clock := _place_on_wall(dress, space, P + "clock.glb", Vector3(8.2, 2.1, -5.4), Vector3(1, 0, 0), st, "living wall clock")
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
	# --- framed picture on the upstairs hall wall (stock art until the family photos arrive; the open-plan living room has no free wall) ---
	_place_on_wall(dress, space, P + "painting2.glb", Vector3(5.0, 5.4, -8.0), Vector3(-1, 0, 0), st, "hall painting")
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
	# The given direction first; if it finds no wall within 4 m, the nearest wall in any of the four directions.
	var h := {}
	for d in [dir, Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
		var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(near, near + (d as Vector3).normalized() * 4.0, 1))
		if r.is_empty() or absf((r["normal"] as Vector3).y) > 0.3 or not _flat_wall(space, near, d as Vector3, r):
			continue
		if d == dir:
			h = r
			break
		if h.is_empty() or near.distance_to(r["position"]) < near.distance_to(h["position"]):
			h = r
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
