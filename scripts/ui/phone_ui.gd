extends CanvasLayer
## PhoneUI: Arham's phone. A small phone icon top-right (red unread badge) opens a portrait phone with Messages, Map and
## Notes. Opens from the icon, a notification banner or the "phone" action (P / joypad BACK); Esc, P, CLOSE, Android back
## or a tap outside puts it away. The game is paused while it is open. Everything is built from Controls and draw calls.
##   var phone := preload("res://scripts/ui/phone_ui.gd").new(); add_child(phone); phone.setup(director)
##   phone.push_message("chacha", "Chacha Nadeem", "Beta, your room is ready. Just like when you were small.")
##   phone.set_route(points, dest, "12 Briar Lane, Gulgasht Colony"); phone.set_tracker(car)

signal opened
signal closed
signal thread_read(thread_id: String)
signal replied(thread_id: String, choice_index: int, text_en: String)

const UI := preload("res://scripts/ui/chilla_ui.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const ItemSfx := preload("res://scripts/systems/item_sfx.gd")
const MC := preload("res://scripts/ui/mobile_controls.gd")
const LOCAL_UR := "res://data/phone_strings_ur.json"   # phone-only Urdu, used until merged into i18n_ur.json
const REPLIES_DATA: String = "res://data/phone_replies.json"
const DEFAULT_REPLIES: Dictionary = {
	"ammi": ["Reached the petrol pump. Almost there.", "Don't worry Ammi, I'll call you.", "Ok"],
	"chacha": ["On my way, Chachu.", "Thank you Chachu, see you soon."],
}
const MAP_ZOOM_MIN: float = 0.5
const MAP_ZOOM_MAX: float = 6.0
const ICON_ALERT_SECONDS: float = 1.6
const PING := "res://assets/audio/real/ui/phone_notif_ping.ogg"
const ETA_SPEED := 40.0 / 3.6                            # m/s
const APPS := ["messages", "map", "notes"]
const APP_NAMES := {"messages": "Messages", "map": "Map", "notes": "Notes"}

const SCREEN_BG := Color(0.030, 0.032, 0.036, 1.0)
const BEZEL := Color(0.045, 0.043, 0.046, 1.0)
const BEZEL_EDGE := Color(0.16, 0.15, 0.145, 1.0)
const TILE_BG := Color(0.060, 0.058, 0.062, 1.0)
const BUBBLE := Color(0.150, 0.148, 0.155, 1.0)
const BUBBLE_OUT: Color = Color(0.19, 0.075, 0.055, 1.0)
const ROW_HOT := Color(0.090, 0.030, 0.035, 1.0)
const MAP_GROUND := Color(0.075, 0.092, 0.080, 1.0)
const MAP_GRID := Color(0.105, 0.125, 0.110, 1.0)
const MAP_ROAD_EDGE := Color(0.040, 0.045, 0.042, 1.0)
const MAP_ROAD := Color(0.30, 0.31, 0.29, 1.0)
const MAP_DONE := Color(0.36, 0.08, 0.08, 1.0)

var available: bool = true:
	set(v):
		available = v
		_update_icon()
var clock_text: String = "8:21 PM":
	set(v):
		clock_text = v
		_refresh_status()
var signal_bars: int = 2:
	set(v):
		signal_bars = clampi(v, 0, 4)
		_refresh_status()
var battery_pct: int = 23:
	set(v):
		var was := battery_pct
		battery_pct = clampi(v, 0, 100)
		_refresh_status()
		# a real phone chirps once when it drops into the red (15 %, then 5 %)
		for mark in [15, 5]:
			if was > mark and battery_pct <= mark and battery_pct > 0 and is_inside_tree():
				var s := load("res://assets/audio/real/cc0/low_battery.tres") as AudioStream
				if s != null:
					var p := AudioStreamPlayer.new()
					p.stream = s
					p.volume_db = -10.0
					p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
					add_child(p)
					p.finished.connect(p.queue_free)
					p.play()
				break

static var _local: Dictionary = {}
static var _local_loaded := false

var _director: Node = null
var _tracker: Node3D = null
var _threads: Dictionary = {}          # id -> {"name", "msgs": Array[{"text", "time", "outgoing"}], "unread"}
var _reply_offers: Dictionary = {}     # id -> {"choices": Array[String], "version": int}
var _reply_version: int = 0
var _default_replies: Dictionary = {}
var _replies_loaded: bool = false
var _typing_left: Dictionary = {}      # id -> seconds; runs while the phone pauses the game
var _reply_buttons: Array[Button] = []
var _reply_scroll: ScrollContainer = null
var _reply_press_scroll: int = 0
var _typing_canvas: Control = null
var _thread_scroll_restore: int = -1
var _order: Array[String] = []         # thread ids, most recent first
var _notes: Array[Dictionary] = []     # {"title": String, "text": String}
var _pts := PackedVector2Array()       # route in world XZ (ends at the destination)
var _after := PackedFloat32Array()     # route length after the end of segment i
var _dest := Vector2.ZERO
var _has_dest := false
var _dest_label := ""
var _map_labels: Array[Dictionary] = [] # {"world": Vector2 (XZ), "text": String (English)}
var _map_follow: bool = true
var _map_centre: Vector2 = Vector2.ZERO
var _map_base_scale: float = 1.0       # canvas units / world metre, frozen during manual exploration
var _map_zoom: float = 1.0            # relative to the last automatically fitted view
var _map_touches: Dictionary = {}     # captured finger index -> map-local point
var _map_mouse_drag: bool = false
var _map_mouse_last: Vector2 = Vector2.ZERO
var _map_recentre: Button = null
var _icon_alert_left: float = 0.0

var _open := false
var _was_paused := false
var _prev_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _app := "home"
var _cur_thread := ""
var _cur_note := -1
var _built_lang := ""
var _k := 1.0                          # viewport units per dp (>= 1)
var _touch_k: float = 1.0              # uncapped dp scale for minimum touch targets
var _view := Vector2(1280, 720)
var _screen_w := 300.0
var _screen_h: float = 600.0
var _press_scroll := 0
var _map_tick := 0.0
var _buzz_stream: AudioStream = null
var _banner_tw: Tween = null
var _banner_thread := ""

var _hud: Control = null
var _icon: Button = null
var _banner: PanelContainer = null
var _banner_from: Label = null
var _banner_text: Label = null
var _banner_app: Label = null
var _phone_root: Control = null
var _frame: Panel = null
var _status_time: Label = null
var _status_sig: Label = null
var _status_carrier: Label = null
## the phone and the network are parodies (no real brands): a "Samtong" handset on the "Zang" network
const BRAND := "SAMTONG"
const CARRIER := "Zang 4G"
var _status_bat: Label = null
var _status_draw: Control = null
var _header: VBoxContainer = null
var _title: Label = null
var _content: MarginContainer = null
var _nav_back: Button = null
var _scroll: ScrollContainer = null
var _map_canvas: Control = null
var _map_dist: Label = null
var _map_eta: Label = null


func _ready() -> void:
	layer = 118
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("phone_ui")
	_ensure_action()
	_build()
	get_viewport().size_changed.connect(_on_resize)


static func _ensure_action() -> void:
	if InputMap.has_action("phone"):
		return
	InputMap.add_action("phone")
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_P
	InputMap.action_add_event("phone", ev)
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_BACK
	InputMap.action_add_event("phone", jb)


# ---- public API -------------------------------------------------------------------------------------------------------
func setup(director: Node) -> void:
	_director = director


func push_message(thread_id: String, sender_en: String, text_en: String, notify: bool = true) -> void:
	if not _threads.has(thread_id):
		_threads[thread_id] = {"name": sender_en, "msgs": [], "unread": 0}
	var th: Dictionary = _threads[thread_id]
	_typing_left.erase(thread_id)
	(th["msgs"] as Array).append({"text": text_en, "time": clock_text, "outgoing": false})
	_icon_alert_left = ICON_ALERT_SECONDS
	_order.erase(thread_id)
	_order.push_front(thread_id)
	if _open and _app == "thread" and _cur_thread == thread_id:
		thread_read.emit(thread_id)
	else:
		th["unread"] = int(th["unread"]) + 1
	if _open:
		if _app == "home" or _app == "messages" or _app == "thread":
			_show(_app)
		if notify:
			_buzz()
	elif notify:
		_show_banner(thread_id, sender_en, text_en)
		_buzz()
	if _icon != null:
		_icon.queue_redraw()


## Replace this thread's pending choices. Empty choices dismiss the offer; at most three are shown.
## Offers may precede the first incoming message. Nothing is automatically offered or sent.
func offer_replies(thread_id: String, choices_en: Array[String]) -> void:
	var choices: Array[String] = []
	for text_en: String in choices_en:
		if not text_en.strip_edges().is_empty():
			choices.append(text_en)
		if choices.size() == 3:
			break
	_reply_version += 1
	if choices.is_empty():
		_reply_offers.erase(thread_id)
	else:
		_reply_offers[thread_id] = {"choices": choices, "version": _reply_version}
	_refresh_thread_view(thread_id)


## Director convenience: explicitly offer the built-in (or optional JSON override) choices.
func offer_default_replies(thread_id: String) -> void:
	_load_default_replies()
	var choices: Array[String] = []
	var entries: Array = _default_replies.get(thread_id, [])
	for entry: String in entries:
		choices.append(entry)
	offer_replies(thread_id, choices)


## The next incoming message removes the indicator immediately; timeout also removes it.
## Call from replied, then schedule push_message in the director (the phone never invents a response).
func show_typing(thread_id: String, seconds: float) -> void:
	if is_finite(seconds) and seconds > 0.0:
		_typing_left[thread_id] = seconds
	else:
		_typing_left.erase(thread_id)
	_refresh_thread_view(thread_id)


func add_map_label(world_pos: Vector3, text_en: String) -> void:
	var map_point: Vector2 = Vector2(world_pos.x, world_pos.z)
	if not map_point.is_finite() or text_en.strip_edges().is_empty():
		return
	for entry: Dictionary in _map_labels:
		var label_world: Vector2 = entry["world"]
		if String(entry["text"]) == text_en and label_world.is_equal_approx(map_point):
			return
	_map_labels.append({"world": map_point, "text": text_en})
	if is_instance_valid(_map_canvas):
		_map_canvas.queue_redraw()


func _load_default_replies() -> void:
	if _replies_loaded:
		return
	_replies_loaded = true
	_default_replies = DEFAULT_REPLIES.duplicate(true)
	if not FileAccess.file_exists(REPLIES_DATA):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(REPLIES_DATA))
	if not parsed is Dictionary:
		return
	for thread_key: Variant in parsed:
		var entries: Variant = (parsed as Dictionary)[thread_key]
		if not thread_key is String or not entries is Array:
			continue
		var choices: Array[String] = []
		for entry: Variant in entries:
			if entry is String and not String(entry).strip_edges().is_empty():
				choices.append(String(entry))
			if choices.size() == 3:
				break
		if not choices.is_empty():
			_default_replies[String(thread_key)] = choices


