extends Node
## Ambience beds: recorded loops that crossfade with where the player stands (outside / inside / cellar),
## per-room colored tones in the Gulgasht Colony house, cellar damp/resonance layers & 3D drips, and
## storm house-detail 3D one-shots (branches knocking, shutter rattling, door-gap wind whistle).

const AudioMix := preload("res://scripts/audio/audio_mix.gd")
const I18N := preload("res://scripts/systems/i18n.gd")

const LAYERS := {
	"crickets": "res://assets/audio/ambience/crickets_night.ogg",
	"wind": "res://assets/audio/real/ambience/wind_soft_loop.ogg",
	"rain": "res://assets/audio/real/ambience/rain_outside_loop.ogg",
	"rain_in": "res://assets/audio/ambience/fs_rain_window_interior.ogg",
	"door_whistle": "res://assets/audio/storm/wind_door_whistle_loop.ogg",
	"cellar_damp": "res://assets/audio/ambience/cellar/cellar_damp_loop.ogg",
	"cellar_res": "res://assets/audio/ambience/cellar/cellar_resonance_loop.ogg",
	"pak_gen": "res://assets/audio/pakistani/neighbour_generator_loop.ogg",
	"dawn_birds": "res://assets/audio/pakistani/dawn_birds_pak.ogg",
}

const ROOM_TONES := {
	"kitchen": "res://assets/audio/ambience/house/tone_kitchen.ogg",
	"hall": "res://assets/audio/ambience/house/tone_hall.ogg",
	"upstairs": "res://assets/audio/ambience/house/tone_upstairs.ogg",
	"bedroom": "res://assets/audio/ambience/house/tone_bedroom.ogg",
	"bathroom": "res://assets/audio/ambience/house/tone_bathroom.ogg",
	"cellar": "res://assets/audio/ambience/house/tone_cellar.ogg",
}

const CELLAR_DRIPS := [
	"res://assets/audio/ambience/cellar/cellar_drip_01.ogg",
	"res://assets/audio/ambience/cellar/cellar_drip_02.ogg",
	"res://assets/audio/ambience/cellar/cellar_drip_03.ogg",
	"res://assets/audio/ambience/cellar/cellar_drip_04.ogg",
]

const STORM_DETAILS := [
	"res://assets/audio/storm/branch_knock_01.ogg",
	"res://assets/audio/storm/branch_knock_02.ogg",
	"res://assets/audio/storm/branch_knock_03.ogg",
	"res://assets/audio/storm/shutter_rattle_01.ogg",
	"res://assets/audio/storm/shutter_rattle_02.ogg",
	"res://assets/audio/storm/shutter_rattle_03.ogg",
]

const MIX := {
	"outside": {"crickets": -14.0, "wind": -16.0, "rain": -10.0, "rain_in": -80.0, "door_whistle": -80.0, "cellar_damp": -80.0, "cellar_res": -80.0, "pak_gen": -29.0, "dawn_birds": -26.0},
	"inside": {"crickets": -32.0, "wind": -26.0, "rain": -28.0, "rain_in": -19.0, "door_whistle": -34.0, "cellar_damp": -80.0, "cellar_res": -80.0, "pak_gen": -35.0, "dawn_birds": -34.0},
	"cellar": {"crickets": -80.0, "wind": -38.0, "rain": -36.0, "rain_in": -80.0, "door_whistle": -80.0, "cellar_damp": -18.0, "cellar_res": -22.0, "pak_gen": -46.0, "dawn_birds": -80.0},
}
const SOURCE_TRIM_DB := {"rain": -2.0}
const FADE := 1.5
const DUCK_DB := -7.0

var player: Node3D = null
var rain_on := false
var _players: Dictionary = {}
var _room_players: Dictionary = {}
var _detail_3d: AudioStreamPlayer3D = null
var _house_clock_3d: AudioStreamPlayer3D = null
var _house_fridge_3d: AudioStreamPlayer3D = null
var _house_fan_3d: AudioStreamPlayer3D = null
var _house_pump_3d: AudioStreamPlayer3D = null
var _pump_played: bool = false
var _pump_wait: float = 42.0
var _was_blackout: bool = false
var _was_dawn: bool = false
var _area := ""
var _room := ""
var _check_t := 0.0
var _detail_t := 12.0
var _last_drip := -1
var _last_storm_detail := -1
var _duck := 0.0
var _was_ducked := false
var _tweens: Dictionary = {}
var _insect_hush_db: float = 0.0
var _silence_db: float = 0.0


