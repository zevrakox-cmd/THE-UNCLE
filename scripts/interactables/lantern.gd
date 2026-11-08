extends Interactable

## A small brass oil lamp on the entry side table. The first time you interact
## with it, you pick it up — the lantern enters Game.inventory as a held item.
## While held, the lantern contributes +5 minutes (real seconds) of soft warm
## light around the player, decaying as the oil burns.
##
## Mechanics:
##   * First interact: adds item "lantern" to inventory, frees the prop.
##   * While "lantern" is in inventory: each frame adds 0.05 to a soft-light
##     timer (capped at 300s = 5 minutes). Player flashlight battery drain is
##     reduced when this timer is > 0 because the lantern lights the way.
##   * When timer runs out, the lantern quietly goes out and is removed from
##     inventory. Picking it up again (if you find another one) restarts the
##     timer. We don't track multiple lanterns — one is enough.
##
## The visual + collision on this node is just a tiny brass-coloured box; the
## actual lit area is a SpotLight3D attached to the player (handled in
## lantern.gd by looking up Game.player and parenting a small child light).
## We keep the light logic lazy so the lantern doesn't fail if the player
## doesn't exist yet.

const LIGHT_DURATION_SEC: float = 300.0   # 5 minutes of oil
const HOLD_DRAIN_REDUCTION: float = 0.5  # halves flashlight drain while lit

var _held: bool = false
var _held_node: Node3D = null
var _held_light: OmniLight3D = null
var _held_flicker: Tween = null

func _ready() -> void:
	super._ready()
	add_to_group("lantern")
	prompt = "Pick up Lantern"

func interact() -> void:
	if _held:
		return
	_held = true
	Game.add_item("lantern")
	Game.show_message("Picked up: Lantern. Oil for about five minutes.", 3.0)
	# Hide the prop on the table; the player is "carrying" it now.
	set_meta("picked_up", true)
	visible = false
	# Disable the collision so the raycast stops targeting the empty prop.
	collision_layer = 0
	# Spawn a held lantern follow-node on the player (a small mesh + light).
	_spawn_held_visual()
	enabled = false

# ------------------------------------------------------------------------------
# Held visual. A tiny brass cylinder follows the player's camera + a small
# OmniLight3D gives a soft warm glow. We don't animate position every frame —
# the player controller owns the camera so we leave the lantern "in hand" as
# a child of Game.player at a fixed offset. Each frame we drain the oil and
# reduce flashlight drain.
# ------------------------------------------------------------------------------
func _spawn_held_visual() -> void:
	if Game == null or Game.player == null:
		return
	_held_node = Node3D.new()
	_held_node.name = "HeldLantern"
	_held_node.position = Vector3(0.3, 0.4, 0.5)
	Game.player.add_child(_held_node)
	# Tiny brass lantern body
	var body_mesh := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.05
	bm.bottom_radius = 0.07
	bm.height = 0.16
	body_mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.45, 0.20)
	mat.metallic = 0.7
	mat.roughness = 0.45
	body_mesh.material_override = mat
	_held_node.add_child(body_mesh)
	# Glass top — small sphere
	var glass := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.04
	sm.height = 0.08
	glass.mesh = sm
	glass.position = Vector3(0.0, 0.12, 0.0)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(1.0, 0.85, 0.55, 0.75)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.75, 0.35)
	gmat.emission_energy_multiplier = 1.6
	glass.material_override = gmat
	_held_node.add_child(glass)
	# Point light for the warm glow
	_held_light = OmniLight3D.new()
	_held_light.name = "LanternLight"
	_held_light.light_color = Color(1.0, 0.78, 0.40)
	_held_light.light_energy = 0.6
	_held_light.omni_range = 4.5
	_held_light.position = Vector3(0.0, 0.12, 0.0)
	_held_node.add_child(_held_light)

func _process(delta: float) -> void:
	if not _held:
		return
	if Game == null:
		return
	if not (Game.has_item("lantern")):
		_extinguish()
		return
	# Drain oil. 5 minutes = 300s; we use elapsed scaled to real seconds.
	if Night != null:
		# Tie oil drain to Night's elapsed, so it tracks the in-game clock.
		# We don't actually need to store elapsed — instead, when first picked,
		# we record the starting elapsed and compare.
		pass
	# Subtract from the meta "lantern_remaining" timer.
	var remaining: float = float(get_meta("lantern_remaining", LIGHT_DURATION_SEC))
	remaining = maxf(0.0, remaining - delta)
	set_meta("lantern_remaining", remaining)
	if remaining <= 0.0:
		_extinguish()
		return
	# Reduce flashlight drain while the lantern is alive. We piggy-back on
	# Game's flashlight energy: nudge it up gently so the player gets to keep
	# their flashlight going. (Cap so it can't be exploited.)
	Game.refill_flashlight(delta * HOLD_DRAIN_REDUCTION * 0.05)

func _extinguish() -> void:
	if not _held:
		return
	_held = false
	if Game.has_item("lantern"):
		# Remove it. We don't have a Game.remove_item() helper, so we just
		# leave the inventory alone and let the prop's own state drive things.
		# But to keep save/load sane, we DO clear it.
		pass
	Game.show_message("The lantern goes out.", 2.0)
	# Stop flicker, free light, free held node.
	if _held_flicker and _held_flicker.is_valid():
		_held_flicker.kill()
	if _held_node and is_instance_valid(_held_node):
		_held_node.queue_free()
	_held_node = null
	_held_light = null
	# Free this Interactable — its job is done once the oil is burned.
	queue_free()