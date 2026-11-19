extends RefCounted
## EscapeItems: every carryable thing of the captive-house escape (Granny-style loop, Resident Evil-style inventory).
## Each item has a name, an examine line, a real 3D model (supplied / CC0 packs, see docs/ASSET_LICENSES.md), a length in metres
## (models are normalised to it) and a kind. Recipes combine two items into a third.
##   EscapeItems.make_model("crowbar") -> Node3D, bottom at y = 0, centred, longest side = the item's length

const TOOLS := "res://assets/items/tools/pbr/tools_pack.fbx"
const TOOLS_TEX := "res://assets/items/tools/pbr/"
const KIT := "res://assets/items/horror_kit/horror_kit.glb"
const RETRO := "res://assets/interior/props/"
const PLIERS := "res://assets/items/tools/pliers.glb"
const KEYS := "res://assets/items/keys/"   # CC0 keys (Quaternius, iPoly3D via poly.pizza) - one real model per key
const SHOTGUN := "res://assets/models/weapons/SawedOffDoubleBarrelShotgun.fbx"   # supplied PSX shotgun pack: its own shell models
const SHELL_TEX := "res://assets/models/weapons/shotgunShellTexture.jpg"
const PHONE := "res://assets/items/phone/PSX_MOBILE_000.glb"   # supplied PSX Mobile Phone pack   # CC0 cutting pliers, scaled up to a long-handled cutter

## id -> {name, desc, kind, len, src: [scene, [mesh names]], tex, tint, stack}
const ITEMS := {
	"cutters": {"name": "Wire cutters", "kind": "tool", "len": 0.24, "src": [PLIERS, []],
		"desc": "Long-handled cutters. Heavy enough to bite through a chain."},
	"key_padlock": {"name": "Brass padlock key", "kind": "key", "len": 0.11, "src": [KEYS + "key_brass.glb", []],
		"desc": "A brass key with a paper tag: GATE. The tag is stained brown."},
	"wrench": {"name": "Wrench", "kind": "tool", "len": 0.26, "src": [TOOLS, ["Wrench"]], "tex": "wrench.png",
		"desc": "An open-ended spanner. Fits a big bolt - the gate winch, or a car battery clamp."},
	"key_iron": {"name": "Iron key", "kind": "key", "len": 0.15, "src": [KEYS + "key_iron.glb", []],
		"desc": "A long, old iron key. Too big for any padlock. A door, then."},
	"crowbar": {"name": "Crowbar", "kind": "tool", "len": 0.75, "src": [TOOLS, ["Crowbar"]], "tex": "crowbar.png",
		"desc": "Rusted at the claw. It would pull boards off a wall."},
	"hammer": {"name": "Claw hammer", "kind": "tool", "len": 0.33, "src": [TOOLS, ["Claw Hammer"]], "tex": "claw_hammer.png",
		"desc": "The claw end pulls nails. Loud if you use it wrong."},
	"screwdriver": {"name": "Screwdriver", "kind": "tool", "len": 0.22, "src": [TOOLS, ["Screwdriver"]], "tex": "screwdriver.png",
		"desc": "Flat head. Old hinges are only held by screws."},
	"key_car": {"name": "Your car keys", "kind": "key", "len": 0.11, "src": [KEYS + "key_car.glb", []],
		"desc": "A worn car key on a ring. The car outside is the only one on the street."},
	"tire_iron": {"name": "Tyre iron", "kind": "tool", "len": 0.42, "src": [TOOLS, ["Tire Iron"]], "tex": "tire_iron.png",
		"desc": "L-shaped wheel brace. Someone loosened the nuts on that car on purpose."},
	"key_basement": {"name": "Rusted key", "kind": "key", "len": 0.12, "src": [KEYS + "key_rusted.glb", []],
		"desc": "Rust-red, a tag with a downward arrow scratched into it. The grille over the cellar stairs."},
	"key_small": {"name": "Small key", "kind": "key", "len": 0.08, "src": [KEYS + "key_small.glb", []],
		"desc": "A tiny key. A padlock on a chest, maybe."},
	"key_toolbox": {"name": "Toolbox key", "kind": "key", "len": 0.07, "src": ["res://assets/props/padlocks_keys/key_brass.glb", []],
		"desc": "A little brass key on a string. A paper tag: TOOLBOX."},
	"key_nadeem": {"name": "Iron key", "kind": "key", "len": 0.1, "src": [KEYS + "key_brass.glb", []],
		"desc": "Heavy and cold, on a loop of string, as if someone wore it round his neck. The door upstairs with NADEEM scratched into it."},
	"key_desk": {"name": "Drawer key", "kind": "key", "len": 0.06, "src": ["res://assets/props/padlocks_keys/key_house.glb", []],
		"desc": "A tiny flat key. Scratched into it: DRAWER."},
	"shotgun": {"name": "Shotgun", "kind": "weapon", "len": 0.75,
		"desc": "His sawed-off. It will not kill him. It will put him down for a while."},
	"shells": {"name": "Shotgun shells", "kind": "ammo", "len": 0.07, "stack": true, "src": [SHOTGUN, ["ShellLowPolyRed_006"]], "tex": SHELL_TEX,
		"desc": "Red paper shells. Load them into the shotgun."},
	"gunpowder": {"name": "Gunpowder", "kind": "material", "len": 0.16, "src": [RETRO + "bottle.glb", []], "tint": Color(0.35, 0.33, 0.3),
		"desc": "A bottle of black powder. With empty cases you could pack shells."},
	"phone": {"name": "Your phone", "kind": "key", "len": 0.14, "src": [PHONE, []], "up_surface": 1,   # surface 1 is the screen: it lay face down (a grey slab)
		"desc": "Your own phone. He hid it. Two percent battery, no signal down here - upstairs, by an outside wall, maybe."},
	"casings": {"name": "Empty shells", "kind": "material", "len": 0.07, "stack": true, "src": [SHOTGUN, ["ShellLowPolyGreen_006"]], "tex": SHELL_TEX, "tint": Color(0.55, 0.52, 0.45),
		"desc": "Spent cases, primers still good. They need powder."},
}

