extends Node3D
const OUT := "res://evidence/codex_2026_11_11/"

func _ready() -> void:
	Game.selected_difficulty = "practice"
	var house := (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(house)
	await get_tree().create_timer(4).timeout
	var d := house.get_node("StoryQuestDirector")
	d.call("_sit_uncle_at_table")
	var player := house.get_node("Player")
	player.set_physics_process(false)
	var face := d.get("_uncle_face") as Node
	var sk := d.get("_uncle_skeleton") as Skeleton3D
	var camera := Camera3D.new()
	house.add_child(camera)
	camera.fov = 35
	for mode: String in ["shadow","no_shadow","unshaded"]:
		if mode == "no_shadow":
			for light: Light3D in house.find_children("*","Light3D",true,false): light.shadow_enabled = false
		if mode == "unshaded":
			var actor := d.get("uncle_actor") as Node
			for mi: MeshInstance3D in actor.find_children("*","MeshInstance3D",true,false):
				if mi.skin == null: continue
				for surface in mi.mesh.get_surface_count():
					var mat := mi.get_active_material(surface).duplicate() as StandardMaterial3D
					mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					mi.set_surface_override_material(surface,mat)
		for jaw: float in [0.0,.85]:
			face.set("debug_open",jaw)
			await get_tree().create_timer(.6).timeout
			var head := sk.global_transform*sk.get_bone_global_pose(sk.find_bone("mixamorig_Head")).origin
			var target := head+Vector3(0,.07,0)
			camera.look_at_from_position(target+Vector3(.65,.02,0),target)
			camera.make_current()
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OUT+"dinner_face_%s_%d.png" % [mode,int(jaw*100)])
	print("[DINNER-FACE] captured closed/speaking jaw under actual lights, without shadows, and unshaded")
	house.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
