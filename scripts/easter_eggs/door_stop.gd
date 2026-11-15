extends Node

## Easter Egg #5 — Open the same door 10 times
## Trigger: The player toggles the same door ten times in a row.
## Reward:  On the 10th open, the prompt text for that door flips to
##          "stop." and the door refuses to open a few more times.

# Manager reference (set by easter_egg_manager._ready()).
var manager: Node = null

# Per-door open counter.
#   key = door instance ID, value = count of toggles so far.
var _counts: Dictionary = {}
# Per-door "stop" lockout until this real-time (ms).
var _stop_until_ms: Dictionary = {}
var _poll_acc: float = 0.0
var _doors_cache: Array[Node] = []
var _doors_cache_at: int = -5000


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS


## Called from scripts/interactables/door.gd's interact() — but door.gd is
## owned by another agent, so we DON'T mutate it. Instead we listen via a
## SceneTree poll (2Hz) that compares door.is_open against its last-known
## state and counts each toggle.
func _process(delta: float) -> void:
    if Game == null or get_tree() == null:
        return
    _poll_acc += delta
    if _poll_acc < 0.5:
        return
    _poll_acc = 0.0
    var now_ms: int = Time.get_ticks_msec()
    if now_ms - _doors_cache_at >= 2000 or _doors_cache.is_empty():
        _doors_cache_at = now_ms
        _doors_cache = get_tree().get_nodes_in_group("door")
    for d in _doors_cache:
        if not is_instance_valid(d) or not (d is Node3D):
            continue
        var id: int = d.get_instance_id()
        var now_open: bool = bool(d.get("is_open"))
        if not _counts.has(id):
            _counts[id] = {"last": now_open, "n": 0}
        var entry: Dictionary = _counts[id]
        if bool(entry["last"]) != now_open:
            entry["last"] = now_open
            # Respect the lockout window — toggles while locked-out don't count.
            var until: int = int(_stop_until_ms.get(id, 0))
            if Time.get_ticks_msec() < until:
                continue
            entry["n"] = int(entry["n"]) + 1
            var n: int = int(entry["n"])
            if n >= 10:
                # Reset and flip prompt + lockout.
                entry["n"] = 0
                _stop_until_ms[id] = Time.get_ticks_msec() + 20000
                if d.has_method("set"):
                    d.set("prompt", "stop.")
                manager.notify_egg("door_stop")
                if Game and Game.has_method("show_message"):
                    Game.show_message("stop.", 2.5)
                A11y.vibrate("light")
            # Special flavor prompt on 5/10 too — encourage the player to keep going.
            if n == 5 and d.has_method("set"):
                d.set("prompt", "again?")