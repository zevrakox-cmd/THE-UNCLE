extends Node
# Renders stills of the isolated probe clips so the retarget can be judged by eye
# instead of inferred from matrices. Separate project, separate .godot cache; never
# touches the main game.

const TARGETS := [
	{"tag": "naive_walk_t000", "path": "res://fixed/guest_walk.glb", "t": 0.0},
	{"tag": "retarget_walk_t000", "path": "res://retarget/guest_walk.glb", "t": 0.0},
	{"tag": "naive_walk_t036", "path": "res://fixed/guest_walk.glb", "t": 0.36},
	{"tag": "retarget_walk_t036", "path": "res://retarget/guest_walk.glb", "t": 0.36},
	{"tag": "naive_walk_t072", "path": "res://fixed/guest_walk.glb", "t": 0.72},
	{"tag": "retarget_walk_t072", "path": "res://retarget/guest_walk.glb", "t": 0.72},
	{"tag": "naive_grab_t200", "path": "res://fixed/guest_grab.glb", "t": 2.0},
	{"tag": "retarget_grab_t200", "path": "res://retarget/guest_grab.glb", "t": 2.0},
	{"tag": "retarget_idle_t300", "path": "res://retarget/guest_idle.glb", "t": 3.0},
	{"tag": "retarget_chase_t100", "path": "res://retarget/guest_chase.glb", "t": 1.0},
]

var _cam: Camera3D = null
var _root: Node = null


func _setup_world() -> void:
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.85, 0.92)
	env.ambient_light_energy = 0.85
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52.0, 34.0, 0.0)
	light.light_energy = 0.95
	add_child(light)

	_cam = Camera3D.new()
	_cam.fov = 48.0
	_cam.position = Vector3(1.75, 1.30, 1.75)
	add_child(_cam)
	_cam.look_at(Vector3(0.0, 0.95, 0.0), Vector3(0.0, 1.0, 0.0))
	_cam.current = true


func _ready() -> void:
	print("RENDER_PROBE start")
	_setup_world()
	_run()


func _find(node: Node, klass: String, out: Array) -> void:
	if node.is_class(klass):
		out.append(node)
	for c in node.get_children():
		_find(c, klass, out)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	for item in TARGETS:
		if _root != null:
			_root.queue_free()
			_root = null
			await get_tree().process_frame
		var ps: PackedScene = load(item["path"])
		_root = ps.instantiate()
		add_child(_root)
		var players: Array = []
		_find(_root, "AnimationPlayer", players)
		var skels: Array = []
		_find(_root, "Skeleton3D", skels)
		if players.is_empty() or skels.is_empty():
			print("  SKIP no player/skeleton: ", item["tag"])
			continue
		var ap: AnimationPlayer = players[0]
		var cn: String = ap.get_animation_list()[0]
		ap.play(cn)
		ap.seek(item["t"], true)
		var sk: Skeleton3D = skels[0]
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var out := "res://shots/%s.png" % item["tag"]
		var img := _cam.get_viewport().get_texture().get_image()
		var err := img.save_png(out)
		var hips := sk.find_bone("mixamorig_Hips")
		var la := sk.find_bone("mixamorig_LeftArm")
		var ra := sk.find_bone("mixamorig_RightArm")
		print("  %s err=%s hips=%s LeftArm=%s RightArm=%s" % [
			item["tag"], err,
			sk.get_bone_global_pose(hips).origin,
			sk.get_bone_global_pose(la).origin,
			sk.get_bone_global_pose(ra).origin])
	_dir_changed()
	print("RENDER_PROBE_DONE")
	get_tree().quit()


func _dir_changed() -> void:
	var d := DirAccess.open("res://shots")
	if d:
		for f in d.get_files():
			print("  shot: ", f)
