extends Node
## Quiet recorded forest/house layers shared by both story houses.
## Owns only its audio players; no gameplay state, renderer or bus edits.
const AudioMix := preload("res://scripts/audio/audio_mix.gd")
const ROOT_AUDIO: String = "res://assets/audio/real/horror/"
var director: Node = null
var _bed: AudioStreamPlayer = null
var _drone: AudioStreamPlayer = null
var _event: AudioStreamPlayer3D = null
var _update_left: float = 0.0
var _event_left: float = 24.0
var _last_event: int = -1
var _exterior: bool = false
var _captive_beds: Array[AudioStreamPlayer3D] = []
var _captive_source: Node = null

func setup(story_director: Node) -> void:
	director = story_director
	_bed = _loop("jungle_silence_loop")
	_drone = _loop("deep_room_drone")
	_event = AudioStreamPlayer3D.new()
	_event.bus = &"Ambient"
	_event.max_distance = 32.0
	_event.unit_size = 3.0
	_event.attenuation_filter_cutoff_hz = 3000.0
	add_child(_event)
	_event_left = randf_range(24.0, 48.0)

func _loop(cue: String) -> AudioStreamPlayer:
	var audio_player: AudioStreamPlayer = AudioStreamPlayer.new()
	audio_player.bus = &"Ambient"
	audio_player.volume_db = -80.0
	var path: String = ROOT_AUDIO + cue + ".ogg"
	if ResourceLoader.exists(path):
		var source: AudioStreamOggVorbis = load(path) as AudioStreamOggVorbis
		if source != null:
			var recording: AudioStreamOggVorbis = source.duplicate() as AudioStreamOggVorbis
			recording.loop = true
			audio_player.stream = recording
	add_child(audio_player)
	if audio_player.stream != null:
		audio_player.play(randf_range(0.0, 10.0))
	return audio_player

func _process(delta: float) -> void:
	if not is_instance_valid(director) or _bed == null:
		return
	_update_left -= delta
	_event_left -= delta
	if _update_left > 0.0:
		return
	_update_left = 0.8
	var player_node: Node3D = director.get("player") as Node3D
	if not is_instance_valid(player_node) or not player_node.is_inside_tree() or player_node.get_world_3d() == null:
		return
	var origin: Vector3 = player_node.global_position + Vector3(0, 1.7, 0)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, origin + Vector3(0, 9, 0), 1)
	if player_node is CollisionObject3D:
		ray.exclude = [(player_node as CollisionObject3D).get_rid()]
	_exterior = player_node.global_position.y > -1.0 and player_node.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var desired_bed: float = AudioMix.db("horror.forest", -25.0) if _exterior else AudioMix.db("horror.forest_inside", -46.0)
	var desired_drone: float = AudioMix.db("horror.drone", -36.0) if not _exterior else -80.0
	_bed.volume_db = move_toward(_bed.volume_db, desired_bed, 5.0)
	_drone.volume_db = move_toward(_drone.volume_db, desired_drone, 5.0)
	# The old captive-house insects also breathe with the new bed's quiet windows.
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
			insect.volume_db = -14.0 + insect_trim
	if _event_left > 0.0 or _event.playing or hush < 5.0:
		return
	_event_left = randf_range(28.0, 58.0)
	var take: int = randi_range(0, 4) if _exterior else randi_range(5, 7)
	if take == _last_event:
		take = (take + 1) % 5 if _exterior else 5 + (take - 4) % 3
	_last_event = take
	var event_path: String = ROOT_AUDIO + "night_event_%d.ogg" % take
	if not ResourceLoader.exists(event_path):
		return
	_event.stream = load(event_path) as AudioStream
	_event.volume_db = AudioMix.db("horror.event", -23.0)
	_event.pitch_scale = randf_range(0.97, 1.03)
	var angle: float = randf() * TAU
	var distance: float = randf_range(9.0, 17.0) if _exterior else randf_range(3.0, 7.0)
	_event.global_position = player_node.global_position + Vector3(cos(angle) * distance, 1.4, sin(angle) * distance)
	_event.play()
