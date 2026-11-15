extends Node3D
## Positional footsteps for a walking character (Uncle, the officer, the stalker). Fires one recorded step
## (Kenney Impact Sounds, CC0) every `stride` metres the parent actually travels on the ground, so steps stay locked
## to the movement and stop the moment the character stops. Surface: concrete below y -1 (cellar), grass when the
## character is outside under open sky, otherwise wood.
##   var fs := ActorFootsteps.new(); actor.add_child(fs)

const AudioMix := preload("res://scripts/audio/audio_mix.gd")
const STEP := "res://assets/audio/sfx/footsteps/footstep_%s_%03d.ogg"

@export var stride: float = 0.78        # metres per step at a walk (adult NPC)
@export var volume_db: float = -9.0
@export var max_distance: float = 24.0

var _player: AudioStreamPlayer3D
var _last: Vector3 = Vector3.INF
var _acc := 0.0
var _take := -1
var _cache: Dictionary = {}


func _ready() -> void:
	name = "ActorFootsteps"
	_player = AudioStreamPlayer3D.new()
	_player.bus = "SFX"
	_player.unit_size = 2.5
	_player.max_distance = max_distance
	add_child(_player)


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
		_acc = 0.0   # teleported (a cut), not walked
		return
	_acc += moved
	if _acc >= stride:
		_acc -= stride
		_step(p)


func _surface(p: Vector3) -> String:
	if p.y < -1.0:
		return "concrete"
	if not is_inside_tree() or get_world_3d() == null or get_world_3d().direct_space_state == null:
		return "wood"
	var from := p + Vector3(0, 1.8, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 8.0, 0), 1)
	return "grass" if get_world_3d().direct_space_state.intersect_ray(q).is_empty() else "wood"


func _step(p: Vector3) -> void:
	var take := randi() % 5
	if take == _take:
		take = (take + 1 + randi() % 4) % 5
	_take = take
	var surface: String = _surface(p)
	var path: String = ("res://assets/audio/real/horror/actor_boot_%d.ogg" % take) if surface == "wood" else (STEP % [surface, take])
	if not _cache.has(path):
		_cache[path] = load(path) if ResourceLoader.exists(path) else null
	if _cache[path] == null:
		return
	_player.stream = _cache[path]
	_player.volume_db = AudioMix.db("footsteps.actor", volume_db)
	_player.pitch_scale = randf_range(0.95, 1.05)
	_player.play()
