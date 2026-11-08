extends Control

## FeedbackPanel — main-menu dialog for sending player feedback.
##
## Submit behaviour:
##   1) If WEBHOOK_URL (set in the project settings) is non-empty, POST the
##      payload as JSON.
##   2) Otherwise (or on any failure), copy the payload to the system clipboard
##      and tell the player to paste it into Discord / email / our issue tracker.
##
## Fields:
##   - how_much_played (dropdown)
##   - which_ending (dropdown)
##   - what_worked (free text, multi-line)
##   - what_didnt (free text, multi-line)
##   - bugs (free text, multi-line)
##
## Total length cap: 2000 characters across the free-text fields. The submit
## button is disabled while over budget.

const TranslationManager = preload("res://scripts/systems/translation_manager.gd")

## Configure your Discord webhook URL here, or leave empty to fall back to
## clipboard-only. Stored in the project settings so you don't need to
## recompile to change it.
const WEBHOOK_URL: String = ""  # e.g. "https://discord.com/api/webhooks/..."

## Combined character limit across the three free-text fields ("worked", "didn't", "bugs").
const MAX_FREE_CHARS: int = 2000
## Translation keys for the "How much did you play?" dropdown options.
const PLAYED_OPTIONS := ["feedback_played_0", "feedback_played_1", "feedback_played_2", "feedback_played_3", "feedback_played_4"]
## Translation keys for the "Which ending did you reach?" dropdown options.
const ENDING_OPTIONS := ["feedback_ending_none", "A", "B", "C", "D"]

## Maps each free-text field's local key to its translation key for the field label.
const FIELD_TEXTS := {
	"worked": "feedback_what_worked",
	"didnt": "feedback_what_didnt",
	"bugs": "feedback_bugs",
}

var _panel: Control
var _played_dropdown: OptionButton
var _ending_dropdown: OptionButton
var _worked_edit: TextEdit
var _didnt_edit: TextEdit
var _bugs_edit: TextEdit
var _counter_label: Label
var _submit_btn: Button
var _status_label: Label
var _close_btn: Button
var _dim: ColorRect

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()

func _build() -> void:
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.9)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.offset_left = -340.0
	_panel.offset_right = 340.0
	_panel.offset_top = -260.0
	_panel.offset_bottom = 260.0
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel)

	var panel_bg := ColorRect.new()
	panel_bg.color = Color(0.04, 0.04, 0.05, 0.96)
	panel_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(panel_bg)

	# Title
	var title := Label.new()
	title.text = TranslationManager.t("feedback_title")
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 10.0
	title.offset_bottom = 50.0
	_panel.add_child(title)

	# Close X
	_close_btn = Button.new()
	_close_btn.text = TranslationManager.t("settings_close_x")
	_close_btn.flat = true
	_close_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_close_btn.offset_left = -50.0
	_close_btn.offset_right = -10.0
	_close_btn.offset_top = 10.0
	_close_btn.offset_bottom = 42.0
	_close_btn.add_theme_font_size_override("font_size", 18)
	_close_btn.add_theme_color_override("font_color", Color(0.85, 0.7, 0.65))
	_close_btn.pressed.connect(_close)
	_panel.add_child(_close_btn)

	var y := 64.0

	# "How much did you play?" dropdown
	_played_dropdown = _add_dropdown(_panel, "feedback_how_much", y)
	for opt in PLAYED_OPTIONS:
		_played_dropdown.add_item(TranslationManager.t(opt))
	y += 64.0

	# "Which ending" dropdown
	_ending_dropdown = _add_dropdown(_panel, "feedback_ending", y)
	for opt in ENDING_OPTIONS:
		_ending_dropdown.add_item(TranslationManager.t(opt))
	y += 64.0

	# "What worked?"
	_worked_edit = _add_text_field(_panel, TranslationManager.t(FIELD_TEXTS["worked"]), y)
	y += 86.0
	# "What didn't?"
	_didnt_edit = _add_text_field(_panel, TranslationManager.t(FIELD_TEXTS["didnt"]), y)
	y += 86.0
	# "Bugs"
	_bugs_edit = _add_text_field(_panel, TranslationManager.t(FIELD_TEXTS["bugs"]), y)
	y += 86.0

	# Counter (live)
	_counter_label = Label.new()
	_counter_label.add_theme_font_size_override("font_size", 12)
	_counter_label.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	_counter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_counter_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_counter_label.offset_left = -200.0
	_counter_label.offset_right = 200.0
	_counter_label.offset_top = y
	_counter_label.offset_bottom = y + 18.0
	_panel.add_child(_counter_label)
	_refresh_counter()

	# Status row (shows "Submitted" / "Copied to clipboard" / "Failed")
	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_status_label.offset_left = -200.0
	_status_label.offset_right = 200.0
	_status_label.offset_top = -52.0
	_status_label.offset_bottom = -32.0
	_panel.add_child(_status_label)

	# Submit
	_submit_btn = Button.new()
	_submit_btn.text = TranslationManager.t("feedback_submit")
	_submit_btn.flat = true
	_submit_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_submit_btn.offset_left = -90.0
	_submit_btn.offset_right = 90.0
	_submit_btn.offset_top = -28.0
	_submit_btn.offset_bottom = -2.0
	_submit_btn.add_theme_font_size_override("font_size", 16)
	_submit_btn.add_theme_color_override("font_color", Color(0.95, 0.85, 0.65))
	_submit_btn.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	_submit_btn.focus_mode = Control.FOCUS_NONE
	_submit_btn.pressed.connect(_on_submit)
	_panel.add_child(_submit_btn)

	# Wire text changes to live counter + validation.
	_worked_edit.text_changed.connect(_refresh_counter)
	_didnt_edit.text_changed.connect(_refresh_counter)
	_bugs_edit.text_changed.connect(_refresh_counter)

