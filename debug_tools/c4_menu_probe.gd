extends Node
func _ready() -> void:
	var m = (load("res://scenes/ui/main_menu.tscn") as PackedScene).instantiate()
	add_child(m)
	get_tree().current_scene = m
	for i in 60: await get_tree().process_frame
	for b in m.find_children("*", "Button", true, false):
		print("BTN ", b.name, " text=[", b.text, "] visible=", b.is_visible_in_tree(), " disabled=", b.disabled)
	get_tree().quit()
