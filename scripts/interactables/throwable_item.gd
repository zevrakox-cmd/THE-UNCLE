extends Interactable

## Throwable: an item the player can pick up (E), carry, and then either
## throw or drop via PlayerController.hold_item / throw_item / drop_item.
## The held-item reminder reads the live InputMap keys so it never lies
## about the binding. While held, the player_controller owns the held-item
## slot and the prompt is overridden to surface the throw/drop reminder.

@export var item_id: String = "rock"
@export var item_name: String = "Rock"
## If set, the player's held_item_scene is initialized with this path so
## throw/drop can re-spawn the visual representation. Leave blank to let
## the throw system spawn a generic cube.
@export var visual_scene: String = ""

var _held: bool = false

func _ready() -> void:
	super._ready()
	prompt = "Pick up " + item_name

## Builds a "[Q] throw"-style hint from the *current* InputMap keyboard
## binding for `action`, so the held-item reminder reflects whatever key the
## player actually has mapped. Falls back to the bare action name when no
## keyboard event is bound, so we never claim a stale/hardcoded key.
func _action_hint(action: String) -> String:
	if InputMap.has_action(action):
		for ev in InputMap.action_get_events(action):
			if ev is InputEventKey:
				var key: InputEventKey = ev
				var code: int = key.physical_keycode if key.physical_keycode != 0 else key.keycode
				if code != 0:
					return "[%s] %s" % [OS.get_keycode_string(code), action]
	return action

func interact() -> void:
	var player: Node = Game.player as Node
	if player == null:
		return
	if not player.has_method("hold_item"):
		# Fallback: just add to inventory if player has no held-item API.
		Game.add_item(item_id)
		queue_free()
		return
	if not player.has_held_item() and player.hold_item(item_id, visual_scene):
		_held = true
		Game.show_message("Holding " + item_name + ". " + _action_hint("throw") + " / " + _action_hint("drop") + ".", 2.5)
		# The interactable stays in the world as a hidden "where the item
		# came from" anchor. We hide the visual but keep the script so
		# other systems (e.g. a scare that steals the held item) can
		# reference the original.
		visible = false
		# While invisible we still want the prompt to be blank — disable
		# so the player's crosshair doesn't show it.
		enabled = false
		set_meta("picked_up", true)
	elif player.has_held_item():
		Game.show_message("Hands full.", 1.5)
