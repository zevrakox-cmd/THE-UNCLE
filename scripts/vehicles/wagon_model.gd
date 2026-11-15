extends Node3D
## Arham's car: "Retro Car With Interior" by Bricchi Games (CC BY 4.0 - credit in docs/ASSET_LICENSES.md and the credits),
## an 80s sedan with a full cabin, separate doors / wheels / steering wheel and emissive headlights. Replaces the
## exterior-only GGBot wagon behind the same interface, so the intro, the parked car at the house and the captive
## house's escape car all use it:
##   FLWheel FRWheel RLWheel RRWheel   wheel pivots (spin: rotation.x)
##   SteeringWheel                     steering pivot (turn: rotation.z, along the column)
##   LDoor                             the DRIVER's door pivot (meta "door_open_sign": multiply the open angle by it)
##   DriverEye                         Marker3D at the driver's eyes (first-person cabin camera)
##   set_speed_kmh(v)                  kept for callers (no extra gauge: the model has its own dashboard)
## Frame: faces +Z, ground at y = 0, about 6.2 m long in its own units (the owners scale it by 0.72 -> ~4.5 m) - the
## same frame as the old wagon. Right-hand drive (mirrored), like a car in Pakistan.

const FBX := "res://assets/models/vehicles/retro_car/retro_car.fbx"
const TEX := "res://assets/models/vehicles/retro_car/retro_car_blue.png"
const EMI := "res://assets/models/vehicles/retro_car/retro_car_emissive.png"
const S := 1.31                 # raw 4.73 m long -> 6.2 units (x 0.72 by the owners = 4.46 m)
const LIFT := 0.77              # raw bottom is at y = -0.77

var _kmh := 0.0


func _ready() -> void:
	if get_node_or_null("Mirror") != null or not ResourceLoader.exists(FBX):
		return
	var mirror := Node3D.new()
	mirror.name = "Mirror"
	mirror.scale = Vector3(-S, S, S)          # right-hand drive: the raw model is left-hand drive
	mirror.position = Vector3(0.1, LIFT * S, 0.49)   # centred: the raw body sits 0.08 / 0.37 m off its origin
	add_child(mirror)
	var raw := (load(FBX) as PackedScene).instantiate() as Node3D
	mirror.add_child(raw)
	_materials(raw)
	# moving parts get clean pivots OUTSIDE the mirror (so rotations keep their usual direction)
	var parts := {}
	for n in raw.find_children("*", "MeshInstance3D", true, false):
		parts[String(n.name)] = n
	_wheel_pivot(parts, "L_Tire_front", "FRWheel")    # raw left = right after the mirror
	_wheel_pivot(parts, "R_Tire_Front", "FLWheel")
	_wheel_pivot(parts, "L_Tire_Back", "RRWheel")
	_wheel_pivot(parts, "R_Tire_Back", "RLWheel")
	_steering_pivot(parts.get("Steering"))
	_door_pivot(parts.get("L_Door_Front"))           # the raw left front door is the driver's door after the mirror
	_cabin()


func _materials(raw: Node3D) -> void:
	var body := StandardMaterial3D.new()
	body.albedo_texture = load(TEX)
	body.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	body.roughness = 0.55
	body.metallic_specular = 0.6
	if ResourceLoader.exists(EMI):
		body.emission_enabled = true
		body.emission_texture = load(EMI)
		body.emission = Color(1, 0.95, 0.8)
		body.emission_energy_multiplier = 1.6
		body.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY   # ADD (the default) made the whole body glow white
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.1, 0.12, 0.14, 0.32)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.metallic_specular = 0.9
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED   # seen from the cabin too
	for n in raw.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			var is_glass := src != null and src.resource_name.to_lower().contains("window")
			mi.set_surface_override_material(s, glass if is_glass else body)


func _reparent_keep(n: Node3D, to: Node3D) -> void:
	var gt := n.global_transform
	n.get_parent().remove_child(n)
	to.add_child(n)
	n.global_transform = gt


func _wheel_pivot(parts: Dictionary, mesh_name: String, pivot_name: String) -> void:
	var mi := parts.get(mesh_name) as MeshInstance3D
	if mi == null:
		return
	var p := Node3D.new()
	p.name = pivot_name
	add_child(p)
	p.global_position = (mi.global_transform * mi.mesh.get_aabb()).get_center()
	_reparent_keep(mi, p)


func _steering_pivot(n: Node) -> void:
	var mi := n as MeshInstance3D
	if mi == null:
		return
	var p := Node3D.new()
	p.name = "SteeringWheel"
	add_child(p)
	var bb := mi.global_transform * mi.mesh.get_aabb()
	p.global_position = bb.get_center()
	var holder := mi.get_parent() as Node3D        # the importer wraps it ("Steering" node) - move the mesh itself
	# +Z of the pivot along the column (right-handed even though the source sits under the mirror)
	var zc := (global_basis.inverse() * mi.global_basis.z).normalized()
	if zc.length() > 0.5:
		p.basis = Basis.looking_at(-zc, Vector3.UP)
	_reparent_keep(mi, p)
	if holder != null and holder.get_child_count() == 0 and holder != self:
		holder.queue_free()
	# the driver's eyes: behind the wheel, head height (the cabin camera reads this)
	var eye := Marker3D.new()
	eye.name = "DriverEye"
	add_child(eye)
	eye.position = to_local(p.global_position) + Vector3(0.14, 0.62, -0.62)   # a touch inboard: the A-pillar no longer fills the view


func _door_pivot(n: Node) -> void:
	var mi := n as MeshInstance3D
	if mi == null:
		return
	var p := Node3D.new()
	p.name = "LDoor"
	add_child(p)
	var lb := (global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb()
	# hinge: the door's front edge (+Z is forward), outer face
	p.position = Vector3(lb.position.x if lb.get_center().x < 0.0 else lb.end.x, lb.get_center().y, lb.end.z)
	_reparent_keep(mi, p)
	# the driver's door is on -X (the car's right): a positive turn about +Y swings its rear edge out
	set_meta("door_open_sign", 1.0 if to_local(p.global_position).x < 0.0 else -1.0)


## A faint warm glow on the dash at night (the model's own textured instrument panel stays; no extra gauge).
func _cabin() -> void:
	var sw := get_node_or_null("SteeringWheel") as Node3D
	if sw == null:
		return
	var glow := OmniLight3D.new()
	glow.name = "DashGlow"
	glow.light_color = Color(1.0, 0.72, 0.4)
	glow.light_energy = 0.08
	glow.omni_range = 0.6
	glow.shadow_enabled = false
	add_child(glow)
	glow.position = sw.position + Vector3(0, 0.12, 0.05)
	# the dashboard clock: green LED digits in the middle of the dash (Noor glances at it when the engine stops)
	var clock := Label3D.new()
	clock.name = "DashClock"
	clock.text = "8:45"
	clock.font_size = 40
	clock.pixel_size = 0.00045
	clock.visible = false   # shown only while Noor glances at it (intro_director _dash_look)
	clock.modulate = Color(0.45, 1.0, 0.55)
	clock.outline_size = 0
	clock.shaded = false
	clock.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	clock.no_depth_test = false
	clock.set_meta("psx_disable", true)
	add_child(clock)
	clock.position = Vector3(0.0, sw.position.y + 0.16, sw.position.z)
	var cg := OmniLight3D.new()
	cg.light_color = Color(0.4, 1.0, 0.5)
	cg.light_energy = 0.05
	cg.omni_range = 0.35
	cg.shadow_enabled = false
	clock.add_child(cg)


func set_speed_kmh(v: float) -> void:
	_kmh = v
	pass
