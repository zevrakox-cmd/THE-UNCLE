extends Node3D
## StreetLights: Gulgasht Colony's lamp posts were dark props. The nearest few to Chachu's house get a real sodium lamp
## (warm orange, a soft cone of light on the asphalt, a halo in the volumetric fog on PC), and ONE of them is dying:
## it buzzes and stutters, sometimes going out for a few seconds - the classic street-light-at-night unease.
## Phones get fewer lamps (light budget). Also gives Chachu's house its reflection probes (glass, tiles, the TV).
##   Created by house_model_setup.gd.

const HOUSE_FRONT := Vector3(5.0, 0.6, 20.0)   # the street in front of the house
const MAX_LAMPS_PC := 5
const MAX_LAMPS_PHONE := 2
const SODIUM := Color(1.0, 0.71, 0.45)
const PorchWayfindingLook := preload("res://scripts/world/porch_wayfinding_look.gd")

var _flicker: SpotLight3D = null
var _pulse: Tween = null
var _base := 2.2
var _t := 0.0
var _next := 3.0
var _out_t := 0.0
var _buzz: AudioStreamPlayer3D = null
var _acc := 0.0                       # P2-13: banked frame time while the lamp is far or hidden
var _a11y: Node = null
const FAR_TICK := 1.0 / 15.0          # P2-13: far or hidden lamp is updated at 15 Hz
const FAR_DIST := 45.0                # P2-13: nearer than this is always updated


## P2-13: true when the lamp is close to the camera or inside its view (the cheap test that decides the 15 Hz path).
func _lamp_in_view() -> bool:
	var vp := get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return true
	var p := _flicker.global_position
	if cam.global_position.distance_squared_to(p) <= FAR_DIST * FAR_DIST:
		return true
	return cam.is_position_in_frustum(p)


func setup(model_root: Node3D) -> void:
	name = "StreetLights"
	var gs := load("res://scripts/systems/graphics_settings.gd") as GDScript
	var mobile := bool(gs.call("is_mobile"))
	var posts: Array = []
	for n in model_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not String(mi.name).to_lower().begins_with("lamppost"):
			continue
		var bb: AABB = mi.global_transform * mi.mesh.get_aabb()
		if bb.size.y < 2.5:
			continue
		posts.append([bb, Vector2(bb.get_center().x - HOUSE_FRONT.x, bb.get_center().z - HOUSE_FRONT.z).length()])
	posts.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]))
	var count := mini(posts.size(), MAX_LAMPS_PHONE if mobile else MAX_LAMPS_PC)
	_base = 3.2 if RenderingServer.get_current_rendering_method() == "forward_plus" else 4.5
	for i in count:
		var bb: AABB = posts[i][0]
		var l := SpotLight3D.new()
		l.light_color = SODIUM
		l.light_energy = _base
		# Aim each existing post down at wet asphalt instead of broadly washing houses and trees.
		l.spot_range = clampf(bb.size.y + 4.2, 7.5, 13.0)
		l.spot_angle = 47.0
		l.spot_angle_attenuation = 1.5
		l.spot_attenuation = 1.0
		l.shadow_enabled = false
		l.light_volumetric_fog_energy = 0.65
		l.set_meta("atm_tamed", true)   # already balanced per renderer (atmosphere.gd would scale it again)
		l.set_meta("exterior_light", true)
		add_child(l)
		l.global_position = Vector3(bb.get_center().x, bb.end.y - 0.35, bb.get_center().z)
		l.global_basis = Basis(Vector3.RIGHT, -PI * 0.5)
		if i == 1 or (count == 1 and i == 0):
			_flicker = l
	if _flicker != null and ResourceLoader.exists("res://assets/audio/amb_electric_hum.tres"):
		_buzz = AudioStreamPlayer3D.new()
		_buzz.stream = load("res://assets/audio/amb_electric_hum.tres")
		_buzz.unit_size = 3.0
		_buzz.max_distance = 18.0
		_buzz.volume_db = -14.0
		_buzz.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
		add_child(_buzz)
		_buzz.global_position = _flicker.global_position
		_buzz.play()
	var where: Array = []
	for c in get_children():
		if c is SpotLight3D:
			where.append((c as Node3D).global_position.snapped(Vector3.ONE * 0.1))
	print("[StreetLights] %d sodium lamps (%d posts found) at %s" % [count, posts.size(), str(where)])
	await get_tree().create_timer(2.5).timeout   # the house collision must exist for the probe floor scan
	if is_instance_valid(model_root) and model_root.is_inside_tree():
		await preload("res://scripts/systems/house_collision_builder.gd").until_built(model_root.get_parent())
	if is_instance_valid(model_root) and model_root.is_inside_tree():
		await _house_probes(model_root)
	if is_instance_valid(model_root) and model_root.is_inside_tree():
		var mark := PorchWayfindingLook.new()
		mark.name = "PorchWayfindingLook"
		add_child(mark)