func set_insect_hush(db: float) -> void:
	var target: float = clampf(db, -30.0, 0.0)
	if absf(target - _insect_hush_db) < 0.5:
		return
	_insect_hush_db = target
	_update(true)


func set_silence_attenuation(db_offset: float, fade_s: float = 0.5) -> void:
	_silence_db = clampf(db_offset, -60.0, 0.0)
	for id: String in _players:
		var ap: AudioStreamPlayer = _players[id]
		if is_instance_valid(ap):
			_tween_player(id, ap, _target_for_layer(id), maxf(0.05, fade_s))
	for rm: String in _room_players:
		var rp: AudioStreamPlayer = _room_players[rm]
		if is_instance_valid(rp):
			_tween_player("room_" + rm, rp, _target_for_room(rm), maxf(0.05, fade_s))


func _load_loop_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStream = load(path) as AudioStream
	if s is AudioStreamMP3:
		(s as AudioStreamMP3).loop = true
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	return s


func setup(p: Node3D) -> void:
	player = p
	name = "AmbienceBeds"
	for id: String in LAYERS:
		var s: AudioStream = _load_loop_stream(String(LAYERS[id]))
		if s == null:
			continue
		var ap := AudioStreamPlayer.new()
		ap.name = "Bed_" + id
		ap.bus = "Ambient"
		ap.stream = s
		ap.volume_db = -80.0
		add_child(ap)
		ap.play(randf() * 7.0)
		_players[id] = ap

	for rm: String in ROOM_TONES:
		var rs: AudioStream = _load_loop_stream(String(ROOM_TONES[rm]))
		if rs == null:
			continue
		var rp := AudioStreamPlayer.new()
		rp.name = "RoomTone_" + rm
		rp.bus = "Ambient"
		rp.stream = rs
		rp.volume_db = -80.0
		add_child(rp)
		rp.play(randf() * 9.0)
		_room_players[rm] = rp

	_detail_3d = AudioStreamPlayer3D.new()
	_detail_3d.name = "AmbienceDetail3D"
	_detail_3d.bus = "Ambient"
	_detail_3d.unit_size = 2.2
	_detail_3d.max_distance = 22.0
	_detail_3d.attenuation_filter_cutoff_hz = 3800.0
	add_child(_detail_3d)

	_house_clock_3d = _spawn_house_loop_3d("HouseClock3D", "res://assets/audio/real/appliances/clock_loop.ogg", Vector3(3.2, 2.3, -4.8), -26.0, 1.8, 12.0)
	_house_fridge_3d = _spawn_house_loop_3d("HouseFridge3D", "res://assets/audio/real/appliances/fridge_loop.ogg", Vector3(7.4, 1.0, -10.2), -25.0, 1.8, 12.0)
	_house_fan_3d = _spawn_house_loop_3d("HouseBedroomFan3D", "res://assets/audio/pakistani/ceiling_fan_loop.ogg", Vector3(5.4, 5.2, -3.5), -25.0, 2.4, 11.0)
	_house_pump_3d = AudioStreamPlayer3D.new()
	_house_pump_3d.name = "HouseWaterPump3D"
	_house_pump_3d.bus = "Ambient"
	_house_pump_3d.unit_size = 3.5
	_house_pump_3d.max_distance = 28.0
	_house_pump_3d.volume_db = -24.0
	_house_pump_3d.attenuation_filter_cutoff_hz = 2800.0
	add_child(_house_pump_3d)
	_house_pump_3d.global_position = Vector3(-4.5, 4.2, -9.5)

	_update(true)


func _spawn_house_loop_3d(node_name: String, path: String, pos: Vector3, db: float, unit_s: float, max_d: float) -> AudioStreamPlayer3D:
	var ap: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	ap.name = node_name
	ap.bus = "Ambient"
	ap.unit_size = unit_s
	ap.max_distance = max_d
	ap.volume_db = db
	ap.attenuation_filter_cutoff_hz = 3200.0
	var s: AudioStream = _load_loop_stream(path)
	if s != null:
		ap.stream = s
	add_child(ap)
	ap.global_position = pos
	if ap.stream != null:
		ap.play(randf() * 4.0)
	return ap


