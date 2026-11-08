extends SceneTree

## Temporary diagnostic: keep the built house alive long enough for deferred
## visual systems to run, so a one-shot assignment error surfaces with its
## backtrace instead of being lost when the tree exits early.

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed := load("res://scenes/environment/house.tscn") as PackedScene
	root.add_child(packed.instantiate())
	for frame in 600:
		await process_frame
	print("DIAG: house survived 600 frames")
	quit(0)
