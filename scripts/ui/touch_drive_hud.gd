extends Control
## TouchDriveHud (21 Nov, developer: "the driving HUD and the car controller are trash"): a mobile driving layout like
## the driving games players know.
##   Left thumb:  a steering wheel. Drag it sideways (or round): analog steering, springs back to the centre on release,
##                with a red top marker so you can see how far it is turned. The car's own wheel turns with it.
##   Right thumb: GAS (tall) and BRAKE (wide) pedals that sink when pressed; slide between them without lifting.
##   Above them:  a small speedometer.
## Native touch owns independent steer and pedal axes. The intro reads them without the keyboard vector's circular clamp;
## capture never mutates keyboard actions. Drawn in code (no textures): sharp at any phone DPI.
##   hud.speed_source = func() -> float: return speed_mps
##   hud.steer_enabled = false   # the self-driving forest stretch: the wheel dims and does nothing

const I18N := preload("res://scripts/systems/i18n.gd")
const BONE := Color(0.86, 0.83, 0.76, 1.0)
const BLOOD_HI := Color(0.86, 0.10, 0.09, 1.0)
const FILL := Color(0.05, 0.05, 0.06, 0.42)
const MAX_TURN := 2.1           # the drawn wheel turns up to ~120 degrees each way
const RETURN_SPEED := 7.0       # spring back to the centre (per second, exponential)
const STEER_DRAG_MIN := 0.02    # same signal floor as action dispatch; no steering lock change
const TIM := preload("res://scripts/ui/touch_input_maths.gd")   # P1-12: steering deadzone 0.06 + curve 1.5
enum SteerDrag { UNDECIDED, SLIDE, RIM }

var speed_source: Callable = Callable()
var steer_enabled := true:
	set(v):
		if v == steer_enabled:
			return
		steer_enabled = v
		if not v:
			_steer_touch = -1
		queue_redraw()

var _font: Font = null
var _r := 100.0                 # wheel radius (px)
var _wheel_c := Vector2.ZERO
var _gas := Rect2()
var _brake := Rect2()
var _steer := 0.0               # -1 left .. +1 right
var _steer_touch := -1
var _steer_x0 := 0.0
var _steer_drag := SteerDrag.UNDECIDED
var _steer_last_angle := 0.0
var _steer_arc := 0.0
var _steer_on_rim := false
var _steer_v0 := 0.0
var _pedal_touch := {}          # captured touch index -> "gas", "brake", or "" off both
var _gas_on := false
var _brake_on := false
var _kmh := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://assets/ui/fonts/Inter-Variable.ttf"):
		_font = load("res://assets/ui/fonts/Inter-Variable.ttf") as Font
	else:
		_font = ThemeDB.fallback_font
	get_viewport().size_changed.connect(_layout)
	_layout()


# Keep the steering capture disc and the pedal hitboxes inside the usable screen.
static func _drive_layout_for(safe: Rect2) -> Array:
	var r := minf(clampf(safe.size.y * 0.17, 84.0, 170.0), minf(safe.size.x / 5.1, safe.size.y / 2.8))
	var m := r * 0.32
	var wheel := Vector2(safe.position.x + m + r * 1.08, safe.end.y - m - r * 1.02)
	var gas := Rect2(safe.end.x - m - r * 0.66, safe.end.y - m - r * 1.32, r * 0.66, r * 1.32)
	var brake := Rect2(gas.position.x - r * 0.24 - r * 0.95, safe.end.y - m - r * 0.78, r * 0.95, r * 0.78)
	return [r, wheel, gas, brake]