func set_rain(on: bool) -> void:
	rain_on = on
	_update(true)


func duck(seconds: float) -> void:
	_duck = maxf(_duck, seconds)


func _process(delta: float) -> void:
	_check_t -= delta
	_detail_t -= delta
	_duck = maxf(_duck - delta, 0.0)
	var is_blk: bool = bool(Engine.get_meta("blackout_active", false))
	var is_dawn: bool = bool(Engine.get_meta("dawn_ending_active", false))
	if not _pump_played and not is_blk and player != null and is_instance_valid(player) and player.global_position.x < 180.0:
		_pump_wait -= delta
		if _pump_wait <= 0.0:
			_pump_played = true
			var pump_path: String = "res://assets/audio/pakistani/water_tank_pump.ogg"
			if _house_pump_3d != null and ResourceLoader.exists(pump_path):
				var ps: AudioStream = (load(pump_path) as AudioStream).duplicate() as AudioStream
				if ps is AudioStreamOggVorbis:
					(ps as AudioStreamOggVorbis).loop = false
				_house_pump_3d.stream = ps
				_house_pump_3d.volume_db = -24.0
				_house_pump_3d.play()
	if is_blk != _was_blackout or is_dawn != _was_dawn:
		_was_blackout = is_blk
		_was_dawn = is_dawn
		_update(true)
		if is_instance_valid(_house_fridge_3d):
			_house_fridge_3d.volume_db = -80.0 if is_blk else -25.0
		if is_instance_valid(_house_fan_3d):
			_house_fan_3d.volume_db = -80.0 if is_blk else -25.0
	if _check_t <= 0.0:
		_check_t = 0.4
		_update(false)
	if _detail_t <= 0.0:
		_tick_detail_oneshot()


func _tick_detail_oneshot() -> void:
	if _silence_db < -12.0 or player == null or not player.is_inside_tree():
		_detail_t = 4.0
		return
	if _detail_3d == null or _detail_3d.playing:
		_detail_t = 2.5
		return
	var pos: Vector3 = player.global_position
	if pos.x > 200.0:
		_detail_t = 8.0
		return
	if _area == "cellar":
		_detail_t = randf_range(4.5, 11.5)
		var idx: int = randi() % CELLAR_DRIPS.size()
		if idx == _last_drip:
			idx = (idx + 1) % CELLAR_DRIPS.size()
		_last_drip = idx
		var path: String = CELLAR_DRIPS[idx]
		if ResourceLoader.exists(path):
			_detail_3d.stream = load(path) as AudioStream
			_detail_3d.volume_db = AudioMix.db("beds.cellar_drip", -16.0)
			_detail_3d.pitch_scale = randf_range(0.96, 1.04)
			var ang: float = randf() * TAU
			var dist: float = randf_range(2.0, 5.5)
			_detail_3d.global_position = pos + Vector3(cos(ang) * dist, 1.6, sin(ang) * dist)
			_detail_3d.play()
		return

	if bool(Engine.get_meta("storm_active", false)) and _area == "inside":
		_detail_t = randf_range(12.0, 26.0)
		var idx2: int = randi() % STORM_DETAILS.size()
		if idx2 == _last_storm_detail:
			idx2 = (idx2 + 1) % STORM_DETAILS.size()
		_last_storm_detail = idx2
		var spath: String = STORM_DETAILS[idx2]
		if ResourceLoader.exists(spath):
			_detail_3d.stream = load(spath) as AudioStream
			_detail_3d.volume_db = AudioMix.db("beds.storm_detail", -20.0)
			_detail_3d.pitch_scale = randf_range(0.96, 1.04)
			var ang2: float = randf() * TAU
			var dist2: float = randf_range(5.0, 10.5)
			_detail_3d.global_position = pos + Vector3(cos(ang2) * dist2, 1.8, sin(ang2) * dist2)
			_detail_3d.play()
		return

	_detail_t = 8.0