func _on_reply(thread_id: String, choice_index: int, offer_version: int) -> void:
	if not _open or _app != "thread" or _cur_thread != thread_id or not _reply_offers.has(thread_id):
		return
	if is_instance_valid(_reply_scroll) and absi(_reply_scroll.scroll_vertical - _reply_press_scroll) > int(6.0 * _k):
		return
	var offer: Dictionary = _reply_offers[thread_id]
	var choices: Array = offer["choices"]
	if int(offer["version"]) != offer_version or choice_index < 0 or choice_index >= choices.size():
		return
	var text_en: String = choices[choice_index]
	_reply_offers.erase(thread_id)   # Consume before rebuilding/emitting: stale/double taps cannot send twice.
	var th: Dictionary = _threads[thread_id]
	(th["msgs"] as Array).append({"text": text_en, "time": clock_text, "outgoing": true})
	_order.erase(thread_id)
	_order.push_front(thread_id)
	_tap(1.0)
	_show("thread")
	replied.emit(thread_id, choice_index, text_en)   # English source text, including when UI language is Urdu.


func _on_reply_down() -> void:
	_reply_press_scroll = _reply_scroll.scroll_vertical if is_instance_valid(_reply_scroll) else 0


func _refresh_thread_view(thread_id: String) -> void:
	if not _open or _app != "thread" or _cur_thread != thread_id or _content == null:
		return
	if is_instance_valid(_scroll):
		var bar: VScrollBar = _scroll.get_v_scroll_bar()
		if float(_scroll.scroll_vertical) + bar.page < bar.max_value - 8.0 * _k:
			_thread_scroll_restore = _scroll.scroll_vertical
	_show("thread")


func set_route(points_world: PackedVector3Array, dest_world: Vector3, dest_label_en: String) -> void:
	_pts = PackedVector2Array()
	for p: Vector3 in points_world:
		_pts.append(Vector2(p.x, p.z))
	_dest = Vector2(dest_world.x, dest_world.z)
	_dest_label = dest_label_en
	_has_dest = not (points_world.is_empty() and dest_label_en == "")
	if not _has_dest:
		_pts = PackedVector2Array()
	elif _pts.is_empty() or _pts[_pts.size() - 1].distance_to(_dest) > 0.5:
		_pts.append(_dest)
	_after = PackedFloat32Array()
	_after.resize(maxi(_pts.size() - 1, 0))
	var acc := 0.0
	for i in range(_pts.size() - 2, -1, -1):
		_after[i] = acc
		acc += _pts[i].distance_to(_pts[i + 1])
	if _open and _app == "map":
		_update_map_info()


func set_tracker(node: Node3D) -> void:
	_tracker = node


func add_note(title_en: String, text_en: String) -> void:
	_notes.append({"title": title_en, "text": text_en})
	if _open and _app == "notes":
		_show("notes")


func open_app(app: String) -> void:
	if not is_inside_tree():
		return
	if _built_lang != I18N.ui_lang():
		_build()   # the UI language changed since the phone was built
	if not _open:
		_open = true
		_was_paused = get_tree().paused
		_prev_mouse = Input.mouse_mode
		get_tree().paused = true
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_phone_root.visible = true
		_hide_banner()
		_update_icon()
		ItemSfx.play(get_tree(), "phone_open")
		opened.emit()
	_show(app if (app == "home" or APPS.has(app)) else "home")


func close_phone() -> void:
	if not _open:
		return
	_open = false
	_phone_root.visible = false
	_scroll = null
	_reset_map_gesture()
	get_tree().paused = _was_paused
	Input.mouse_mode = _prev_mouse
	ItemSfx.play(get_tree(), "phone_close")
	_update_icon()
	closed.emit()


func is_open() -> bool:
	return _open


# ---- input ------------------------------------------------------------------------------------------------------------
func _input(event: InputEvent) -> void:
	if not _open:
		return
	if _app == "map" and is_instance_valid(_map_canvas) and _handle_map_input(event):
		get_viewport().set_input_as_handled()
		return
	if (event.is_action_pressed("phone") or event.is_action_pressed("ui_cancel")) and not event.is_echo():
		close_phone()
		get_viewport().set_input_as_handled()
		return
	var reply_focused: bool = _reply_buttons.has(get_viewport().gui_get_focus_owner())
	if not reply_focused and _scroll != null and is_instance_valid(_scroll) and (_app == "thread" or _app == "note"):
		if event.is_action_pressed("ui_down", true):
			_scroll.scroll_vertical += int(60.0 * _k)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("ui_up", true):
			_scroll.scroll_vertical -= int(60.0 * _k)
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("phone") and not event.is_echo() and not _open and _can_open():
		open_app("home")
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_reset_map_gesture()


func _can_open() -> bool:
	return available and not _open and is_inside_tree() and not get_tree().paused and not _other_ui_open() and not _screen_blacked_out()


## No phone while the screen is black: a knock-out, a cut, a loading fade (playtest 16 Nov: it opened over the
## knock-out screen).
func _screen_blacked_out() -> bool:
	if _director != null and is_instance_valid(_director):
		var fade = _director.get("_fade_rect")
		if fade is ColorRect and (fade as ColorRect).is_visible_in_tree() and (fade as ColorRect).color.a > 0.35:
			return true
		if _director.get("_catch_active") == true:
			return true
	for n in get_tree().get_nodes_in_group("loading_screen"):
		if n is CanvasItem and (n as CanvasItem).is_visible_in_tree():
			return true
	return false


var _inventory_cache: Node = null
var _inventory_cache_at: int = -1000

func _other_ui_open() -> bool:
	var g: Node = Game
	if g != null and g.has_method("is_ui_open") and bool(g.call("is_ui_open")):
		return true
	if Time.get_ticks_msec() - _inventory_cache_at >= 500:
		_inventory_cache_at = Time.get_ticks_msec()
		_inventory_cache = get_tree().get_first_node_in_group("inventory_menu")
	return is_instance_valid(_inventory_cache) and bool(_inventory_cache.call("is_open"))


func _pressed(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT
	return event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed


func _on_dim_input(event: InputEvent) -> void:
	if _pressed(event):
		close_phone()


func _on_banner_input(event: InputEvent) -> void:
	if not _pressed(event):
		return
	_banner.accept_event()
	if _can_open() and _threads.has(_banner_thread):
		open_app("messages")
		_open_thread(_banner_thread)


func _on_icon() -> void:
	if _can_open():
		open_app("home")


func _on_tile(kind: String) -> void:
	_tap(1.0)
	_show(kind)


func _on_back() -> void:
	_tap(0.82)
	match _app:
		"thread":
			_show("messages")
		"note":
			_show("notes")
		"home":
			close_phone()
		_:
			_show("home")


func _on_home() -> void:
	_tap(1.0)
	_show("home")


func _on_close() -> void:
	_tap(0.82)
	close_phone()


func _on_row_down() -> void:
	_press_scroll = _scroll.scroll_vertical if (_scroll != null and is_instance_valid(_scroll)) else 0


## A drag that scrolled the list is not a tap on the row it started on.
func _scrolled() -> bool:
	return _scroll != null and is_instance_valid(_scroll) and absi(_scroll.scroll_vertical - _press_scroll) > int(6.0 * _k)


func _on_thread_row(id: String) -> void:
	if not _scrolled():
		_tap(1.0)
		_open_thread(id)


func _on_note_row(i: int) -> void:
	if not _scrolled():
		_tap(1.0)
		_cur_note = i
		_show("note")


func _open_thread(id: String) -> void:
	if not _threads.has(id):
		return
	_cur_thread = id
	var th: Dictionary = _threads[id]
	th["unread"] = 0
	_show("thread")
	if _icon != null:
		_icon.queue_redraw()
	thread_read.emit(id)


# ---- per frame --------------------------------------------------------------------------------------------------------
func _process(delta: float) -> void:
	_update_icon()
	if _icon_alert_left > 0.0:
		_icon_alert_left = maxf(0.0, _icon_alert_left - delta)
		if is_instance_valid(_icon):
			_icon.queue_redraw()
	var typing_changed: bool = false
	for thread_id: String in _typing_left.keys():
		var remaining: float = float(_typing_left[thread_id]) - delta
		if remaining <= 0.0:
			_typing_left.erase(thread_id)
			typing_changed = typing_changed or thread_id == _cur_thread
		else:
			_typing_left[thread_id] = remaining
	if typing_changed:
		_refresh_thread_view(_cur_thread)
	if _open and _app == "thread" and is_instance_valid(_typing_canvas):
		_typing_canvas.queue_redraw()
	if _open and _app == "map" and _map_canvas != null and is_instance_valid(_map_canvas):
		_map_canvas.queue_redraw()
		_map_tick -= delta
		if _map_tick <= 0.0:
			_map_tick = 0.25
			_update_map_info()


func _update_icon() -> void:
	if _icon == null or not is_inside_tree():
		return
	var want := available and not _open and not get_tree().paused and not _other_ui_open() and not _screen_blacked_out()   # nothing on the knock-out black (Argon 015734)
	if _icon.visible != want:
		_icon.visible = want


func _on_resize() -> void:
	_build()
	if _open:
		_show(_app)


# ---- text helpers -----------------------------------------------------------------------------------------------------
func _tr(en: String) -> String:
	if en == "" or not I18N.is_ur_ui():
		return en
	var r := I18N.t(en)
	if r != en:
		return r
	if not _local_loaded:
		_local_loaded = true
		if FileAccess.file_exists(LOCAL_UR):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(LOCAL_UR))
			if typeof(parsed) == TYPE_DICTIONARY:
				var d: Variant = (parsed as Dictionary).get("strings", {})
				if typeof(d) == TYPE_DICTIONARY:
					_local = d
	return String(_local[en]) if _local.has(en) else en


func _text_font() -> Font:
	var f: Font = I18N.font_for("ur") if I18N.is_ur_ui() else UI.font(UI.FONT_UI)
	return f if f != null else ThemeDB.fallback_font


func _font_px(base: int) -> int:
	var px := int(round(float(base) * _k))
	return int(float(px) * 1.12) if I18N.is_ur_ui() else px


func _line_h(base: int) -> float:
	return _text_font().get_height(_font_px(base))


func _style(c: Control, base: int) -> void:
	var px := int(round(float(base) * _k))
	if I18N.is_ur_ui():
		I18N.style_text(c, "ur", px)
	else:
		c.add_theme_font_size_override("font_size", px)
		var f := UI.font(UI.FONT_UI)
		if f != null:
			c.add_theme_font_override("font", f)


