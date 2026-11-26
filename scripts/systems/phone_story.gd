extends Node
## PhoneStory: Arham's phone carries the story through the night (scripts/ui/phone_ui.gd is the phone itself).
## Beats fire once, when the story reaches them during play:
##   in the house        - Ammi: reply that you've arrived ("Shukar hai...")
##   the hungry kitchen  - an unknown number: "Don't eat anything he cooks." (you can ask who it is)
##   the blackout, 3:07  - no signal, 9 % battery... and still a message from Chacha: "Beta, are you awake?"
##   the captive house   - he has taken the phone
## Created by the StoryQuestDirector for every game (New Game or Continue). If the phone does not exist yet (a
## continued save skips the petrol station) it is created here and the earlier messages are filled in quietly.

const PhoneScript := "res://scripts/ui/phone_ui.gd"
const LEDGER_FOYER_NOTE_ID := "ledger_foyer_papers_v1"
const LEDGER_FOYER_NOTE_TITLE := "Abu's papers"
const LEDGER_FOYER_NOTE_BODY := "Ask Chachu about Abu's papers after dinner. If I put it off tonight, I'll keep putting it off. Call Ammi before bed."
var sqd: Node = null
var phone: Node = null
var _fired: Dictionary = {}
var _last_stage := -1
var _blackout_t := -1.0
# 3 AM: a phone rings inside his empty room (CHECK_UNCLE_ROOM); it stops dead when you reach the door
const RING := "res://assets/audio/stinger_phone_ring_loud.tres"
const UNCLE_ROOM_RING := Vector3(7.4, 4.6, -12.9)
const UNCLE_ROOM_DOOR := Vector3(6.42, 4.06, -11.84)
var _ring: AudioStreamPlayer3D = null
var _ring_t := -1.0


func setup(director: Node) -> void:
	sqd = director
	name = "PhoneStory"


func _ready() -> void:
	_ensure_phone.call_deferred()


func _ensure_phone() -> void:
	var root := sqd.get_parent()
	phone = root.get_node_or_null("PhoneUI")
	if phone != null:
		_connect()
		return
	# the station creates it on a New Game; give it a moment, then create it ourselves (Continue)
	await get_tree().create_timer(3.0).timeout
	phone = root.get_node_or_null("PhoneUI")
	if phone == null and ResourceLoader.exists(PhoneScript):
		var sc := load(PhoneScript) as GDScript
		if sc != null and sc.can_instantiate():
			phone = sc.new()
			phone.name = "PhoneUI"
			root.add_child(phone)
			phone.call("setup", sqd)
			phone.call("set_tracker", sqd.get("player"))
			# the earlier conversation, already read
			phone.call("push_message", "chacha", "Chachu Nadeem", "Beta, your room is ready. Just like when you were small.", false)
			phone.call("push_message", "chacha", "Chachu Nadeem", "I will wait at the window.", false)
			phone.call("push_message", "ammi", "Ammi", "Be kind to him. He has nobody left. And call me when you get there.", false)
			phone.call("add_note", "Why I'm going", "Abu's younger brother. I haven't seen him since Abu's funeral, ten years ago. Chachi died last winter and he never answered anyone. Then last week he called me himself: 'Come home, beta. The family should be together.' His place in Gulgasht Colony, Multan. Dadi's old house is out in the forest. One night. I owe Abu that much.\n\n— Noor-ul-Arafat Lashary Baloch")
	_connect()


func _connect() -> void:
	if phone != null and phone.has_signal("replied") and not phone.is_connected("replied", _on_replied):
		phone.connect("replied", _on_replied)


func _process(delta: float) -> void:
	if sqd == null or phone == null or not is_instance_valid(phone):
		return
	var st := int(sqd.get("current_stage"))
	if st != _last_stage:
		_last_stage = st
		_on_stage(st)
	# Foyer entry has happened by stage 3; Continue can rebuild this optional note
	# without inventing a read/reply flag or writing to a player's checkpoint.
	if st >= 3 and st < 14 and not _fired.has(LEDGER_FOYER_NOTE_ID):
		_offer_ledger_foyer_note()
	_tick_ring(delta, st)
	if _blackout_t >= 0.0:
		_blackout_t += delta
		if _blackout_t > 22.0 and not _fired.has("bk1"):
			_fired["bk1"] = true
			phone.call("push_message", "chacha", "Chachu Nadeem", "Beta, are you awake?", true)
		if _blackout_t > 70.0 and not _fired.has("bk2"):
			_fired["bk2"] = true
			phone.call("push_message", "chacha", "Chachu Nadeem", "I can hear you.", true)
			_blackout_t = -1.0


