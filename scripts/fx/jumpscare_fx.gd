extends RefCounted
const AudioMix := preload("res://scripts/audio/audio_mix.gd")
## JumpScareFX: instant, loud, Granny-style scares. Everything is procedural (stinger audio included) and respects the
## accessibility options (A11y.reduce_jump_scares halves the sting and removes flash/shake; reduce_flashing caps the flash;
## screen_shake_enabled gates the camera shake).
##   JumpScareFX.sting(host)                       # screech + sub-boom
##   JumpScareFX.flash(host)                       # white/red screen flash
##   JumpScareFX.shake(player)                     # short camera shake
##   JumpScareFX.uncle_behind(director, player)    # Uncle appears right behind the player, then is gone
##   JumpScareFX.full(director, player)            # sting + flash + shake + Uncle behind

static var _sting_stream: AudioStreamWAV = null


static func _a11y() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("A11y") if loop != null else null


static func _reduced() -> bool:
	var a := _a11y()
	return a != null and bool(a.get("reduce_jump_scares"))


## 1.2 s stinger: detuned screeching saw/sine cluster with a falling pitch, a noise burst and a 45 Hz boom.
static func _make_sting() -> AudioStreamWAV:
	if _sting_stream != null:
		return _sting_stream
	var rate := 24000
	var n := int(1.25 * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90210
	var ph := [0.0, 0.0, 0.0, 0.0]
	for i in n:
		var t := float(i) / float(rate)
		var env := minf(t / 0.008, 1.0) * exp(-t * 2.6)
		var pitch_fall := 1.0 - 0.35 * minf(t / 1.0, 1.0)
		var s := 0.0
		var freqs := [1180.0, 1243.0, 1730.0, 2310.0]
		for k in 4:
			ph[k] += TAU * float(freqs[k]) * pitch_fall / float(rate)
			s += sin(ph[k] + 2.2 * sin(ph[k] * 0.5)) * (0.34 - 0.05 * k)
		var noise := rng.randf_range(-1.0, 1.0) * exp(-t * 14.0) * 0.8
		var boom := sin(TAU * 45.0 * t) * exp(-t * 5.0) * 0.9
		var v: float = clampf((s * env + noise + boom) * 0.8, -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	_sting_stream = w
	return w


## Recorded stinger (CC0 Kenney Impact Sounds): a heavy body hit pitched down for the low thump, and a heavy metal
## clang pitched far down for the dissonant ring under it. Falls back to the old synthesized stab if files are missing.
const STING_LAYERS := [
	["res://assets/audio/sfx/impacts/impactPunch_heavy_00%d.ogg", 0.62, "punch", 0.0],
	["res://assets/audio/sfx/impacts/impactMetal_heavy_00%d.ogg", 0.42, "metal", -5.0],
	["res://assets/audio/sfx/impacts/impactWood_heavy_00%d.ogg", 0.55, "wood", -3.0],
]

static func sting(host: Node, loud: float = 1.0) -> void:
	if host == null or not host.is_inside_tree():
		return
	var base_db := linear_to_db(clampf(loud * (0.5 if _reduced() else 1.0), 0.05, 1.5))
	var bus := "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	var played := false
	for layer in STING_LAYERS:
		var path := String(layer[0]) % (randi() % 5)
		if not ResourceLoader.exists(path):
			continue
		var p := AudioStreamPlayer.new()
		p.stream = load(path)
		p.bus = bus
		p.pitch_scale = float(layer[1]) * randf_range(0.97, 1.03)
		p.volume_db = base_db + AudioMix.db("sting." + String(layer[2]), float(layer[3]))
		p.finished.connect(p.queue_free)
		host.add_child(p)
		p.play()
		played = true
	if played:
		return
	var f := AudioStreamPlayer.new()
	f.stream = _make_sting()
	f.bus = bus
	f.volume_db = base_db
	f.finished.connect(f.queue_free)
	host.add_child(f)
	f.play()


static func flash(host: Node, color: Color = Color(1, 1, 1), hold: float = 0.07) -> void:
	if host == null or not host.is_inside_tree() or _reduced():
		return
	var a := _a11y()
	var alpha := 0.9
	if a != null and a.has_method("safe_flash_alpha"):
		alpha = float(a.call("safe_flash_alpha", 0.9))
	var layer := CanvasLayer.new()
	layer.layer = 96
	var r := ColorRect.new()
	r.color = Color(color.r, color.g, color.b, alpha)
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(r)
	host.add_child(layer)
	var tw := layer.create_tween()
	tw.tween_interval(hold)
	tw.tween_property(r, "color:a", 0.0, 0.35)
	tw.tween_callback(layer.queue_free)


static func shake(player: Node, strength: float = 0.05, seconds: float = 0.45) -> void:
	if player == null or _reduced():
		return
	var a := _a11y()
	if a != null and not bool(a.get("screen_shake_enabled")):
		return
	var head := player.get_node_or_null("Head") as Node3D
	if head == null:
		return
	var tw := head.create_tween()
	var steps := 9
	for i in steps:
		var k := 1.0 - float(i) / float(steps)
		tw.tween_property(head, "rotation:z", randf_range(-strength, strength) * k, seconds / steps)
	tw.tween_property(head, "rotation:z", 0.0, 0.05)


## Uncle steps into view directly behind the player (facing them), the sting hits, he vanishes after `hold` seconds.
static func uncle_behind(director: Node, player: Node3D, hold: float = 0.55) -> void:
	if director == null or player == null:
		return
	var uncle: Node3D = director.get("uncle_actor")
	if uncle == null or not is_instance_valid(uncle):
		return
	var back := player.global_transform.basis.z   # +Z is behind the player
	back.y = 0.0
	back = back.normalized()
	var pos := player.global_position + back * 1.5
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 1.0, 0), pos + Vector3(0, -2.0, 0), 1)
	var h := space.intersect_ray(q)
	if not h.is_empty():
		pos.y = float(h["position"].y)
	var was_visible := uncle.visible
	var previous_transform := uncle.global_transform
	preload("res://scripts/characters/character_appearance.gd").apply(uncle, "res://assets/characters/Uncle_Nadeem_monster_baked.png")
	uncle.global_position = pos
	var to_player := player.global_position - pos
	# rig faces +X at yaw 0 (see story_quest_director): yaw = atan2(-dz, dx) maps +X onto the direction to the player
	uncle.rotation.y = atan2(-to_player.z, to_player.x)
	uncle.visible = true
	director.get_tree().create_timer(hold).timeout.connect(func() -> void:
		if is_instance_valid(uncle):
			uncle.visible = was_visible)
	# Restore the actor after the apparition, including its position.
	director.get_tree().create_timer(hold + 0.02).timeout.connect(func() -> void:
		if is_instance_valid(uncle):
			uncle.global_transform = previous_transform
			preload("res://scripts/characters/character_appearance.gd").apply(uncle, "res://assets/characters/Uncle_Nadeem_baked.png"))


static func full(director: Node, player: Node3D) -> void:
	sting(director, 1.0)
	flash(director, Color(0.9, 0.9, 0.95))
	shake(player, 0.06, 0.5)
	uncle_behind(director, player)
