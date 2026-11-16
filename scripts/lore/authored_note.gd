extends "res://scripts/interactables/note.gd"

const I18N := preload("res://scripts/systems/i18n.gd")
var entry: Dictionary = {}

func _ready() -> void:
	super._ready()
	set_meta("note_id", String(entry.id))
	add_to_group("authored_notes")
	set_available(false)

func get_prompt() -> String:
	return "Read: " + String(entry.title_en)

func set_available(value: bool) -> void:
	enabled = value
	visible = value
	collision_layer = (1 << INTERACTABLE_LAYER) if value else 0

func interact() -> void:
	if not enabled or Game.is_ui_open():
		return
	_play_paper_rustle()
	Game.open_note(I18N.t(String(entry.title_en)), I18N.t(String(entry.text_en)))
	_begin_world_pause()
	_read_aloud()


## Notes with a recorded reading (data/notes.json id -> voice stem) play it while the page is open.
const READINGS := {"chachu-diary": "nadeem_diary_read"}
var _reader: AudioStreamPlayer = null

func _read_aloud() -> void:
	var stem := String(READINGS.get(String(entry.get("id", "")), ""))
	if stem == "":
		return
	var path := I18N.voice_path("res://assets/audio/voice/%s.wav" % stem)
	if not ResourceLoader.exists(path):
		return
	if _reader == null:
		_reader = AudioStreamPlayer.new()
		_reader.bus = "Voice" if AudioServer.get_bus_index("Voice") >= 0 else "Master"
		_reader.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(_reader)
	_reader.stream = load(path) as AudioStream
	_reader.play()
	if Game.has_signal("note_closed") and not Game.is_connected("note_closed", _stop_reading):
		Game.connect("note_closed", _stop_reading)


func _stop_reading(_title: String = "") -> void:
	if _reader != null and _reader.playing:
		_reader.stop()