func _lbl(text: String, base: int, color: Color = Color(0.86, 0.83, 0.76, 1.0), wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style(l, base)
	return l


func _one_line(l: Label) -> Label:
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _box(bg: Color, border: Color = Color(0, 0, 0, 0), bw: int = 0, radius: float = 0.0, pad: Vector2 = Vector2.ZERO) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(int(radius))
	sb.content_margin_left = pad.x
	sb.content_margin_right = pad.x
	sb.content_margin_top = pad.y
	sb.content_margin_bottom = pad.y
	return sb


func _fmt_dist(m: float) -> String:
	if m < 1000.0:
		return _tr("%d m") % (int(round(m / 10.0)) * 10)
	return _tr("%.1f km") % (m / 1000.0)


func _unread_total() -> int:
	var n := 0
	for id: String in _threads:
		n += int((_threads[id] as Dictionary)["unread"])
	return n


func _safe_margins() -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var scr := DisplayServer.screen_get_size()
	if scr.x <= 0 or scr.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var sx := _view.x / float(scr.x)
	var sy := _view.y / float(scr.y)
	return Vector4(safe.position.x * sx, safe.position.y * sy, (scr.x - safe.end.x) * sx, (scr.y - safe.end.y) * sy)


# ---- building ---------------------------------------------------------------------------------------------------------
func _build() -> void:
	_reset_map_gesture()
	if _hud != null:
		_hud.hide()
		_hud.queue_free()
	if _phone_root != null:
		_phone_root.hide()
		_phone_root.queue_free()
	if _banner_tw != null:
		_banner_tw.kill()
	_scroll = null
	_map_canvas = null
	_map_dist = null
	_map_eta = null
	_map_recentre = null
	_typing_canvas = null
	_reply_buttons.clear()
	_reply_scroll = null
	_built_lang = I18N.ui_lang()
	_view = get_viewport().get_visible_rect().size
	_touch_k = maxf(1.0, MC.dp_scale(_view, false))
	_k = clampf(_touch_k, 1.0, 1.75)
	var m := _safe_margins()
	# -- HUD: icon + notification banner
	_hud = Control.new()
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	_icon = Button.new()
	_icon.flat = true
	_icon.focus_mode = Control.FOCUS_NONE
	_icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_icon.tooltip_text = _tr("Phone")
	_icon.accessibility_name = _tr("Phone")
	_icon.mouse_force_pass_scroll_events = false
	for state: String in ["normal", "hover", "pressed", "focus"]:
		_icon.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var isz := ceilf(56.0 * _touch_k)
	_icon.custom_minimum_size = Vector2(isz, isz)
	_icon.size = Vector2(isz, isz)
	_icon.position = Vector2(_view.x - m.z - isz - roundf(14.0 * _k), m.y + roundf(12.0 * _k))
	_icon.draw.connect(_draw_icon)
	_icon.pressed.connect(_on_icon)
	_icon.button_down.connect(_icon.queue_redraw)
	_icon.button_up.connect(_icon.queue_redraw)
	_hud.add_child(_icon)
	_banner = PanelContainer.new()
	var bsb := _box(Color(0.05, 0.048, 0.052, 0.97), UI.BLOOD, 1, 6.0 * _k, Vector2(14.0 * _k, 9.0 * _k))
	bsb.border_width_left = maxi(3, int(4.0 * _k))
	bsb.shadow_color = Color(0, 0, 0, 0.6)
	bsb.shadow_size = int(10.0 * _k)
	_banner.add_theme_stylebox_override("panel", bsb)
	_banner.mouse_filter = Control.MOUSE_FILTER_STOP
	_banner.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_banner.gui_input.connect(_on_banner_input)
	_banner.visible = false
	var brow := HBoxContainer.new()
	brow.add_theme_constant_override("separation", int(12.0 * _k))
	brow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.add_child(brow)
	var bg := Control.new()
	bg.custom_minimum_size = Vector2(30, 30) * _k
	bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.draw.connect(_draw_glyph.bind(bg, "messages", false))
	brow.add_child(bg)
	var bcol := VBoxContainer.new()
	bcol.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bcol.add_theme_constant_override("separation", 0)
	bcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brow.add_child(bcol)
	_banner_app = _one_line(_lbl(_tr("Messages") + "  •  " + _tr("now"), 12, UI.DIM))
	bcol.add_child(_banner_app)
	_banner_from = _one_line(_lbl("", 16, UI.BONE))
	_banner_text = _one_line(_lbl("", 15, UI.DIM))
	bcol.add_child(_banner_from)
	bcol.add_child(_banner_text)
	_hud.add_child(_banner)
	# -- the phone
	_phone_root = Control.new()
	_phone_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phone_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_phone_root.mouse_force_pass_scroll_events = false
	if I18N.is_ur_ui():
		_phone_root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_phone_root.visible = _open
	add_child(_phone_root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(_on_dim_input)
	_phone_root.add_child(dim)
	var ph := roundf(_view.y * 0.92)
	var pw := roundf(clampf(ph * 0.5 * maxf(1.0, _k * 0.8), ph * 0.48, minf(_view.x * 0.6, ph * 0.75)))
	_frame = Panel.new()
	var fsb := _box(BEZEL, BEZEL_EDGE, maxi(2, int(2.0 * _k)), 30.0 * _k)
	fsb.shadow_color = Color(0, 0, 0, 0.7)
	fsb.shadow_size = int(24.0 * _k)
	_frame.add_theme_stylebox_override("panel", fsb)
	_frame.size = Vector2(pw, ph)
	_frame.position = ((_view - _frame.size) * 0.5).floor()
	_frame.draw.connect(_draw_bezel)
	_phone_root.add_child(_frame)
	var side := roundf(10.0 * _k)
	var top := roundf(30.0 * _k)
	var bot := roundf(22.0 * _k)
	var screen := Panel.new()
	screen.add_theme_stylebox_override("panel", _box(SCREEN_BG, Color(0, 0, 0, 1), 1, 14.0 * _k))
	screen.position = Vector2(side, top)
	screen.size = Vector2(pw - side * 2.0, ph - top - bot)
	screen.clip_contents = true
	_frame.add_child(screen)
	_screen_w = screen.size.x
	_screen_h = screen.size.y
	var vb := VBoxContainer.new()
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.add_theme_constant_override("separation", 0)
	screen.add_child(vb)
	# status bar
	var smar := MarginContainer.new()
	smar.add_theme_constant_override("margin_left", int(16.0 * _k))
	smar.add_theme_constant_override("margin_right", int(16.0 * _k))
	smar.add_theme_constant_override("margin_top", int(5.0 * _k))
	smar.add_theme_constant_override("margin_bottom", int(3.0 * _k))
	vb.add_child(smar)
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", int(6.0 * _k))
	smar.add_child(srow)
	_status_time = _lbl(clock_text, 15, UI.BONE)
	srow.add_child(_status_time)
	_status_carrier = _lbl(CARRIER, 13, UI.DIM)
	srow.add_child(_status_carrier)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	srow.add_child(sp)
	_status_sig = _lbl("", 15, UI.BLOOD_HI)
	srow.add_child(_status_sig)
	_status_draw = Control.new()
	_status_draw.custom_minimum_size = Vector2(52.0, 18.0) * _k
	_status_draw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_status_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_draw.draw.connect(_draw_status)
	srow.add_child(_status_draw)
	_status_bat = _lbl("", 15, UI.BONE)
	srow.add_child(_status_bat)
	# app header
	_header = VBoxContainer.new()
	_header.add_theme_constant_override("separation", 0)
	vb.add_child(_header)
	var hmar := MarginContainer.new()
	hmar.add_theme_constant_override("margin_left", int(16.0 * _k))
	hmar.add_theme_constant_override("margin_right", int(16.0 * _k))
	hmar.add_theme_constant_override("margin_top", int(6.0 * _k))
	hmar.add_theme_constant_override("margin_bottom", int(8.0 * _k))
	_header.add_child(hmar)
	_title = _one_line(_lbl("", 20, UI.BONE))
	hmar.add_child(_title)
	_header.add_child(UI.divider(1.0))
	# content
	_content = MarginContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.mouse_filter = Control.MOUSE_FILTER_PASS
	vb.add_child(_content)
	# navigation bar
	vb.add_child(UI.divider(1.0))
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 0)
	vb.add_child(nav)
	_nav_back = _nav_button("BACK", _on_back)
	nav.add_child(_nav_back)
	nav.add_child(_nav_button("HOME", _on_home))
	nav.add_child(_nav_button("CLOSE", _on_close))
	# glass: a cracked corner
	var crack := Control.new()
	crack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crack.draw.connect(_draw_crack.bind(crack))
	screen.add_child(crack)
	_refresh_status()
	_update_icon()


func _nav_button(text_en: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = _tr(text_en)
	b.focus_mode = Control.FOCUS_ALL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, roundf(44.0 * _k))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_style(b, 15)
	b.add_theme_color_override("font_color", UI.DIM)
	b.add_theme_color_override("font_hover_color", UI.BONE)
	b.add_theme_color_override("font_focus_color", UI.BONE)
	b.add_theme_color_override("font_pressed_color", UI.BLOOD_HI)
	var hot := _box(ROW_HOT, UI.BLOOD, 0)
	hot.border_width_top = maxi(2, int(2.0 * _k))
	b.add_theme_stylebox_override("normal", _box(Color(0, 0, 0, 0)))
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	b.add_theme_stylebox_override("pressed", hot)
	b.pressed.connect(cb)
	return b


func _row(height: float) -> Button:
	var b := Button.new()
	b.mouse_filter = Control.MOUSE_FILTER_PASS   # drags fall through to the ScrollContainer
	b.focus_mode = Control.FOCUS_ALL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_stylebox_override("normal", _box(Color(0, 0, 0, 0)))
	b.add_theme_stylebox_override("hover", _box(Color(1, 1, 1, 0.035)))
	var hot := _box(ROW_HOT, UI.BLOOD_HI, 0)
	hot.border_width_left = maxi(2, int(3.0 * _k))
	b.add_theme_stylebox_override("pressed", hot)
	b.add_theme_stylebox_override("focus", hot)
	b.button_down.connect(_on_row_down)
	return b


func _row_box(b: Button) -> HBoxContainer:
	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = roundf(14.0 * _k)
	hb.offset_right = -roundf(14.0 * _k)
	hb.add_theme_constant_override("separation", int(10.0 * _k))
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(hb)
	return hb


func _make_scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.scroll_deadzone = int(12.0 * _k)
	sc.follow_focus = true
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar := sc.get_v_scroll_bar()
	bar.custom_minimum_size.x = roundf(5.0 * _k)
	bar.add_theme_stylebox_override("scroll", _box(Color(0, 0, 0, 0)))
	bar.add_theme_stylebox_override("grabber", _box(UI.LINE, Color(0, 0, 0, 0), 0, 3.0 * _k))
	bar.add_theme_stylebox_override("grabber_highlight", _box(UI.DIM, Color(0, 0, 0, 0), 0, 3.0 * _k))
	bar.add_theme_stylebox_override("grabber_pressed", _box(UI.DIM, Color(0, 0, 0, 0), 0, 3.0 * _k))
	_scroll = sc
	return sc


func _list_box(sc: ScrollContainer, sep: float, pad: float) -> VBoxContainer:
	var mar := MarginContainer.new()
	mar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mar.mouse_filter = Control.MOUSE_FILTER_PASS
	for s in ["left", "right", "top", "bottom"]:
		mar.add_theme_constant_override("margin_" + String(s), int(pad * _k))
	sc.add_child(mar)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_theme_constant_override("separation", int(sep * _k))
	mar.add_child(col)
	return col


# ---- views ------------------------------------------------------------------------------------------------------------
func _show(app: String) -> void:
	if _content == null:
		return
	_reset_map_gesture()
	_app = app
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_scroll = null
	_map_canvas = null
	_map_dist = null
	_map_eta = null
	_map_recentre = null
	_typing_canvas = null
	_reply_buttons.clear()
	_reply_scroll = null
	_header.visible = app != "home"
	_nav_back.focus_neighbor_top = NodePath("")
	match app:
		"messages":
			_build_messages()
		"thread":
			_build_thread()
		"map":
			_build_map()
		"notes":
			_build_notes()
		"note":
			_build_note()
		_:
			_app = "home"
			_build_home()
	_refresh_status()
	if _icon != null:
		_icon.queue_redraw()


func _empty(text_en: String) -> void:
	var l := _lbl(_tr(text_en), 16, UI.DIM)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_content.add_child(l)
	_nav_back.grab_focus()


const WALLPAPER := "res://assets/story_art/phone_wallpaper.png"   # docs/prompts/IMAGE_TASKS.md #4 (optional)

func _build_home() -> void:
	# the old family photo behind the clock, dimmed (only once the image exists - IMAGE_TASKS #4)
	if ResourceLoader.exists(WALLPAPER):
		var wp := TextureRect.new()
		wp.texture = load(WALLPAPER) as Texture2D
		wp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		wp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		wp.modulate = Color(0.55, 0.52, 0.5, 1.0)
		wp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_content.add_child(wp)
	var mar := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		mar.add_theme_constant_override("margin_" + String(s), int(14.0 * _k))
	_content.add_child(mar)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", int(6.0 * _k))
	mar.add_child(col)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 22.0 * _k)
	col.add_child(gap)
	var clock := _lbl(clock_text, 52, UI.BONE)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(clock)
	var n := _unread_total()
	var summary := _tr("No new messages") if n == 0 else (_tr("1 new message") if n == 1 else _tr("%d new messages") % n)
	var sub := _lbl(summary, 15, UI.BLOOD_HI if n > 0 else UI.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(fill)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", int(10.0 * _k))
	col.add_child(grid)
	var tw := floorf((_screen_w - 28.0 * _k - 20.0 * _k) / 3.0)
	var first: Button = null
	for kind: String in APPS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.custom_minimum_size = Vector2(tw, tw * 0.5 + _line_h(14) + 26.0 * _k)
		b.add_theme_stylebox_override("normal", _box(TILE_BG, UI.LINE, 1, 10.0 * _k))
		b.add_theme_stylebox_override("hover", _box(TILE_BG, UI.BONE, 1, 10.0 * _k))
		b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), UI.BLOOD_HI, maxi(2, int(2.0 * _k)), 10.0 * _k))
		b.add_theme_stylebox_override("pressed", _box(ROW_HOT, UI.BLOOD_HI, maxi(2, int(2.0 * _k)), 10.0 * _k))
		var tcol := VBoxContainer.new()
		tcol.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tcol.alignment = BoxContainer.ALIGNMENT_CENTER
		tcol.add_theme_constant_override("separation", int(4.0 * _k))
		tcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tcol)
		var g := Control.new()
		g.custom_minimum_size = Vector2(tw * 0.5, tw * 0.5)
		g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.draw.connect(_draw_glyph.bind(g, kind, true))
		tcol.add_child(g)
		var l := _lbl(_tr(String(APP_NAMES[kind])), 14, UI.BONE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tcol.add_child(l)
		b.pressed.connect(_on_tile.bind(kind))
		grid.add_child(b)
		if first == null:
			first = b
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 10.0 * _k)
	col.add_child(gap2)
	first.grab_focus()


