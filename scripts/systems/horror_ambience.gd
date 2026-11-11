extends Node
## HorrorAmbience: the "house is alive" layer from the blackout onwards (Granny-style). Distant, positional, muffled one-shots around
## the player: dogs barking somewhere in the colony, iron clanging, slow footsteps above / behind a wall, creaks, a drip, a distant
## bang. Quiet stretches between events matter as much as the events; the rate follows A11y.horror_intensity and backs off while
## the Uncle is chasing (the chase already has its own audio).

const STREAMS := {
	"dog": ["res://assets/audio/amb_dog_bark.tres", "res://assets/audio/amb_dog_bark_far.tres"],
	"iron": ["res://assets/audio/sfx/metal_clank.tres", "res://assets/audio/sfx/metal_ring.tres", "res://assets/audio/sfx/metal_scrape.tres"],
	"step": ["res://assets/audio/footstep_wood.tres", "res://assets/audio/footstep_b.tres"],
	"creak": ["res://assets/audio/amb_wood_creak.tres", "res://assets/audio/sfx/wood_floor.tres", "res://assets/audio/amb_furniture_settle.tres"],
	"bang": ["res://assets/audio/sfx/wood_door.tres", "res://assets/audio/sfx/wood_furniture.tres"],
}

var player: Node3D = null
var director: Node = null
var _t: Dictionary = {"dog": 12.0, "iron": 30.0, "step": 22.0, "creak": 14.0, "bang": 55.0}
var _cache: Dictionary = {}
var _steps_left: int = 0
var _step_pos: Vector3 = Vector3.ZERO
var _step_t: float = 0.0
var active: bool = true


func setup(p: Node3D, d: Node) -> void:
	player = p
	director = d
	name = "HorrorAmbience"


func _intensity() -> float:
	var a := get_node_or_null("/root/A11y")
	var h := 0.5
	if a != null and a.get("horror_intensity") != null:
		h = float(a.get("horror_intensity"))
	return clampf(0.35 + h * 1.3, 0.2, 1.7)   # 0.35..1.7 events-rate multiplier


func _load(kind: String) -> AudioStream:
	var list: Array = STREAMS[kind]
	var path: String = list[randi() % list.size()]
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _cache[path]


## One positional, low-passed one-shot at `pos`.
func _play_at(kind: String, pos: Vector3, db: float, cutoff: float = 2600.0, pitch: float = 1.0) -> void:
	var st := _load(kind)
	if st == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = st
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 6.0
	p.max_distance = 60.0
	p.attenuation_filter_cutoff_hz = cutoff
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = pos
	p.play()


func _ring_pos(min_r: float, max_r: float, y_off: float = 0.0) -> Vector3:
	var a := randf() * TAU
	var r := randf_range(min_r, max_r)
	return player.global_position + Vector3(cos(a) * r, y_off, sin(a) * r)


func _process(delta: float) -> void:
	if not active or player == null or not is_instance_valid(player):
		return
	if _steps_left > 0:
		_step_t -= delta
		if _step_t <= 0.0:
			_play_at("step", _step_pos, -4.0, 1800.0, randf_range(0.9, 1.05))
			_step_pos += Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5))
			_steps_left -= 1
			_step_t = randf_range(0.5, 0.75)
	var chasing := false
	for g in get_tree().get_nodes_in_group("guest"):
		if "state" in g and int(g.get("state")) == 2:
			chasing = true
	var k := _intensity() * (0.25 if chasing else 1.0)
	for kind in _t.keys():
		_t[kind] -= delta * k
		if _t[kind] <= 0.0:
			_fire(kind)
			_t[kind] = _next(kind)


func _next(kind: String) -> float:
	match kind:
		"dog": return randf_range(55.0, 130.0)     # sparse on purpose: quiet stretches carry the tension, events must not become noise
		"iron": return randf_range(75.0, 170.0)
		"step": return randf_range(70.0, 150.0)
		"creak": return randf_range(35.0, 80.0)
		_: return randf_range(130.0, 260.0)


func _fire(kind: String) -> void:
	match kind:
		"dog":
			# outside, far: each stream already holds a volley of three barks, from one fixed direction
			_play_at("dog", _ring_pos(28.0, 55.0), -8.0, 2200.0, randf_range(0.88, 1.12))
		"iron":
			_play_at("iron", _ring_pos(9.0, 20.0, randf_range(-0.5, 2.5)), -8.0, 3200.0, randf_range(0.8, 1.1))
		"step":
			# slow footsteps above or in the next room (only when something is plausibly walking: always a little too close)
			_step_pos = _ring_pos(6.0, 11.0, 3.0)
			_steps_left = randi_range(4, 9)
			_step_t = 0.1
		"creak":
			_play_at("creak", _ring_pos(4.0, 12.0, randf_range(0.0, 3.0)), -7.0, 3000.0, randf_range(0.85, 1.1))
		"bang":
			_play_at("bang", _ring_pos(10.0, 22.0, randf_range(0.0, 3.0)), -4.0, 1800.0, randf_range(0.7, 0.95))
