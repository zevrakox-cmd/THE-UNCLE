extends Node
## Ambience beds: recorded loops that crossfade with where the player stands (outside / inside / cellar) and the
## weather (rain from the blackout on). Calm play has no music: this IS the soundtrack, so levels are low and steady.
##   var beds := AmbienceBeds.new(); add_child(beds); beds.setup(player); beds.set_rain(true)
## Inside = there is a roof within 8 m above the player (one ray up), cellar = below y -1.
## Sources (CC0): OpenGameArt crickets, Freesound field-recorded wind/rain and interior window rain.
## Field-recorded wind/rain now use the processed CC0 library; see docs/ASSET_LICENSES.md.

const LAYERS := {
	"crickets": "res://assets/audio/ambience/crickets_night.ogg",
	"wind": "res://assets/audio/real/ambience/wind_soft_loop.ogg",
	"rain": "res://assets/audio/real/ambience/rain_outside_loop.ogg",
	"rain_in": "res://assets/audio/ambience/fs_rain_window_interior.ogg",
}
## target dB per area for each layer; -80 = off
const MIX := {
	"outside": {"crickets": -10.0, "wind": -12.0, "rain": -4.0, "rain_in": -80.0},
	"inside": {"crickets": -26.0, "wind": -22.0, "rain": -24.0, "rain_in": -14.0},
	"cellar": {"crickets": -80.0, "wind": -34.0, "rain": -30.0, "rain_in": -80.0},
}
const SOURCE_TRIM_DB := {"rain": -6.0}  # Recorded roof rain: preserve the existing outdoor-bed balance.
const FADE := 1.5
const DUCK_DB := -6.0   # while a line of dialogue plays
const AudioMix := preload("res://scripts/audio/audio_mix.gd")

var player: Node3D = null
var rain_on := false
var _players: Dictionary = {}
var _area := ""
var _check_t := 0.0
var _duck := 0.0
var _was_ducked := false
var _tweens: Dictionary = {}
var _insect_hush_db: float = 0.0


func set_insect_hush(db: float) -> void:
	var target: float = clampf(db, -30.0, 0.0)
	if absf(target - _insect_hush_db) < 0.5:
		return
	_insect_hush_db = target
	_update(true)


func setup(p: Node3D) -> void:
	player = p
	name = "AmbienceBeds"
	for id in LAYERS:
		var path: String = LAYERS[id]
		if not ResourceLoader.exists(path):
			continue
		var s: AudioStream = load(path)
		if s is AudioStreamMP3:
			(s as AudioStreamMP3).loop = true
		elif s is AudioStreamOggVorbis:
			(s as AudioStreamOggVorbis).loop = true
		var ap := AudioStreamPlayer.new()
		ap.name = "Bed_" + id
		ap.bus = "Ambient"
		ap.stream = s
		ap.volume_db = -80.0
		add_child(ap)
		ap.play(randf() * 5.0)   # never start every layer on the same frame of its loop
		_players[id] = ap
	_update(true)


func set_rain(on: bool) -> void:
	rain_on = on
	_update(true)


## Dialogue ducks the beds a little so lines sit on top without the world going dead.
func duck(seconds: float) -> void:
	_duck = maxf(_duck, seconds)


func _process(delta: float) -> void:
	_check_t -= delta
	_duck = maxf(_duck - delta, 0.0)
	if _check_t <= 0.0:
		_check_t = 0.4
		_update(false)


func _current_area() -> String:
	if player == null or not player.is_inside_tree():
		return "inside"
	if player.global_position.y < -1.0:
		return "cellar"
	var from := player.global_position + Vector3(0, 1.7, 0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0, 8.0, 0), 1)
	if player is CollisionObject3D:
		q.exclude = [(player as CollisionObject3D).get_rid()]
	var w3d: World3D = player.get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return "inside"
	return "outside" if w3d.direct_space_state.intersect_ray(q).is_empty() else "inside"


func _update(force: bool) -> void:
	var area := _current_area()
	var ducked := _duck > 0.0
	if area == _area and not force and ducked == _was_ducked:
		return
	_area = area
	_was_ducked = ducked
	var mix: Dictionary = MIX[area]
	for id in _players:
		var target: float = AudioMix.db("beds.%s.%s" % [area, id], float(mix.get(id, -80.0)))
		if target > -79.0:
			target += float(SOURCE_TRIM_DB.get(id, 0.0))
		if (id == "rain" or id == "rain_in") and (not rain_on or bool(Engine.get_meta("storm_active", false))):   # the storm has its own beds
			target = -80.0
		if id == "crickets" and (rain_on or bool(Engine.get_meta("storm_active", false))):
			target -= 10.0   # insects go quiet in the rain
		if id == "crickets" and target > -79.0:
			target += _insect_hush_db
		if _duck > 0.0 and target > -79.0:
			target += AudioMix.db("beds.duck_during_dialogue", DUCK_DB)
		var ap: AudioStreamPlayer = _players[id]
		if _tweens.has(id) and is_instance_valid(_tweens[id]) and (_tweens[id] as Tween).is_valid():
			(_tweens[id] as Tween).kill()
		var tw := create_tween()
		_tweens[id] = tw
		tw.tween_property(ap, "volume_db", target, FADE)