func _build_messages() -> void:
	_title.text = _tr("Messages")
	if _order.is_empty():
		_empty("No messages")
		return
	var sc := _make_scroll()
	_content.add_child(sc)
	var list := _list_box(sc, 0.0, 0.0)
	var rh := _line_h(17) + _line_h(15) + 20.0 * _k
	var first: Button = null
	for id: String in _order:
		var th: Dictionary = _threads[id]
		var msgs: Array = th["msgs"]
		var last: Dictionary = msgs[msgs.size() - 1]
		var unread := int(th["unread"]) > 0
		var shown := _tr(String(th["name"]))
		var b := _row(rh)
		var hb := _row_box(b)
		var av := Control.new()
		av.custom_minimum_size = Vector2(40, 40) * _k
		av.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		av.mouse_filter = Control.MOUSE_FILTER_IGNORE
		av.draw.connect(_draw_avatar.bind(av, shown, id == "news"))
		hb.add_child(av)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(col)
		col.add_child(_one_line(_lbl(shown, 17, UI.BONE)))
		col.add_child(_one_line(_lbl(_tr(String(last["text"])), 15, UI.BONE if unread else UI.DIM)))
		var side := VBoxContainer.new()
		side.alignment = BoxContainer.ALIGNMENT_CENTER
		side.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(side)
		side.add_child(_lbl(String(last["time"]), 13, UI.BLOOD_HI if unread else UI.DIM))
		if unread:
			var dot := Control.new()
			dot.custom_minimum_size = Vector2(12, 12) * _k
			dot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
			dot.draw.connect(func() -> void: dot.draw_circle(dot.size * 0.5, 5.0 * _k, UI.BLOOD_HI))
			side.add_child(dot)
		b.pressed.connect(_on_thread_row.bind(id))
		list.add_child(b)
		list.add_child(UI.divider(1.0))
		if first == null:
			first = b
	first.grab_focus()


func _build_thread() -> void:
	if not _threads.has(_cur_thread):
		_title.text = _tr("Messages")
		_empty("No messages")
		return
	var th: Dictionary = _threads[_cur_thread]
	_title.text = _tr(String(th["name"]))
	var thread_col: VBoxContainer = VBoxContainer.new()
	thread_col.add_theme_constant_override("separation", 0)
	_content.add_child(thread_col)
	var sc: ScrollContainer = _make_scroll()
	sc.custom_minimum_size.y = 32.0 * _k
	thread_col.add_child(sc)
	var col := _list_box(sc, 12.0, 12.0)
	var f := _text_font()
	var fs := _font_px(17)
	var maxw := floorf(_screen_w * 0.76 - 24.0 * _k)
	for msg: Dictionary in th["msgs"]:
		var text := _tr(String(msg["text"]))
		var outgoing: bool = bool(msg.get("outgoing", false))
		var align_right: bool = outgoing != I18N.is_ur_ui()
		var row := HBoxContainer.new()
		# Explicit sides: incoming left/outgoing right in English, reversed in Urdu.
		row.layout_direction = Control.LAYOUT_DIRECTION_LTR
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		col.add_child(row)
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sp.mouse_filter = Control.MOUSE_FILTER_PASS
		if align_right:
			row.add_child(sp)
		var box := VBoxContainer.new()
		box.layout_direction = Control.LAYOUT_DIRECTION_RTL if I18N.is_ur_ui() else Control.LAYOUT_DIRECTION_LTR
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		box.add_theme_constant_override("separation", int(3.0 * _k))
		row.add_child(box)
		var bubble := PanelContainer.new()
		bubble.mouse_filter = Control.MOUSE_FILTER_PASS
		var sb := _box(BUBBLE_OUT if outgoing else BUBBLE, Color(0, 0, 0, 0), 0, 10.0 * _k, Vector2(12.0 * _k, 8.0 * _k))
		if align_right:
			sb.corner_radius_top_right = int(2.0 * _k)
		else:
			sb.corner_radius_top_left = int(2.0 * _k)
		bubble.add_theme_stylebox_override("panel", sb)
		box.add_child(bubble)
		var l := _lbl(text, 17, UI.BONE, true)
		l.custom_minimum_size.x = minf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 4.0, maxw)
		bubble.add_child(l)
		var receipt: Label = _lbl(String(msg["time"]) + (" · " + _tr("Delivered") if outgoing else ""), 13, UI.DIM)
		receipt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if align_right else HORIZONTAL_ALIGNMENT_LEFT
		box.add_child(receipt)
		if not align_right:
			row.add_child(sp)
	if _typing_left.has(_cur_thread):
		_add_typing_bubble(col)
	_build_reply_choices(thread_col)
	if _reply_buttons.is_empty():
		_nav_back.grab_focus()
	else:
		_reply_buttons[0].grab_focus()
	var restore_scroll: int = _thread_scroll_restore
	_thread_scroll_restore = -1
	if restore_scroll >= 0:
		_restore_thread_scroll(sc, restore_scroll)
	else:
		_scroll_to_end(sc)


