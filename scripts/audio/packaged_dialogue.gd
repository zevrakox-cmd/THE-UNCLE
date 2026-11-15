extends RefCounted
## Packaged AI dialogue is separate from the CC0 recording catalogue.
## Resolves the older voice-id resources without changing their public API.
const LEGACY: Dictionary = {
	"res://assets/audio/voice/ending_a.ogg": "ending_a",
	"res://assets/audio/voice/ending_b.ogg": "ending_b",
	"res://assets/audio/voice/ending_c.ogg": "ending_c",
	"res://assets/audio/voice/ending_d.ogg": "ending_d",
	"res://assets/audio/voice/guest_caught_default.ogg": "catch",
	"res://assets/audio/voice/guest_door_face.ogg": "voice_welcome",
	"res://assets/audio/voice/guest_knock_warning.ogg": "knock_warning",
	"res://assets/audio/voice/catch.tres": "catch",
	"res://assets/audio/voice/ending_a.tres": "ending_a",
	"res://assets/audio/voice/ending_b.tres": "ending_b",
	"res://assets/audio/voice/ending_c.tres": "ending_c",
	"res://assets/audio/voice/ending_d.tres": "ending_d",
	"res://assets/audio/voice/landline_1.tres": "landline_1",
	"res://assets/audio/voice/landline_2.tres": "landline_2",
	"res://assets/audio/voice/landline_3.tres": "landline_3",
	"res://assets/audio/voice/shh.tres": "shh",
	"res://assets/audio/voice/knock_warning.tres": "knock_warning",
	"res://assets/audio/voice/voice_welcome.tres": "voice_welcome",
	"res://assets/audio/voice/voice_door_open.tres": "voice_door_open",
	"res://assets/audio/voice/voice_hungry.tres": "voice_hungry",
	"res://assets/audio/voice/voice_wait.tres": "voice_wait",
	"res://assets/audio/voice/voice_why.tres": "voice_why",
	"res://assets/audio/voice/voice_sorry.tres": "voice_sorry",
	"res://assets/audio/voice/voice_stay.tres": "voice_stay",
	"res://assets/audio/voice/voice_proud.tres": "voice_proud",
	"res://assets/audio/voice/voice_love.tres": "voice_love",
	"res://assets/audio/voice/voice_never.tres": "voice_never",
	"res://assets/audio/voice/voice_died.tres": "voice_died",
	"res://assets/audio/voice/voice_watch.tres": "voice_watch",
	"res://assets/audio/voice/voice_grandma.tres": "voice_grandma",
	"res://assets/audio/voice/voice_young.tres": "voice_young",
	"res://assets/audio/voice/voice_song.tres": "voice_song",
	"res://assets/audio/voice/voice_tea.tres": "voice_tea",
	"res://assets/audio/voice/voice_food.tres": "voice_food",
	"res://assets/audio/voice/voice_sleep.tres": "voice_sleep",
	"res://assets/audio/voice/voice_dawn.tres": "voice_dawn",
	"res://assets/audio/voice/voice_goodbye.tres": "voice_goodbye",
	"res://assets/audio/voice/voice_thirsty.tres": "voice_thirsty",
	"res://assets/audio/voice/voice_tired.tres": "voice_tired",
	"res://assets/audio/voice/voice_alone.tres": "voice_alone",
	"res://assets/audio/voice/voice_come.tres": "voice_come",
	"res://assets/audio/voice/voice_leave.tres": "voice_leave",
	"res://assets/audio/voice/voice_help.tres": "voice_help",
	"res://assets/audio/voice/voice_please.tres": "voice_please",
	"res://assets/audio/voice/voice_thanks.tres": "voice_thanks",
	"res://assets/audio/voice/voice_guest_laugh.tres": "voice_guest_laugh",
	"res://assets/audio/voice/voice_guest_sigh.tres": "voice_guest_sigh",
	"res://assets/audio/voice/voice_guest_whisper.tres": "voice_guest_whisper",
	"res://assets/audio/voice/voice_guest_call.tres": "voice_guest_call",
	"res://assets/audio/voice/voice_guest_warning.tres": "voice_guest_warning",
	"res://assets/audio/voice/voice_remember.tres": "voice_remember",
	"res://assets/audio/voice/voice_promise.tres": "voice_promise",
	"res://assets/audio/voice/voice_table.tres": "voice_table",
	"res://assets/audio/voice/voice_cold.tres": "voice_cold",
	"res://assets/audio/voice/voice_wait_long.tres": "voice_wait_long",
	"res://assets/audio/vocal/whisper_sorry.tres": "vocal_whisper_sorry",
	"res://assets/audio/vocal/whisper_miss.tres": "vocal_whisper_miss",
	"res://assets/audio/vocal/whisper_angry.tres": "vocal_whisper_angry",
	"res://assets/audio/vocal/whisper_fear.tres": "vocal_whisper_fear",
	"res://assets/audio/vocal/whisper_joy.tres": "vocal_whisper_joy",
	"res://assets/audio/vocal/hello_repeat.tres": "vocal_hello_repeat",
	"res://assets/audio/vocal/counting.tres": "vocal_counting",
}
static var language: String = "en"
static var _streams: Dictionary = {}
static var _lock: Mutex = Mutex.new()

static func set_language(selected: String) -> void:
	language = "ur" if selected == "ur" else "en"

static func source_path(cue_id: String, selected: String = "") -> String:
	var code: String = language if selected.is_empty() else selected
	return "res://assets/audio/voice_final/%s/%s.ogg" % [code, cue_id]

static func stream(legacy_path: String) -> AudioStream:
	var cue_id: String = String(LEGACY.get(legacy_path, ""))
	if cue_id.is_empty():
		return null
	var path: String = source_path(cue_id)
	if not ResourceLoader.exists(path):
		path = source_path(cue_id, "en")
	_lock.lock()
	if not _streams.has(path):
		_streams[path] = load(path) as AudioStream
	var result: AudioStream = _streams[path]
	_lock.unlock()
	if result == null:
		return null
	var instance: AudioStream = result.duplicate() as AudioStream
	instance.set_meta("packaged_dialogue_source", path)
	return instance
