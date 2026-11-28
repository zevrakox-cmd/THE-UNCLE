extends Node3D
## StationOpening: the first minutes of a new game. 8:20 PM, a petrol station at the start of the forest road
## ("Gas station" by Elbolilloduro, CC0). Arham is on foot beside his car at pump 1:
##   1. "Fill the tank" (the nozzle: litres tick up on the pump, pump motor + fuel sound)
##   2. the phone buzzes: Chacha, Ammi, a news alert (PhoneUI; the map shows the way to 12 Briar Lane)
##   3. "Pay inside": the attendant knows the name Nadeem; notes in the shop (MISSING poster, newspaper, logbook)
##   4. "Get back in the car": the door opens, the view settles into the driver's seat, the door shuts, the engine
##      catches, and the intro's drive (IntroDirector.begin_drive) takes the car out onto the forest road.
## Created by IntroLauncher with the intro (station_mode) already in the tree; everything is placed in the station
## pack's own frame (intro.station_frame: +X along the road, +Z toward it), so it follows the road wherever it is.

signal entered_car
signal on_foot   # Arham has stepped out of the car after the drive in: the HUD comes back

const ItemSfx := preload("res://scripts/systems/item_sfx.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const Slice := preload("res://scripts/systems/load_slice.gd")

const GS := "res://assets/environment/gas_station/Models/"
const KEEP_RECT := Rect2(-10.0, -31.0, 38.0, 50.6)       # pack x / z: forecourt, canopy, shop and the toilet block (x 23); ends 0.4 m short of the road (z 19.6)
const DROP_WORDS := ["tree", "bush", "grass", "plant", "road", "sign_road"]
# Only the car queries this bit; the complete pedestrian perimeter stays untouched.
const STATION_VEHICLE_GATE_BIT := 1 << 23
const STATION_VEHICLE_GATE := Vector2(3.4, 14.0)
const SPAWN := Vector3(-2.45, 0.25, 3.0)                  # pack: between the driver's door and pump island 1
const PUMP := Vector3(-1.2, 0.0, 1.2)                     # pack: Fuel_pump_03 (the car's pump)
const COUNTER := Vector3(8.0, 0.0, -17.3)                 # pack: the till, beside the display rack (not behind it)
const ATTENDANT := Vector3(9.3, 0.0, -17.3)              # behind the counter, in front of the cigarette shelf (the room is L-shaped: past z -17.9 is wall)
const VOICE := "res://assets/audio/voice/%s.wav"

var sqd: Node = null
var intro: Node = null
var player: CharacterBody3D = null
var phone: Node = null
var frame: Transform3D = Transform3D.IDENTITY
var _pump_ia: Node = null
var _pay_ia: Node = null
var _door_ia: Node = null
var _pump_label: Label3D = null
var _attendant: Node3D = null
var _car_block: StaticBody3D = null
var _filled := false
var _paid := false
var _read_chacha := false
var _busy := false
var _sfx: Array[AudioStreamPlayer3D] = []
var _mat_cache: Dictionary = {}


func setup(director: Node, intro_node: Node, player_node: CharacterBody3D) -> void:
	sqd = director
	intro = intro_node
	player = player_node
	frame = intro.get("station_frame")
	name = "StationOpening"
	# [Enter House stutter] built over several frames under the loading screen (load_slice.gd budget), same order;
	# IntroLauncher awaits setup()
	var tree := get_tree()
	await _build_station()
	if not is_inside_tree():
		return
	# [P0-01] one step at a time on the shared budget (same order), each timed in --load-profile runs
	var steps: Array = [["lights", _lights_and_sound], ["attendant", _spawn_attendant], ["notes", _notes],
			["car collision", _car_collision], ["cctv", _cctv], ["phone", _phone], ["interactables", _interactables]]
	for st in steps:
		await Slice.step(tree)
		if not is_inside_tree():
			return
		var t := Time.get_ticks_usec()
		(st[1] as Callable).call()
		Slice.lap("station " + String(st[0]), t)
	# the opening drive brings the car in first; Arham steps out when it stops (or at once without the drive)
	if int(intro.get("_current_state")) == 1 and intro.has_signal("arrived"):   # State.BEAT0_ARRIVAL
		intro.connect("arrived", _on_arrived, CONNECT_ONE_SHOT)
	else:
		_place_player()
		on_foot.emit()
		_begin.call_deferred()


func w(p: Vector3) -> Vector3:
	return frame * p


# ---- the place ----------------------------------------------------------------------------------------------------
func _build_station() -> void:
	var root := Node3D.new()
	root.name = "PetrolStation"
	add_child(root)
	root.global_transform = frame
	_flag_pole(root)
	# (Gas_station_Props.fbx is the pack's loose showcase of the same props laid out round the origin - not used)
	for f in ["Gas_station"]:
		var ps := load(GS + f + ".fbx") as PackedScene
		if ps == null:
			continue
		# [Enter House stutter] the pack is instanced on a worker thread (outside the tree), then added here
		var made: Array = [null]
		var task := WorkerThreadPool.add_task(func() -> void: made[0] = ps.instantiate())
		while not WorkerThreadPool.is_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		var inst := made[0] as Node3D
		if inst == null:
			continue
		if not is_inside_tree():
			inst.free()
			return
		var ta := Time.get_ticks_usec()
		root.add_child(inst)
		Slice.lap("station pack add_child", ta)
		await Slice.step(get_tree())
		var drop: Array[Node] = []
		for n in inst.find_children("*", "MeshInstance3D", true, false):
			if Slice.due():
				await get_tree().process_frame
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				drop.append(mi)
				continue
			var lb := (root.global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb()
			var c := lb.get_center()
			var nm := String(mi.name).to_lower()
			var bad := not KEEP_RECT.has_point(Vector2(c.x, c.z)) or lb.size.x > 60.0 or lb.size.z > 60.0
			for wd in DROP_WORDS:
				if nm.begins_with(wd) or nm.contains("_" + wd):
					bad = true
			if nm == "car" or nm.begins_with("car_") or nm.begins_with("car."):
				bad = true   # the pack's parked cars: Arham's is the only car here
			if nm.begins_with("door_03"):
				bad = true   # the shop's entrance door is propped open (an open doorway)
			if bad:
				drop.append(mi)
				continue
			_fix_material(mi)
			# walls, counters, pumps, pillars, shelves block; flat decals, lamps and glass panes in the door frame do not need to
			if lb.size.length() > 0.45 and not nm.begins_with("lamp") and not nm.begins_with("carpet"):
				var tc := Time.get_ticks_usec()
				mi.create_trimesh_collision()
				Slice.lap("station trimesh " + String(mi.name), tc)
		for d in drop:
			if d is Node3D:
				(d as Node3D).visible = false
			d.queue_free()
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		var nm := String(mi.name).to_lower()
		if nm.begins_with("management_008"):
			continue
		var sz: Vector3 = mi.mesh.get_aabb().size * mi.global_transform.basis.get_scale()
		var max_ax := maxf(sz.x, maxf(sz.y, sz.z))
		if max_ax < 1.2:
			mi.visibility_range_end = 65.0
			mi.visibility_range_end_margin = 8.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		elif max_ax < 3.0:
			mi.visibility_range_end = 110.0
			mi.visibility_range_end_margin = 12.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	# [21 Nov load time] sliced over the opening frames: the station is 400 m away behind the fog when this runs
	(load("res://scripts/systems/static_geometry_batcher.gd") as GDScript).call("build_sliced", root, 24.0, ["management_008"])
	var tb := Time.get_ticks_usec()
	_bounds(root)
	Slice.lap("station bounds", tb)


## The pack's FBX materials: keep their textures, nearest filtering (PSX), cutout instead of blend where they are alpha
## (the comment on the pack's page: black squares around leaves = alpha not honoured).
func _fix_material(mi: MeshInstance3D) -> void:
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s) as StandardMaterial3D
		if m == null:
			continue
		var glass := String(mi.name).to_lower().begins_with("glass") or m.resource_name.to_lower().contains("glass")
		var key := "%d:%s" % [m.get_instance_id(), str(glass)]
		if not _mat_cache.has(key):
			var d := m.duplicate() as StandardMaterial3D
			d.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			if d.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and not glass:
				d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				d.alpha_scissor_threshold = 0.5
			if glass:
				d.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				d.albedo_color = Color(0.55, 0.6, 0.62, 0.28)
				d.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mat_cache[key] = d
		mi.set_surface_override_material(s, _mat_cache[key])


## Invisible walls round the lot (the road side included) and one solid floor under all of it: the forest and the road
## are not for walking, and no gap in the pack's ground can drop the player through (user report: "on the road he falls").
func _bounds(root: Node3D) -> void:
	var r := KEEP_RECT
	var floor_b := StaticBody3D.new()
	floor_b.name = "StationFloor"
	var fcs := CollisionShape3D.new()
	var fbs := BoxShape3D.new()
	fbs.size = Vector3(r.size.x + 2.0, 0.4, r.size.y + 2.0)
	fcs.shape = fbs
	floor_b.add_child(fcs)
	root.add_child(floor_b)
	floor_b.position = Vector3(r.position.x + r.size.x * 0.5, -0.2, r.position.y + r.size.y * 0.5)
	var wide := StaticBody3D.new()   # and a wide one under everything round it: nothing to fall through, anywhere
	wide.name = "StationWideFloor"
	var wcs := CollisionShape3D.new()
	var wbs := BoxShape3D.new()
	wbs.size = Vector3(220.0, 0.4, 220.0)
	wcs.shape = wbs
	wide.add_child(wcs)
	root.add_child(wide)
	wide.position = Vector3(r.position.x + r.size.x * 0.5, -0.45, r.position.y + r.size.y * 0.5)
	var walls := [
		[Vector3(r.position.x + r.size.x * 0.5, 2.0, r.position.y), Vector3(r.size.x, 4.0, 0.4)],
		[Vector3(r.position.x + r.size.x * 0.5, 2.0, r.end.y), Vector3(r.size.x, 4.0, 0.4)],
		[Vector3(r.position.x, 2.0, r.position.y + r.size.y * 0.5), Vector3(0.4, 4.0, r.size.y)],
		[Vector3(r.end.x, 2.0, r.position.y + r.size.y * 0.5), Vector3(0.4, 4.0, r.size.y)],
	]
	for i in range(walls.size()):
		var wl: Array = walls[i]
		var b := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = wl[1]
		cs.shape = bs
		b.add_child(cs)
		root.add_child(b)
		b.position = wl[0]
		b.add_to_group("station_bounds")   # invisible: sight lines ignore them
		if i == 1:
			b.add_to_group("station_road_side_pedestrian_bound")
	# Two car-only segments replace only the road-facing wall in the car query.
	# Both children must exist before the full pedestrian wall can be excluded.
	_vehicle_road_bound(root, r.position.x, STATION_VEHICLE_GATE.x, "StationVehicleGateWest")
	_vehicle_road_bound(root, STATION_VEHICLE_GATE.y, r.end.x, "StationVehicleGateEast")


func _vehicle_road_bound(root: Node3D, low_x: float, high_x: float, body_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = STATION_VEHICLE_GATE_BIT
	body.collision_mask = 0
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(high_x - low_x, 4.0, 0.4)
	collider.shape = box
	body.add_child(collider)
	root.add_child(body)
	body.position = Vector3((low_x + high_x) * 0.5, 2.0, KEEP_RECT.end.y)


func _lights_and_sound() -> void:
	# canopy: three cold tube lights (no shadows: phone budget), the shop: two warm ones
	for z in [-2.0, 4.0, 9.6]:
		_omni(Vector3(4.0, 6.0, z), Color(0.86, 0.93, 1.0), 2.4, 12.5)
		_tube(Vector3(4.0, 5.93, z), z == 4.0)
	_omni(Vector3(5.0, 3.6, -17.4), Color(1.0, 0.93, 0.8), 1.6, 9.0)
	_omni(Vector3(5.0, 3.6, -23.0), Color(1.0, 0.93, 0.8), 0.8, 7.0)
	_add_pump_bounce()
	_loop3d("res://assets/audio/ambience/station/station_canopy_hum_loop.ogg", Vector3(4.0, 6.0, 4.0), -18.0, 4.5)      # the canopy hum
	_loop3d("res://assets/audio/amb_fridge_drone.tres", Vector3(6.3, 0.8, -24.0), -16.0, 2.5)    # the shop fridge
	_loop3d("res://assets/audio/pakistani/shop_radio_chatter_loop.ogg", Vector3(7.5, 1.32, -17.3), -25.0, 2.2) # counter radio UR chatter
	_loop3d("res://assets/audio/pakistani/ceiling_fan_loop.ogg", Vector3(5.5, 3.85, -19.5), -24.0, 3.2)      # shop ceiling fan
	_loop3d("res://assets/audio/ambience/crickets_night.ogg", Vector3(-8.0, 1.0, -28.0), -10.0, 8.0)
	_loop3d("res://assets/audio/ambience/fs_dogs_distant.ogg", Vector3(-12.0, 1.0, -19.0), -25.0, 12.0)
	_schedule_traffic_passes()
	# moths round the canopy lights
	for z2 in []:   # [20 Nov] no moth particles round the canopy lights (floating particles removed)
		var m := CPUParticles3D.new()
		m.amount = 7
		m.lifetime = 3.0
		m.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		m.emission_sphere_radius = 0.7
		m.gravity = Vector3.ZERO
		m.initial_velocity_min = 0.4
		m.initial_velocity_max = 1.1
		m.direction = Vector3(0, -1, 0)
		m.spread = 180.0
		m.orbit_velocity_min = 0.3
		m.orbit_velocity_max = 0.8
		var q := QuadMesh.new()
		q.size = Vector2(0.035, 0.025)
		var mm := StandardMaterial3D.new()
		mm.albedo_color = Color(0.85, 0.82, 0.74)
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		q.material = mm
		m.mesh = q
		add_child(m)
		m.global_position = w(Vector3(4.0, 5.7, z2))



## A single low-energy bounce just on pump 1's player-facing side. Keep the road, roof,
## the sky, the shop and the overall black levels on their authored lighting.
func _add_pump_bounce() -> void:
	var fill := OmniLight3D.new()
	fill.name = "PumpCanopyBounce"
	fill.light_color = Color(0.83, 0.89, 1.0)
	fill.light_energy = 0.30 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.46
	fill.light_specular = 0.16
	fill.omni_range = 2.6
	fill.omni_attenuation = 1.8
	fill.shadow_enabled = false
	fill.set_meta("atm_tamed", true)
	add_child(fill)
	fill.global_position = w(PUMP + Vector3(-0.95, 2.10, 0.12))


## A fluorescent tube under the canopy: a glowing strip you see from the road. One of them is dying - it stutters and
## buzzes, and its light stutters with it (the station's one honest warning).
var _dying: Array = []   # [tube material, light]

func _tube(p: Vector3, dying: bool) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.14, 0.05, 1.5)
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.92, 0.96, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.86, 0.93, 1.0)
	m.emission_energy_multiplier = 3.2
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("psx_disable", true)
	add_child(mi)
	mi.global_transform = Transform3D(frame.basis, w(p))
	if dying:
		var l := get_children().filter(func(c): return c is OmniLight3D).back() as OmniLight3D
		_dying = [m, l, l.light_energy if l != null else 2.4]
		_loop3d("res://assets/audio/ambience/station/station_tube_buzz_loop.ogg", p, -12.0, 3.2)
		var t := Timer.new()
		t.wait_time = 2.0
		t.autostart = true
		add_child(t)
		t.timeout.connect(_flicker_tick.bind(t))


