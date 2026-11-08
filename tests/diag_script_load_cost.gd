extends SceneTree

## Diagnostic: is the 1.6 s interactive-prop stage GDScript compile cost or node
## construction cost? A cold load() pays compile once; the same load() after it
## is cached and nearly free.

const SCRIPTS := [
	"res://scripts/interactables/light_switch.gd",
	"res://scripts/interactables/thermostat.gd",
	"res://scripts/interactables/doorbell.gd",
	"res://scripts/interactables/rotary_phone.gd",
	"res://scripts/interactables/radio.gd",
	"res://scripts/interactables/book.gd",
	"res://scripts/interactables/pen.gd",
	"res://scripts/interactables/window.gd",
	"res://scripts/interactables/faucet.gd",
	"res://scripts/interactables/grandma_mirror.gd",
	"res://scripts/interactables/photo_album.gd",
	"res://scripts/interactables/music_box_interact.gd",
]

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var cold_total := 0
	var warm_total := 0
	for s in SCRIPTS:
		var t := Time.get_ticks_msec()
		var cold_script: Script = load(s)
		var cold := Time.get_ticks_msec() - t
		t = Time.get_ticks_msec()
		var warm_script: Script = load(s)
		var warm := Time.get_ticks_msec() - t
		cold_total += cold
		warm_total += warm
		print("LOAD: %-40s cold=%dms warm=%dms ok=%s" % [s.get_file(), cold, warm, cold_script != null and warm_script != null])
	print("LOAD: cold_total=%dms warm_total=%dms" % [cold_total, warm_total])
	quit(0)
