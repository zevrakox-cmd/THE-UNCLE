class_name Typewriter
extends RefCounted
## Dialogue text that types itself out (developer, 17 Nov). With the voices off (the default) this IS the voice: the
## words arrive letter by letter with a soft key-tick, hesitate on "..." and commas, and each speaker has their own
## tone - Chachu low and slow, Noor quick and light, Farhan clipped. With voices on, the same reveal runs fast and silent
## so the caption keeps pace with the take. Works for Urdu Nastaliq too (characters are counted after shaping).
##
##   Typewriter.reveal(label, seconds_on_screen, speaker_en)

const TICKS := ["res://assets/audio/ui/text_tick_01.wav", "res://assets/audio/ui/text_tick_02.wav",
		"res://assets/audio/ui/text_tick_03.wav", "res://assets/audio/ui/text_tick_04.wav"]
const I18N := preload("res://scripts/systems/i18n.gd")

## speaker → [characters per second, tick pitch, tick level dB]
const VOICES := {
	"chachu": [22.0, 0.72, -23.0],
	"noor": [34.0, 1.12, -25.0],
	"farhan": [30.0, 0.88, -24.0],
	"attendant": [26.0, 0.83, -24.0],
	"broadcast": [40.0, 1.08, -29.0],
	"": [30.0, 1.0, -25.0],
}
const MIN_TICK_GAP := 0.07
const PAUSES := {".": 0.20, "!": 0.20, "?": 0.22, ",": 0.09, ";": 0.12, ":": 0.10, "—": 0.14, "-": 0.04, "۔": 0.20, "،": 0.09, "؟": 0.22}

static var _streams: Array[AudioStream] = []


static func reveal(label: Label, seconds: float, speaker: String = "") -> void:
	if label == null or not is_instance_valid(label) or not label.is_inside_tree():
		return
	var old: Variant = label.get_meta("_tw_tween") if label.has_meta("_tw_tween") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	var text := label.text
	var total := label.get_total_character_count()
	if total <= 0 or text.is_empty():
		label.visible_ratio = 1.0
		return
	var voiced := I18N.voices_on()
	var v: Array = VOICES[_voice_key(speaker)]
	var cps: float = 70.0 if voiced else float(v[0])
	if I18N.sub_lang() == "ur":
		cps *= 0.8   # Nastaliq reads slower
	# When each character appears: a steady rate plus a breath after punctuation (not when voiced - the take sets the pace).
	var times := PackedFloat32Array()
	times.resize(total)
	var clock := 0.0
	var chars := text.length()
	for i in total:
		times[i] = clock
		clock += 1.0 / cps
		if not voiced and i < chars:
			clock += float(PAUSES.get(text[i], 0.0)) * (1.0 if i + 1 >= chars or text[i + 1] in [" ", "\n", ".", "\""] else 0.0)
	# Never longer than three quarters of the time the line is on screen: the reader always gets the whole line.
	var budget := maxf(0.25, seconds * 0.75)
	var scale := minf(1.0, budget / maxf(clock, 0.001))
	var span := clock * scale
	label.visible_characters = 0
	var tick_player: AudioStreamPlayer = null
	if not voiced:
		tick_player = _ticker(label)
	var state := {"shown": 0, "last_tick": -1.0}
	var step := func(t: float) -> void:
		if not is_instance_valid(label):
			return
		var shown: int = state["shown"]
		while shown < total and times[shown] * scale <= t:
			shown += 1
		if shown == int(state["shown"]):
			return
		label.visible_characters = shown
		var ch: String = text[mini(shown - 1, chars - 1)] if chars > 0 else " "
		state["shown"] = shown
		if tick_player != null and ch.strip_edges() != "" and not PAUSES.has(ch) and t - float(state["last_tick"]) >= MIN_TICK_GAP:
			state["last_tick"] = t
			_tick(tick_player, float(v[1]), float(v[2]))
	var tw := label.create_tween()
	tw.tween_method(step, 0.0, span, span)
	tw.tween_callback(func() -> void:
		if is_instance_valid(label):
			label.visible_characters = -1)
	label.set_meta("_tw_tween", tw)


## Show the whole line at once (a skipped line, or a label that is being cleared).
static func finish(label: Label) -> void:
	if label == null or not is_instance_valid(label):
		return
	var old: Variant = label.get_meta("_tw_tween") if label.has_meta("_tw_tween") else null
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	label.visible_characters = -1


static func _voice_key(speaker: String) -> String:
	var s := speaker.to_lower()
	for pair in [["chachu", "Chachu Nadeem"], ["uncle", "Chachu Nadeem"], ["noor", "Noor"], ["farhan", "Sub-Inspector Farhan Ali"],
			["attendant", "Attendant"], ["newsreader", "Newsreader"], ["anchor", "TV Anchor"], ["radio", "Newsreader"]]:
		var ur := I18N.speaker(String(pair[1]), "ur")
		if s.contains(String(pair[0])) or (ur != String(pair[1]) and speaker.contains(ur)):
			var k := String(pair[0])
			if k == "uncle":
				return "chachu"
			if k in ["newsreader", "anchor", "radio"]:
				return "broadcast"
			return k
	return ""


static func _ticker(label: Label) -> AudioStreamPlayer:
	var p := label.get_node_or_null("TypeTicks") as AudioStreamPlayer
	if p != null:
		return p
	if _streams.is_empty():
		for path in TICKS:
			if ResourceLoader.exists(path):
				_streams.append(load(path) as AudioStream)
	if _streams.is_empty():
		return null
	var poly := AudioStreamPolyphonic.new()
	poly.polyphony = 4
	p = AudioStreamPlayer.new()
	p.name = "TypeTicks"
	p.stream = poly
	p.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	label.add_child(p)
	p.play()
	return p


static func _tick(p: AudioStreamPlayer, pitch: float, db: float) -> void:
	if not is_instance_valid(p) or _streams.is_empty():
		return
	if not p.playing:
		p.play()
	var pb := p.get_stream_playback() as AudioStreamPlaybackPolyphonic
	if pb == null:
		return
	var s: AudioStream = _streams[randi() % _streams.size()]
	pb.play_stream(s, 0.0, db + randf_range(-1.5, 1.0), pitch * randf_range(0.95, 1.05))