func _flicker_tick(t: Timer) -> void:
	if _dying.is_empty():
		return
	var m := _dying[0] as StandardMaterial3D
	var l := _dying[1] as OmniLight3D
	var base: float = _dying[2]
	t.wait_time = randf_range(1.5, 6.0)
	var tw := create_tween()
	for k in randi_range(2, 6):
		var off := randf() < 0.6
		tw.tween_callback(func() -> void:
			m.emission_energy_multiplier = 0.15 if off else 3.2
			if l != null:
				l.light_energy = base * (0.05 if off else 1.0))
		tw.tween_interval(randf_range(0.03, 0.14))
	tw.tween_callback(func() -> void:
		m.emission_energy_multiplier = 3.2
		if l != null:
			l.light_energy = base)


func _omni(p: Vector3, c: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = c
	# [21 Nov emulator test] the phone renderer burned the white shop front and the island columns flat white under
	# these (the PC look is unchanged)
	l.light_energy = e * (0.62 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0)
	l.omni_range = r
	l.shadow_enabled = false
	l.name = "StationLight"
	l.set_meta("exterior_light", true)   # perf_tuner: keep its reach and show it from the road (it is the station's beacon)
	l.set_meta("atm_tamed", true)
	add_child(l)
	l.global_position = w(p)


func _loop3d(path: String, at: Vector3, db: float, unit: float) -> AudioStreamPlayer3D:
	if not ResourceLoader.exists(path):
		return null
	var s := (load(path) as AudioStream)
	if s == null:
		return null
	s = s.duplicate() as AudioStream
	if s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	elif s is AudioStreamWAV:
		var wv := s as AudioStreamWAV
		wv.loop_mode = AudioStreamWAV.LOOP_FORWARD
		if wv.loop_end <= 0:
			wv.loop_end = int(wv.get_length() * float(wv.mix_rate))
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.bus = &"Ambient"
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = 60.0
	add_child(p)
	p.global_position = w(at)
	p.play()
	_sfx.append(p)
	return p


func _spawn_attendant() -> void:
	var a: Node3D = (load("res://scripts/characters/officer_actor.gd") as GDScript).new()
	a.set("model_path", "res://assets/characters/attendant/Character_29.fbx")
	a.set("texture_path", "res://assets/characters/attendant/Character_29.png")
	a.set("actor_name", "StationAttendant")
	add_child(a)
	a.global_position = w(ATTENDANT) + Vector3(0, 0.08, 0)
	# the rig faces +X at yaw 0: face the customer side of the counter (pack -X)
	var face_dir := frame.basis * Vector3(-1, 0, 0)
	a.rotation.y = atan2(-face_dir.z, face_dir.x)
	_attendant = a


func _notes() -> void:
	var N := load("res://scripts/lore/authored_note.gd") as GDScript
	var list := [
		["station-missing-poster", "MISSING", "MISSING. Bilal Ahmed, 17, delivery rider. Last seen Tuesday, 9 PM, on the forest road to Gulgasht Colony. His motorbike was found at the edge of the trees, keys still in it. Any information: Gulgasht police station.", Vector3(8.2, 1.55, -14.2), 0.0, true],
		["station-newspaper", "Daily Awaz - local page", "SECOND DISAPPEARANCE IN GULGASHT COLONY. Residents of the quiet colony say the forest road is 'not safe after dark'. Police have searched the woods twice. 'People don't just vanish,' said one neighbour, who asked not to be named. 'Somebody is taking them.'", Vector3(7.8, 1.27, -15.4), -90.0, false],
		["station-logbook", "Credit logbook", "Thursdays, the same neat handwriting every week: 'N. Nadeem - 40 litres - 2 Pepsi - PAID.' Today's line is different, written this morning: 'N. Nadeem - for my nephew - 40 litres - PAID IN ADVANCE.'", Vector3(7.8, 1.27, -18.3), -90.0, false],
	]
	for e in list:
		var note: Node = N.new()
		note.set("entry", {"id": e[0], "title_en": e[1], "text_en": e[2]})
		note.name = "Note_" + String(e[0]).replace("-", "_")
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.45, 0.45, 0.3)
		shape.shape = box
		note.add_child(shape)
		var paper := MeshInstance3D.new()
		var q := QuadMesh.new()
		var poster: bool = e[5]
		q.size = Vector2(0.42, 0.56) if poster else Vector2(0.34, 0.26)
		paper.mesh = q
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.86, 0.84, 0.76) if poster else Color(0.78, 0.76, 0.7)
		pm.roughness = 1.0
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		paper.material_override = pm
		note.add_child(paper)
		# photo-art from docs/prompts/IMAGE_TASKS.md when present: Bilal's photo on the poster, the newspaper page
		var art_path := "res://assets/story_art/missing_bilal.png" if poster else ("res://assets/story_art/newspaper_daily_awaz.png" if String(e[0]).ends_with("newspaper") else "")
		var art: Texture2D = load(art_path) as Texture2D if art_path != "" and ResourceLoader.exists(art_path) else null
		if art != null and not poster:
			pm.albedo_color = Color(0.95, 0.93, 0.88)
			pm.albedo_texture = art
			pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			q.size = Vector2(0.3, 0.4)
		elif art != null and poster:
			var ph := MeshInstance3D.new()
			var phq := QuadMesh.new()
			phq.size = Vector2(0.24, 0.3)
			ph.mesh = phq
			var phm := StandardMaterial3D.new()
			phm.albedo_texture = art
			phm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
			phm.cull_mode = BaseMaterial3D.CULL_DISABLED
			ph.material_override = phm
			ph.position = Vector3(0, 0.02, 0.003)
			note.add_child(ph)
		var lbl := Label3D.new()
		lbl.text = ("MISSING" + ("\n\n\n\n\n\nBILAL AHMED, 17" if art != null else "\n\n?\n\nBILAL AHMED, 17")) if poster else ("DAILY AWAZ" if String(e[0]).ends_with("newspaper") else "N. NADEEM\n40 L - PAID")
		lbl.visible = not (art != null and not poster)   # the newspaper image carries its own masthead
		lbl.font_size = 34 if poster else 22
		lbl.pixel_size = 0.0022
		lbl.modulate = Color(0.12, 0.05, 0.05) if poster else Color(0.1, 0.1, 0.1)
		lbl.outline_size = 0
		lbl.position = Vector3(0, 0.02 if poster else 0.0, 0.004)
		note.add_child(lbl)
		add_child(note)
		note.call("set_available", true)
		note.global_position = w(e[3] as Vector3)
		# poster: on the shop's front glass facing the canopy (+Z); papers: lying on the counter
		var bz := frame.basis
		if poster:
			note.global_basis = bz
		else:
			note.global_basis = bz * Basis(Vector3.RIGHT, deg_to_rad(float(e[4])))


