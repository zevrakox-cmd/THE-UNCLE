extends SceneTree

## Measures what a 0-byte voice .ogg actually decodes to, so the report can say
## whether those dialogue lines are silent rather than inferring it.

const STUBS := ["guest_door_face.ogg", "guest_caught_default.ogg", "guest_knock_warning.ogg",
	"ending_a.ogg", "tape_for_aarav.ogg", "tape_birthday.ogg"]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	for f in STUBS:
		var p: String = "res://assets/audio/voice/" + String(f)
		var exists := ResourceLoader.exists(p)
		var r: Resource = null
		var err := ""
		if exists:
			r = ResourceLoader.load(p)
		if r == null:
			print("STUB: %-28s exists=%s load=null  -> silence" % [f, exists])
		else:
			var ln: float = 0.0
			if r is AudioStream:
				ln = (r as AudioStream).get_length()
			print("STUB: %-28s exists=%s class=%s len=%.3f -> %s"
				% [f, exists, r.get_class(), ln, "SILENT" if ln <= 0.001 else "has audio"])
	quit(0)