func _layout() -> void:
	var safe := get_viewport_rect()
	if OS.has_feature("mobile"):
		var display_safe := DisplayServer.get_display_safe_area()
		if display_safe.has_area():
			var mapped := get_viewport().get_screen_transform().affine_inverse() * Rect2(display_safe)
			var overlap := safe.intersection(mapped)
			if overlap.has_area():
				safe = overlap
	if not safe.has_area():
		_release_all()
		return
	var next := _drive_layout_for(safe)
	if _wheel_c != next[1] or _gas != next[2] or _brake != next[3]:
		_release_all() # Rotation/resize invalidates contacts captured in the old geometry.
	_r = next[0]
	_wheel_c = next[1]
	_gas = next[2]
	_brake = next[3]
	queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.canceled or not t.pressed:
			if _end_touch(t.index):
				get_viewport().set_input_as_handled()
		else:
			if t.index == _steer_touch or _pedal_touch.has(t.index):
				get_viewport().set_input_as_handled()
				return
			if steer_enabled and _steer_touch < 0 and t.position.distance_to(_wheel_c) < _r * 1.25:
				_steer_touch = t.index
				_steer_x0 = t.position.x
				var wheel_offset := t.position - _wheel_c
				_steer_drag = SteerDrag.UNDECIDED
				_steer_last_angle = wheel_offset.angle()
				_steer_arc = 0.0
				_steer_on_rim = wheel_offset.length() > _r * 0.45
				_steer_v0 = _steer
				get_viewport().set_input_as_handled()
				return
			var p := _pedal_at(t.position)
			if p != "":
				_pedal_touch[t.index] = p
				get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _steer_touch:
			_update_steer_drag(d.position)
			get_viewport().set_input_as_handled()
		elif _pedal_touch.has(d.index):
			# Keep ownership across the gap so sliding to the other pedal works, but
			# stop applying the old pedal while this finger is outside both hit areas.
			_pedal_touch[d.index] = _pedal_at(d.position)
			get_viewport().set_input_as_handled()



## Establish one intent per contact; never compete between axes on each frame.
## Incremental wrapped differences preserve the sign as a thumb crosses ±PI.
func _update_steer_drag(pos: Vector2) -> void:
	var slide := (pos.x - _steer_x0) / (_r * 1.05)
	var offset := pos - _wheel_c
	var on_rim := offset.length() > _r * 0.45
	if on_rim:
		var now := offset.angle()
		if _steer_on_rim:
			var turn := wrapf(now - _steer_last_angle, -PI, PI)
			# Clamp the accumulator at lock so reversing responds immediately.
			_steer_arc = clampf(_steer_arc + turn, (-1.0 - _steer_v0) * MAX_TURN, (1.0 - _steer_v0) * MAX_TURN)
		_steer_last_angle = now
	_steer_on_rim = on_rim  # rebases after a hub crossing, where angle is undefined
	var rim := _steer_arc / MAX_TURN
	if _steer_drag == SteerDrag.UNDECIDED:
		if maxf(absf(slide), absf(rim)) <= STEER_DRAG_MIN:
			return
		_steer_drag = SteerDrag.SLIDE if absf(slide) >= absf(rim) else SteerDrag.RIM
	var movement := slide if _steer_drag == SteerDrag.SLIDE else rim
	_steer = clampf(_steer_v0 + movement, -1.0, 1.0)


func _end_touch(index: int) -> bool:
	if index == _steer_touch:
		_steer_touch = -1
		return true
	return _pedal_touch.erase(index)


func _pedal_at(pos: Vector2) -> String:
	if _gas.grow(_r * 0.12).has_point(pos):
		return "gas"
	if _brake.grow(_r * 0.12).has_point(pos):
		return "brake"
	return ""


# x = steer right+, y = brake+ / gas-. Read per contact, not through Input.get_vector.
func read_drive_axes(physical: Vector2) -> Vector2:
	if not is_visible_in_tree():
		return physical
	var axes := physical
	if steer_enabled and (_steer_touch >= 0 or (is_zero_approx(axes.x) and absf(_steer) > 0.01)):
		axes.x = TIM.shape_steer(_steer)
	if not _pedal_touch.is_empty():
		var pedals := _pedal_flags()
		axes.y = float(pedals.y - pedals.x)
	return axes


func read_gas_pressed(physical_gas: bool) -> bool:
	if not is_visible_in_tree() or _pedal_touch.is_empty():
		return physical_gas
	return _pedal_flags().x != 0


