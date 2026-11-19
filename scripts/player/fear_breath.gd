extends Node
## FearBreath: Arham's breathing follows his fear (on top of the stamina breaths and the tension heartbeat).
##   fear comes from: Chacha chasing you (full when he is close), Chacha simply near, sprinting / low stamina
##   breathing: a loop that gets louder and faster with fear; calm = almost inaudible
##   hiding with him close: you hold your breath (near silence) - when he has gone, one shaky exhale
## Uses the project's breath sound (assets/audio/amb_breath_own.tres - the real-SFX pass may replace the file behind
## that path; this code does not care). Created by the StoryQuestDirector.

const BREATH := "res://assets/audio/amb_breath_own.tres"
var sqd: Node = null
var _p: AudioStreamPlayer = null
var _fear := 0.0
var _held := false
var _held_t := 0.0
var _audible_wait: float = 0.0


func setup(director: Node) -> void:
	sqd = director
	name = "FearBreath"


func _ready() -> void:
	if not ResourceLoader.exists(BREATH):
		return
	var s := load(BREATH) as AudioStream
	if s == null:
		return
	s = s.duplicate() as AudioStream
	if s is AudioStreamWAV:
		var w := s as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		if w.loop_end <= 0:
			w.loop_end = int(w.get_length() * float(w.mix_rate))
	elif s is AudioStreamOggVorbis:
		(s as AudioStreamOggVorbis).loop = true
	_p = AudioStreamPlayer.new()
	_p.stream = s
	_p.bus = &"SFX" if AudioServer.get_bus_index("SFX") >= 0 else &"Master"
	_p.volume_db = -60.0
	add_child(_p)
	_p.play()


func _process(delta: float) -> void:
	if _p == null or sqd == null:
		return
	var player := sqd.get("player") as CharacterBody3D
	if player == null or not is_instance_valid(player) or not player.is_physics_processing():
		_p.volume_db = move_toward(_p.volume_db, -60.0, delta * 40.0)
		return
	var want := 0.0
	var g := sqd.get("guest_stalker") as Node3D
	var guest_near := false
	if g != null and is_instance_valid(g) and g.is_visible_in_tree():
		var d := g.global_position.distance_to(player.global_position)
		var st := int(g.get("state")) if g.get("state") != null else 0
		if st == 2:
			want = maxf(want, clampf(1.0 - (d - 8.0) / 12.0, 0.25, 1.0))
		elif d < 7.0:
			want = maxf(want, 0.45 * (1.0 - d / 7.0) + 0.15)
		guest_near = d < 6.0
	if bool(player.get("is_sprinting")):
		want = maxf(want, 0.5)
	var stamina = player.get("_stamina")
	var stamina_max = player.get("stamina_max")
	if stamina != null and stamina_max != null and float(stamina_max) > 0.0 and float(stamina) / float(stamina_max) < 0.3:
		want = maxf(want, 0.7)
	_fear = lerpf(_fear, want, 1.0 - exp(-(2.5 if want > _fear else 0.6) * delta))
	# Holding breath is a deliberate, finite action, not automatic immunity.
	var held_now: bool = bool(player.get("holding_breath"))
	if held_now:
		_held_t += delta
	elif _held and _held_t > 2.0:
		_exhale()
		_held_t = 0.0
	_held = held_now
	_audible_wait -= delta
	if not _held and guest_near and _fear > 0.35 and _audible_wait <= 0.0:
		_audible_wait = 2.5
		# A quiet breath reaches only a nearby hunter; holding it suppresses this event.
		Game.emit_noise(player.global_position, lerpf(0.025, 0.09, _fear))
	# [20 Nov] calm = silent (testers: "breathing like he ran 10 km while standing"); audible only once afraid
	var vol := -80.0 if _fear < 0.12 else lerpf(-38.0, -16.0, (_fear - 0.12) / 0.88)
	if _held:
		vol = -46.0
	_p.volume_db = lerpf(_p.volume_db, vol, 1.0 - exp(-4.0 * delta))
	_p.pitch_scale = lerpf(_p.pitch_scale, lerpf(0.94, 1.2, _fear), 1.0 - exp(-3.0 * delta))


func _exhale() -> void:
	var tw := create_tween()
	tw.tween_property(_p, "volume_db", -8.0, 0.25)
	tw.parallel().tween_property(_p, "pitch_scale", 0.8, 0.25)
	tw.tween_property(_p, "volume_db", -30.0, 1.4)
