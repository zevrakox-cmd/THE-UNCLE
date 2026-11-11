extends Node3D
## C.4: lightweight hiding spot for the story (upstairs hall closet).
## Joins the "hiding_spot" group so the Guest's existing hide-spot search/patience logic can find it, exposes
## is_player_inside() like the legacy HidingSpot, and sets player.hidden_in_spot so the Guest's sight test fails.
## The player is NOT teleported: the body stays where it was and is frozen at a low, shadowed eye height.

var player: Node = null
var inside: bool = false
## Where a searching Guest stands to open the closet (set by the director from a verified standable point).
var search_point: Vector3 = Vector3.ZERO
var exit_prompt: String = "Exit Closet"
var enter_prompt: String = "Hide in Closet"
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
		player.call("set_seated", true, 1.0)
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
