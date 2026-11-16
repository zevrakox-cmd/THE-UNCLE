extends Node3D
## C.4: lightweight hiding spot for the story (upstairs hall closet).
## Joins the "hiding_spot" group so the Guest's existing hide-spot search/patience logic can find it, exposes
## is_player_inside() like the legacy HidingSpot, and sets player.hidden_in_spot so the Guest's sight test fails.
## The player is NOT teleported: the body stays where it was and is frozen at a low, shadowed eye height.

var player: Node = null
var inside: bool = false
## Where a searching Guest stands to open the closet (set by the director from a verified standable point).
var search_point: Vector3 = Vector3.ZERO
## Step into the closet (the spot's own position, facing out to search_point) and back out again, instead of
## freezing where you stood (playtest 16 Nov: "hide in closet" just stood you in place).
var move_inside: bool = false
var _came_from: Vector3 = Vector3.INF
var _move_tween: Tween = null
var exit_prompt: String = "Exit Closet"
var enter_prompt: String = "Hide in Closet"
var eye_height: float = 1.0      # seated eye height inside the spot (under a bed: lying flat, ~0.25 m)
var _veil: ColorRect = null
signal hidden_changed(is_hidden: bool)


func _ready() -> void:
	add_to_group("hiding_spot")


func is_player_inside() -> bool:
	return inside


func get_search_point() -> Vector3:
	return search_point if search_point != Vector3.ZERO else global_position


func toggle(p: Node) -> void:
	if inside:
		exit_hide()
	else:
		enter_hide(p)


func enter_hide(p: Node) -> void:
	if inside or p == null:
		return
	player = p
	inside = true
	player.set("hidden_in_spot", true)
	if player.has_method("set_seated"):
		player.call("set_seated", true, eye_height)
	if move_inside and player is Node3D:
		var body := player as Node3D
		_came_from = body.global_position
		var out := get_search_point() - global_position
		out.y = 0.0
		var yaw := atan2(-out.x, -out.z) if out.length() > 0.05 else body.rotation.y   # -Z forward faces the way out
		# a little deeper than the centre, away from the door: at the centre the camera's near plane poked through the
		# closet front into the furniture beside it (Argon 020139)
		var deeper := -out.normalized() * 0.12 if out.length() > 0.05 else Vector3.ZERO
		_tween_body(body, Vector3(global_position.x + deeper.x, body.global_position.y, global_position.z + deeper.z), yaw, 0.55)
	_show_veil(true)
	# Tell every Guest whether it watched the player conceal themselves (a valid reason to wait outside).
	for g in get_tree().get_nodes_in_group("guest"):
		if g.has_method("on_player_hide_started"):
			g.call("on_player_hide_started", self)
	hidden_changed.emit(true)


func exit_hide() -> void:
	if not inside:
		return
	inside = false
	if player != null and is_instance_valid(player):
		player.set("hidden_in_spot", false)
		if move_inside and player is Node3D and _came_from != Vector3.INF:
			var body := player as Node3D
			var back := get_search_point()
			_tween_body(body, Vector3(back.x, body.global_position.y, back.z), body.rotation.y, 0.45)
			_came_from = Vector3.INF
		if player.has_method("set_seated"):
			player.call("set_seated", false)
	_show_veil(false)
	hidden_changed.emit(false)


## Called by the Guest when it opens the closet and finds the player inside.
func reveal_player() -> void:
	exit_hide()


func _show_veil(on: bool) -> void:
	if on:
		if _veil == null:
			var layer := CanvasLayer.new()
			layer.layer = 40
			_veil = ColorRect.new()
			_veil.color = Color(0, 0, 0, 0.0)
			_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
			layer.add_child(_veil)
			add_child(layer)
		create_tween().tween_property(_veil, "color:a", 0.55, 0.4)
	elif _veil != null:
		create_tween().tween_property(_veil, "color:a", 0.0, 0.3)



## Glide the (frozen) body to `to` and turn it to `yaw`: a step in / out of the closet.
func _tween_body(body: Node3D, to: Vector3, yaw: float, seconds: float) -> void:
	if _move_tween != null and _move_tween.is_valid():
		_move_tween.kill()
	_move_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_move_tween.tween_property(body, "global_position", to, seconds)
	var end_yaw := body.rotation.y + wrapf(yaw - body.rotation.y, -PI, PI)
	_move_tween.tween_property(body, "rotation:y", end_yaw, seconds)
	if "_seated_yaw" in body:
		body.set("_seated_yaw", end_yaw)   # the seated look limit is centred on the way out