## [a, b, result, count]
const RECIPES := [
	["gunpowder", "casings", "shells", 2],
]


static func info(id: String) -> Dictionary:
	return ITEMS.get(id, {"name": id, "desc": "", "kind": "misc", "len": 0.2})


static func item_name(id: String) -> String:
	return String(info(id).get("name", id))


static func combine_result(a: String, b: String) -> Array:
	for r in RECIPES:
		if (r[0] == a and r[1] == b) or (r[0] == b and r[1] == a):
			return [r[2], r[3]]
	return []


## A display model for the item. `director` builds the few that are not file models (bolt cutters, shotgun, shells).
static func make_model(id: String, director: Node = null) -> Node3D:
	var it := info(id)
	var raw: Node3D = null
	if it.has("src"):
		raw = _from_scene(String(it.src[0]), it.src[1], String(it.get("tex", "")))
	elif id == "cutters" and director != null and director.has_method("_create_bolt_cutters_mesh"):
		raw = director.call("_create_bolt_cutters_mesh")
	elif id == "shotgun":
		raw = (load("res://scripts/player/gun_system.gd") as GDScript).call("make_fitted_model", 0.75)
	elif id == "shells" or id == "casings":
		raw = _shells(id == "shells")
	if raw == null:
		raw = Node3D.new()
	if it.has("tint"):
		_tint(raw, it.tint)
	return _normalise(raw, float(it.get("len", 0.2)), int(it.get("up_surface", -1)))


static func _from_scene(path: String, names: Array, tex: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var src := (load(path) as PackedScene).instantiate() as Node3D
	var out := Node3D.new()
	var mat: StandardMaterial3D = null
	var tex_path := tex if tex.begins_with("res://") else TOOLS_TEX + tex
	if tex != "" and ResourceLoader.exists(tex_path):
		mat = StandardMaterial3D.new()
		mat.albedo_texture = load(tex_path)
		mat.roughness = 0.75
		mat.metallic = 0.3
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	for n in src.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var nm := String(mi.name)
		if not names.is_empty():
			var hit := false
			for want in names:
				if nm == String(want) or nm.replace(".", "_") == String(want).replace(".", "_"):
					hit = true
			if not hit:
				continue
		var copy := MeshInstance3D.new()
		copy.mesh = mi.mesh
		copy.transform = _rel_xf(mi, src)
		if mat != null:
			copy.material_override = mat
		else:
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m != null:
					copy.set_surface_override_material(s, m)
		out.add_child(copy)
		if not names.is_empty() and out.get_child_count() >= names.size():
			break
	src.free()
	return out


## Two shotgun shells: red paper hull and a brass head.
static func _shells(live: bool) -> Node3D:
	var root := Node3D.new()
	var hull := StandardMaterial3D.new()
	hull.albedo_color = Color(0.62, 0.08, 0.06) if live else Color(0.45, 0.12, 0.1)
	hull.roughness = 0.8
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.78, 0.6, 0.28)
	brass.metallic = 0.8
	brass.roughness = 0.35
	for k in 2:
		var h := MeshInstance3D.new()
		var cy := CylinderMesh.new()
		cy.top_radius = 0.0105
		cy.bottom_radius = 0.0105
		cy.height = 0.05
		cy.radial_segments = 10
		h.mesh = cy
		h.material_override = hull
		h.position = Vector3(k * 0.024, 0.0105, 0.0)
		h.rotation_degrees = Vector3(0, 0, 90)
		root.add_child(h)
		var b := MeshInstance3D.new()
		var bc := CylinderMesh.new()
		bc.top_radius = 0.011
		bc.bottom_radius = 0.011
		bc.height = 0.016
		bc.radial_segments = 10
		b.mesh = bc
		b.material_override = brass
		b.position = Vector3(k * 0.024, 0.0105, 0.0) + Vector3(-0.033, 0, 0)
		b.rotation_degrees = Vector3(0, 0, 90)
		root.add_child(b)
	return root


