extends Node
## Quiet recorded forest/house layers shared by both story houses.
## Handles:
##   - Chapter 1 house night 3D one-shots (pipes groaning, wood settling, distant events)
##   - Chapter 5 captive house dry-thunderstorm beds (NO rain: wind moan, old house creaks,
##     dead-forest insects) & forest outside dead-branches bed + 3D pools (crows, gate chain,
##     twigs, distant owls).

const AudioMix := preload("res://scripts/audio/audio_mix.gd")
const ROOT_AUDIO: String = "res://assets/audio/real/horror/"

const PRE_STORM_STREET_EVENTS := [
	"res://assets/audio/pakistani/rickshaw_pass.ogg",
	"res://assets/audio/pakistani/far_horn.ogg",
	"res://assets/audio/real/ambience/dog_distant.ogg",
	"res://assets/audio/real/ambience/district_dog_bark.ogg",
]

const HOUSE_EVENTS := [
	"res://assets/audio/ambience/house/pipe_groan_01.ogg",
	"res://assets/audio/ambience/house/pipe_groan_02.ogg",
	"res://assets/audio/ambience/house/pipe_groan_03.ogg",
	"res://assets/audio/ambience/house/wood_settle_01.ogg",
	"res://assets/audio/ambience/house/wood_settle_02.ogg",
	"res://assets/audio/ambience/house/wood_settle_03.ogg",
	"res://assets/audio/real/horror/night_event_5.ogg",
	"res://assets/audio/real/horror/night_event_6.ogg",
	"res://assets/audio/real/horror/night_event_7.ogg",
	"res://assets/audio/real/ambience/dog_distant.ogg",
]

const CAPTIVE_INSIDE_EVENTS := [
	"res://assets/audio/ambience/house/wood_settle_01.ogg",
	"res://assets/audio/ambience/house/wood_settle_02.ogg",
	"res://assets/audio/ambience/house/pipe_groan_01.ogg",
	"res://assets/audio/ambience/captive/gate_chain_rattle_01.ogg",
	"res://assets/audio/ambience/captive/crow_distant_01.ogg",
]

const FOREST_OUTSIDE_EVENTS := [
	"res://assets/audio/ambience/forest/forest_twigs_01.ogg",
	"res://assets/audio/ambience/forest/forest_twigs_02.ogg",
	"res://assets/audio/ambience/forest/forest_twigs_03.ogg",
	"res://assets/audio/ambience/forest/owl_distant_01.ogg",
	"res://assets/audio/ambience/forest/owl_distant_02.ogg",
	"res://assets/audio/ambience/captive/crow_distant_01.ogg",
	"res://assets/audio/ambience/captive/crow_distant_02.ogg",
	"res://assets/audio/ambience/captive/crow_distant_03.ogg",
	"res://assets/audio/ambience/captive/gate_chain_rattle_01.ogg",
	"res://assets/audio/ambience/captive/gate_chain_rattle_02.ogg",
	"res://assets/audio/ambience/captive/gate_chain_rattle_03.ogg",
]

var director: Node = null
var _bed: AudioStreamPlayer = null
var _drone: AudioStreamPlayer = null
var _cap_wind: AudioStreamPlayer = null
var _cap_creak: AudioStreamPlayer = null
var _cap_insects: AudioStreamPlayer = null
var _forest_wind: AudioStreamPlayer = null
var _event: AudioStreamPlayer3D = null
var _update_left: float = 0.0
var _event_left: float = 18.0
var _last_path: String = ""
var _exterior: bool = false
var _in_captive: bool = false
var _silence_db: float = 0.0
var _captive_beds: Array[AudioStreamPlayer3D] = []
var _captive_source: Node = null


func setup(story_director: Node) -> void:
	director = story_director
	_bed = _loop_path(ROOT_AUDIO + "jungle_silence_loop.ogg")
	_drone = _loop_path(ROOT_AUDIO + "deep_room_drone.ogg")
	_cap_wind = _loop_path("res://assets/audio/ambience/captive/captive_wind_moan_loop.ogg")
	_cap_creak = _loop_path("res://assets/audio/ambience/captive/captive_creak_bed_loop.ogg")
	_cap_insects = _loop_path("res://assets/audio/ambience/captive/captive_insects_dead_loop.ogg")
	_forest_wind = _loop_path("res://assets/audio/ambience/forest/forest_dead_branches_loop.ogg")

	_event = AudioStreamPlayer3D.new()
	_event.bus = &"Ambient"
	_event.max_distance = 34.0
	_event.unit_size = 3.0
	_event.attenuation_filter_cutoff_hz = 3200.0
	add_child(_event)
	_event_left = randf_range(14.0, 28.0)


func set_silence_attenuation(db_offset: float, _fade_s: float = 0.5) -> void:
	_silence_db = clampf(db_offset, -60.0, 0.0)


func _loop_path(path: String) -> AudioStreamPlayer:
	var audio_player: AudioStreamPlayer = AudioStreamPlayer.new()
	audio_player.bus = &"Ambient"
	audio_player.volume_db = -80.0
	if ResourceLoader.exists(path):
		var source: AudioStreamOggVorbis = load(path) as AudioStreamOggVorbis
		if source != null:
			var recording: AudioStreamOggVorbis = source.duplicate() as AudioStreamOggVorbis
			recording.loop = true
			audio_player.stream = recording
	add_child(audio_player)
	if audio_player.stream != null:
		audio_player.play(randf_range(0.0, 12.0))
	return audio_player


func _apply_sil(db: float) -> float:
	if db <= -79.0:
		return -80.0
	return maxf(-80.0, db + _silence_db)