## The TV above the till (the pack's screen was a flat green placeholder): a live CCTV picture of the forecourt -
## grainy black-and-white, a timestamp, the pumps, the car... and whoever is standing at them. Drawn only while the
## player is near the shop (an extra camera is an extra render).
var _cctv_vp: SubViewport = null
var _cctv_stamp: Label = null

func _cctv() -> void:
	var tv: MeshInstance3D = null
	for n in find_children("Management_008", "MeshInstance3D", true, false):
		tv = n as MeshInstance3D
	if tv == null or tv.mesh == null or tv.mesh.get_surface_count() < 3:
		return
	_cctv_vp = SubViewport.new()
	_cctv_vp.size = Vector2i(224, 160)
	_cctv_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_cctv_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_cctv_vp)
	var cam := Camera3D.new()
	cam.fov = 78.0
	cam.far = 60.0
	_cctv_vp.add_child(cam)
	cam.global_position = w(Vector3(14.5, 6.2, 12.0))
	cam.look_at(w(Vector3(1.0, 0.5, 1.5)), Vector3.UP)
	_cctv_stamp = Label.new()
	_cctv_stamp.add_theme_font_size_override("font_size", 11)
	_cctv_stamp.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_cctv_stamp.position = Vector2(6, 4)
	_cctv_stamp.text = "CAM 01   13-11   20:21:07"
	_cctv_vp.add_child(_cctv_stamp)
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode unshaded;
uniform sampler2D feed : source_color, filter_nearest;
void fragment() {
	vec3 c = texture(feed, UV).rgb;
	float g = dot(c, vec3(0.3, 0.59, 0.11));
	float n = fract(sin(dot(UV * 400.0 + TIME, vec2(12.9898, 78.233))) * 43758.5453);
	float scan = 0.88 + 0.12 * sin(UV.y * 320.0 + TIME * 6.0);
	g = (pow(g, 0.6) * 1.9 + 0.07) * scan + (n - 0.5) * 0.09;   // night picture: lifted like a real low-light camera
	ALBEDO = vec3(g * 0.92, g, g * 0.95);
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("feed", _cctv_vp.get_texture())
	tv.set_surface_override_material(2, m)
	tv.set_meta("psx_disable", true)


var _shop_bell_rang: bool = false

func _schedule_traffic_passes() -> void:
	for idx: int in [0, 1]:
		var delay_s: float = 5.5 if idx == 0 else 22.0
		get_tree().create_timer(delay_s).timeout.connect(func() -> void:
			if not is_instance_valid(self) or not is_inside_tree():
				return
			var clip: String = "res://assets/audio/ambience/station/station_traffic_pass_%02d.ogg" % [idx + 1]
			if not ResourceLoader.exists(clip):
				return
			var st: AudioStream = (load(clip) as AudioStream).duplicate() as AudioStream
			if st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = false
			var tp := AudioStreamPlayer3D.new()
			tp.stream = st
			tp.bus = &"Ambient"
			tp.volume_db = -14.0
			tp.unit_size = 7.5
			tp.max_distance = 75.0
			add_child(tp)
			var start_x: float = -38.0 if idx == 0 else 40.0
			var end_x: float = 40.0 if idx == 0 else -38.0
			tp.global_position = w(Vector3(start_x, 1.1, 22.5))
			tp.play()
			tp.finished.connect(tp.queue_free)
			var tw := create_tween()
			tw.tween_property(tp, "global_position", w(Vector3(end_x, 1.1, 22.5)), 8.0).set_trans(Tween.TRANS_LINEAR)
			print("[StationAudio] traffic_pass_%02d" % [idx + 1])
		)

func _process(_delta: float) -> void:
	if player != null and is_instance_valid(player) and not _shop_bell_rang:
		var local_p: Vector3 = frame.affine_inverse() * player.global_position
		if local_p.z < -12.0 and local_p.x > 0.0 and local_p.x < 16.0:
			_shop_bell_rang = true
			var bell_path: String = "res://assets/audio/ambience/station/station_door_bell.ogg"
			if ResourceLoader.exists(bell_path):
				var bs: AudioStream = (load(bell_path) as AudioStream).duplicate() as AudioStream
				if bs is AudioStreamOggVorbis:
					(bs as AudioStreamOggVorbis).loop = false
				var bp := AudioStreamPlayer3D.new()
				bp.stream = bs
				bp.bus = &"SFX"
				bp.volume_db = -10.0
				bp.unit_size = 3.0
				bp.max_distance = 22.0
				add_child(bp)
				bp.global_position = w(Vector3(5.2, 2.5, -12.2))
				bp.play()
				bp.finished.connect(bp.queue_free)
				print("[StationAudio] shop_door_bell")
	if _cctv_vp == null or player == null:
		return
	var near := player.global_position.distance_to(w(Vector3(8.0, 1.0, -17.3))) < 13.0
	_cctv_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if near else SubViewport.UPDATE_DISABLED
	if near and _cctv_stamp != null:
		var t := Time.get_ticks_msec() / 1000
		_cctv_stamp.text = "CAM 01   13-11   20:%02d:%02d" % [21 + int(t / 60) % 30, t % 60]


func _car_collision() -> void:
	var car_root := intro.get("car_root") as Node3D
	if car_root == null:
		return
	_car_block = StaticBody3D.new()
	_car_block.name = "StationCarBlock"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.85, 1.5, 4.5)
	cs.shape = bs
	cs.position = Vector3(0, 0.75, 0)
	_car_block.add_child(cs)
	car_root.add_child(_car_block)


