extends Interactable

## FuseBox — wall-mounted box in the coal room. If the player has the Fuse
## item, interacting mounts it and the TV / basement lights come back. If
## not, it just tells them they need to find a fuse.
##
## Inventory mutation (add/remove items) is owned by Game; we read/write via
## Game.has_item() / Game.add_item() (add_item is idempotent). The actual
## unlock of the TV happens through groups / signals — we just notify the
## TV that the fuse is mounted.

## Inventory id the player must have in order to mount the fuse (default "fuse").
@export var requires_item: String = "fuse"

var _mounted: bool = false
var _prompt: String = "Check Fuse Box"

## Registers the fuse_box group and disables physics queries against this object.
func _ready() -> void:
	super._ready()
	collision_mask = 0
	add_to_group("fuse_box")

## Returns a context-sensitive prompt ("Fuse Box", "Mount Fuse", or "Fuse Box (mounted)").
func get_prompt() -> String:
	if _mounted:
		return "Fuse Box (mounted)"
	if Game.has_item(requires_item):
		return "Mount Fuse"
	return "Fuse Box"

## Returns true; the fuse box is always usable (prompt changes instead).
func can_interact() -> bool:
	return true

## Mounts the fuse if the player has it, otherwise shows a hint to find one.
func interact() -> void:
	if _mounted:
		Game.open_note("FUSE BOX", """The fuse is already in. The wire hums softly.

You wonder when the last person to stand here was. You wonder who taught them what to put the fuse in for.""")
		return
	if not Game.has_item(requires_item):
		Game.open_note("FUSE BOX", """An old fuse box. The door hangs open. The fuse slot is empty.

Whatever this house used to be wired to, it's not wired anymore.

You'll need a fuse. Somewhere in this house, there must be one.""")
		return
	_mounted = true
	Game.show_message("Mounted the fuse. The basement hums with power.", 3.5)
	Game.flash_screen(Color(1.0, 0.95, 0.8), 0.15, 0.25)
	if Audio and Audio.has_method("play_stinger"):
		Audio.play_stinger()
	# Power restored: light up the basement coal room
	var light := OmniLight3D.new()
	light.name = "BasementFuseLight"
	light.light_color = Color(1.0, 0.82, 0.55)
	light.light_energy = 1.2
	light.omni_range = 10.0
	light.position = Vector3(0, 0.5, 0.5)
	add_child(light)
	# Tell the TV it can run, and let any "fuse_needed" listeners react.
	var tv := get_tree().get_first_node_in_group("tv")
	if tv and tv.has_method("on_fuse_mounted"):
		tv.on_fuse_mounted()
	# Also emit a signal-style group call for any future listeners.
	get_tree().call_group("fuse_listeners", "on_fuse_mounted")