func _offer_ledger_foyer_note() -> void:
	if not phone.has_method("add_note") or not phone.has_method("is_open"):
		return
	# Adding a note while Notes is visible rebuilds the list and grabs focus.
	if not bool(phone.get("available")) or bool(phone.call("is_open")):
		return
	_fired[LEDGER_FOYER_NOTE_ID] = true
	phone.call("add_note", LEDGER_FOYER_NOTE_TITLE, LEDGER_FOYER_NOTE_BODY)


func _on_stage(st: int) -> void:
	# stage numbers: scripts/systems/story_quest_director.gd StoryStage
	if st >= 2 and st < 14 and not _fired.has("arrived"):
		_fired["arrived"] = true
		phone.set("clock_text", "8:47 PM")
		var r: Array[String] = ["Reached Chachu's house, Ammi.", "I'm here, Ammi. I'll ask him about Abu's papers."]
		if phone.has_method("offer_replies"):
			phone.call("offer_replies", "ammi", r)
	if st == 7:
		phone.set("clock_text", "10:58 PM")
	if st == 8 and not _fired.has("unknown"):
		_fired["unknown"] = true
		phone.set("clock_text", "11:31 PM")
		phone.call("push_message", "unknown", "Unknown number", "Don't eat anything he cooks.", true)
		var ru: Array[String] = ["Who is this?", "Wrong number."]
		if phone.has_method("offer_replies"):
			phone.call("offer_replies", "unknown", ru)
	if st == 14:
		phone.set("clock_text", "11:52 PM")
	if st == 15 and not _fired.has("blackout"):
		_fired["blackout"] = true
		phone.set("clock_text", "3:07 AM")
		phone.set("signal_bars", 0)
		phone.set("battery_pct", 9)
		_blackout_t = 0.0
	if st == 17 and not _fired.has("ring"):
		_fired["ring"] = true
		_ring_t = 0.0
	if st >= 21 and st < 26:
		phone.set("battery_pct", 4)
	if st == 26 and not _fired.has("taken"):
		_fired["taken"] = true
		if bool(phone.call("is_open")):
			phone.call("close_phone")
		phone.set("available", false)
		get_tree().create_timer(9.0).timeout.connect(func() -> void:
			if is_instance_valid(sqd):
				sqd.call("show_subtitle", "Noor", "My phone... He took my phone.", 3.2))


func _tick_ring(delta: float, st: int) -> void:
	if _ring_t < 0.0:
		return
	_ring_t += delta
	var player := sqd.get("player") as Node3D
	if _ring == null and _ring_t > 6.0 and st == 17 and ResourceLoader.exists(RING):
		var s := (load(RING) as AudioStream).duplicate() as AudioStream
		if s is AudioStreamWAV:
			var w := s as AudioStreamWAV
			w.loop_mode = AudioStreamWAV.LOOP_FORWARD
			if w.loop_end <= 0:
				w.loop_end = int(w.get_length() * float(w.mix_rate))
		_ring = AudioStreamPlayer3D.new()
		_ring.stream = s
		_ring.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
		_ring.volume_db = -4.0
		_ring.unit_size = 3.0
		_ring.attenuation_filter_cutoff_hz = 2200.0   # through his closed door
		sqd.get_parent().add_child(_ring)
		_ring.global_position = UNCLE_ROOM_RING
		_ring.play()
		if phone != null and is_instance_valid(phone):
			phone.call("push_message", "chacha", "Chachu Nadeem", "Answer it, beta.", true)
	if _ring != null:
		var near := player != null and player.global_position.distance_to(UNCLE_ROOM_DOOR) < 2.8
		if near or st != 17 or _ring_t > 70.0:
			_ring.stop()
			_ring.queue_free()
			_ring = null
			_ring_t = -1.0
			if near and is_instance_valid(sqd):
				sqd.call("show_subtitle", "Noor", "It stopped.", 2.0)


func _on_replied(thread_id: String, choice: int, _text: String) -> void:
	if thread_id == "ammi" and _fired.has("arrived") and not _fired.has("ammi_back"):
		_fired["ammi_back"] = true
		phone.call("show_typing", "ammi", 3.0)
		await get_tree().create_timer(3.2).timeout
		if is_instance_valid(phone):
			phone.call("push_message", "ammi", "Ammi", "Shukar hai. Give him my salaam. Call me tomorrow, beta.", true)
	elif thread_id == "unknown" and not _fired.has("unknown_back"):
		_fired["unknown_back"] = true
		if choice == 0:
			phone.call("show_typing", "unknown", 5.0)
			await get_tree().create_timer(5.5).timeout
			if is_instance_valid(phone):
				phone.call("push_message", "unknown", "Unknown number", "You're at his house, aren't you?", true)
