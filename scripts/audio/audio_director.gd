extends Node
## Positional room sources specific to the authored house.
## AudioManager remains the owner of menu/ending music and the chase score.

const AudioMix := preload("res://scripts/audio/audio_mix.gd")
const TV_STATIC := "res://assets/audio/ambience/fs_alt_tv_static_loop.ogg"
const TV_STAGE := 6 # StoryStage.TV_EVENING in story_quest_director.gd.
const TV_FALLBACK_POSITION := Vector3(9.25, 1.9, -2.23)

var director: Node = null
var player: Node3D = null
var uncle_actor: Node3D = null
var cellar_world: Node3D = null
var _tv: AudioStreamPlayer3D = null
var _tv_on := false
var _tick := 0.0


func setup(story_director: Node) -> void:
	director = story_director
	player = story_director.get("player") as Node3D
	uncle_actor = story_director.get("uncle_actor") as Node3D
	cellar_world = story_director.get("cellar_world") as Node3D
	call_deferred("_create_tv_source")
	var night_audio: Node = (preload("res://scripts/audio/night_audio.gd") as GDScript).new()
	add_child(night_audio)
	night_audio.call("setup", story_director)


func _create_tv_source() -> void:
	if not ResourceLoader.exists(TV_STATIC) or get_parent() == null:
		return
	var stream := load(TV_STATIC)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	_tv = AudioStreamPlayer3D.new()
	_tv.name = "LivingRoomTVStatic"
	_tv.stream = stream
	_tv.bus = "Ambient"
	_tv.volume_db = -80.0
	_tv.unit_size = 2.0
	_tv.max_distance = 15.0
	_tv.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_tv.attenuation_filter_cutoff_hz = 4200.0
	get_parent().add_child(_tv)
	_tv.global_position = _tv_position()
	_tv.play()


func _tv_position() -> Vector3:
	if director != null and director.get_parent() != null:
		var house := director.get_parent().get_node_or_null("HouseModel")
		if house != null:
			var tv_mesh := house.find_child("TV_03", true, false) as Node3D
			if tv_mesh != null:
				return tv_mesh.global_position
	return TV_FALLBACK_POSITION


func _process(delta: float) -> void:
	if director == null or not is_instance_valid(director) or _tv == null or not is_instance_valid(_tv):
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.2
	var stage_value: Variant = director.get("current_stage")
	var should_play := int(stage_value) == TV_STAGE
	if should_play == _tv_on:
		return
	_tv_on = should_play
	var target_db := AudioMix.db("sources.tv.static", -35.0) if should_play else -80.0
	if should_play and not _tv.playing:
		_tv.play()
	var tween := create_tween()
	tween.tween_property(_tv, "volume_db", target_db, 0.45)
	if not should_play:
		tween.tween_callback(Callable(_tv, "stop"))


func _exit_tree() -> void:
	if is_instance_valid(_tv):
		_tv.stop()
