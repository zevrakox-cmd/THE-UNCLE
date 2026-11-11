@tool
extends SceneTree

func _init() -> void:
	var path := "res://assets/raw_animations/Breathing_Idle.fbx"
	var scene: PackedScene = load(path)
	print("Breathing_Idle loaded: ", scene)
	if scene:
		var inst: Node = scene.instantiate()
		for a in inst.find_children("*", "AnimationPlayer", true, false):
			var ap: AnimationPlayer = a
			print("AnimationPlayer found in FBX: ", ap.get_animation_list())
			for anim_name in ap.get_animation_list():
				var anim: Animation = ap.get_animation(anim_name)
				print("Anim: ", anim_name, " length=", anim.length, " track_count=", anim.get_track_count())
				for t in range(min(5, anim.get_track_count())):
					print("  track ", t, ": ", anim.track_get_path(t), " type=", anim.track_get_type(t))
		inst.free()
	quit(0)