static func _tint(root: Node3D, c: Color) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		if mi.material_override is StandardMaterial3D:
			var d0 := (mi.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			d0.albedo_color = d0.albedo_color * c
			mi.material_override = d0
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if m is StandardMaterial3D:
				var d := (m as StandardMaterial3D).duplicate() as StandardMaterial3D
				d.albedo_color = d.albedo_color * c
				mi.set_surface_override_material(s, d)


## Scale so the longest side is `length` metres, centre on X/Z, bottom on y = 0. The result is a wrapper node (the
## caller can rotate / place it freely).
## The rotation (about X and Z, 15-degree steps) that gives the model its lowest height: its resting pose.
static func _flattest(raw: Node3D) -> Basis:
	var pts := PackedVector3Array()
	for n in raw.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var xf := _rel_xf(mi, raw)
		var faces := mi.mesh.get_faces()
		var step := maxi(1, faces.size() / 600)
		for i in range(0, faces.size(), step):
			pts.append(xf * faces[i])
	if pts.is_empty():
		return Basis.IDENTITY
	var best := Basis.IDENTITY
	var best_h := INF
	for ax in 12:
		for az in 12:
			var b := Basis(Vector3(0, 0, 1), deg_to_rad(az * 15.0)) * Basis(Vector3(1, 0, 0), deg_to_rad(ax * 15.0))
			var lo := INF
			var hi := -INF
			for p in pts:
				var y := (b * p).y
				lo = minf(lo, y)
				hi = maxf(hi, y)
			if hi - lo < best_h - 0.0001:
				best_h = hi - lo
				best = b
	return best


static func _normalise(raw: Node3D, length: float, up_surface: int = -1) -> Node3D:
	var bb := AABB()
	var first := true
	for n in raw.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		var b := _rel_xf(mi, raw) * mi.mesh.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	var wrap := Node3D.new()
	wrap.add_child(raw)
	if first:
		return wrap
	var longest := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
	var k := length / maxf(longest, 0.0001)
	# lay it the way it would rest on a shelf: the orientation with the lowest height, measured on the real vertices
	# (some source models are tilted diagonally - a crowbar or hammer then stood up instead of lying flat)
	if length > 0.12:
		var flat := _flattest(raw)
		if up_surface >= 0 and _surface_normal(raw, up_surface, flat).y < 0.0:
			flat = Basis(Vector3(0, 0, 1), PI) * flat   # turn it over: that surface (a phone's screen) faces up
		raw.basis = flat
		bb = AABB()
		var f2 := true
		for n2 in raw.find_children("*", "MeshInstance3D", true, false):
			var mi2 := n2 as MeshInstance3D
			if mi2.mesh == null:
				continue
			var b2 := (Transform3D(flat, Vector3.ZERO) * _rel_xf(mi2, raw)) * mi2.mesh.get_aabb()
			bb = b2 if f2 else bb.merge(b2)
			f2 = false
		longest = maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
		k = length / maxf(longest, 0.0001)
	raw.scale = Vector3.ONE * k
	var c := bb.get_center() * k
	raw.position = Vector3(-c.x, -bb.position.y * k, -c.z)
	wrap.set_meta("item_size", bb.size * k)
	return wrap


## The area-weighted normal of surface `si` on the first mesh that has it, after turning the model by `turn`.
static func _surface_normal(raw: Node3D, si: int, turn: Basis) -> Vector3:
	for n in raw.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() <= si:
			continue
		var arrays := mi.mesh.surface_get_arrays(si)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var b := turn * _rel_xf(mi, raw).basis
		var sum := Vector3.ZERO
		for nv in normals:
			sum += (b * nv).normalized()
		return sum
	return Vector3.UP


static func _rel_xf(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
