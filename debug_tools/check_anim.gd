extends SceneTree
func _initialize() -> void:
	var s = load('res://assets/animations/guest_idle.glb').instantiate()
	var ap = s.find_child('AnimationPlayer', true, false)
	var f = FileAccess.open('res://debug_tools/anim_out.txt', FileAccess.WRITE)
	if ap:
		f.store_string(str(ap.get_animation_list()))
	else:
		f.store_string('NO AP')
	f.close()
	quit(0)
