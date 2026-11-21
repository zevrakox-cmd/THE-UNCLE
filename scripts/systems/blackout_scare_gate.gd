extends RefCounted

const SAFE_DISTANCE := 9.0


static func allows(director: Node, inside_wardrobe := false) -> bool:
	var player := director.get("player") as Node3D
	if not is_instance_valid(player) or not bool(Engine.get_meta("blackout_active", false)):
		return false
	if A11y.reduce_jump_scares or player.get_tree().paused or Game.is_ui_open():
		return false
	if bool(player.get("cine_lock")) or bool(director.get("_catch_active")) or bool(director.get("game_ended")):
		return false
	if not inside_wardrobe and (bool(player.get("hidden_in_spot")) or bool(player.get("seated"))):
		return false
	if _near(director.get("uncle_actor") as Node3D, player):
		return false
	for guest in player.get_tree().get_nodes_in_group("guest"):
		if _near(guest as Node3D, player):
			return false
	return true


static func _near(actor: Node3D, player: Node3D) -> bool:
	return is_instance_valid(actor) and actor.is_visible_in_tree() and actor.global_position.distance_squared_to(player.global_position) < SAFE_DISTANCE * SAFE_DISTANCE