## Box-projected reflection probes for the rooms of Chachu's house (High / Ultra only - reflection_probes.gd decides).
## [P0-01] the floor scan (~1,400 rays) runs on the shared start-up budget (load_slice.gd), a row at a time, instead of
## in one frame; same points, same order.
func _house_probes(_model_root: Node3D) -> void:
	var tree := get_tree()
	var space := get_world_3d().direct_space_state
	var pts: Array[Vector3] = []
	var x := -1.0
	while x <= 12.0:
		await preload("res://scripts/systems/load_slice.gd").step(tree)
		if not is_inside_tree():
			return
		var z := -15.0
		while z <= 3.0:
			for top in [7.5, 3.4]:
				var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, top, z), Vector3(x, top - 3.5, z), 1))
				if not h.is_empty():
					var y: float = (h.position as Vector3).y
					if (y > 0.4 and y < 0.9) or (y > 3.7 and y < 4.2):
						pts.append(h.position)
			z += 0.6
		x += 0.6
	var n: int = (load("res://scripts/systems/reflection_probes.gd") as GDScript).call("place", self, pts)
	print("[StreetLights] house reflection probes: %d" % n)


func _process(delta: float) -> void:
	if _flicker == null:
		return
	# P2-13: a lamp the player cannot see (far and off-screen) flickers at 15 Hz. The time is banked and handed over
	# in one step, so the dying-lamp timers and the stutter keep their real-time length.
	_acc += delta
	if _acc < FAR_TICK and not _lamp_in_view():
		return
	delta = _acc
	_acc = 0.0
	if _a11y == null or not is_instance_valid(_a11y):
		_a11y = get_node_or_null("/root/A11y")
	var a11y := _a11y
	if a11y != null and bool(a11y.get("reduce_flashing")):
		if _pulse != null and _pulse.is_valid():
			_pulse.kill()
		_t = 0.0
		_out_t = 0.0
		_flicker.light_energy = _base
		if _buzz != null:
			_buzz.volume_db = -14.0
		return
	_t += delta
	if _out_t > 0.0:   # dead for a few seconds, then it struggles back
		_out_t -= delta
		_flicker.light_energy = 0.0 if _out_t > 0.4 else _base * randf_range(0.0, 0.6)
		if _buzz != null:
			_buzz.volume_db = -40.0
		return
	if _t >= _next:
		_t = 0.0
		_next = randf_range(4.0, 11.0)
		if randf() < 0.25:
			_out_t = randf_range(1.5, 4.0)
			return
		# a stutter: a few fast drops
		_pulse = create_tween()
		for k in randi_range(3, 7):
			_pulse.tween_property(_flicker, "light_energy", _base * randf_range(0.05, 0.4), randf_range(0.03, 0.08))
			_pulse.tween_property(_flicker, "light_energy", _base * randf_range(0.7, 1.05), randf_range(0.04, 0.12))
		_pulse.tween_property(_flicker, "light_energy", _base, 0.1)
	if _buzz != null:
		_buzz.volume_db = lerpf(_buzz.volume_db, -14.0 + (_flicker.light_energy / _base - 1.0) * 10.0, 0.2)