func _current_area() -> String:
	if player == null or not player.is_inside_tree():
		return "inside"
	if player.global_position.y < -1.0:
		return "cellar"
	var from := player.global_position + Vector3(0, 1.7, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 8.0, 0), 1)
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	var w3d: World3D = player.get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return "inside"
	return "outside" if w3d.direct_space_state.intersect_ray(q).is_empty() else "inside"


func _current_room(area: String) -> String:
	if player == null or not player.is_inside_tree():
		return ""
	var p: Vector3 = player.global_position
	if p.x > 200.0 or area == "outside":
		return ""
	if area == "cellar" or p.y < -1.0:
		return "cellar"
	if p.y >= 2.2:
		if p.x < 3.5 and p.z < -8.0:
			return "bathroom"
		if p.z >= -5.2:
			return "bedroom"
		if p.z > -8.5:
			return "hall"
		return "upstairs"
	if p.z < -8.5:
		return "kitchen"
	return "hall"


func _target_for_layer(id: String) -> float:
	var area: String = _area if not _area.is_empty() else "inside"
	var mix: Dictionary = MIX[area]
	var in_captive: bool = player != null and is_instance_valid(player) and player.global_position.x > 200.0
	var target: float = AudioMix.db("beds.%s.%s" % [area, id], float(mix.get(id, -80.0)))
	if target > -79.0:
		target += float(SOURCE_TRIM_DB.get(id, 0.0))
	if id == "door_whistle":
		var storm_on: bool = bool(Engine.get_meta("storm_active", false))
		if in_captive or not storm_on or area != "inside" or (player != null and player.global_position.y >= 2.2):
			target = -80.0
	if (id == "cellar_damp" or id == "cellar_res") and (in_captive or area != "cellar"):
		target = -80.0
	if (id == "rain" or id == "rain_in") and (in_captive or not rain_on or bool(Engine.get_meta("storm_active", false))):
		target = -80.0
	if id == "pak_gen":
		if in_captive or not bool(Engine.get_meta("blackout_active", false)):
			target = -80.0
	if id == "dawn_birds":
		if not bool(Engine.get_meta("dawn_ending_active", false)):
			target = -80.0
	if id == "crickets":
		if in_captive:
			target = -80.0
		elif rain_on or bool(Engine.get_meta("storm_active", false)):
			target -= 10.0
		if target > -79.0:
			target += _insect_hush_db
	var bus_sidechain: bool = bool(Engine.get_meta("audio_director_sidechain_active", false))
	if _duck > 0.0 and target > -79.0 and AudioMix.sidechain_duck_enabled() and not bus_sidechain:
		target += AudioMix.sidechain_duck_db() * (1.0 if I18N.voices_on() else 0.45)
	if target > -79.0 and _silence_db < -0.1:
		target = maxf(-80.0, target + _silence_db)
	return target


func _target_for_room(rm: String) -> float:
	if rm != _room or _room.is_empty():
		return -80.0
	var target: float = AudioMix.db("beds.room_tone", -26.0)
	if _silence_db < -0.1:
		target = maxf(-80.0, target + _silence_db)
	return target


func _tween_player(id: String, ap: AudioStreamPlayer, target: float, fade_s: float) -> void:
	if _tweens.has(id) and is_instance_valid(_tweens[id]) and (_tweens[id] as Tween).is_valid():
		(_tweens[id] as Tween).kill()
	var tw := create_tween()
	_tweens[id] = tw
	tw.tween_property(ap, "volume_db", target, fade_s)


func _update(force: bool) -> void:
	var area := _current_area()
	var room := _current_room(area)
	var ducked := _duck > 0.0
	if area == _area and room == _room and not force and ducked == _was_ducked:
		return
	_area = area
	_room = room
	_was_ducked = ducked
	for id: String in _players:
		var ap: AudioStreamPlayer = _players[id]
		if is_instance_valid(ap):
			_tween_player(id, ap, _target_for_layer(id), FADE)
	for rm: String in _room_players:
		var rp: AudioStreamPlayer = _room_players[rm]
		if is_instance_valid(rp):
			_tween_player("room_" + rm, rp, _target_for_room(rm), FADE)
