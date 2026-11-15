class_name StoryInteractableProxy
extends Interactable

## Dynamic interactable proxy that wraps a callable callback and meta properties.
## Used by StoryQuestDirector to safely wire domestic story interactions.

func _ready() -> void:
	super._ready()
	if has_meta("prompt"):
		prompt = str(get_meta("prompt"))
	if has_meta("enabled"):
		enabled = bool(get_meta("enabled"))
	_sync_collision_to_enabled()


func get_prompt() -> String:
	# English source only: the player's pickup detection and the touch verb
	# matcher key off this string; Game.set_prompt localises it for display.
	if has_meta("prompt"):
		return str(get_meta("prompt"))
	return prompt


func can_interact() -> bool:
	if has_meta("enabled"):
		return bool(get_meta("enabled"))
	return enabled


func set_enabled(value: bool) -> void:
	if value and not enabled:
		set_meta("enabled_at", Time.get_ticks_msec())   # the objective marker points at the newest enabled interactable
	enabled = value
	set_meta("enabled", value)
	_sync_collision_to_enabled()


## C.1: a disabled proxy must not keep a collider on the interactable layer. These boxes sit on top of
## doors/chairs, and a disabled one still intercepts the interact ray, which hid the real HouseDoor
## (e.g. the front door could not be targeted after the knock scene).
func _sync_collision_to_enabled() -> void:
	var layer_bit: int = 1 << 3   # same layer StoryQuestDirector._create_interactable assigns
	if enabled:
		collision_layer |= layer_bit
	else:
		collision_layer &= ~layer_bit


func set_prompt(value: String) -> void:
	prompt = value
	set_meta("prompt", value)


func interact() -> void:
	if not can_interact():
		return
	if has_meta("callback"):
		var cb: Callable = get_meta("callback")
		if cb.is_valid():
			cb.call()
