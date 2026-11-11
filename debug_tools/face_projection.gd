extends Node3D
## Offline texture fit tool. Captures an orthographic reference of each actual
## skinned head and its UV triangles for a seamless frontal texture bake.
const OUT := "res://evidence/codex_2026_11_11/"
const Officer := preload("res://scripts/characters/officer_actor.gd")
const MODELS := {"officer": "res://assets/characters/police/Character_17_Police.fbx", "player": "res://assets/characters/aarav/Character_12.fbx", "uncle": "res://assets/animations/guest_idle.glb"}
var camera: Camera3D

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.18, 0.18, 0.18)
	env.environment = e
	add_child(env)
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	camera.near = 0.01
	add_child(camera)
	for kind: String in MODELS:
		await capture(kind)
	get_tree().quit()

func capture(kind: String) -> void:
	var target := (load(MODELS[kind]) as PackedScene).instantiate() as Node3D
	add_child(target)
	var sk := target.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var ap := target.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var lib := AnimationLibrary.new()
	lib.add_animation("reference", Officer.stand_clip(String(target.get_path_to(sk)), kind == "uncle"))
	for key in ap.get_animation_library_list():
		ap.remove_animation_library(key)
	ap.add_animation_library("", lib)
	ap.play("reference")
	ap.advance(0)
	sk.force_update_all_bone_transforms()
	var head := sk.find_bone("mixamorig_Head")
	var points: Array[Vector3] = []
	var surfaces: Array = []
	for node in target.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.skin == null:
			continue
		for surf in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(surf).duplicate() as StandardMaterial3D
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mi.set_surface_override_material(surf, mat)
			var a := mi.mesh.surface_get_arrays(surf)
			var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var geometry: Array = []
			var influences: int = bones.size() / verts.size()
			for v in verts.size():
				var pos := Vector3.ZERO
				var normal := Vector3.ZERO
				var head_weight := 0.0
				for k in influences:
					var bind := bones[v * influences + k]
					var bone := sk.find_bone(mi.skin.get_bind_name(bind)) if mi.skin.get_bind_name(bind) != &"" else mi.skin.get_bind_bone(bind)
					var w := weights[v * influences + k]
					var xf := sk.global_transform * sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(bind)
					pos += xf * verts[v] * w
					normal += xf.basis * normals[v] * w
					if bone == head:
						head_weight += w
				geometry.append({"p": pos, "n": normal.normalized(), "uv": uv[v], "h": head_weight})
				if head_weight > 0.5:
					points.append(pos)
			surfaces.append({"geometry": geometry, "indices": indices})
	var bounds := AABB(points[0], Vector3.ZERO)
	for p in points:
		bounds = bounds.expand(p)
	camera.size = maxf(bounds.size.y, bounds.size.z) * 1.18
	var center := bounds.get_center()
	camera.look_at_from_position(center + Vector3(1.0, 0, 0), center)
	for frame in 4:
		await get_tree().process_frame
	var triangles: Array = []
	var vp_size := get_viewport().get_visible_rect().size
	for surface: Dictionary in surfaces:
		var vertices: Array = surface.geometry
		var indices: PackedInt32Array = surface.indices
		for i in range(0, indices.size(), 3):
			var tri: Array = []
			for j in 3:
				var g: Dictionary = vertices[indices[i + j]]
				var screen := camera.unproject_position(g.p) / vp_size
				tri.append({"uv": [g.uv.x, g.uv.y], "screen": [screen.x, screen.y], "front": g.n.x, "head": g.h})
			if float(tri[0].head) + float(tri[1].head) + float(tri[2].head) > 1.5:
				triangles.append(tri)
	FileAccess.open(OUT + "face_projection_" + kind + ".json", FileAccess.WRITE).store_string(JSON.stringify(triangles))
	if DisplayServer.get_name() != "headless":
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(OUT + "face_reference_" + kind + ".png"))
	print("[FACE-PROJECTION] ", kind, " head bounds=", bounds, " triangles=", triangles.size())
	target.queue_free()
	await get_tree().process_frame
