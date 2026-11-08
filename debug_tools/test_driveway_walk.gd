extends Node3D

var player: CharacterBody3D = null
var target := Vector3(2.49, 0.58, 2.0)
var elapsed: float = 0.0

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)
	player = house.get_node_or_null("Player") as CharacterBody3D
	if player:
		player.global_position = Vector3(5.6, 0.45, 22.0)
		print("Spawned player at: ", player.global_position)

func _physics_process(delta: float) -> void:
	if player == null:
		return
	elapsed += delta
	var dist = player.global_position.distance_to(target)
	if dist < 0.8 or elapsed > 7.0:
		print("Test finished at elapsed=%f pos=%s (dist to target=%f)" % [elapsed, player.global_position, dist])
		get_tree().quit(0)
		return
	var dir = (target - player.global_position).normalized()
	player.velocity = Vector3(dir.x * 4.0, -9.8 * delta, dir.z * 4.0)
	player.move_and_slide()
