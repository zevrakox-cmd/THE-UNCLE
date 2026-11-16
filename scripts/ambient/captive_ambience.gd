extends Node3D
## CaptiveAmbience: the captive house sounds like a place.
##   outside      crickets in the forest past the plot walls (positional: loud on the patio, faint through the walls)
##   the weather  wind - full in the yard, a low moan indoors (cross-faded by where the player stands)
##   inside       a clock ticking in one ground-floor room, water dripping in the basement, the old fridge hum upstairs
## All loops are recorded CC0 files already in the project (assets/audio/ambience, see its README).

const CRICKETS := "res://assets/audio/ambience/crickets_night.ogg"
# Hydrogen 16 Nov: one recorded wind moan replaces the two generated wind beds (wind_outside_a/b.mp3)
const WIND := ["res://assets/audio/ambience/captive/captive_wind_moan_loop.ogg"]
const CLOCK := "res://assets/audio/ambience/fs_clock_tick_loop.ogg"
const DRIP := "res://assets/audio/amb_pipes_drip.tres"
const HUM := "res://assets/audio/ambience/fs_fridge_hum.ogg"

var player: Node3D = null
var _house: AABB
var _wind: Array[AudioStreamPlayer] = []
var _indoor := 1.0


func setup(p: Node3D, house_world: AABB, patio_world: AABB, cells: Array) -> void:
	player = p
	_house = house_world
	name = "CaptiveAmbience"
	# crickets: four groups in the trees beyond the plot's corners
	var pa := patio_world.grow(5.0)
	var corners := [Vector3(pa.position.x, 0, pa.position.z), Vector3(pa.end.x, 0, pa.position.z),
		Vector3(pa.position.x, 0, pa.end.z), Vector3(pa.end.x, 0, pa.end.z)]
	var gy := house_world.position.y + 0.5
	for i in corners.size():
		var c: Vector3 = corners[i]
		# in the monsoon (storm.gd owns the rain) crickets only just carry under it
		var cdb := -21.0 if Engine.get_meta("storm_active", false) else -9.0
		_loop3d(CRICKETS, Vector3(c.x, gy, c.z), cdb, 7.0, float(i) * 3.1)
	# inside: clock on the ground floor, drip in the basement, a hum upstairs (from the walkable cells of each storey)
	var ground: Array = []
	var base: Array = []
	var upper: Array = []
	for c in cells:
		var v: Vector3 = c
		if not _house.has_point(Vector3(v.x, _house.get_center().y, v.z)):
			continue
		if v.y < -2.0:
			base.append(v)
		elif v.y > 2.0:
			upper.append(v)
		else:
			ground.append(v)
	if not ground.is_empty():
		_loop3d(CLOCK, ground[ground.size() / 3] + Vector3(0, 1.9, 0), -16.0, 2.2, 0.0)
	if not base.is_empty():
		_loop3d(DRIP, base[base.size() / 2] + Vector3(0, 2.2, 0), -10.0, 2.5, 0.0)
	if not upper.is_empty():
		_loop3d(HUM, upper[upper.size() / 2] + Vector3(0, 0.6, 0), -22.0, 1.8, 0.0)
	for i in WIND.size():
		if not ResourceLoader.exists(WIND[i]):
			continue
		var w := AudioStreamPlayer.new()
		w.stream = _looped(load(WIND[i]))
		w.bus = &"Ambient"
		w.volume_db = -40.0
		add_child(w)
		w.play(float(i) * 7.0)
		_wind.append(w)


func _looped(s: AudioStream) -> AudioStream:
	if s == null:
		return null
	var d := s.duplicate() as AudioStream
	if d is AudioStreamOggVorbis:
		(d as AudioStreamOggVorbis).loop = true
	elif d is AudioStreamMP3:
		(d as AudioStreamMP3).loop = true
	elif d is AudioStreamWAV:
		(d as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		if (d as AudioStreamWAV).loop_end <= 0:
			(d as AudioStreamWAV).loop_end = int((d as AudioStreamWAV).get_length() * (d as AudioStreamWAV).mix_rate)
	return d


func _loop3d(path: String, at: Vector3, db: float, unit: float, offset: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var src: Resource = load(path)
	var stream: AudioStream = src as AudioStream
	if stream == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = _looped(stream)
	p.bus = &"Ambient"
	p.volume_db = db
	p.unit_size = unit
	p.max_distance = 40.0
	p.attenuation_filter_cutoff_hz = 3000.0   # through walls / far away it loses its top end
	add_child(p)
	p.global_position = at
	p.play(offset)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player) or _wind.is_empty():
		return
	var pp := player.global_position
	var inside := _house.grow(-0.3).has_point(Vector3(pp.x, _house.get_center().y, pp.z))
	_indoor = move_toward(_indoor, 1.0 if inside else 0.0, delta * 0.6)
	var db := lerpf(-15.0, -29.0, _indoor)
	for i in _wind.size():
		_wind[i].volume_db = db - float(i) * 4.0
