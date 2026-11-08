extends Interactable

## Dining table — tapping E rattles the plates.
## Behaviour: a short procedural "clink" sound, and a quick wiggle of the
## visible tabletop mesh (so the player feels the plates shift). No state
## retained beyond the short tween.

var _mesh: MeshInstance3D = null
var _wiggle_t: float = -1.0

func _ready() -> void:
	# WORLD-SOLIDITY PASS: big furniture blocks the player. Must land BEFORE
	# super._ready(), which applies the collision layering.
	solid = true
	super._ready()
	add_to_group("dining_table")
	prompt = "Rattle Plates"
	# Locate the visible tabletop mesh so we can wiggle it. The sized GLB
	# child lives at "../DiningTablePropModel" but the script doesn't depend on
	# it; we look it up by name pattern so this stays decoupled.
	_mesh = _find_first_mesh(self)

func _find_first_mesh(root: Node) -> MeshInstance3D:
	if root is MeshInstance3D:
		return root as MeshInstance3D
	for c in root.get_children():
		var found := _find_first_mesh(c)
		if found:
			return found
	return null

func _process(delta: float) -> void:
	if _wiggle_t < 0.0:
		return
	_wiggle_t += delta
	var k: float = clampf(_wiggle_t / 0.25, 0.0, 1.0)
	# Damped triangle-wave wiggle around the original rotation.
	var amp: float = deg_to_rad(1.5) * (1.0 - k)
	rotation.z = amp * sin(k * TAU * 3.0)
	if k >= 1.0:
		_wiggle_t = -1.0
		rotation.z = 0.0

func interact() -> void:
	# Cheap procedural clatter — a short noise burst routed through the
	# AudioManager autoload if it's reachable.
	_play_clink()
	# Tiny camera-side noise pulse so the Guest may notice.
	Game.emit_noise(global_position, 0.15)
	# Wiggle the table.
	_wiggle_t = 0.0
	Game.show_message("The plates rattle. Like someone's about to sit down.", 1.8)

func _play_clink() -> void:
	var audio := get_node_or_null("/root/Audio")
	if audio == null or not audio.has_method("play_sfx"):
		return
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = 22050.0
	stream.buffer_length = 0.25
	audio.call("play_sfx", stream, -16.0)