func _phone() -> void:
	var root := sqd.get_parent()
	phone = root.get_node_or_null("PhoneUI")
	var phone_script := load("res://scripts/ui/phone_ui.gd") as GDScript if ResourceLoader.exists("res://scripts/ui/phone_ui.gd") else null
	if phone == null and phone_script != null and phone_script.can_instantiate():   # a broken phone never takes the station down with it
		phone = phone_script.new()
		phone.name = "PhoneUI"
		root.add_child(phone)
		phone.call("setup", sqd)
	if phone == null:
		return
	phone.set("clock_text", "8:21 PM")
	phone.set("available", false)   # in the car / during the drive in: the phone comes out when Arham is on foot
	on_foot.connect(func() -> void:
		if phone != null and is_instance_valid(phone):
			phone.set("available", true), CONNECT_ONE_SHOT)
	phone.call("add_note", "Why I'm going", "Abu's younger brother. I haven't seen him since Abu's funeral, ten years ago. Chachi died last winter and he never answered anyone. Then last week he called me himself: 'Come home, beta. The family should be together.' His place in Gulgasht Colony, Multan. Dadi's old house is out in the forest. One night. I owe Abu that much.\n\n— Noor-ul-Arafat Lashary Baloch")
	# navigation: the whole drive, pump to driveway, in world space
	var route: PackedVector3Array = intro.get("_route")
	var path := (intro.get("path_follow") as Node3D).get_parent() as Node3D
	var world := PackedVector3Array()
	for i in range(0, route.size(), 4):
		world.append(path.global_transform * route[i])
	if not route.is_empty():
		world.append(path.global_transform * route[route.size() - 1])
	phone.call("set_route", world, Vector3(2.0, 0.0, -0.45), "12 Briar Lane, Gulgasht Colony")
	phone.call("set_tracker", player)
	if phone.has_signal("thread_read"):
		phone.connect("thread_read", _on_thread_read)
	if phone.has_signal("replied"):
		phone.connect("replied", _on_replied)
	if phone.has_method("add_map_label"):
		phone.call("add_map_label", w(Vector3(4.0, 0.0, -10.0)), "Al-Noor Filling Station")
		if route.size() > 40:
			phone.call("add_map_label", path.global_transform * route[mini(route.size() - 1, 160)], "Forest road")
		phone.call("add_map_label", Vector3(2.0, 0.0, -0.45), "Gulgasht Colony")


