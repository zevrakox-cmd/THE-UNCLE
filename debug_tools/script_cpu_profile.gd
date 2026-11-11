extends Node
## Measure script processing between adjacent-priority timestamp nodes.
## Diagnostic fixture only: no edits to production scripts or player saves.
const OUT := "res://evidence/codex_2026_11_11/"
var stats: Dictionary = {}

class Stamp extends Node:
	var profile: Node
	var key: String
	var start := false
	func _process(_delta: float) -> void:
		var row: Dictionary = profile.stats[key]
		var now := Time.get_ticks_usec()
		if start:
			row.begin = now
		else:
			row.samples.append(float(now - int(row.begin)) / 1000.0)

func _ready() -> void:
	var house := (load("res://scenes/environment/house.tscn") as PackedScene).instantiate()
	get_tree().root.add_child.call_deferred(house)
	await get_tree().create_timer(6.0).timeout
	var targets: Array[Node] = []
	for node: Node in get_tree().root.find_children("*", "Node", true, false):
		if node != self and node.is_processing() and node.get_script() != null:
			targets.append(node)
	var probes: Array[Node] = []
	var priorities := {}
	for i in targets.size():
		var target := targets[i]
		var key := String(target.get_path())
		priorities[target] = target.process_priority
		target.process_priority = 10001 + i * 3
		stats[key] = {"begin": 0, "samples": []}
		for start: bool in [true, false]:
			var probe := Stamp.new()
			probe.profile = self
			probe.key = key
			probe.start = start
			probe.process_priority = target.process_priority + (-1 if start else 1)
			add_child(probe)
			probes.append(probe)
	for frame in 150: await get_tree().process_frame
	for probe: Node in probes: probe.set_process(false)
	var rows: Array[Dictionary] = []
	for key: String in stats:
		var samples: Array = stats[key].samples
		if samples.is_empty(): continue
		samples.sort()
		rows.append({"node": key, "mean_ms": samples.reduce(func(a: float,b: float) -> float: return a+b, 0.0)/samples.size(), "max_ms":samples[-1], "p95_ms":samples[int(samples.size()*.95)]})
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.mean_ms > b.mean_ms)
	FileAccess.open(OUT+"script_cpu_profile.json",FileAccess.WRITE).store_string(JSON.stringify(rows,"  "))
	for row in rows.slice(0,15): print("[SCRIPT-COST] ",JSON.stringify(row))
	for target: Node in priorities:
		if is_instance_valid(target): target.process_priority = priorities[target]
	house.queue_free()
	for probe: Node in probes: probe.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