func _build_reply_choices(thread_col: VBoxContainer) -> void:
	if not _reply_offers.has(_cur_thread):
		return
	var offer: Dictionary = _reply_offers[_cur_thread]
	var choices: Array = offer["choices"]
	var status_margin: Control = _status_time.get_parent().get_parent() as Control
	var navigation: Control = _nav_back.get_parent() as Control
	var content_height: float = _screen_h - status_margin.get_combined_minimum_size().y - _header.get_combined_minimum_size().y - navigation.get_combined_minimum_size().y - 2.0
	# Keep history visible; unusually long director strings can scroll within this pinned shelf.
	var shelf_budget: float = maxf(48.0 * _touch_k, content_height - 32.0 * _k)
	var row_budget: float = maxf(48.0 * _touch_k, (shelf_budget - 14.0 * _k) / float(choices.size()))
	_reply_scroll = ScrollContainer.new()
	_reply_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_reply_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_reply_scroll.follow_focus = true
	_reply_scroll.scroll_deadzone = int(12.0 * _k)
	_reply_scroll.mouse_force_pass_scroll_events = false
	thread_col.add_child(_reply_scroll)
	var shelf: MarginContainer = MarginContainer.new()
	shelf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for edge: String in ["left", "right", "top", "bottom"]:
		shelf.add_theme_constant_override("margin_" + edge, int((8.0 if edge == "left" or edge == "right" else 4.0) * _k))
	_reply_scroll.add_child(shelf)
	var choices_col: VBoxContainer = VBoxContainer.new()
	choices_col.add_theme_constant_override("separation", int(3.0 * _k))
	shelf.add_child(choices_col)
	var text_width: float = maxf(40.0 * _k, floorf(_screen_w - 52.0 * _k))
	var shelf_height: float = 8.0 * _k + float(choices.size() - 1) * 3.0 * _k
	for choice_index: int in choices.size():
		var shown: String = _tr(String(choices[choice_index]))
		var button: Button = Button.new()
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.mouse_force_pass_scroll_events = false
		button.accessibility_name = shown
		var text_base: int = 15
		var extent: Vector2 = _text_font().get_multiline_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, text_width, _font_px(text_base))
		while extent.y + 8.0 * _k > row_budget and text_base > 11:
			text_base -= 1
			extent = _text_font().get_multiline_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, text_width, _font_px(text_base))
		button.custom_minimum_size.y = ceilf(maxf(48.0 * _touch_k, extent.y + 8.0 * _k))
		shelf_height += button.custom_minimum_size.y
		button.add_theme_stylebox_override("normal", _box(BUBBLE_OUT.darkened(0.3), UI.BLOOD, 1, 6.0 * _k))
		button.add_theme_stylebox_override("hover", _box(BUBBLE_OUT, UI.BONE, 1, 6.0 * _k))
		button.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), UI.BLOOD_HI, 2, 6.0 * _k))
		button.add_theme_stylebox_override("pressed", _box(ROW_HOT, UI.BLOOD_HI, 2, 6.0 * _k))
		var label: Label = _lbl(shown, text_base, UI.BONE, true)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.offset_left = roundf(12.0 * _k)
		label.offset_right = -roundf(12.0 * _k)
		label.offset_top = roundf(4.0 * _k)
		label.offset_bottom = -roundf(4.0 * _k)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if I18N.is_ur_ui() else HORIZONTAL_ALIGNMENT_LEFT
		button.add_child(label)
		button.button_down.connect(_on_reply_down)
		button.pressed.connect(_on_reply.bind(_cur_thread, choice_index, int(offer["version"])))
		choices_col.add_child(button)
		_reply_buttons.append(button)
	_reply_scroll.custom_minimum_size.y = ceilf(minf(shelf_height, shelf_budget))
	for choice_index: int in _reply_buttons.size():
		var button: Button = _reply_buttons[choice_index]
		button.focus_neighbor_top = _reply_buttons[maxi(0, choice_index - 1)].get_path()
		button.focus_neighbor_bottom = _reply_buttons[choice_index + 1].get_path() if choice_index + 1 < _reply_buttons.size() else _nav_back.get_path()
	_nav_back.focus_neighbor_top = _reply_buttons[_reply_buttons.size() - 1].get_path()


func _add_typing_bubble(col: VBoxContainer) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	col.add_child(row)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_PASS
	if I18N.is_ur_ui():
		row.add_child(spacer)
	var typing_col: VBoxContainer = VBoxContainer.new()
	typing_col.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(typing_col)
	var bubble: PanelContainer = PanelContainer.new()
	bubble.mouse_filter = Control.MOUSE_FILTER_PASS
	bubble.add_theme_stylebox_override("panel", _box(BUBBLE, Color(0, 0, 0, 0), 0, 10.0 * _k, Vector2(8, 6) * _k))
	typing_col.add_child(bubble)
	_typing_canvas = Control.new()
	_typing_canvas.custom_minimum_size = Vector2(44, 20) * _k
	_typing_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_typing_canvas.draw.connect(_draw_typing)
	bubble.add_child(_typing_canvas)
	typing_col.add_child(_lbl(_tr("typing..."), 13, UI.DIM))
	if not I18N.is_ur_ui():
		row.add_child(spacer)


func _draw_typing() -> void:
	var phase: float = float(Time.get_ticks_msec()) / 1000.0 * 5.0
	for dot_index: int in 3:
		var bright: float = 0.35 + 0.65 * maxf(0.0, sin(phase - float(dot_index) * 0.8))
		var dot_centre: Vector2 = _typing_canvas.size * 0.5 + Vector2((float(dot_index) - 1.0) * 12.0 * _k, 0)
		_typing_canvas.draw_circle(dot_centre, 2.5 * _k, Color(UI.BONE, bright))


func _restore_thread_scroll(sc: ScrollContainer, scroll_offset: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(sc):
		sc.scroll_vertical = scroll_offset


func _scroll_to_end(sc: ScrollContainer) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(sc):
		sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value)


func _build_notes() -> void:
	_title.text = _tr("Notes")
	if _notes.is_empty():
		_empty("No notes")
		return
	var sc := _make_scroll()
	_content.add_child(sc)
	var list := _list_box(sc, 0.0, 0.0)
	var rh := _line_h(17) + _line_h(15) + 20.0 * _k
	var first: Button = null
	for i in _notes.size():
		var nd: Dictionary = _notes[i]
		var b := _row(rh)
		var hb := _row_box(b)
		var g := Control.new()
		g.custom_minimum_size = Vector2(34, 34) * _k
		g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		g.draw.connect(_draw_glyph.bind(g, "notes", false))
		hb.add_child(g)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.add_theme_constant_override("separation", 0)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(col)
		col.add_child(_one_line(_lbl(_tr(String(nd["title"])), 17, UI.BONE)))
		col.add_child(_one_line(_lbl(_tr(String(nd["text"])), 15, UI.DIM)))
		b.pressed.connect(_on_note_row.bind(i))
		list.add_child(b)
		list.add_child(UI.divider(1.0))
		if first == null:
			first = b
	first.grab_focus()


func _build_note() -> void:
	if _cur_note < 0 or _cur_note >= _notes.size():
		_title.text = _tr("Notes")
		_empty("No notes")
		return
	var nd: Dictionary = _notes[_cur_note]
	_title.text = _tr(String(nd["title"]))
	var sc := _make_scroll()
	_content.add_child(sc)
	var col := _list_box(sc, 0.0, 16.0)
	var l := _lbl(_tr(String(nd["text"])), 17, UI.BONE, true)
	l.custom_minimum_size.x = floorf(_screen_w - 40.0 * _k)
	l.add_theme_constant_override("line_spacing", int(4.0 * _k))
	col.add_child(l)
	_nav_back.grab_focus()


func _build_map() -> void:
	_title.text = _tr("Map")
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	_content.add_child(col)
	# Clip through a parent as well: manually projected route geometry can lie outside the map.
	var map_clip: Control = Control.new()
	map_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_clip.clip_contents = true
	map_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(map_clip)
	_map_canvas = Control.new()
	_map_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_canvas.clip_contents = true
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_canvas.mouse_force_pass_scroll_events = false
	_map_canvas.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_map_canvas.gui_input.connect(_on_map_gui_input)
	_map_canvas.draw.connect(_draw_map)
	map_clip.add_child(_map_canvas)
	_map_recentre = Button.new()
	_map_recentre.custom_minimum_size = Vector2(48, 48) * _touch_k
	_map_recentre.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_map_recentre.offset_left = -48.0 * _touch_k - 8.0 * _k
	_map_recentre.offset_right = -8.0 * _k
	_map_recentre.offset_top = 8.0 * _k
	_map_recentre.offset_bottom = 48.0 * _touch_k + 8.0 * _k
	_map_recentre.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_map_recentre.mouse_force_pass_scroll_events = false
	_map_recentre.tooltip_text = _tr("Re-centre")
	_map_recentre.accessibility_name = _tr("Re-centre")
	_map_recentre.add_theme_stylebox_override("normal", _box(Color(0.02, 0.025, 0.023, 0.9), UI.LINE, 1, 6.0 * _k))
	_map_recentre.add_theme_stylebox_override("hover", _box(TILE_BG, UI.BONE, 1, 6.0 * _k))
	_map_recentre.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), UI.BLOOD_HI, 2, 6.0 * _k))
	_map_recentre.add_theme_stylebox_override("pressed", _box(ROW_HOT, UI.BLOOD_HI, 1, 6.0 * _k))
	_map_recentre.draw.connect(_draw_recentre)
	_map_recentre.pressed.connect(_on_recentre)
	_map_canvas.add_child(_map_recentre)
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", _box(Color(0.02, 0.02, 0.024, 1.0), Color(0, 0, 0, 0), 0, 0.0, Vector2(16.0 * _k, 8.0 * _k)))
	col.add_child(info)
	var icol := VBoxContainer.new()
	icol.add_theme_constant_override("separation", int(2.0 * _k))
	info.add_child(icol)
	_map_dist = _lbl("", 16, UI.BONE, true)
	_map_dist.custom_minimum_size.x = floorf(_screen_w - 34.0 * _k)
	icol.add_child(_map_dist)
	_map_eta = _lbl("", 15, UI.DIM)
	icol.add_child(_map_eta)
	_map_tick = 0.0
	_update_map_info()
	_nav_back.grab_focus()


func _update_map_info() -> void:
	if _map_dist == null or not is_instance_valid(_map_dist):
		return
	if not _has_dest:
		_map_dist.text = _tr("No route")
		_map_eta.text = ""
		return
	var rem := _remaining()
	if rem < 15.0:
		_map_dist.text = _tr(_dest_label) + " — " + _tr("You have arrived")
		_map_eta.text = ""
		return
	_map_dist.text = _tr(_dest_label) + " — " + _fmt_dist(rem)
	_map_eta.text = _tr("ETA %d min") % maxi(1, int(ceil(rem / ETA_SPEED / 60.0)))


func _refresh_status() -> void:
	if _status_time == null or not is_instance_valid(_status_time):
		return
	_status_time.text = clock_text
	_status_sig.text = _tr("No signal")
	_status_sig.visible = signal_bars == 0
	if _status_carrier != null:
		_status_carrier.text = CARRIER if signal_bars > 0 else "Zang"
		_status_carrier.visible = true
	_status_bat.text = "%d%%" % battery_pct
	_status_draw.queue_redraw()


