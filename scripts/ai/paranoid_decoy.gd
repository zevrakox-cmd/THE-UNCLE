extends Node3D

## ParanoidDecoy — a fleeting mimic of the Guest used by ParanoidEvents.
##
## Unlike the "real" doorway mimic (which behaves like a watcher, sits for a
## long while, plays stingers, and dissolves only when the player looks at it
## for ~1.5s), this decoy is INTENTIONALLY thin:
##
##   * It appears in a doorway or window for 1-2 seconds.
##   * It does NOT move.
##   * It does NOT play a stinger.
##   * It just stands there, facing perpendicular to the player so the
##     silhouette reads from the side.
##   * Then it vanishes.
##
## The visual ALONE is the paranoia. The real Guest might be elsewhere. The
## player is never sure.
##
## Implementation notes:
##   * Loads the Guest.tscn model only (no AI, no CharacterBody3D, no collision).
##   * Cheap: one-shot tween, then queue_free. Zero per-frame cost after spawn.
##   * No group membership: the Guest AI never sees it.
##
## Schedule from ParanoidEvents.try_spawn_decoy() — this class does not pick
## its own timing; it's the visual leaf.

const GUEST_SCENE_PATH := "res://scenes/enemy/Guest.tscn"

# Seconds this decoy stays alive before queue_free'ing. Set by the spawner
# (paranoid_events.gd) BEFORE add_child, so this script's _ready reads the
# caller-supplied value.
@export var lifetime: float = 1.5

var _model: Node3D = null

func _ready() -> void:
	# Load Guest scene and pull only the visible Model subtree (drop the
	# CharacterBody3D + AI). We do NOT add the decoy to group "guest" so the
	# Guest's own AI never mistakes it for the real one.
	var packed: PackedScene = load(GUEST_SCENE_PATH) as PackedScene
	if packed == null:
		queue_free()
		return
	var guest_root: Node = packed.instantiate()
	if guest_root == null:
		queue_free()
		return
	var model_node: Node = guest_root.get_node_or_null("Model")
	if model_node:
		guest_root.remove_child(model_node)
		add_child(model_node)
		_model = model_node
		# Slightly darken / lower alpha so it reads as a half-glimpsed shape
		# rather than the crisp real Guest.
		if _model is Node3D:
			(_model as Node3D).modulate = Color(0.78, 0.78, 0.84, 0.95)
	guest_root.queue_free()

	# Face perpendicular to the player's view (face away from camera), so the
	# silhouette reads as a side-profile rather than confronting them.
	var player := Game.player
	if player and _model:
		var to_p: Vector3 = player.global_position - global_position
		to_p.y = 0
		if to_p.length() > 0.1:
			# Rotate ~90° from player-facing so the decoy is "watching sideways"
			var ang: float = atan2(-to_p.x, -to_p.z)
			_model.rotation.y = ang + PI * 0.5

	visible = true
	# Schedule despawn. We use a SceneTreeTimer so this script has zero
	# per-frame cost between spawn and despawn.
	var t: SceneTreeTimer = get_tree().create_timer(lifetime)
	t.timeout.connect(queue_free)