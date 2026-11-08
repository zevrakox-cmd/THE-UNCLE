extends Node

func _ready() -> void:
	print("--- CAPTURE HOUSE SPAWN ---")
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	var house = house_scene.instantiate()
	add_child(house)

	for i in range(30):
		await get_tree().process_frame

	var vp := get_viewport()
	if vp:
		var img := vp.get_texture().get_image()
		if img:
			img.save_png("res://evidence/baseline/house_player_spawn.png")
			print("Saved house_player_spawn.png!")
	get_tree().quit(0)
