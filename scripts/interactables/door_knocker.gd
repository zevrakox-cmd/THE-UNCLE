extends Interactable

## Front-door knocker — "Knock" prompt. Forwards to the front door's
## existing knocking pathway if it can find one, otherwise fires its own
## bounce + knock sequence (so the player gets *some* response even if the
## front door's cutscene flow is still loading).

func _ready() -> void:
	super._ready()
	add_to_group("door_knocker")
	prompt = "Knock"

func interact() -> void:
	Game.show_message("*knock knock*", 1.4)
	Game.emit_noise(global_position, 0.3)
	# Try to find an existing door in the scene that owns the knock pathway.
	var door := get_tree().get_first_node_in_group("door")
	if door != null and door.has_method("_do_knock_sequence"):
		door.call("_do_knock_sequence")
		return
	# Fallback: small bounce animation on the knocker itself so the player
	# still sees a feedback beat even when no scripted door is around.
	_animate_bounce()

func _animate_bounce() -> void:
	# Tiny rotation tween so the player sees the knocker shudder.
	var tw := create_tween()
	tw.tween_property(self, "rotation:z", deg_to_rad(4.0), 0.10)
	tw.tween_property(self, "rotation:z", deg_to_rad(-4.0), 0.12)
	tw.tween_property(self, "rotation:z", 0.0, 0.10)