extends Node3D
## PoliceCar: Sub-Inspector Farhan's patrol car. The supplied sedan (Suspicious Car, PSX pack) in white with a roof light
## bar: it drives up Gulgasht Colony with its headlights on and the bar flashing red / blue (no siren - it is a quiet visit),
## slows, stops at the kerb, the engine idles, the driver's door opens. Then the officer walks to the house.
##   var car := PoliceCar.new(); parent.add_child(car); await car.drive_in(from, to, 7.0); car.door_open()

const MODEL := "res://assets/models/vehicles/Suspicious Car.obj"
const TEX := "res://assets/models/vehicles/Texture White.png"
const SCALE := 1.6

var _body: Node3D = null
var _flash: Array[OmniLight3D] = []
var _bar_mats: Array[StandardMaterial3D] = []
var _t := 0.0
var _engine: AudioStreamPlayer3D = null
var flashing := true


func _ready() -> void:
	name = "PoliceCar"
	_body = Node3D.new()
	add_child(_body)
	var mesh := load(MODEL) as Mesh
	if mesh != null:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var m := StandardMaterial3D.new()
		if ResourceLoader.exists(TEX):
			m.albedo_texture = load(TEX)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 0.45
		m.metallic = 0.2
		mi.material_override = m
		mi.scale = Vector3.ONE * SCALE
		_body.add_child(mi)
	# roof light bar: two lamps (red / blue) on a dark base
	var top := 0.849 * SCALE
	var base := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.95, 0.07, 0.22)
	base.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.05, 0.05, 0.06)
	base.material_override = bmat
	base.position = Vector3(0, top + 0.02, -0.1)
	_body.add_child(base)
	for i in 2:
		var lamp := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.4, 0.09, 0.18)
		lamp.mesh = lm
		var mat := StandardMaterial3D.new()
		var col := Color(1.0, 0.08, 0.05) if i == 0 else Color(0.1, 0.25, 1.0)
		mat.albedo_color = col
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 0.2
		lamp.material_override = mat
		lamp.position = Vector3(-0.22 if i == 0 else 0.22, top + 0.09, -0.1)
		_body.add_child(lamp)
		_bar_mats.append(mat)
		var l := OmniLight3D.new()
		l.light_color = col
		l.omni_range = 9.0
		l.light_energy = 0.0
		l.shadow_enabled = false
		l.position = lamp.position + Vector3(0, 0.25, 0)
		l.set_meta("atm_tamed", true)
		_body.add_child(l)
		_flash.append(l)
	# headlights (the car faces local -Z: the bonnet of the model is at its -Z end)
	for sx in [-0.28, 0.28]:
		var h := SpotLight3D.new()
		h.light_color = Color(1.0, 0.95, 0.85)
		h.light_energy = 2.2
		h.spot_range = 22.0
		h.spot_angle = 28.0
		h.shadow_enabled = false
		h.set_meta("atm_tamed", true)
		h.position = Vector3(sx * SCALE, 0.45 * SCALE, -1.35 * SCALE)
		h.rotation = Vector3(deg_to_rad(-6.0), 0, 0)
		_body.add_child(h)
	if ResourceLoader.exists("res://assets/audio/real/horror/car_idle_loop.ogg"):
		_engine = AudioStreamPlayer3D.new()
		_engine.stream = load("res://assets/audio/real/horror/car_idle_loop.ogg")
		_engine.unit_size = 6.0
		_engine.max_distance = 60.0
		_engine.volume_db = -6.0
		_engine.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
		add_child(_engine)


func _process(delta: float) -> void:
	_t += delta
	var on := int(_t * 2.6) % 2
	for i in _flash.size():
		var lit := flashing and ((i == 0) == (on == 0))
		_flash[i].light_energy = 2.4 if lit else 0.0
		_bar_mats[i].emission_energy_multiplier = 3.0 if lit else 0.2
	if _engine != null and not _engine.playing and flashing:
		_engine.play()


## Drive from `from` to `to` (world, on the road) facing the way it goes, easing to a stop.
func drive_in(from: Vector3, to: Vector3, secs: float) -> void:
	var dir := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
	global_position = from
	global_basis = Basis.looking_at(dir, Vector3.UP)   # -Z forward
	var tw := create_tween()
	tw.tween_property(self, "global_position", to, secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _engine != null:
		_engine.pitch_scale = 1.25
		tw.parallel().tween_property(_engine, "pitch_scale", 0.85, secs)
	await tw.finished


func door_open() -> void:
	if ResourceLoader.exists("res://assets/audio/real/horror/car_door_open.ogg"):
		var a := AudioStreamPlayer3D.new()
		a.stream = load("res://assets/audio/real/horror/car_door_open.ogg")
		a.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
		add_child(a)
		a.play()


## He is back in: the door shuts, a moment, then the car pulls away along the street and is gone.
func drive_away() -> void:
	if ResourceLoader.exists("res://assets/audio/real/horror/car_door_close.ogg"):
		var a := AudioStreamPlayer3D.new()
		a.stream = load("res://assets/audio/real/horror/car_door_close.ogg")
		a.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
		add_child(a)
		a.play()
	await get_tree().create_timer(1.6).timeout
	var fwd := -global_basis.z
	var tw := create_tween()
	if _engine != null:
		tw.tween_property(_engine, "pitch_scale", 1.35, 3.0)
	tw.parallel().tween_property(self, "global_position", global_position + fwd * 80.0, 9.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(queue_free)


## The driver's-side kerb point (where the officer appears), world space.
func driver_point() -> Vector3:
	return global_transform * Vector3(-0.9 * SCALE, 0.0, -0.1)
