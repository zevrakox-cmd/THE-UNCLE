extends Node3D
## FollowerSteps (21 Nov, horror pass; docs/research/HORROR_RESEARCH_2026-11-21.md, techniques 2 and 6): in the
## blackout, now and then, someone walks behind Noor. Chachu's own footsteps, about three metres back, matching her
## stride but half a beat late. When she stops, they take one more step and stop. When she turns round, they stop at
## once: nobody there; sometimes a breath where they were. No text on screen, no monster: sound as information.
##   Added by StoryQuestDirector._set_house_lights_for_blackout (one per run). Respects the "reduce scares" option.

const STEP_LEN := 0.72          # metres of Noor's walking per follower step (her stride)
const LATE_S := 0.17            # half a beat behind her own footfall
const BEHIND_M := 3.1
const TURN_DEG := 100.0         # she has turned round
const FIRST_AFTER_S := 40.0     # walking time in the blackout before the first time
const PATHS := {
	"wood": ["res://assets/audio/footsteps/chacha/wood/step_0%d.ogg", 6],
	"tile": ["res://assets/audio/footsteps/chacha/tile/step_0%d.ogg", 6],
	"stone": ["res://assets/audio/footsteps/chacha/stone/step_0%d.ogg", 6],
}
const BREATH := "res://assets/audio/voice_final/%s/barks/bark_breathing_whisper.ogg"

var _cool := FIRST_AFTER_S
var _active := false
var _steps_left := 0
var _acc := 0.0
var _still_t := 0.0
var _yaw0 := 0.0
var _last := Vector3.ZERO
var _last_take := -1
var _player_rid_owner: Node3D = null
var _audio: AudioStreamPlayer3D = null


func _ready() -> void:
	name = "FollowerSteps"
	_audio = AudioStreamPlayer3D.new()
	_audio.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_audio.unit_size = 2.2
	_audio.max_distance = 14.0
	_audio.attenuation_filter_cutoff_hz = 5200.0   # through the dark house: a little dull
	add_child(_audio)


func _process(delta: float) -> void:
	if not bool(Engine.get_meta("blackout_active", false)):
		return
	var player := Game.player as Node3D if Game != null else null
	if player == null or not is_instance_valid(player):
		return
	if bool(player.get("hidden_in_spot")) or bool(player.get("seated")) or bool(player.get("cine_lock")) or get_tree().paused:
		_end(false)
		return
	var pos := player.global_position
	var moved := Vector2(pos.x - _last.x, pos.z - _last.z).length()
	_last = pos
	if moved > 1.5:
		moved = 0.0   # a teleport / respawn, not walking
	if not _active:
		if moved > 0.005:
			_cool -= delta
		if _cool <= 0.0 and moved > 0.005 and _clear_of_him(pos) and not _reduced():
			_active = true
			_steps_left = randi_range(5, 9)
			_acc = 0.0
			_still_t = 0.0
			_yaw0 = _yaw(player)
		return
	# she turned round: nothing there
	if absf(rad_to_deg(angle_difference(_yaw0, _yaw(player)))) > TURN_DEG:
		if randf() < 0.45:
			_play(_breath_stream(), player, -16.0)
		_end(true)
		return
	if moved / maxf(delta, 0.0001) < 0.25:
		_still_t += delta
		if _still_t > 0.55:
			# she stopped: one more step, then silence
			get_tree().create_timer(0.42).timeout.connect(func() -> void:
				if is_instance_valid(player):
					_play(_step_stream(player), player, -9.0))
			_end(true)
		return
	_still_t = 0.0
	_acc += moved
	if _acc >= STEP_LEN:
		_acc -= STEP_LEN
		_steps_left -= 1
		get_tree().create_timer(LATE_S).timeout.connect(func() -> void:
			if _active and is_instance_valid(player):
				_play(_step_stream(player), player, -7.0))
		if _steps_left <= 0:
			_end(true)


func _end(cooldown: bool) -> void:
	if not _active:
		return
	_active = false
	if cooldown:
		_cool = randf_range(75.0, 150.0)


func _play(s: AudioStream, player: Node3D, db: float) -> void:
	if s == null:
		return
	var cam := player.get_viewport().get_camera_3d()
	var back := Vector3.BACK
	if cam != null:
		back = cam.global_basis.z
		back.y = 0.0
		back = back.normalized() if back.length() > 0.01 else Vector3.BACK
	_audio.global_position = player.global_position + back * BEHIND_M + Vector3(0, 0.1, 0)
	_audio.stream = s
	_audio.volume_db = db
	_audio.pitch_scale = randf_range(0.94, 1.03)
	_audio.play()


func _step_stream(player: Node3D) -> AudioStream:
	# the floor under her: tile in the kitchen / bathrooms is rare enough to treat the house as wood; the cellar is stone
	var kind := "stone" if player.global_position.y < -0.5 else "wood"
	var spec: Array = PATHS[kind]
	var take := randi_range(1, int(spec[1]))
	if take == _last_take:
		take = take % int(spec[1]) + 1
	_last_take = take
	var p := String(spec[0]) % take
	return load(p) as AudioStream if ResourceLoader.exists(p) else null


func _breath_stream() -> AudioStream:
	var lang := "ur" if String(A11y.voice_language) == "ur" else "en"
	var p := BREATH % lang
	return load(p) as AudioStream if ResourceLoader.exists(p) else null


func _yaw(player: Node3D) -> float:
	var cam := player.get_viewport().get_camera_3d()
	return cam.global_rotation.y if cam != null else player.global_rotation.y


## Never while he is actually near (then the steps would be his, and it would only confuse).
func _clear_of_him(pos: Vector3) -> bool:
	for g in get_tree().get_nodes_in_group("guest"):
		if g is Node3D and (g as Node3D).is_visible_in_tree() and (g as Node3D).global_position.distance_to(pos) < 9.0:
			return false
	return true


func _reduced() -> bool:
	return A11y != null and bool(A11y.reduce_jump_scares)
