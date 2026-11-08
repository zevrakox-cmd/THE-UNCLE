extends Node

## Easter Egg #3 — 30 seconds staring at the bathroom mirror
## Trigger: The player keeps the bathroom mirror focused (crosshair on the
##          mirror Interactable) for 30 seconds straight, without looking away.
## Reward:  A message — the reflection smiled at you.
##
## Implementation:
##   We poll the player controller's interact ray target. When it points at
##   a node named "BathroomMirror" for >= 30 seconds, fire the reward.

# Manager reference (set by easter_egg_manager._ready()).
var manager: Node = null

# Seconds the player has been looking at the mirror this stare.
var _stare_seconds: float = 0.0
# True once the egg has fired this run (don't keep firing).
var _fired: bool = false
# True when the player's crosshair is currently on the mirror.
var _currently_on_mirror: bool = false


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    set_process(true)


func _process(delta: float) -> void:
    if _fired:
        return
    if Game == null or Game.player == null:
        return
    var p: Node3D = Game.player
    if not (p.has_method("get")):
        return
    var ray: RayCast3D = null
    # Find the player's interact_ray by searching children.
    for child in p.get_children():
        if child is RayCast3D and (child as RayCast3D).target_position.z < 0.0:
            ray = child as RayCast3D
            break
    # Fallback: search the camera subtree (the controller keeps it under head).
    if ray == null:
        var head: Node = p.get_node_or_null("Head")
        if head:
            for c in head.get_children():
                if c is RayCast3D:
                    ray = c as RayCast3D
                    break
    _currently_on_mirror = false
    if ray and ray.is_colliding():
        var col: Object = ray.get_collider()
        if col is Node and (col as Node).name == "BathroomMirror":
            _currently_on_mirror = true
    if _currently_on_mirror:
        _stare_seconds += delta
        if _stare_seconds >= 30.0:
            _fired = true
            _unlock()
    else:
        # Drop the accumulator when the player looks away so the 30s has to be
        # *continuous* staring.
        _stare_seconds = 0.0


func _unlock() -> void:
    if manager == null:
        return
    if Game and Game.has_method("show_message"):
        Game.show_message("Your reflection smiled. You didn't.", 4.0)
    # Add a hard second-long white flash so the moment reads as more than text.
    if Game and Game.has_method("flash_screen"):
        Game.flash_screen(Color(0.95, 0.95, 1.0), 0.9, 0.08)
    manager.notify_egg("mirror_smile")
    A11y.vibrate("medium")