func _add_dropdown(parent: Control, label_key: String, y: float) -> OptionButton:
	var lbl := Label.new()
	lbl.text = TranslationManager.t(label_key)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lbl.offset_left = 16.0
	lbl.offset_right = 320.0
	lbl.offset_top = y
	lbl.offset_bottom = y + 22.0
	parent.add_child(lbl)
	var dd := OptionButton.new()
	dd.set_anchors_preset(Control.PRESET_TOP_LEFT)
	dd.offset_left = 16.0
	dd.offset_right = 650.0
	dd.offset_top = y + 24.0
	dd.offset_bottom = y + 56.0
	dd.focus_mode = Control.FOCUS_NONE
	parent.add_child(dd)
	return dd

func _add_text_field(parent: Control, label_text: String, y: float) -> TextEdit:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	lbl.offset_left = 16.0
	lbl.offset_right = 650.0
	lbl.offset_top = y
	lbl.offset_bottom = y + 20.0
	parent.add_child(lbl)
	var te := TextEdit.new()
	te.set_anchors_preset(Control.PRESET_TOP_LEFT)
	te.offset_left = 16.0
	te.offset_right = 650.0
	te.offset_top = y + 22.0
	te.offset_bottom = y + 76.0
	te.placeholder_text = label_text
	te.add_theme_font_size_override("font_size", 12)
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.focus_mode = Control.FOCUS_NONE
	parent.add_child(te)
	return te

func _refresh_counter() -> void:
	if _counter_label == null:
		return
	var total: int = _worked_edit.text.length() + _didnt_edit.text.length() + _bugs_edit.text.length()
	_counter_label.text = "%d / %d" % [total, MAX_FREE_CHARS]
	if total > MAX_FREE_CHARS:
		_counter_label.add_theme_color_override("font_color", Color(0.95, 0.4, 0.4))
		if _submit_btn:
			_submit_btn.disabled = true
	else:
		_counter_label.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
		if _submit_btn:
			_submit_btn.disabled = false

# ----------------------------------------------------------------------------
# Public API
# ----------------------------------------------------------------------------
func show_panel() -> void:
	visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if _worked_edit:
		_played_dropdown.select(0)
		_ending_dropdown.select(0)
		_worked_edit.text = ""
		_didnt_edit.text = ""
		_bugs_edit.text = ""
		_refresh_counter()
	if _status_label:
		_status_label.text = ""

func _close() -> void:
	visible = false
	# Caller decides what mouse mode to restore.
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)

# ----------------------------------------------------------------------------
# Submit
# ----------------------------------------------------------------------------
func _on_submit() -> void:
	var payload := _build_payload()
	var json: String = JSON.stringify(payload, "\t")
	var sent := false
	if WEBHOOK_URL != "":
		sent = _post_to_webhook(WEBHOOK_URL, json)
	if sent:
		if _status_label:
			_status_label.text = TranslationManager.t("feedback_submitted")
	else:
		# Always fall back to clipboard so the feedback isn't lost.
		DisplayServer.clipboard_set(json)
		if _status_label:
			_status_label.text = TranslationManager.t("feedback_copied")

func _build_payload() -> Dictionary:
	var played_idx: int = 0
	var ending_idx: int = 0
	if _played_dropdown:
		played_idx = _played_dropdown.get_selected()
	if _ending_dropdown:
		ending_idx = _ending_dropdown.get_selected()
	return {
		"how_much_played": TranslationManager.t(PLAYED_OPTIONS[played_idx]) if played_idx >= 0 and played_idx < PLAYED_OPTIONS.size() else "",
		"ending": TranslationManager.t(ENDING_OPTIONS[ending_idx]) if ending_idx >= 0 and ending_idx < ENDING_OPTIONS.size() else "",
		"what_worked": _worked_edit.text,
		"what_didnt": _didnt_edit.text,
		"bugs": _bugs_edit.text,
		"app_version": _app_version(),
		"os": OS.get_name(),
		"submitted_unix": Time.get_unix_time_from_system(),
		"submitted_iso": Time.get_datetime_string_from_system(true),
	}

func _app_version() -> String:
	# ProjectSettings.get_setting returns a Variant — cast defensively.
	var v: Variant = ProjectSettings.get_setting("application/config/version", "")
	return String(v)

func _post_to_webhook(url: String, json: String) -> bool:
	# We use HTTPRequest so we don't block the UI thread. On success the
	# status label shows "Submitted"; on any failure we fall back to clipboard.
	if not ClassDB.class_exists("HTTPRequest"):
		return false
	var req := HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(_on_webhook_done.bind(req))
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := req.request(url, headers, HTTPClient.METHOD_POST, json)
	if err != OK:
		req.queue_free()
		return false
	# We return false here so the clipboard fallback runs *immediately*;
	# if the webhook later succeeds, we update the status label in the
	# response callback. This double-mode keeps feedback safe on offline PCs.
	return false

func _on_webhook_done(_result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray, req: HTTPRequest) -> void:
	if response_code >= 200 and response_code < 300:
		if _status_label:
			_status_label.text = TranslationManager.t("feedback_submitted")
	else:
		# Webhook rejected; keep the clipboard fallback as the source of truth.
		if _status_label:
			_status_label.text = TranslationManager.t("feedback_copied")
	if req:
		req.queue_free()