func _pedal_flags() -> Vector2i:
	var result := Vector2i.ZERO
	for i in _pedal_touch:
		var pedal: String = _pedal_touch[i]
		if pedal == "gas":
			result.x = 1
		elif pedal == "brake":
			result.y = 1
	return result


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		_release_all()
		return
	if _steer_touch < 0:
		_steer = lerpf(_steer, 0.0, 1.0 - exp(-RETURN_SPEED * delta))
		if absf(_steer) < 0.01:
			_steer = 0.0
	var pedals := _pedal_flags()
	var gas := pedals.x != 0
	var brake := pedals.y != 0
	var kmh := int(round(absf(float(speed_source.call())) * 3.6)) if speed_source.is_valid() else 0
	if gas != _gas_on or brake != _brake_on or kmh != _kmh or _steer_touch >= 0 or absf(_steer) > 0.0:
		_gas_on = gas
		_brake_on = brake
		_kmh = kmh
		queue_redraw()


func _release_all() -> void:
	_pedal_touch.clear()
	_steer_touch = -1
	var redraw := _steer != 0.0 or _gas_on or _brake_on
	_steer = 0.0
	_gas_on = false
	_brake_on = false
	if redraw and is_inside_tree():
		queue_redraw()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		_release_all()


func _exit_tree() -> void:
	_release_all()


func _draw() -> void:
	_draw_wheel()
	_draw_pedal(_brake, _brake_on, I18N.t("BRAKE"), false)
	_draw_pedal(_gas, _gas_on, I18N.t("GAS"), true)
	# speedometer above the pedals
	var sp := Vector2(_brake.position.x, _gas.position.y - _r * 0.18)
	var big := int(_r * 0.42)
	draw_string(_font, sp, str(_kmh), HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(BONE, 0.95))
	var w := _font.get_string_size(str(_kmh), HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	draw_string(_font, sp + Vector2(w + _r * 0.08, 0), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, int(_r * 0.17), Color(BONE, 0.7))


func _draw_wheel() -> void:
	var a := 1.0 if steer_enabled else 0.35
	var ang := _steer * MAX_TURN
	draw_set_transform(_wheel_c, ang, Vector2.ONE)
	var r := _r
	draw_circle(Vector2.ZERO, r, Color(FILL, FILL.a * a))
	# rim: a thick bone ring with a darker inner edge (a leather grip)
	draw_arc(Vector2.ZERO, r * 0.9, 0.0, TAU, 72, Color(BONE, 0.88 * a), r * 0.17, true)
	draw_arc(Vector2.ZERO, r * 0.8, 0.0, TAU, 72, Color(0.0, 0.0, 0.0, 0.35 * a), r * 0.03, true)
	# three spokes (left, right, bottom) into the hub
	for sa in [PI, 0.0, PI * 0.5]:
		var dir := Vector2.from_angle(sa)
		draw_line(dir * r * 0.24, dir * r * 0.82, Color(BONE, 0.8 * a), r * 0.13, true)
	draw_circle(Vector2.ZERO, r * 0.27, Color(BONE, 0.85 * a))
	draw_circle(Vector2.ZERO, r * 0.19, Color(0.08, 0.07, 0.07, 0.9 * a))
	# the top marker: shows how far the wheel is turned
	draw_line(Vector2(0, -r * 0.99), Vector2(0, -r * 0.81), Color(BLOOD_HI, 0.95 * a), r * 0.09, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_pedal(rc: Rect2, on: bool, label: String, tall: bool) -> void:
	var r := rc
	if on:
		r = Rect2(rc.position + Vector2(rc.size.x * 0.03, rc.size.y * 0.05), rc.size * Vector2(0.94, 0.95))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(BONE, 0.32) if on else FILL
	sb.border_color = Color(BONE, 0.95 if on else 0.8)
	sb.set_border_width_all(int(maxf(2.0, _r * 0.035)))
	sb.set_corner_radius_all(int(_r * 0.14))
	sb.anti_aliasing = true
	sb.corner_detail = 12
	draw_style_box(sb, r)
	# rubber grip ribs
	var ribs := 6 if tall else 4
	for i in ribs:
		var t := (float(i) + 1.0) / float(ribs + 1)
		var y := r.position.y + r.size.y * (0.12 + t * 0.62)
		draw_line(Vector2(r.position.x + r.size.x * 0.2, y), Vector2(r.end.x - r.size.x * 0.2, y), Color(BONE, 0.45 if on else 0.3), maxf(2.0, _r * 0.03), true)
	var fs := int(_r * 0.17)
	var lw := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, Vector2(r.get_center().x - lw * 0.5, r.end.y - r.size.y * 0.08), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(BONE, 0.95))
