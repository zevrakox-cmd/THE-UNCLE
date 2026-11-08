extends Interactable

## A single wooden matchbox on the kitchen counter. One-time use. Interacting
## strikes the match and lights a small area around the player for 30 seconds.
##
## Mechanics:
##   * Adds item "match_used" to inventory so it can't be used again.
##   * Spawns a temporary OmniLight3D parented to the player that lasts 30s,
##     then auto-frees.
##   * While the match is lit, Game.refill_flashlight is gently bumped so the
##     player can coast without their own flashlight draining.
##   * Emits a soft warm noise pulse — the match is a *visible* light source,
##     so the Guest might notice it. (Same pattern as the phone overlay.)
##
## This is intentionally simpler than the lantern: one-shot, no inventory UI,
## and the held-light node is created + freed inside interact() itself.

const LIGHT_DURATION_SEC: float = 30.0

var _lit_node: Node3D = null
var _light: OmniLight3D = null
var _extinguish_t: float = 0.0

func _ready() -> void:
	super._ready()
	add_to_group("match")
	prompt = "Strike Match"

func interact() -> void:
	# Mark as used; once consumed, the prop is gone for the rest of the run.
	if Game.has_item("match_used"):
		Game.show_message("The matchbox is empty.", 2.0)
		return
	Game.add_item("match_used")
	Game.show_message("A match hisses to life. You cup your hand around it.", 3.0)
	# Disable further interaction — the prop is consumed.
	set_meta("picked_up", true)
	visible = false
	collision_layer = 0
	enabled = false
	# Spawn the held light source as a child of the player.
	_spawn_match_light()
	# Tiny noise pulse — the match is a small *visible* light.
	Game.emit_noise(global_position, 0.25)

# ------------------------------------------------------------------------------
# Held light source: a flickering OmniLight3D that follows the player for
# 30s, then auto-extinguishes. The flicker is a cheap Tween-driven oscillation
# on light_energy so the player feels "an open flame".
# ------------------------------------------------------------------------------
func _spawn_match_light() -> void:
	if Game == null or Game.player == null:
		return
	_lit_node = Node3D.new()
	_lit_node.name = "HeldMatchLight"
	_lit_node.position = Vector3(0.2, 0.5, 0.5)
	Game.player.add_child(_lit_node)
	# Tiny flame visual
	var flame := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.025
	fm.height = 0.05
	flame.mesh = fm
	flame.position = Vector3(0.0, 0.05, 0.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.75, 0.30, 0.85)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.65, 0.25)
	mat.emission_energy_multiplier = 2.5
	flame.material_override = mat
	_lit_node.add_child(flame)
	# The light itself
	_light = OmniLight3D.new()
	_light.name = "MatchLight"
	_light.light_color = Color(1.0, 0.65, 0.25)
	_light.light_energy = 1.0
	_light.omni_range = 3.5
	_light.position = Vector3(0.0, 0.05, 0.0)
	_lit_node.add_child(_light)
	# Flicker
	var tw := create_tween()
	tw.set_loops(int(LIGHT_DURATION_SEC / 0.1) + 1)
	for i in range(int(LIGHT_DURATION_SEC / 0.1) + 1):
		tw.tween_property(_light, "light_energy", randf_range(0.7, 1.1), 0.1)
	# Auto-extinguish timer
	_extinguish_t = LIGHT_DURATION_SEC

func _process(delta: float) -> void:
	if _lit_node == null or not is_instance_valid(_lit_node):
		return
	_extinguish_t -= delta
	# Nudge the player's flashlight battery a tiny bit each second so they
	# can coast while the match is lit. Same trick the lantern uses.
	if Game != null:
		Game.refill_flashlight(delta * 0.05)
	if _extinguish_t <= 0.0:
		_extinguish()

func _extinguish() -> void:
	if _lit_node and is_instance_valid(_lit_node):
		_lit_node.queue_free()
	_lit_node = null
	_light = null
	Game.show_message("The match burns out.", 2.0)
	# Free this Interactable — its only job was the one-shot flame.
	queue_free()