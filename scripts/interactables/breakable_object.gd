extends Interactable

## Breakable: a fragile object (crate, vase, glass, chair) that the
## player can smash by pressing F when holding an item. If the player is
## not holding anything, the prompt is updated to "Smash with F (hands)"
## and bare-handed break still works but with reduced break_force.

## Base toughness of this object. Bare hands provide a 1.0 multiplier; the effective break is break_force * multiplier.
@export var break_force: float = 1.0
## Multiplier applied to break_force when the player is holding an item and presses F.
@export var held_break_multiplier: float = 2.5
## Verb shown on the interact prompt (e.g. "Smash", "Break").
@export var break_prompt: String = "Smash"
## Optional message to show on break.
@export var break_message: String = "Smashed."
## Optional list of item ids that the object drops on break.
@export var drop_item_ids: Array[String] = []
## Optional scene path for a "shards" effect (debris). If unset, the
## object just disappears with a flash.
@export var shards_scene: String = ""

var _broken: bool = false

## Sets the interact prompt to break_prompt.
func _ready() -> void:
	super._ready()
	prompt = break_prompt

## E-press break path: applies a 1.0 multiplier (bare hands).
func interact() -> void:
	# Direct E-press on the breakable. The F-press variant is handled
	# separately by player_controller when an item is held and the
	# crosshair is over us — see player_controller._try_break().
	_apply_break(1.0)

## Public entry-point for player_controller's "F to break" flow.
func try_break_with_held() -> bool:
	if _broken:
		return false
	_apply_break(held_break_multiplier)
	return true

## Performs the break: plays SFX, spawns shards + drops, queue_frees the object.
func _apply_break(multiplier: float) -> void:
	if _broken:
		Game.show_message("Already broken.", 1.0)
		return
	# Only "break" if effective force passes threshold. Bare hands at 1.0
	# works for flimsy objects (break_force <= 1.0); tougher objects
	# require the held-item multiplier.
	var effective: float = break_force * multiplier
	if effective < 1.0:
		Game.show_message("Too tough without something in hand.", 1.5)
		return
	_broken = true
	Game.show_message(break_message, 1.6)
	# Visual / audio cues.
	Game.flash_screen(Color(0.7, 0.6, 0.5), 0.15, 0.12)
	Game.emit_noise(global_position, 0.7)
	# Optional shards: instantiate if scene path is set.
	if shards_scene != "" and ResourceLoader.exists(shards_scene):
		var packed: PackedScene = load(shards_scene) as PackedScene
		if packed:
			var shards := packed.instantiate() as Node3D
			if shards:
				get_tree().get_root().add_child(shards)
				shards.global_position = global_position
	# Spawn dropped items as fresh pickup_items at our position.
	for id in drop_item_ids:
		_spawn_pickup(id, global_position)
	queue_free()

## Spawns a pickup_item StaticBody3D at `pos` carrying the given inventory id.
func _spawn_pickup(id: String, pos: Vector3) -> void:
	var pickup_script := load("res://scripts/interactables/pickup_item.gd") as Script
	if pickup_script == null:
		return
	var p := StaticBody3D.new()
	p.set_script(pickup_script)
	p.set_meta("item_id", id)
	get_tree().get_root().add_child(p)
	p.global_position = pos
	if p.has_method("_ready"):
		p._ready()
