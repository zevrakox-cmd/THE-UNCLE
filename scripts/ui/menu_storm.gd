extends Control
## The main menu's storm: slanted rain over the house at night, a rain bed under the music, and now and then a lightning
## flicker with the thunder rolling in after it (the same CC0 recordings as the game's storm, assets/audio/storm).
## Respects A11y.reduce_flashing (no flashes, the thunder stays).

const S := "res://assets/audio/storm/"
const THUNDER := ["thunder_far_a", "thunder_far_b", "thunder_roll_c", "thunder_close_b"]
const DROPS := 170

var _interior_backdrop := false
var _drops: Array[Vector3] = []   # x, y, speed
var _flash: ColorRect
var _bed: AudioStreamPlayer
var _thunder: AudioStreamPlayer
var _next := 6.0
var _last := -1
var _thunder_cache: Dictionary = {}


func _ready() -> void:
	_interior_backdrop = has_meta("interior_backdrop") and bool(get_meta("interior_backdrop"))
	for nm in THUNDER:
		var tp: String = S + String(nm) + ".ogg"
		if ResourceLoader.exists(tp):
			_thunder_cache[tp] = load(tp)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash = ColorRect.new()
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(0.75, 0.82, 1.0, 0.0)
	add_child(_flash)
	var indoor_bed := S + "rain_window_a.ogg"
	var bed_path := indoor_bed if _interior_backdrop and ResourceLoader.exists(indoor_bed) else S + "rain_ext_night.ogg"
	if ResourceLoader.exists(bed_path):
		var st := load(bed_path) as AudioStream
		if st is AudioStreamOggVorbis:
			(st as AudioStreamOggVorbis).loop = true
		_bed = AudioStreamPlayer.new()
		_bed.stream = st
		_bed.bus = "Ambient" if AudioServer.get_bus_index("Ambient") >= 0 else "Master"
		_bed.volume_db = -40.0
		add_child(_bed)
		_bed.play(randf() * 10.0)
		create_tween().tween_property(_bed, "volume_db", -15.0, 2.5)
	_thunder = AudioStreamPlayer.new()
	_thunder.bus = "Ambient" if AudioServer.get_bus_index("Ambient") >= 0 else "Master"
	add_child(_thunder)
	if not _interior_backdrop:
		resized.connect(_seed)
		_seed()


func _seed() -> void:
	_drops.clear()
	for i in DROPS:
		_drops.append(Vector3(randf() * maxf(size.x, 1.0), randf() * maxf(size.y, 1.0), randf_range(900.0, 1500.0)))


func _process(delta: float) -> void:
	if size.x < 10.0:
		return
	for i in _drops.size():
		var d := _drops[i]
		d.y += d.z * delta
		d.x -= d.z * 0.18 * delta
		if d.y > size.y or d.x < -20.0:
			d = Vector3(randf() * (size.x + 200.0), -randf() * 60.0, randf_range(900.0, 1500.0))
		_drops[i] = d
	if not _interior_backdrop:
		queue_redraw()
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(11.0, 26.0)
		_strike()


func _draw() -> void:
	var col := Color(0.70, 0.76, 0.9, 0.16)
	for d in _drops:
		var ln := d.z * 0.022
		draw_line(Vector2(d.x, d.y), Vector2(d.x + ln * 0.18, d.y - ln), col, 1.0)


func _strike() -> void:
	var a11y := get_node_or_null("/root/A11y")
	var calm := a11y != null and bool(a11y.get("reduce_flashing"))
	if not calm and not _interior_backdrop:
		var tw := create_tween()
		tw.tween_property(_flash, "color:a", 0.22, 0.04)
		tw.tween_property(_flash, "color:a", 0.03, 0.06)
		tw.tween_property(_flash, "color:a", 0.15, 0.05)
		tw.tween_property(_flash, "color:a", 0.0, 0.4)
	var i := randi() % THUNDER.size()
	if i == _last:
		i = (i + 1) % THUNDER.size()
	_last = i
	var path: String = S + String(THUNDER[i]) + ".ogg"
	if ResourceLoader.exists(path):
		get_tree().create_timer(randf_range(0.8, 2.6)).timeout.connect(func() -> void:
			if is_inside_tree():
				_thunder.stream = _thunder_cache.get(path, null) if _thunder_cache.has(path) else load(path)
				_thunder.volume_db = -9.0
				_thunder.play())


func fade_out(t: float) -> void:
	if _bed != null:
		create_tween().tween_property(_bed, "volume_db", -60.0, t)