func _process(delta: float) -> void:
	if not is_instance_valid(director) or _bed == null:
		return
	_update_left -= delta
	_event_left -= delta
	if _update_left > 0.0:
		return
	_update_left = 0.6
	var player_node: Node3D = director.get("player") as Node3D
	if not is_instance_valid(player_node) or not player_node.is_inside_tree() or player_node.get_world_3d() == null:
		return
	var ppos: Vector3 = player_node.global_position
	_in_captive = ppos.x > 200.0
	var origin: Vector3 = ppos + Vector3(0, 1.7, 0)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + Vector3(0, 9, 0), 1)
	if player_node is CollisionObject3D:
		ray.exclude = [(player_node as CollisionObject3D).get_rid()]
	_exterior = ppos.y > -1.0 and player_node.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

	var desired_bed: float = AudioMix.db("horror.forest", -26.0) if _exterior else AudioMix.db("horror.forest_inside", -44.0)
	var desired_drone: float = AudioMix.db("horror.drone", -29.0) if not _exterior else -80.0
	var desired_cap_wind: float = (-16.0 if _exterior else -27.0) if _in_captive else -80.0
	var desired_cap_creak: float = (-24.0 if not _exterior else -36.0) if _in_captive else -80.0
	var desired_cap_ins: float = (-19.0 if _exterior else -34.0) if _in_captive else -80.0
	var desired_for_wind: float = (-17.0 if _exterior else -36.0) if _in_captive else -80.0

	_bed.volume_db = move_toward(_bed.volume_db, _apply_sil(desired_bed), 4.0)
	_drone.volume_db = move_toward(_drone.volume_db, _apply_sil(desired_drone), 4.0)
	_cap_wind.volume_db = move_toward(_cap_wind.volume_db, _apply_sil(desired_cap_wind), 4.0)
	_cap_creak.volume_db = move_toward(_cap_creak.volume_db, _apply_sil(desired_cap_creak), 4.0)
	_cap_insects.volume_db = move_toward(_cap_insects.volume_db, _apply_sil(desired_cap_ins), 4.0)
	_forest_wind.volume_db = move_toward(_forest_wind.volume_db, _apply_sil(desired_for_wind), 4.0)

	var seconds: float = fmod(_bed.get_playback_position(), 64.0)
	var hush: float = minf(absf(seconds - 18.0), absf(seconds - 47.0))
	var insect_trim: float = -25.0 * clampf((5.0 - hush) / 3.0, 0.0, 1.0)
	var beds: Node = director.get("_beds") as Node
	if is_instance_valid(beds) and beds.has_method("set_insect_hush"):
		beds.call("set_insect_hush", insect_trim)
	if not is_instance_valid(_captive_source):
		_captive_beds.clear()
		_captive_source = director.get_parent().get_node_or_null("CaptiveAmbience") if director.get_parent() != null else null
		if _captive_source != null:
			for child: Node in _captive_source.get_children():
				if child is AudioStreamPlayer3D:
					var insect: AudioStreamPlayer3D = child as AudioStreamPlayer3D
					if insect.stream != null and "cricket" in insect.stream.resource_path:
						_captive_beds.append(insect)
	for insect: AudioStreamPlayer3D in _captive_beds:
		if is_instance_valid(insect):
			insect.volume_db = _apply_sil(-14.0 + insect_trim)

	if _silence_db < -12.0 or _event_left > 0.0 or _event.playing or hush < 5.0:
		return

	var pool: Array = FOREST_OUTSIDE_EVENTS if (_in_captive and _exterior) else (CAPTIVE_INSIDE_EVENTS if _in_captive else HOUSE_EVENTS)
	if not _in_captive and not bool(Engine.get_meta("storm_active", false)):
		# Street before the storm peaks: distant rickshaw, far horns, street dogs barking far off.
		_event_left = randf_range(12.0, 22.0)
		var street_pick: String = String(PRE_STORM_STREET_EVENTS[randi() % PRE_STORM_STREET_EVENTS.size()])
		if street_pick == _last_path and PRE_STORM_STREET_EVENTS.size() > 1:
			street_pick = String(PRE_STORM_STREET_EVENTS[(PRE_STORM_STREET_EVENTS.find(street_pick) + 1) % PRE_STORM_STREET_EVENTS.size()])
		_play_3d_pool_item(street_pick, ppos, true)
		return
	if not _in_captive and _exterior:
		# Chapter 1 exterior uses night_event_0..4
		_event_left = randf_range(24.0, 48.0)
		var take: int = randi_range(0, 4)
		var fallback_path: String = ROOT_AUDIO + "night_event_%d.ogg" % take
		_play_3d_pool_item(fallback_path, ppos, true)
		return

	_event_left = randf_range(12.0, 26.0) if _in_captive else randf_range(18.0, 38.0)
	var pick: String = String(pool[randi() % pool.size()])
	if pick == _last_path and pool.size() > 1:
		pick = String(pool[(pool.find(pick) + 1) % pool.size()])
	_play_3d_pool_item(pick, ppos, _exterior)


func _play_3d_pool_item(path: String, ppos: Vector3, is_ext: bool) -> void:
	if not ResourceLoader.exists(path):
		return
	_last_path = path
	_event.stream = load(path) as AudioStream
	_event.volume_db = AudioMix.db("horror.event", -22.0)
	_event.pitch_scale = randf_range(0.96, 1.04)
	var angle: float = randf() * TAU
	var distance: float = randf_range(9.0, 18.0) if is_ext else randf_range(3.5, 8.0)
	_event.global_position = ppos + Vector3(cos(angle) * distance, 1.5, sin(angle) * distance)
	_event.play()
