path = 'g:/Games For Playstore/the-uncle/scripts/player/player_controller.gd'
with open(path, 'r', encoding='utf-8') as f:
    text = f.read()

target = '''func _handle_footsteps(_delta: float) -> void:
	if not is_on_floor():
		return

	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	if horizontal_speed <= 0.5:
		step_cycle_distance = 0.0
		return

	# Track distance travelled (kept for future tuning, but the *trigger* is
	# now the bob sine crossing its positive peak — this is what makes the
	# footstep feel connected to the body).
	step_cycle_distance += horizontal_speed * _delta

	# Bob-peak trigger: when |sin(_bob_time)| is near 1.0 we are at the top or
	# bottom of a step. The positive peak is when the foot lands.
	# Falling edge detection: previous frame was < 0.95, current >= 0.95.
	if _bob_time > 0.0 and sin(_bob_time) >= 0.95 and _last_bob_sin < 0.95:
		# Throttle by an approximate distance so very slow bob doesn't double-fire.
		if step_cycle_distance >= 0.6:
			step_cycle_distance = 0.0
			_play_footstep_sound()
	_last_bob_sin = sin(_bob_time)'''

replacement = '''func _handle_footsteps(_delta: float) -> void:
	if not is_on_floor():
		return

	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	if horizontal_speed <= 0.35:
		step_cycle_distance = 0.0
		return

	step_cycle_distance += horizontal_speed * _delta

	var target_dist: float = 1.35
	if is_sprinting:
		target_dist = 1.05
	elif is_crouching:
		target_dist = 1.65

	if step_cycle_distance >= target_dist:
		step_cycle_distance -= target_dist
		_play_footstep_sound()'''

if target in text:
    text = text.replace(target, replacement, 1)
    print("Replaced _handle_footsteps!")
else:
    print("Target not found for _handle_footsteps")

target_play = '''func _play_footstep_sound() -> void:
	var state_label: String = "Walk"
	var loudness: float = 0.6
	if is_crouching:
		state_label = "Crouch"
		loudness = 0.2
	elif is_sprinting:
		state_label = "Sprint"
		loudness = 1.0
	# The Guest listens to every step
	Game.emit_noise(global_position, loudness)
	# Play 3D footstep via Audio autoload (will use stream when we add one)
	Audio.play_footstep(global_position, null, 0.0)
	# Latch a single-frame flag so immersion.gd can fire its footstep bump.
	_footstep_event_pending = true
	print("[Footstep Audio]: Player stepped (", state_label, ")")'''

replacement_play = '''func _play_footstep_sound() -> void:
	var state_label: String = "Walk"
	var loudness: float = 0.6
	var vol_db: float = 2.0
	if is_crouching:
		state_label = "Crouch"
		loudness = 0.2
		vol_db = -8.0
	elif is_sprinting:
		state_label = "Sprint"
		loudness = 1.0
		vol_db = 5.0
	# The Guest listens to every step
	Game.emit_noise(global_position, loudness)
	# Play 3D footstep via Audio autoload
	var audio_mgr := get_node_or_null("/root/Audio")
	if audio_mgr != null and audio_mgr.has_method("play_footstep"):
		audio_mgr.play_footstep(global_position, null, vol_db)
	_footstep_event_pending = true
	print("[Footstep Audio]: Player stepped (", state_label, " at ", vol_db, " dB)")'''

if target_play in text:
    text = text.replace(target_play, replacement_play, 1)
    print("Replaced _play_footstep_sound!")
else:
    print("Target not found for _play_footstep_sound")

with open(path, 'w', encoding='utf-8') as f:
    f.write(text)
