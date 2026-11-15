extends CanvasLayer
## Navigation: a small marker on the thing the current objective needs (the story interactable enabled most recently).
## On screen: a thin diamond over it with the distance. Off screen / behind you: an arrow at the screen edge pointing the
## way. Another floor: "UPSTAIRS" / "DOWNSTAIRS" under the arrow. It stays out of the way: it appears a few seconds after a
## new objective, never during cut-scenes or when you are already close enough to see the prompt.
##   Created by StoryQuestDirector; reads its `player` and `_objective_source`.

const SHOW_AFTER := 4.0      # seconds after a new target before the marker fades in (read the objective first)
const NEAR := 2.2            # metres: the interact prompt takes over
const EDGE := 56.0           # px from the screen edge for the off-screen arrow
const COL := Color(0.92, 0.86, 0.74, 0.85)
const I18N := preload("res://scripts/systems/i18n.gd")

var director: Node = null
var _target: Node3D = null
var _since := 0.0
var _alpha := 0.0
var _draw: Control
var _label: Label


func _ready() -> void:
	layer = 4
	_draw = Control.new()
	_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.draw.connect(_on_draw)
	add_child(_draw)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", COL)
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 4)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw.add_child(_label)


func _pick_target() -> Node3D:
	if director == null:
		return null
	var player := director.get("player") as Node3D
	if player == null:
		return null
	# newest enabled story interactable; several enabled together (the captive items) -> the nearest of that batch.
	# Hiding spots are not objectives; anything far away (the other house, 400 m off) is a stale leftover.
	var cands: Array = []
	var newest := -1
	for n in director.find_children("*", "StaticBody3D", true, false):   # the captive chapter's interactables live under it too
		if not n.has_meta("enabled_at") or not bool(n.get_meta("enabled", false)) or bool(n.get_meta("ambient", false)):
			continue
		var pr := String(n.get_meta("prompt", "")).to_lower()
		if pr.begins_with("hide") or pr.contains("closet") or pr.begins_with("exit"):
			continue
		if (n as Node3D).global_position.distance_to(player.global_position) > 80.0:
			continue
		cands.append(n)
		newest = maxi(newest, int(n.get_meta("enabled_at")))
	var best: Node3D = null
	var best_d := INF
	for n in cands:
		if int(n.get_meta("enabled_at")) < newest - 2000:
			continue
		var d := (n as Node3D).global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = n as Node3D
	return best


var _scan := 0.0

func _process(delta: float) -> void:
	_scan -= delta
	var t := _target
	if _scan <= 0.0:
		_scan = 0.4
		t = _pick_target()
	if t != _target:
		_target = t
		_since = 0.0
	_since += delta
	var want := 0.0
	var player := director.get("player") as Node3D if director != null else null
	var cam := get_viewport().get_camera_3d()
	if _target != null and player != null and cam != null and _since > SHOW_AFTER and String(director.get("_objective_source")) != "" \
			and not bool(player.get("cine_lock")) and not get_tree().paused and player.is_physics_processing():
		if player.global_position.distance_to(_target.global_position) > NEAR:
			want = 1.0
	_alpha = move_toward(_alpha, want, delta * 2.0)
	_draw.queue_redraw()


func _on_draw() -> void:
	_label.visible = false
	if _alpha <= 0.01 or _target == null:
		return
	var cam := get_viewport().get_camera_3d()
	var player := director.get("player") as Node3D
	if cam == null or player == null:
		return
	var vs := _draw.size
	var tp := _target.global_position
	var dist := player.global_position.distance_to(tp)
	var dy := tp.y - player.global_position.y
	var floor_txt := ""
	if dy > 2.0:
		floor_txt = "UPSTAIRS"
	elif dy < -2.0:
		floor_txt = "DOWNSTAIRS" if tp.y > -0.5 else "BELOW"
	var c := COL
	c.a *= _alpha
	var behind := cam.is_position_behind(tp)
	var sp := cam.unproject_position(tp)
	var on_screen := not behind and sp.x > EDGE and sp.x < vs.x - EDGE and sp.y > EDGE and sp.y < vs.y - EDGE
	var txt := "%d m" % int(round(dist))
	if floor_txt != "":
		txt = I18N.t(floor_txt) + "  " + txt
	if on_screen:
		# diamond over the target
		var s := 9.0
		_draw.draw_polyline(PackedVector2Array([sp + Vector2(0, -s), sp + Vector2(s, 0), sp + Vector2(0, s), sp + Vector2(-s, 0), sp + Vector2(0, -s)]), c, 2.0, true)
		_place_label(txt, sp + Vector2(0, 14), c)
	else:
		# arrow on the screen edge, pointing toward the target
		var ctr := vs * 0.5
		var dir := (sp - ctr)
		if behind:
			dir = -dir
		if dir.length() < 1.0:
			dir = Vector2(0, 1)
		dir = dir.normalized()
		var half := ctr - Vector2(EDGE, EDGE)
		var k := minf(absf(half.x / dir.x) if absf(dir.x) > 0.001 else 1e9, absf(half.y / dir.y) if absf(dir.y) > 0.001 else 1e9)
		var p := ctr + dir * k
		var nrm := Vector2(-dir.y, dir.x)
		_draw.draw_colored_polygon(PackedVector2Array([p + dir * 12.0, p - dir * 6.0 + nrm * 9.0, p - dir * 6.0 - nrm * 9.0]), c)
		_place_label(txt, p - dir * 30.0, c)


func _place_label(txt: String, at: Vector2, c: Color) -> void:
	_label.visible = true
	_label.text = txt
	_label.modulate = Color(1, 1, 1, c.a / COL.a)
	_label.reset_size()
	_label.position = at - Vector2(_label.size.x * 0.5, 0)
