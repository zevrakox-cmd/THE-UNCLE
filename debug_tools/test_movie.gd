extends SceneTree

var frames: int = 0

func _init() -> void:
	print("Test movie runner starting...")

func _process(_delta: float) -> bool:
	frames += 1
	if frames > 45:
		print("Recorded 45 frames, quitting.")
		quit(0)
		return true
	return false
