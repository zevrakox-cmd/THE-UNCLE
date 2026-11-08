extends Node

## Easter Egg #6 — Walk backwards for one minute
## Trigger: The player holds the "back" movement key (S / down) for a total
##          of 60 real seconds while moving. Crouched backwards still counts.
## Reward:  A Guest silhouette (procedurally drawn ColorRect) flashes in
##          behind the player for half a second.

# Manager reference (set by easter_egg_manager._ready()).
var manager: Node = null

# Seconds spent moving backwards.
var _backwards_seconds: float = 0.0
const REQUIRED_SECONDS := 60.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)


func _process(delta: float) -> void:
	if Game == null or Game.player == null:
		return
	var p: CharacterBody3D = Game.player
	# The player's movement vector (local): -Z forward, +Z backward.
	var input_dir: Vector2 = Vector2.ZERO
	# Use Input directly to detect held keys without coupling to controller.
	var left: float = Input.get_action_strength("ui_left")
	var right: float = Input.get_action_strength("ui_right")
	var up: float = Input.get_action_strength("ui_up")
	var down: float = Input.get_action_strength("ui_down")
	input_dir.x = right - left
	input_dir.y = up - down
	# If the player is moving forward, reset the counter.
	if input_dir.y > 0.1:
		_backwards_seconds = maxf(0.0, _backwards_seconds - delta * 1.5)
		return
	# If standing still, don't accumulate.
	if input_dir.length() < 0.1:
		return
	# Backwards means the stick/key is pushing toward the camera (down/S).
	if input_dir.y < -0.1:
		var moving: float = float(p.velocity.length())
		if moving > 0.3:
			_backwards_seconds += delta
			if _backwards_seconds >= REQUIRED_SECONDS:
				_backwards_seconds = 0.0
				_unlock()


func _unlock() -> void:
	if manager == null:
		return
	if Game and Game.has_method("show_message"):
		Game.show_message("You see him. He's been behind you the whole time.", 4.0)
	# Flash a Guest silhouette on the screen for ~0.5s.
	_show_silhouette(0.5)
	manager.notify_egg("guest_behind")
	A11y.vibrate("strong")


func _show_silhouette(duration: float) -> void:
	if Game == null or Game._ui == null:
		return
	var silhouette := ColorRect.new()
	silhouette.color = Color(0.02, 0.02, 0.02, 0.85)
	silhouette.set_anchors_preset(Control.PRESET_CENTER)
	silhouette.offset_left = -90.0
	silhouette.offset_right = 90.0
	silhouette.offset_top = -160.0
	silhouette.offset_bottom = 160.0
	silhouette.modulate.a = 0.0
	silhouette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Game._ui.add_child(silhouette)
	# Eyes: two tiny dim dots inside the silhouette.
	var eye_l := ColorRect.new()
	eye_l.color = Color(0.85, 0.78, 0.55, 0.9)
	eye_l.size = Vector2(4, 4)
	eye_l.position = Vector2(-30, -60)
	eye_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	silhouette.add_child(eye_l)
	var eye_r := ColorRect.new()
	eye_r.color = Color(0.85, 0.78, 0.55, 0.9)
	eye_r.size = Vector2(4, 4)
	eye_r.position = Vector2(26, -60)
	eye_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	silhouette.add_child(eye_r)
	var tw := create_tween()
	tw.tween_property(silhouette, "modulate:a", 1.0, 0.15)
	tw.tween_interval(duration)
	tw.tween_property(silhouette, "modulate:a", 0.0, 0.2)
	var cb := func() -> void:
		if is_instance_valid(silhouette):
			silhouette.queue_free()
	tw.tween_callback(cb)