## Out of the car after the drive in: the door opens, the view rises out of the seat to standing beside the car, the
## door shuts behind; control comes back on the same frame (no fade, no cut).
func _on_arrived() -> void:
	await get_tree().create_timer(1.0).timeout
	var model := intro.get("suv_model") as Node3D
	var door := intro.get("_ldoor") as Node3D
	var sign := float(model.get_meta("door_open_sign", 1.0)) if model != null else 1.0
	var click: AudioStream = load("res://assets/audio/real/horror/car_door_open.ogg")
	_oneshot(click, -6.0)
	if door != null:
		create_tween().tween_property(door, "rotation_degrees:y", 62.0 * sign, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var car_cam := intro.get("car_camera") as Camera3D
	_place_player(false)
	var pcam := player.get_node_or_null("Head/Camera3D") as Camera3D
	var cam := Camera3D.new()
	cam.fov = car_cam.fov if car_cam != null else 72.0
	get_parent().add_child(cam)
	cam.global_transform = car_cam.global_transform if car_cam != null else player.global_transform
	cam.make_current()
	var from := cam.global_transform
	var to := pcam.global_transform if pcam != null else player.global_transform
	var mid := from.origin.lerp(to.origin, 0.5) + Vector3(0, 0.2, 0)
	var q0 := from.basis.get_rotation_quaternion()
	var q1 := to.basis.get_rotation_quaternion()
	var fov0 := cam.fov
	var fov1 := pcam.fov if pcam != null else fov0
	var gl := create_tween()
	gl.tween_method(func(k: float) -> void:
		cam.global_transform = Transform3D(Basis(q0.slerp(q1, k)), from.origin.lerp(mid, k).lerp(mid.lerp(to.origin, k), k))
		cam.fov = lerpf(fov0, fov1, k), 0.0, 1.0, 1.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await gl.finished
	if pcam != null:
		pcam.make_current()
	cam.queue_free()
	player.set_physics_process(true)
	player.set_process_input(true)
	on_foot.emit()
	if door != null:
		create_tween().tween_property(door, "rotation_degrees:y", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		get_tree().create_timer(0.3).timeout.connect(func() -> void:
			_oneshot(load("res://assets/audio/real/horror/car_door_close.ogg"), -3.0))
	_begin()


## The "Get in the car" box sits on the middle of the driver's door of the car as it is NOW (it was placed when the
## station was built - while the car was still 150 m back on the road at the start of the drive in).
func _place_door_box() -> void:
	var door := intro.get("_ldoor") as Node3D
	var car_root := intro.get("car_root") as Node3D
	if _door_ia == null or car_root == null:
		return
	var back := car_root.global_basis.z
	back.y = 0.0
	back = back.normalized()
	var hinge := door.global_position if door != null else car_root.global_position
	(_door_ia as Node3D).global_position = hinge + back * 0.5 + Vector3(0, 0.62, 0)
	(_door_ia as Node3D).global_basis = Basis(Vector3.UP, car_root.global_rotation.y)


func _place_player(live := true) -> void:
	# on foot: the player's own eyes and controls (the intro scene's car camera is "current" by default)
	player.set_physics_process(live)
	player.set_process_input(live)
	player.visible = true
	var pc := player.get_node_or_null("Head/Camera3D") as Camera3D
	if pc != null and live:
		pc.make_current()
	player.global_position = w(SPAWN)
	var hd := player.get("head") as Node3D
	if hd != null:
		hd.rotation.x = 0.0
	var look := frame.basis * Vector3(1, 0, -0.9)
	player.rotation.y = atan2(-look.x, -look.z)
	player.velocity = Vector3.ZERO
	if player.has_method("reset_safe_spot"):
		player.call("reset_safe_spot")


func _interactables() -> void:
	# (box sizes are along the station's own axes: the boxes are turned with the station - world-aligned boxes reached
	# back over where the player stands, the crosshair ray started inside them and never saw them: no prompt, no E)
	_pump_ia = sqd.call("_create_interactable", "StationPump", w(PUMP + Vector3(-0.55, 1.2, 0.0)), Vector3(0.45, 1.4, 1.1), I18N.t("Fill the tank"), _on_pump)
	(_pump_ia as Node3D).global_basis = frame.basis
	# on the counter top, at standing eye height (the player stops against the counter's front: a box in front of it
	# would hold the camera inside it again)
	_pay_ia = sqd.call("_create_interactable", "StationPay", w(COUNTER + Vector3(-0.1, 1.48, 0.0)), Vector3(0.6, 0.55, 1.4), I18N.t("Pay for the petrol"), _on_pay)
	(_pay_ia as Node3D).global_basis = frame.basis
	_pay_ia.call("set_enabled", false)
	var door := intro.get("_ldoor") as Node3D
	var car_root := intro.get("car_root") as Node3D
	var door_pos := door.global_position if door != null else car_root.global_position
	_door_ia = sqd.call("_create_interactable", "StationCarDoor", door_pos + Vector3(0, 0.6, 0), Vector3(0.5, 1.2, 1.1), I18N.t("Get in the car"), _on_get_in)
	(_door_ia as Node3D).global_basis = Basis(Vector3.UP, car_root.global_rotation.y)
	_door_ia.call("set_enabled", false)
	# the pump's litre display
	_pump_label = Label3D.new()
	_pump_label.text = "00.00 L"
	_pump_label.font_size = 40
	_pump_label.pixel_size = 0.0025
	_pump_label.modulate = Color(0.45, 1.0, 0.55)
	_pump_label.outline_size = 0
	add_child(_pump_label)
	# [21 Nov] on the pump's display (measured in the running game: at +0 / 2.05 m it floated in the air beside the pump)
	_pump_label.global_position = w(PUMP + Vector3(-0.42, 1.78, 0.38))
	_pump_label.global_basis = frame.basis * Basis(Vector3.UP, -PI * 0.5)


func _begin() -> void:
	sqd.call("set_objective", "Fill the tank")
	await get_tree().create_timer(1.6).timeout
	_say("aarav_station_fill", "Noor", "Almost there. Chachu's house is just past the forest.", 3.2)


func _say(stem: String, speaker: String, text: String, secs: float) -> float:
	var r: Variant = sqd.call("_play_voice_line", VOICE % stem, speaker, text, secs)
	return float(r) if r != null else secs


# ---- 1. fuel --------------------------------------------------------------------------------------------------------
func _on_pump() -> void:
	if _filled or _busy:
		return
	_busy = true
	_pump_ia.call("set_enabled", false)
	ItemSfx.play(get_tree(), "pickup_metal")
	var motor := _loop3d("res://assets/audio/ambience/station/station_pump_hum_loop.ogg", PUMP + Vector3(-0.3, 1.0, 0), -8.0, 3.0)
	var flow := _loop3d("res://assets/audio/amb_water_stream.tres", PUMP + Vector3(-1.4, 0.8, 0.6), -12.0, 2.0)
	if flow != null:
		flow.pitch_scale = 1.35
	var t := 0.0
	var seen := false
	while t < 5.5:
		await get_tree().process_frame
		t += get_process_delta_time()
		_pump_label.text = "%05.2f L" % (40.0 * clampf(t / 5.5, 0.0, 1.0))
		if not seen and t > 2.6:
			seen = true
			_figure_in_the_flash()
	for p in [motor, flow]:
		if p != null and is_instance_valid(p):
			p.stop()
	ItemSfx.play(get_tree(), "unlock")
	_filled = true
	_busy = false
	_pay_ia.call("set_enabled", true)
	await get_tree().create_timer(1.2).timeout
	_messages()


# ---- 2. the phone ---------------------------------------------------------------------------------------------------
func _owns_fuel_objective() -> bool:
	# Compare the director's raw source key, before it is localized for display.
	return _filled and not _busy and not _paid and is_inside_tree() and is_instance_valid(sqd) and String(sqd.get("_objective_source")) == "Fill the tank"


func _messages() -> void:
	if not is_instance_valid(sqd) or not is_inside_tree():
		return
	if not is_instance_valid(phone):
		if _owns_fuel_objective():
			sqd.call("set_objective", "Pay inside the shop")
		return
	phone.call("push_message", "chacha", "Chachu Nadeem", "Beta, your room is ready. Just like when you were small.", true)
	# An already open thread can emit thread_read during push_message.
	if not _read_chacha and _owns_fuel_objective():
		sqd.call("set_objective", "Check your phone")
	await get_tree().create_timer(0.6).timeout
	phone.call("push_message", "chacha", "Chachu Nadeem", "Fill up at the station before the forest. It is paid. Then come straight. Don't stop on the forest road.", false)
	phone.call("push_message", "chacha", "Chachu Nadeem", "I will wait at the window.", false)
	await get_tree().create_timer(2.5).timeout
	phone.call("push_message", "ammi", "Ammi", "Did you reach? I called your Chachu on Sunday. He called again this evening. He sounded happy, beta. First time since Chachi passed.", true)
	phone.call("push_message", "ammi", "Ammi", "Be kind to him. He has nobody left. And call me when you get there.", false)
	await get_tree().create_timer(2.5).timeout
	phone.call("push_message", "news", "Dawn News Alert", "Gulgasht Colony: a third resident reported missing. Police ask residents to stay indoors after dark.", true)
	if phone.has_method("offer_replies"):
		var ra: Array[String] = ["At the petrol pump now. Almost there.", "Don't worry, Ammi. I'll call once I get in."]
		phone.call("offer_replies", "ammi", ra)
		var rc: Array[String] = ["Just leaving the pump, Chachu. Be there soon.", "Thanks, Chachu. See you in a bit."]
		phone.call("offer_replies", "chacha", rc)


func _on_thread_read(thread_id: String) -> void:
	if thread_id == "ammi":
		get_tree().create_timer(0.4).timeout.connect(func() -> void:
			if not is_instance_valid(self):
				return
			if phone != null and bool(phone.call("is_open")):
				await phone.closed
				if not is_instance_valid(self) or not is_inside_tree():
					return   # [20 Nov audit] the station was freed while the phone was open
			_say("aarav_station_phone", "Noor", "Ammi worries way too much.", 2.0))
	if thread_id == "chacha" and not _read_chacha:
		_read_chacha = true
		if not _paid:
			sqd.call("set_objective", "Pay inside the shop")


## Arham answers; they answer back (typing dots first). Chacha's answer comes a little too fast.
func _on_replied(thread_id: String, _choice: int, _text: String) -> void:
	if phone == null:
		return
	if thread_id == "ammi":
		phone.call("show_typing", "ammi", 3.0)
		await get_tree().create_timer(3.2).timeout
		if is_instance_valid(phone):
			phone.call("push_message", "ammi", "Ammi", "Acha beta. Drive slowly. Allah hafiz.", true)
	elif thread_id == "chacha":
		phone.call("show_typing", "chacha", 0.8)
		await get_tree().create_timer(0.9).timeout
		if is_instance_valid(phone):
			phone.call("push_message", "chacha", "Chachu Nadeem", "I know, beta. I can see the road from here.", true)


# ---- 3. the attendant -----------------------------------------------------------------------------------------------
func _on_pay() -> void:
	if _paid or _busy:
		return
	_busy = true
	_pay_ia.call("set_enabled", false)
	if not _read_chacha:
		sqd.call("set_objective", "")
	var a := _attendant
	if a != null:
		a.call("look_at_world", func() -> Vector3: return player.global_position + Vector3(0, 1.55, 0) if is_instance_valid(player) else Vector3.ZERO)
	var lines := [
		["station_attendant_1", "Attendant", "Forty litres? ...Heading out far at this hour, beta?", 3.6],
		["aarav_station_reply", "Noor", "Gulgasht Colony. I'm on my way to my Chachu Nadeem's place.", 3.0],
		["station_attendant_2", "Attendant", "Nadeem sahib... Oh. So you're the nephew. He told me you'd be coming tonight.", 4.4],
		["station_attendant_3", "Attendant", "Every Thursday, he stops by for fuel. Always grabs two cold drinks. Says they're for the family.", 5.0],
		["station_attendant_4", "Attendant", "He lives alone, beta. ...Leave the cash, it's settled. He paid for your petrol this morning. Head straight there—don't stop anywhere in the forest.", 7.0],
		["aarav_station_after", "Noor", "Paid this morning? How'd he know I'd stop?", 3.4],
	]
	for l in lines:
		var talking := String(l[1]) == "Attendant"
		if a != null:
			a.call("set_speaking", talking)
			if String(l[0]) == "station_attendant_1":
				# he reaches for the till to ring up forty litres, then talks
				a.call("play", "pick_up", 0.25)
				get_tree().create_timer(1.3).timeout.connect(func() -> void:
					if is_instance_valid(a):
						a.call("play", "talk", 0.3))
			else:
				a.call("play", "talk" if talking else "idle", 0.3)
		var secs := _say(String(l[0]), String(l[1]), String(l[2]), float(l[3]))
		await get_tree().create_timer(maxf(secs, float(l[3])) + 0.35).timeout
	if a != null:
		a.call("set_speaking", false)
		a.call("play", "idle", 0.4)
	_paid = true
	_busy = false
	sqd.call("set_objective", "Get back in the car")
	# The second wrong thing (plan item 1, 19 Nov): he said he would wait at the window, miles away. He can see the pump.
	get_tree().create_timer(2.2).timeout.connect(func() -> void:
		if phone != null and is_instance_valid(phone):
			phone.call("push_message", "chacha", "Chachu Nadeem", "Who is that standing with you at the pump, beta?", true))
	_place_door_box()
	_door_ia.call("set_enabled", true)


# ---- 4. into the car ------------------------------------------------------------------------------------------------
func _on_get_in() -> void:
	if not _paid or _busy:
		return
	_busy = true
	_door_ia.call("set_enabled", false)
	sqd.call("set_objective", "")
	if phone != null:
		if bool(phone.call("is_open")):
			phone.call("close_phone")
		phone.call("set_tracker", intro.get("car_root"))
		phone.set("available", false)   # no phone at the wheel; it comes back at the house
	player.set_physics_process(false)
	player.set_process_input(false)
	entered_car.emit()   # IntroLauncher hides the HUD now
	var model := intro.get("suv_model") as Node3D
	var door := intro.get("_ldoor") as Node3D
	var sign := float(model.get_meta("door_open_sign", 1.0)) if model != null else 1.0
	var click: AudioStream = load("res://assets/audio/real/horror/car_door_open.ogg")
	_oneshot(click, -6.0)
	if door != null:
		create_tween().tween_property(door, "rotation_degrees:y", 62.0 * sign, 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# glide from the player's eyes into the driver's seat, facing down the forecourt
	var pcam := player.get_node_or_null("Head/Camera3D") as Camera3D
	var cam := Camera3D.new()
	cam.fov = pcam.fov if pcam != null else 72.0
	get_parent().add_child(cam)
	cam.global_transform = pcam.global_transform if pcam != null else player.global_transform
	cam.make_current()
	var target: Dictionary = intro.call("get_station_entry_camera_target")
	var to: Transform3D = target["pose"]
	var fov_to: float = target["fov"]
	var from := cam.global_transform
	var fov_from := cam.fov
	var outside := from.origin + (to.origin - from.origin) * 0.5 + Vector3(0, 0.15, 0)
	var q0 := from.basis.get_rotation_quaternion()
	var q1 := to.basis.get_rotation_quaternion()
	var gl := create_tween()
	gl.tween_method(func(k: float) -> void:
		var a1 := from.origin.lerp(outside, k)
		var b1 := outside.lerp(to.origin, k)
		cam.global_transform = Transform3D(Basis(q0.slerp(q1, k)), a1.lerp(b1, k))
		cam.fov = lerpf(fov_from, fov_to, k), 0.0, 1.0, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await gl.finished
	cam.global_transform = to
	cam.fov = fov_to
	if door != null:
		create_tween().tween_property(door, "rotation_degrees:y", 0.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.3).timeout
	_oneshot(load("res://assets/audio/real/horror/car_door_close.ogg"), -3.0)
	await get_tree().create_timer(0.7).timeout
	_oneshot(load("res://assets/audio/real/horror/car_start.ogg"), -9.0)
	await get_tree().create_timer(0.9).timeout
	if _car_block != null and is_instance_valid(_car_block):
		_car_block.queue_free()
	intro.call("begin_drive", cam)
	cam.queue_free()
	# Arham's body waits at the house: the intro's exit puts him beside the car in the driveway
	player.visible = false


func _oneshot(s: AudioStream, db: float) -> void:
	if s == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.bus = &"SFX"
	p.volume_db = db
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## The station stays behind on the road (it is part of the world the car drives away from); the lights and sounds stop
## once the car is far, and the whole thing is freed when the intro ends.
func shut_down() -> void:
	for p in _sfx:
		if is_instance_valid(p):
			p.stop()
	if _attendant != null and is_instance_valid(_attendant):
		_attendant.queue_free()



# ---- the figure in the tree line ---------------------------------------------------------------------------------------
## While the tank fills: lightning, and for the length of the flash a man stands in the tree line, looking at the car.
## The next flash, two seconds later, shows only trees. No sting, no line: the player is left unsure what he saw.
## (It is Chachu - the same model - which the night later makes sense of.)
func _figure_in_the_flash() -> void:
	# wait (up to 40 s, through the fill and the walk to the shop) for a moment he actually looks at the tree line
	var spot := Vector3.INF
	var cam: Camera3D = null
	var waited := 0.0
	while spot == Vector3.INF and waited < 40.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
		cam = get_viewport().get_camera_3d()
		if cam != null:
			spot = _treeline_spot(cam)
	if spot == Vector3.INF:
		print("[Station] no clear view of the tree line for the figure")
		return
	# the real Chachu actor, borrowed for the flash and put back (as jumpscare_fx.gd does)
	var fig: Node3D = sqd.get("uncle_actor") as Node3D if sqd != null else null
	if fig == null or not is_instance_valid(fig):
		print("[Station] no uncle actor to place")
		return
	var prev_xf := fig.global_transform
	var prev_vis := fig.visible
	fig.global_position = spot + Vector3(0, 0.02, 0)
	var to := cam.global_position - spot
	fig.rotation.y = atan2(-to.z, to.x)   # the rig faces +X at yaw 0
	fig.visible = false
	fig.set_meta("treeline_figure", true)
	print("[Station] figure in the tree line at %s (%.0f m)" % [str(spot.snapped(Vector3.ONE * 0.1)), to.length()])
	var storm_s := load("res://scripts/world/storm.gd")
	storm_s.call("strike", get_tree(), true)
	await get_tree().create_timer(0.04).timeout
	if is_instance_valid(fig):
		fig.visible = true
	await get_tree().create_timer(0.42).timeout   # as long as the return strokes light the trees
	if is_instance_valid(fig):
		fig.visible = prev_vis
		fig.global_transform = prev_xf
		fig.remove_meta("treeline_figure")
	await get_tree().create_timer(2.0).timeout
	storm_s.call("strike", get_tree(), false)     # the same trees again: nobody



func _treeline_spot(cam: Camera3D) -> Vector3:
	var inv := frame.affine_inverse()
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length() < 0.1:
		return Vector3.INF
	fwd = fwd.normalized()
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = []
	if player != null:
		ex.append(player.get_rid())
	for bw in get_tree().get_nodes_in_group("station_bounds"):
		ex.append((bw as CollisionObject3D).get_rid())
	for a in [0.0, 10.0, -10.0, 20.0, -20.0]:   # inside his view
		var d := fwd.rotated(Vector3.UP, deg_to_rad(float(a)))
		var cand := cam.global_position + d * randf_range(24.0, 34.0)
		var lp := inv * cand
		if KEEP_RECT.grow(2.0).has_point(Vector2(lp.x, lp.z)):
			continue
		var g := space.intersect_ray(PhysicsRayQueryParameters3D.create(cand + Vector3(0, 20, 0), cand - Vector3(0, 20, 0), 1))
		if g.is_empty():
			continue
		cand = g["position"]
		var los := PhysicsRayQueryParameters3D.create(cam.global_position, cand + Vector3(0, 1.5, 0), 1)
		los.exclude = ex
		if space.intersect_ray(los).is_empty():
			return cand
	return Vector3.INF


## A Pakistani flag on a pole at the forecourt's road corner, moving in the storm wind (the game's identity, developer
## 16 Nov). Pack space: the road edge is z 19.6.
func _flag_pole(root: Node3D) -> void:
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.06
	cm.height = 7.0
	pole.mesh = cm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.78, 0.78, 0.76)
	pm.metallic = 0.6
	pm.roughness = 0.45
	pole.material_override = pm
	pole.set_meta("static_batch_exclude", true)   # a primitive mesh: the batcher only merges imported array meshes
	root.add_child(pole)
	pole.position = Vector3(-8.5, 3.5, 17.5)
	var flag := MadeInPakistan.waving_flag(1.65, 1.1)
	root.add_child(flag)
	flag.position = Vector3(-8.5 + 0.84, 6.35, 17.5)
	var mat := flag.material_override as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("wind", 1.6)   # the storm: it snaps more than a fair-weather flag
