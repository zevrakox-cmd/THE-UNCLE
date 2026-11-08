extends SceneTree
## Read-only probe: loads the menu Uncle model and prints anims, skeleton, AABB.
func _init() -> void:
	var ps := load("res://assets/animations/guest_idle.glb") as PackedScene
	if ps == null:
		print("PROBE: load failed"); quit(); return
	var r := ps.instantiate()
	for ap in r.find_children("*", "AnimationPlayer", true, false):
		print("PROBE anim player ", ap.get_path(), " anims=", ap.get_animation_list())
	for sk in r.find_children("*", "Skeleton3D", true, false):
		print("PROBE skeleton ", sk.name, " bones=", sk.get_bone_count())
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		print("PROBE mesh ", mi.name, " aabb=", mi.get_aabb(), " skin=", mi.skin != null)
	var src := FileAccess.get_file_as_string("res://scenes/ui/main_menu.gd")
	for l in src.split("\n"):
		if l.begins_with("const UNCLE") or l.contains("Camera3D.new") or l.contains("_cam.position") or l.contains("look_at("):
			print("PROBE src ", l.strip_edges())
	r.free()
	quit()
