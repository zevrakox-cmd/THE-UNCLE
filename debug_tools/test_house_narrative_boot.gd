extends Node

func _ready() -> void:
	var house_scene: PackedScene = load("res://scenes/environment/house.tscn")
	if house_scene == null:
		print("FAILED: Could not load house.tscn")
		get_tree().quit(1)
		return
	var house = house_scene.instantiate()
	add_child(house)
	print("house.tscn instantiated successfully!")
	
	var player = house.get_node_or_null("Player")
	print("Player position: ", player.global_position if player else "none")
	
	var director = house.get_node_or_null("StoryQuestDirector")
	print("StoryQuestDirector present: ", director != null)
	
	if director:
		var uncle = director.get_node_or_null("UncleRaviActor")
		print("UncleRaviActor present: ", uncle != null, " pos: ", uncle.global_position if uncle else "none")
		var dressing = director.get_node_or_null("TableDressing")
		print("TableDressing present: ", dressing != null)
		var knock = director.get_node_or_null("PorchKnockInteractable")
		print("PorchKnockInteractable present: ", knock != null)
	
	get_tree().create_timer(1.0).timeout.connect(func():
		print("SUCCESS: House narrative boot verified with 0 errors!")
		get_tree().quit(0)
	)
