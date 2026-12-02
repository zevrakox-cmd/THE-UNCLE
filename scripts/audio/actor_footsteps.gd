extends Node3D
## Positional footsteps for a walking character (Chachu/Uncle, Sub-Inspector Farhan Ali, the stalker).
## Fires one recorded step every `stride` metres the parent actually travels on the ground.
## Part 4 enhancements:
##   - Chachu uses heavy 60-year-old leather shoe takes on wood, tile, stone, gravel,
##     plus dragging steps in his monster form.
##   - Reads Engine.get_meta("hunter_menace", 0.0) (0..100) to raise step volume up to +4 dB
##     and shorten the step interval (stride) by up to 15%.

const AudioMix := preload("res://scripts/audio/audio_mix.gd")
const STEP_LEGACY := "res://assets/audio/sfx/footsteps/footstep_%s_%03d.ogg"
const CHACHA_STEP := "res://assets/audio/footsteps/chacha/%s/step_%02d.ogg"

@export var stride: float = 0.84        # slower, heavier adult walk stride
@export var volume_db: float = -9.0
@export var max_distance: float = 26.0
@export var bus_name: StringName = &"SFX"   # GuestSFX for Guest steps (skips the dialogue SFX duck)
@export var guest_mode: bool = false        # Guest: recorded legacy takes, no menace scaling, own bus

var _player: AudioStreamPlayer3D
var _last: Vector3 = Vector3.INF
var _acc := 0.0
var _take := -1
var _cache: Dictionary = {}


func _ready() -> void:
	if not guest_mode:
		name = "ActorFootsteps"
	_player = AudioStreamPlayer3D.new()
	_player.bus = String(bus_name)
	_player.unit_size = 2.6
	_player.max_distance = max_distance
	_player.attenuation_filter_cutoff_hz = 4500.0
	add_child(_player)


## Turns an existing step player into the Guest's (P1-09): legacy takes, its own bus, no double steps.
func configure_guest(bus: StringName, new_stride: float, new_volume_db: float) -> void:
	guest_mode = true
	bus_name = bus
	stride = new_stride
	volume_db = new_volume_db
	if _player != null:
		_player.bus = String(bus)


func _physics_process(_delta: float) -> void:
	var host := get_parent() as Node3D
	if host == null or not host.is_visible_in_tree():
		_last = Vector3.INF
		return
	var p := host.global_position
	if _last == Vector3.INF:
		_last = p
		return
	var moved := Vector2(p.x - _last.x, p.z - _last.z).length()
	_last = p
	if moved > 1.5:
		_acc = 0.0
		return
	_acc += moved
	var m01: float = _menace_norm(host)
	var eff_stride: float = stride * lerpf(1.0, 0.85, m01)
	if _acc >= eff_stride:
		_acc -= eff_stride
		_step(host, p, m01)


func _menace_norm(host: Node3D) -> float:
	if not _is_chacha(host):
		return 0.0
	var menace: float = clampf(float(Engine.get_meta("hunter_menace", 0.0)), 0.0, 100.0)
	return menace / 100.0


func _is_chacha(host: Node3D) -> bool:
	if guest_mode:
		return false
	var nm: String = String(host.name).to_lower()
	return not nm.contains("officer") and not nm.contains("farhan") and not nm.contains("police")


func _is_monster_form(host: Node3D, p: Vector3) -> bool:
	if bool(host.get_meta("monster_form", false)):
		return true
	var st_val: Variant = host.get("state")
	if p.x > 200.0 and st_val != null and int(st_val) == 2:
		return true
	return false


func _surface(p: Vector3) -> String:
	if p.y < -1.0:
		return "stone"
	if not is_inside_tree() or get_world_3d() == null or get_world_3d().direct_space_state == null:
		return "wood"
	var from := p + Vector3(0, 1.8, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 8.0, 0), 1)
	if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return "gravel"
	# Check floor name under actor for tile (kitchen/bathroom) vs wood
	var dq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p - Vector3(0, 0.6, 0), 1)
	var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(dq)
	if not h.is_empty():
		var col: Object = h.get("collider")
		if col is Node:
			var nm: String = String((col as Node).name).to_lower()
			if nm.contains("tile") or nm.contains("kitchen") or nm.contains("bath"):
				return "tile"
	return "wood"


func _step(host: Node3D, p: Vector3, m01: float) -> void:
	var path: String = ""
	if _is_chacha(host):
		if _is_monster_form(host, p) and randf() < 0.45:
			var dtake: int = randi_range(1, 4)
			path = CHACHA_STEP % ["drag", dtake]
		else:
			var take: int = randi_range(1, 6)
			if take == _take:
				take = (take % 6) + 1
			_take = take
			var surf: String = _surface(p)
			path = CHACHA_STEP % [surf, take]
	else:
		var take2: int = randi() % 5
		if take2 == _take:
			take2 = (take2 + 1 + randi() % 4) % 5
		_take = take2
		var surf2: String = _surface(p)
		var leg_surf: String = "concrete" if surf2 in ["stone", "tile"] else ("grass" if surf2 == "gravel" else "wood")
		path = STEP_LEGACY % [leg_surf, take2]

	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	if _cache[path] == null:
		return
	_player.stream = _cache[path]
	_player.volume_db = AudioMix.db("footsteps.actor", volume_db) + lerpf(0.0, 4.0, m01)
	_player.pitch_scale = randf_range(0.94, 1.03)
	_player.play()