# ---- banner + sound ---------------------------------------------------------------------------------------------------
func _show_banner(id: String, sender_en: String, text_en: String) -> void:
	if _banner == null:
		return
	_banner_thread = id
	_banner_from.text = _tr(sender_en)
	_banner_text.text = _tr(text_en)
	var bw := roundf(minf(_view.x * 0.46, 560.0 * _k))
	_banner.custom_minimum_size = Vector2(bw, 0)
	_banner.size = _banner.get_combined_minimum_size()
	var y_show := _safe_margins().y + roundf(10.0 * _k)
	var y_hide := -_banner.size.y - roundf(30.0 * _k)
	if _banner_tw != null:
		_banner_tw.kill()
	if not _banner.visible:
		_banner.position.y = y_hide
	# Place top-right beside the phone icon so notifications never overlap top-left OBJECTIVE text.
	_banner.position.x = maxf(_safe_margins().x + 8.0, _view.x - bw - _safe_margins().x - roundf(64.0 * _k))
	_banner.visible = true
	_banner_tw = create_tween()
	_banner_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_banner_tw.tween_property(_banner, "position:y", y_show, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_banner_tw.tween_interval(3.5)
	_banner_tw.tween_property(_banner, "position:y", y_hide, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	_banner_tw.tween_callback(_banner.hide)


func _hide_banner() -> void:
	if _banner_tw != null:
		_banner_tw.kill()
		_banner_tw = null
	if _banner != null:
		_banner.visible = false


func _buzz() -> void:
	if not is_inside_tree():
		return
	# a real handset: the vibration motor buzzes twice in the pocket, the tone ("Samtong - Drop") right on it
	var vib := "res://assets/audio/phone/notify_vibrate.ogg"
	var tone := "res://assets/audio/phone/notify_tone.ogg"
	if ResourceLoader.exists(vib):
		_play(load(vib) as AudioStream, -6.0, 1.0)
	else:
		if _buzz_stream == null:
			_buzz_stream = load("res://assets/audio/real/ui/phone_vibrate.ogg") if ResourceLoader.exists("res://assets/audio/real/ui/phone_vibrate.ogg") else _make_buzz()
		_play(_buzz_stream, -9.0, 1.0)
	if ResourceLoader.exists(tone):
		_play(load(tone) as AudioStream, -10.0, 1.0)
	elif ResourceLoader.exists(PING):
		_play(load(PING) as AudioStream, -17.0, 1.0)
	if OS.has_feature("mobile"):
		_buzz_haptic(200)
		# The second pulse re-checks the A11y toggle when it fires, so turning haptics off mid-buzz stops it.
		get_tree().create_timer(0.32).timeout.connect(func() -> void: _buzz_haptic(200))


## Every phone haptic goes through A11y.haptic_enabled (read at fire time, not when scheduled).
func _buzz_haptic(ms: int) -> void:
	var a := get_node_or_null("/root/A11y")
	var on: Variant = a.get("haptic_enabled") if a != null else true
	if typeof(on) != TYPE_BOOL or bool(on):
		Input.vibrate_handheld(ms)


## a touch on the glass: the handset's own soft key tick (not the menu click)
func _tap(pitch: float) -> void:
	var path := "res://assets/audio/phone/key_tap.ogg"
	if ResourceLoader.exists(path):
		_play(load(path) as AudioStream, -8.0, pitch * randf_range(0.97, 1.03))


func _play(stream: AudioStream, db: float, pitch: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()


## Two short pulses of a phone motor rattling against a hard surface.
static func _make_buzz() -> AudioStreamWAV:
	var rate := 22050
	var n := int(0.42 * float(rate))
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(rate)
		var lt := t if t < 0.24 else t - 0.24
		var env := clampf(minf(lt / 0.012, (0.15 - lt) / 0.02), 0.0, 1.0)
		var v := (sin(TAU * 150.0 * t) + 0.5 * sin(TAU * 300.0 * t + 0.3) + 0.3 * signf(sin(TAU * 75.0 * t))) * 0.3 * env
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 22000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w


# ---- drawing ----------------------------------------------------------------------------------------------------------
func _draw_badge(c: Control, centre: Vector2, n: int) -> void:
	var t: String = str(n) if n <= 99 else "99+"
	var f := UI.font(UI.FONT_UI)
	if f == null:
		f = ThemeDB.fallback_font
	var fs := int(round(12.0 * _k))
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var half_width: float = maxf(10.0 * _k, w * 0.5 + 4.0 * _k)
	var badge_rect: Rect2 = Rect2(centre - Vector2(half_width, 10.0 * _k), Vector2(half_width * 2.0, 20.0 * _k))
	c.draw_style_box(_box(UI.BLOOD_HI, Color(0, 0, 0, 0.9), maxi(1, int(_k)), 10.0 * _k), badge_rect)
	var y := centre.y + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5
	c.draw_string(f, Vector2(centre.x - w * 0.5, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


func _draw_icon() -> void:
	var centre: Vector2 = _icon.size * 0.5
	var pressed: bool = _icon.get_draw_mode() == BaseButton.DRAW_PRESSED
	var elapsed: float = ICON_ALERT_SECONDS - _icon_alert_left
	var envelope: float = _icon_alert_left / ICON_ALERT_SECONDS
	var pulse: float = (0.5 + 0.5 * sin(elapsed * TAU * 2.0)) * envelope if _icon_alert_left > 0.0 else 0.0
	_icon.draw_circle(centre + Vector2(0, 2.0 * _k), 24.0 * _k, Color(0, 0, 0, 0.24))
	_icon.draw_circle(centre, 23.0 * _k, Color(0.15, 0.055, 0.04, 0.95) if pressed else Color(0.02, 0.022, 0.025, 0.8))
	_icon.draw_arc(centre, 23.0 * _k, 0.0, TAU, 48, Color(UI.BONE, 0.7 if pressed else 0.35), 1.0)
	if pulse > 0.0:
		_icon.draw_arc(centre, (24.0 + pulse * 2.0) * _k, 0.0, TAU, 48, Color(UI.BLOOD_HI, pulse * 0.45), 2.0 * _k)
	var shake: float = sin(elapsed * 68.0) * exp(-elapsed * 6.0) * 0.09 if _icon_alert_left > 0.0 else 0.0
	var glyph_scale: float = (0.94 if pressed else 1.0) + pulse * 0.035
	_icon.draw_set_transform(centre, shake, Vector2.ONE * glyph_scale)
	var body: Rect2 = Rect2(Vector2(-9, -17) * _k, Vector2(18, 34) * _k)
	_icon.draw_style_box(_box(Color(0.07, 0.065, 0.06), UI.BONE, 1, 3.0 * _k), body)
	var screen_rect: Rect2 = Rect2(Vector2(-6, -10) * _k, Vector2(12, 20) * _k)
	_icon.draw_rect(screen_rect, Color(0.22, 0.15, 0.11) if pressed else Color(0.13, 0.16, 0.15))
	_icon.draw_line(Vector2(-4, -7) * _k, Vector2(3, -7) * _k, Color(UI.BONE, 0.3), 1.0)
	_icon.draw_line(Vector2(-4, -4) * _k, Vector2(1, -4) * _k, Color(UI.BONE, 0.18), 1.0)
	_icon.draw_style_box(_box(UI.DIM, Color(0, 0, 0, 0), 0, _k), Rect2(Vector2(-3, -14) * _k, Vector2(6, 1.5) * _k))
	_icon.draw_circle(Vector2(0, 13.5) * _k, 1.3 * _k, UI.BONE)
	_icon.draw_set_transform(Vector2.ZERO)
	var n := _unread_total()
	if n > 0:
		_draw_badge(_icon, Vector2(_icon.size.x * 0.72, 11.0 * _k), n)


func _draw_glyph(c: Control, kind: String, badge: bool) -> void:
	var u := minf(c.size.x, c.size.y)
	var o := (c.size - Vector2(u, u)) * 0.5
	var lw := maxf(1.5, 2.0 * _k)
	match kind:
		"messages":
			var r := Rect2(o + Vector2(u * 0.08, u * 0.16), Vector2(u * 0.84, u * 0.56))
			c.draw_style_box(_box(Color(0, 0, 0, 0), UI.BONE, int(lw), u * 0.12), r)
			c.draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + u * 0.18, r.end.y - 1.0),
				Vector2(r.position.x + u * 0.14, r.end.y + u * 0.18), Vector2(r.position.x + u * 0.40, r.end.y - 1.0)]), UI.BONE)
			for i in 3:
				c.draw_circle(r.get_center() + Vector2((float(i) - 1.0) * u * 0.18, 0.0), u * 0.045, UI.BONE)
			if badge and _unread_total() > 0:
				_draw_badge(c, o + Vector2(u * 0.92, u * 0.14), _unread_total())
		"map":
			var xs := [0.08, 0.34, 0.62, 0.92]
			for i in 3:
				var x0: float = xs[i]
				var x1: float = xs[i + 1]
				var t0 := 0.16 if i % 2 == 0 else 0.24
				var t1 := 0.24 if i % 2 == 0 else 0.16
				var poly := PackedVector2Array([o + Vector2(x0, t0) * u, o + Vector2(x1, t1) * u,
					o + Vector2(x1, t1 + 0.62) * u, o + Vector2(x0, t0 + 0.62) * u])
				c.draw_colored_polygon(poly, MAP_GRID if i % 2 == 0 else MAP_GROUND.lightened(0.12))
				var outline := poly.duplicate()
				outline.append(poly[0])
				c.draw_polyline(outline, UI.BONE, lw * 0.6)
			c.draw_polyline(PackedVector2Array([o + Vector2(0.18, 0.70) * u, o + Vector2(0.42, 0.52) * u,
				o + Vector2(0.58, 0.60) * u, o + Vector2(0.74, 0.38) * u]), UI.BLOOD_HI, lw)
			c.draw_circle(o + Vector2(0.74, 0.34) * u, u * 0.08, UI.BLOOD_HI)
			c.draw_circle(o + Vector2(0.74, 0.34) * u, u * 0.03, Color(0.1, 0, 0))
		"notes":
			var p := Rect2(o + Vector2(u * 0.22, u * 0.1), Vector2(u * 0.56, u * 0.8))
			c.draw_rect(p, Color(0.10, 0.095, 0.09))
			c.draw_rect(p, UI.BONE, false, lw)
			for i in 4:
				var y := p.position.y + p.size.y * (0.28 + 0.17 * float(i))
				c.draw_line(Vector2(p.position.x + u * 0.08, y), Vector2(p.end.x - u * (0.08 if i < 3 else 0.22), y), UI.DIM, maxf(1.0, lw * 0.6))


func _draw_avatar(c: Control, label_text: String, alert: bool) -> void:
	var r := minf(c.size.x, c.size.y) * 0.5
	var ctr := c.size * 0.5
	c.draw_circle(ctr, r, Color(0.30, 0.05, 0.06) if alert else Color(0.13, 0.12, 0.12))
	c.draw_arc(ctr, r - 0.5, 0.0, TAU, 28, UI.LINE, 1.0)
	if label_text == "":
		return
	var t := label_text.substr(0, 1).to_upper()
	var f := _text_font()
	var fs := _font_px(17)
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string(f, Vector2(ctr.x - w * 0.5, ctr.y + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UI.BONE)


func _draw_status() -> void:
	var c := _status_draw
	var s := c.size
	var bw := 4.0 * _k
	var gap := 2.0 * _k
	var base := s.y * 0.85
	for i in 4:
		var h := s.y * (0.28 + 0.18 * float(i))
		c.draw_rect(Rect2(float(i) * (bw + gap), base - h, bw, h), UI.BONE if i < signal_bars else UI.LINE)
	var r := Rect2(4.0 * (bw + gap) + 6.0 * _k, s.y * 0.3, 22.0 * _k, s.y * 0.5)
	c.draw_rect(r, UI.BONE, false, maxf(1.0, 1.5 * _k))
	c.draw_rect(Rect2(r.end.x, r.position.y + r.size.y * 0.3, 2.5 * _k, r.size.y * 0.4), UI.BONE)
	var fw := (r.size.x - 4.0 * _k) * float(battery_pct) / 100.0
	c.draw_rect(Rect2(r.position + Vector2(2.0, 2.0) * _k, Vector2(fw, r.size.y - 4.0 * _k)), UI.BLOOD_HI if battery_pct <= 25 else UI.BONE)


func _draw_bezel() -> void:
	var s := _frame.size
	_frame.draw_style_box(_box(Color(0.008, 0.008, 0.01), Color(0, 0, 0, 0), 0, 3.0 * _k), Rect2(s.x * 0.5 - 26.0 * _k, 12.0 * _k, 52.0 * _k, 5.0 * _k))
	_frame.draw_circle(Vector2(s.x * 0.5 + 42.0 * _k, 14.5 * _k), 4.0 * _k, Color(0.015, 0.02, 0.03))
	_frame.draw_circle(Vector2(s.x * 0.5 + 41.0 * _k, 13.5 * _k), 1.2 * _k, Color(0.2, 0.22, 0.3, 0.6))
	_frame.draw_rect(Rect2(s.x - 1.0, s.y * 0.2, 3.0 * _k, 46.0 * _k), BEZEL_EDGE)
	_frame.draw_rect(Rect2(s.x - 1.0, s.y * 0.2 + 56.0 * _k, 3.0 * _k, 30.0 * _k), BEZEL_EDGE)
	var f: Font = _frame.get_theme_default_font()
	if f != null:
		var fs := int(11.0 * _k)
		var w: float = f.get_string_size(BRAND, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		_frame.draw_string(f, Vector2((s.x - w) * 0.5, s.y - 7.0 * _k), BRAND, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.55, 0.56, 0.6, 0.35))


func _draw_crack(c: Control) -> void:
	var s := c.size
	var rng := RandomNumberGenerator.new()
	rng.seed = 4111
	var o := Vector2(s.x * 0.84, s.y * 0.86)
	var col := Color(0.85, 0.85, 0.82, 0.09)
	for i in 8:
		var ang := rng.randf_range(0.0, TAU)
		var reach := rng.randf_range(0.10, 0.36) * s.y
		var p := o
		for j in 5:
			var q := p + Vector2.from_angle(ang + rng.randf_range(-0.4, 0.4)) * reach / 5.0
			c.draw_line(p, q, col, 1.0)
			p = q
	c.draw_arc(o, 8.0 * _k, 0.0, TAU, 9, col, 1.0)
	c.draw_arc(o, 19.0 * _k, 0.4, 4.2, 7, Color(col, 0.06), 1.0)


# ---- map --------------------------------------------------------------------------------------------------------------
func _reset_map_gesture() -> void:
	_map_touches.clear()
	_map_mouse_drag = false


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventGesture:
		_map_canvas.accept_event()


## Capture in _input, before GUI/mouse emulation: both fingers keep ownership outside the map too.
## All coordinates here use viewport units, then the inverse canvas transform (canvas_items stretch).
func _handle_map_input(event: InputEvent) -> bool:
	var to_map: Transform2D = _map_canvas.get_global_transform_with_canvas().affine_inverse()
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		var touch_point: Vector2 = to_map * touch.position
		if not touch.pressed or touch.canceled:
			if _map_touches.has(touch.index):
				_map_touches.erase(touch.index)
				return true
		elif _map_point_is_free(touch_point):
			_map_touches[touch.index] = touch_point
			_map_mouse_drag = false
			return true
		return false
	if event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if not _map_touches.has(drag.index):
			return false
		var touch_ids: Array = _map_touches.keys()
		var previous_point: Vector2 = _map_touches[drag.index]
		var next_point: Vector2 = to_map * drag.position
		if touch_ids.size() >= 2:
			var first_id: int = int(touch_ids[0])
			var second_id: int = int(touch_ids[1])
			var old_first: Vector2 = _map_touches[first_id]
			var old_second: Vector2 = _map_touches[second_id]
			_map_touches[drag.index] = next_point
			if drag.index == first_id or drag.index == second_id:
				var new_first: Vector2 = _map_touches[first_id]
				var new_second: Vector2 = _map_touches[second_id]
				var old_span: float = old_first.distance_to(old_second)
				var new_span: float = new_first.distance_to(new_second)
				var factor: float = new_span / old_span if old_span > 2.0 * _k and new_span > 2.0 * _k else 1.0
				_map_zoom_at(_map_zoom * factor, (old_first + old_second) * 0.5, (new_first + new_second) * 0.5)
		else:
			_map_touches[drag.index] = next_point
			_map_pan(next_point - previous_point)
		return true
	if event is InputEventMouse:
		var mouse: InputEventMouse = event as InputEventMouse
		var mouse_point: Vector2 = to_map * mouse.position
		# A touch can generate mouse events too. Never apply the same drag/zoom twice.
		if mouse.device == InputEvent.DEVICE_ID_EMULATION:
			return _map_point_is_free(mouse_point) or not _map_touches.is_empty()
		if not _map_touches.is_empty():
			return true
		if event is InputEventMouseButton:
			var button_event: InputEventMouseButton = event as InputEventMouseButton
			if button_event.button_index == MOUSE_BUTTON_LEFT:
				if not button_event.pressed and _map_mouse_drag:
					_map_mouse_drag = false
					return true
				if button_event.pressed and _map_point_is_free(mouse_point):
					_map_mouse_drag = true
					_map_mouse_last = mouse_point
					return true
			elif button_event.pressed and _map_point_is_free(mouse_point):
				if button_event.button_index == MOUSE_BUTTON_WHEEL_UP or button_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					var wheel_steps: float = button_event.factor if button_event.factor > 0.0 else 1.0
					var wheel_direction: float = 1.0 if button_event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
					_map_zoom_at(_map_zoom * pow(1.2, wheel_direction * wheel_steps), mouse_point, mouse_point)
					return true
		elif event is InputEventMouseMotion and _map_mouse_drag:
			_map_pan(mouse_point - _map_mouse_last)
			_map_mouse_last = mouse_point
			return true
	if event is InputEventMagnifyGesture:
		var magnify: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		var pinch_point: Vector2 = to_map * magnify.position
		if _map_point_is_free(pinch_point):
			if _map_touches.is_empty():
				_map_zoom_at(_map_zoom * magnify.factor, pinch_point, pinch_point)
			return true
	return false


func _map_point_is_free(map_point: Vector2) -> bool:
	if not Rect2(Vector2.ZERO, _map_canvas.size).has_point(map_point):
		return false
	return not is_instance_valid(_map_recentre) or not _map_recentre.get_rect().has_point(map_point)


func _map_pan(canvas_delta: Vector2) -> void:
	if canvas_delta.is_zero_approx():
		return
	_prepare_map_view()
	_map_follow = false
	_map_centre -= canvas_delta / _map_pixels_per_metre()
	_map_canvas.queue_redraw()
	_map_recentre.queue_redraw()


## Keep the world point under old_anchor under new_anchor, including a moving pinch centre.
func _map_zoom_at(next_zoom: float, old_anchor: Vector2, new_anchor: Vector2) -> void:
	if not is_finite(next_zoom) or next_zoom <= 0.0:
		return
	_prepare_map_view()
	var anchor_world: Vector2 = _map_centre + (old_anchor - _map_canvas.size * 0.5) / _map_pixels_per_metre()
	_map_follow = false
	_map_zoom = clampf(next_zoom, MAP_ZOOM_MIN, MAP_ZOOM_MAX)
	_map_centre = anchor_world - (new_anchor - _map_canvas.size * 0.5) / _map_pixels_per_metre()
	_map_canvas.queue_redraw()
	_map_recentre.queue_redraw()


func _map_pixels_per_metre() -> float:
	return maxf(0.000001, _map_base_scale * _map_zoom)


func _on_recentre() -> void:
	_reset_map_gesture()
	_map_follow = true
	_map_zoom = 1.0
	_prepare_map_view()
	_map_canvas.queue_redraw()
	_map_recentre.queue_redraw()
	_tap(1.0)


func _draw_recentre() -> void:
	var centre: Vector2 = _map_recentre.size * 0.5
	var ink: Color = UI.BLOOD_HI if _map_follow else UI.BONE
	_map_recentre.draw_arc(centre, 8.0 * _k, 0.0, TAU, 24, ink, 1.5 * _k)
	_map_recentre.draw_circle(centre, 2.0 * _k, ink)
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		_map_recentre.draw_line(centre + direction * 6.0 * _k, centre + direction * 13.0 * _k, ink, 1.5 * _k)


func _prepare_map_view() -> void:
	if not _map_follow or not is_instance_valid(_map_canvas):
		return
	var trk: Node3D = _tracker_node()
	var anchor_world: Vector2 = _dest if _has_dest else Vector2.ZERO
	if not _pts.is_empty():
		anchor_world = _pts[0]
	elif trk != null:
		anchor_world = Vector2(trk.global_position.x, trk.global_position.z)
	elif not _map_labels.is_empty():
		anchor_world = _map_labels[0]["world"]
	var bounds: Rect2 = Rect2(anchor_world, Vector2.ZERO)
	for point: Vector2 in _pts:
		bounds = bounds.expand(point)
	if _has_dest:
		bounds = bounds.expand(_dest)
	if trk != null:
		bounds = bounds.expand(Vector2(trk.global_position.x, trk.global_position.z))
	if _pts.is_empty() and not _has_dest:
		for entry: Dictionary in _map_labels:
			bounds = bounds.expand(entry["world"])
	bounds = bounds.grow(maxf(bounds.size.x, bounds.size.y) * 0.03 + 20.0)
	var usable: Vector2 = (_map_canvas.size - Vector2(60, 100) * _k).max(Vector2(20, 20) * _k)
	_map_base_scale = maxf(0.000001, minf(usable.x / bounds.size.x, usable.y / bounds.size.y))
	_map_centre = bounds.get_center()


func _tracker_node() -> Node3D:
	if is_instance_valid(_tracker) and _tracker.is_inside_tree():
		return _tracker
	if _director != null and is_instance_valid(_director):
		var p: Variant = _director.get("player")
		if is_instance_valid(p) and p is Node3D and (p as Node3D).is_inside_tree():
			return p as Node3D
	return null


## Closest point of the route to `p`: x = segment index, y = t along it, z = route length left to the destination.
func _progress(p: Vector2) -> Vector3:
	var n := _pts.size()
	if n == 0:
		return Vector3(-1, 0, p.distance_to(_dest) if _has_dest else 0.0)
	if n == 1:
		return Vector3(-1, 0, p.distance_to(_pts[0]))
	var best := INF
	var bj := 0
	var bt := 0.0
	for j in n - 1:
		var a := _pts[j]
		var ab := _pts[j + 1] - a
		var l2 := ab.length_squared()
		var t := 0.0 if l2 < 0.0001 else clampf((p - a).dot(ab) / l2, 0.0, 1.0)
		var d := p.distance_squared_to(a + ab * t)
		if d < best:
			best = d
			bj = j
			bt = t
	return Vector3(bj, bt, (1.0 - bt) * _pts[bj].distance_to(_pts[bj + 1]) + _after[bj])


func _remaining() -> float:
	var trk := _tracker_node()
	if trk != null:
		return _progress(Vector2(trk.global_position.x, trk.global_position.z)).z
	if _pts.size() >= 2:
		return _pts[0].distance_to(_pts[1]) + _after[0]
	return 0.0


func _draw_map() -> void:
	var c: Control = _map_canvas
	if not is_instance_valid(c) or c.size.x < 1.0 or c.size.y < 1.0:
		return
	_prepare_map_view()
	var sz: Vector2 = c.size
	var sc: float = _map_pixels_per_metre()
	var off: Vector2 = sz * 0.5 - _map_centre * sc
	c.draw_rect(Rect2(Vector2.ZERO, sz), MAP_GROUND)
	# World-anchored grid moves and scales with the route, rather than sliding over a fixed grid.
	var step: float = _nice_map_distance(34.0 * _k / sc) * sc
	var gx: float = fposmod(off.x, step)
	while gx < sz.x:
		c.draw_line(Vector2(gx, 0), Vector2(gx, sz.y), MAP_GRID, 1.0)
		gx += step
	var gy: float = fposmod(off.y, step)
	while gy < sz.y:
		c.draw_line(Vector2(0, gy), Vector2(sz.x, gy), MAP_GRID, 1.0)
		gy += step
	var trk: Node3D = _tracker_node()
	var tpos: Vector2 = Vector2.ZERO
	var prog: Vector3 = Vector3.ZERO
	if trk != null:
		tpos = Vector2(trk.global_position.x, trk.global_position.z)
		prog = _progress(tpos)
	var spts: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in _pts:
		spts.append(point * sc + off)
	if spts.size() >= 2:
		var rw: float = 11.0 * _k
		c.draw_polyline(spts, MAP_ROAD_EDGE, rw + 3.0 * _k)
		for point: Vector2 in spts:
			c.draw_circle(point, (rw + 3.0 * _k) * 0.5, MAP_ROAD_EDGE)
		c.draw_polyline(spts, MAP_ROAD, rw)
		for point: Vector2 in spts:
			c.draw_circle(point, rw * 0.5, MAP_ROAD)
		var segment_index: int = clampi(int(prog.x), 0, spts.size() - 2)
		var cut: Vector2 = spts[segment_index].lerp(spts[segment_index + 1], prog.y)
		var done: PackedVector2Array = spts.slice(0, segment_index + 1)
		done.append(cut)
		var rest: PackedVector2Array = PackedVector2Array([cut])
		rest.append_array(spts.slice(segment_index + 1))
		c.draw_polyline(done, MAP_DONE, 4.0 * _k)
		c.draw_polyline(rest, UI.BLOOD_HI, 4.0 * _k)
		c.draw_circle(spts[0], 4.0 * _k, UI.DIM)
	for entry: Dictionary in _map_labels:
		var label_world: Vector2 = entry["world"]
		var label_point: Vector2 = label_world * sc + off
		if Rect2(Vector2.ZERO, sz).grow(8.0 * _k).has_point(label_point):
			c.draw_circle(label_point, 2.5 * _k, UI.DIM)
			_draw_map_label(c, label_point + Vector2(0, 8.0 * _k), String(entry["text"]), UI.DIM)
	if _has_dest:
		var dest_point: Vector2 = _dest * sc + off
		var head: Vector2 = dest_point - Vector2(0, 18.0 * _k)
		c.draw_line(dest_point, head, UI.BONE, maxf(1.5, 2.0 * _k))
		c.draw_circle(head, 8.0 * _k, Color(0, 0, 0, 0.8))
		c.draw_circle(head, 7.0 * _k, UI.BLOOD_HI)
		c.draw_circle(head, 2.6 * _k, Color(0.1, 0, 0))
		c.draw_circle(dest_point, 2.5 * _k, UI.BONE)
		if Rect2(Vector2.ZERO, sz).has_point(dest_point):
			var label_y: float = head.y - _line_h(14) - 10.0 * _k
			if label_y < 6.0 * _k:
				label_y = dest_point.y + 10.0 * _k
			_draw_map_label(c, Vector2(dest_point.x, label_y), _dest_label, UI.BONE)
	# Tracker heading uses world -Z as north. Keep an off-map tracker visible at the map edge.
	if trk != null:
		var inset: Vector2 = Vector2(16, 16) * _k
		var tp: Vector2 = (tpos * sc + off).clamp(inset, (sz - inset).max(inset))
		var fwd: Vector3 = -trk.global_basis.z
		var heading: Vector2 = Vector2(fwd.x, fwd.z)
		heading = Vector2.UP if heading.length_squared() < 0.0001 else heading.normalized()
		var normal: Vector2 = Vector2(-heading.y, heading.x)
		var arrow_radius: float = 12.0 * _k
		var pulse: float = fmod(float(Time.get_ticks_msec()) / 1000.0, 1.4) / 1.4
		c.draw_arc(tp, arrow_radius * (0.8 + pulse * 1.4), 0.0, TAU, 28, Color(UI.BONE, (1.0 - pulse) * 0.5), 1.5 * _k)
		var poly: PackedVector2Array = PackedVector2Array([tp + heading * arrow_radius,
			tp - heading * arrow_radius * 0.7 + normal * arrow_radius * 0.75,
			tp - heading * arrow_radius * 0.3, tp - heading * arrow_radius * 0.7 - normal * arrow_radius * 0.75])
		c.draw_colored_polygon(poly, UI.BONE)
		var ring: PackedVector2Array = poly.duplicate()
		ring.append(poly[0])
		c.draw_polyline(ring, Color(0, 0, 0, 0.9), maxf(1.0, 1.5 * _k))
	if not _has_dest and _pts.is_empty():
		_draw_map_label(c, Vector2(sz.x * 0.5, sz.y * 0.5 + 20.0 * _k), "No route", UI.DIM)
	# North stays fixed while panning/zooming; the crosshair occupies the opposite corner.
	var north_text: String = _tr("N")
	var font: Font = _text_font()
	var north_fs: int = _font_px(13)
	var north_width: float = font.get_string_size(north_text, HORIZONTAL_ALIGNMENT_LEFT, -1, north_fs).x
	var north_centre: Vector2 = Vector2(12.0 * _k + maxf(6.0 * _k, north_width * 0.5), 12.0 * _k)
	c.draw_rect(Rect2(Vector2(5, 5) * _k, Vector2(maxf(24.0 * _k, north_width + 14.0 * _k), 22.0 * _k + font.get_height(north_fs))), Color(0, 0, 0, 0.65))
	c.draw_colored_polygon(PackedVector2Array([north_centre, north_centre + Vector2(5, 9) * _k, north_centre + Vector2(-5, 9) * _k]), UI.BLOOD_HI)
	c.draw_string(font, Vector2(north_centre.x - north_width * 0.5, north_centre.y + 10.0 * _k + font.get_ascent(north_fs)), north_text, HORIZONTAL_ALIGNMENT_LEFT, -1, north_fs, UI.BONE)
	_draw_map_scale(c, sc)


func _draw_map_label(c: Control, anchor: Vector2, text_en: String, ink: Color) -> void:
	var shown: String = _tr(text_en)
	if shown.is_empty():
		return
	var font: Font = _text_font()
	var font_px: int = _font_px(14)
	var max_width: float = maxf(1.0, c.size.x - 24.0 * _k)
	var text_width: float = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	while text_width > max_width and font_px > int(10.0 * _k):
		font_px -= 1
		text_width = font.get_string_size(shown, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	text_width = minf(text_width, max_width)
	var text_height: float = font.get_height(font_px)
	var origin: Vector2 = Vector2(clampf(anchor.x - text_width * 0.5, 12.0 * _k, maxf(12.0 * _k, c.size.x - text_width - 12.0 * _k)), anchor.y)
	c.draw_rect(Rect2(origin - Vector2(4, 2) * _k, Vector2(text_width + 8.0 * _k, text_height + 4.0 * _k)), Color(0, 0, 0, 0.72))
	c.draw_string(font, origin + Vector2(0, font.get_ascent(font_px)), shown, HORIZONTAL_ALIGNMENT_LEFT, text_width, font_px, ink)


func _nice_map_distance(metres: float) -> float:
	var unit: float = pow(10.0, floor(log(maxf(metres, 0.000001)) / log(10.0)))
	var nice: float = unit
	for multiple: float in [1.0, 2.0, 5.0, 10.0]:
		var candidate: float = unit * multiple
		if absf(candidate - metres) < absf(nice - metres):
			nice = candidate
	return nice


func _draw_map_scale(c: Control, sc: float) -> void:
	var metres: float = _nice_map_distance(minf(70.0 * _k, c.size.x * 0.28) / sc)
	var bar_length: float = metres * sc
	# Navigation distance rounds to tens of metres; the scale must stay exact even below 10 m.
	var scale_text: String = _tr("%.1f km") % (metres / 1000.0)
	if metres < 1.0:
		scale_text = _tr("%.1f m") % metres
	elif metres < 1000.0:
		scale_text = _tr("%d m") % int(round(metres))
	var font: Font = _text_font()
	var font_px: int = _font_px(12)
	var text_width: float = font.get_string_size(scale_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x
	var b0: Vector2 = Vector2(12.0 * _k, c.size.y - 12.0 * _k)
	var backing: Rect2 = Rect2(b0 - Vector2(5.0 * _k, font.get_height(font_px) + 12.0 * _k), Vector2(maxf(bar_length, text_width) + 10.0 * _k, font.get_height(font_px) + 18.0 * _k))
	c.draw_rect(backing, Color(0, 0, 0, 0.65))
	c.draw_line(b0, b0 + Vector2(bar_length, 0), UI.BONE, maxf(1.0, 1.5 * _k))
	c.draw_line(b0, b0 - Vector2(0, 5.0 * _k), UI.BONE, maxf(1.0, 1.5 * _k))
	c.draw_line(b0 + Vector2(bar_length, 0), b0 + Vector2(bar_length, -5.0 * _k), UI.BONE, maxf(1.0, 1.5 * _k))
	c.draw_string(font, b0 + Vector2(0, -8.0 * _k), scale_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, UI.BONE)
