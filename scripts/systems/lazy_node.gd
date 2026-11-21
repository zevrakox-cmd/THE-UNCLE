extends Node
## LazyNode (21 Nov, load time): a scene node whose real script is loaded on a background thread after the scene is
## up, instead of being compiled while the loading screen waits. Measured cold on PC: house.tscn's script
## dependencies are most of its load (story director 533 ms, scare scheduler 441 ms, house builder 434 ms); a phone
## CPU is several times slower. Systems that only matter later (the scare scheduler acts after dinner) take this.
##
## When the script has loaded, this node becomes that script's node: the same object (so anything that already
## holds a reference keeps it), re-entered into the tree so its @onready vars, _ready, processing and groups all run
## the normal way. Until then it is an empty Node with the same name and place.
##   [node name="ScareScheduler" type="Node"] script = lazy_node.gd, real_script = "res://scripts/systems/scare_scheduler.gd"

@export_file("*.gd") var real_script := ""
## Seconds after the scene starts before the load begins (the first frames belong to the scene's own start).
@export var start_after := 2.0

var _t := 0.0
var _requested := false


func _ready() -> void:
	if real_script == "" or not ResourceLoader.exists(real_script):
		push_warning("[LazyNode] %s: no script at %s" % [name, real_script])
		set_process(false)


func _process(delta: float) -> void:
	_t += delta
	if _t < start_after:
		return
	if not _requested:
		_requested = true
		ResourceLoader.load_threaded_request(real_script, "", true)
		return
	var st := ResourceLoader.load_threaded_get_status(real_script)
	if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		return
	set_process(false)
	var scr := ResourceLoader.load_threaded_get(real_script) as Script if st == ResourceLoader.THREAD_LOAD_LOADED else load(real_script) as Script
	if scr == null:
		push_error("[LazyNode] %s: failed to load %s" % [name, real_script])
		return
	_become.call_deferred(self, scr, _t)


## Swap to the real script and re-enter the tree so the engine runs the full ready sequence for it. Static: it must
## not run as a method of the script it replaces (that instance is gone the moment set_script returns).
static func _become(n: Node, scr: Script, waited: float) -> void:
	var parent := n.get_parent()
	if parent == null:
		return
	var idx := n.get_index()
	var t0 := Time.get_ticks_msec()
	parent.remove_child(n)
	n.set_script(scr)
	n.request_ready()
	parent.add_child(n)
	parent.move_child(n, idx)
	print("[LazyNode] %s ready %.1f s after the scene (swap %d ms)" % [n.name, waited, Time.get_ticks_msec() - t0])
