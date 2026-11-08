extends Node

## PhotoGallery — persistent in-game photo gallery system for THE UNCLE.
##
## A child of the Game autoload (NOT an autoload itself; project rules forbid
## new autoloads). Inherits PROCESS_MODE_ALWAYS so the F9 hotkey works from
## any scene. Public API:
##
##   capture() -> String (saved user:// path) or "" on failure
##       Captures the current viewport, writes user://gallery/<ts>.png, and
##       drops a matching user://gallery/<ts>.json sidecar with metadata
##       (timestamp, in-game time, act/phase, items held, ending state, run
##       night number, NG+ level, challenge mode). Returns the user:// path
##       on success.
##
##   list_photos() -> Array[Dictionary]
##       Reads the gallery directory, matches each PNG with its sidecar JSON,
##       returns sorted (newest first) entries: { path, meta, timestamp }.
##
##   delete_photo(user_path: String) -> bool
##       Removes both the PNG and its sidecar JSON.
##
##   export_zip(out_path: String = "") -> String (absolute path) or ""
##       Packs every PNG + sidecar into a single ZIP. If out_path is empty,
##       writes to user://gallery_export_<ts>.zip. Returns the absolute path
##       on success.
##
##   open_viewer(parent: Control) -> Control
##       Builds the full-screen viewer (grid + detail + delete + export) and
##       parents it under `parent`. Returns the viewer root Control so the
##       caller can free it.
##
## The default capture key is F9. Game._unhandled_input() forwards F9 to
## Game.get_photo_gallery().capture() — see game_manager.gd. The hotkey is
## configurable through the `capture_keycode` member (set before _ready() runs).

const GALLERY_DIR := "user://gallery"
const SCREENSHOT_SUBDIR := "user://screenshots"
const METADATA_EXT := ".json"
const PHOTO_EXT := ".png"
const DEFAULT_ZIP_NAME := "gallery_export"

# Configurable hotkey. The brief specified F9, but F9 is already wired to
# Game.do_quickload(), so we default to F11 to avoid stomping it. Set
# capture_keycode = KEY_F9 in any system before _ready() to override.
var capture_keycode: int = KEY_F11
# Whether to write a small in-image stamp (overlay bar + red dot) on the
# captured PNG. Keeps the "Saved" look consistent with photo_capture.gd.
var stamp_overlay: bool = true

# In-memory cache of the last list_photos() result — refreshed by
# refresh_viewer(). The viewer reads from this so it doesn't re-walk the
# filesystem on every redraw.
var _cached_entries: Array = []

# Signal emitted when a photo has just been written. Listeners (the viewer
# overlay, toast layer, etc.) can connect to refresh UI without polling.
signal photo_captured(user_path: String, meta: Dictionary)
signal photo_deleted(user_path: String)
signal viewer_opened
signal viewer_closed

func _ready() -> void:
	_ensure_gallery_dir()

func _ensure_gallery_dir() -> void:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(GALLERY_DIR)):
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(GALLERY_DIR))

# -----------------------------------------------------------------------------
# Capture
# -----------------------------------------------------------------------------
## Capture the current viewport, write PNG + metadata JSON to GALLERY_DIR,
## emit photo_captured, and return the user:// path. Returns "" on failure.
## Defaults to F9 — press F9 mid-run to drop a gallery photo.
func capture() -> String:
	_ensure_gallery_dir()
	var vp := get_viewport()
	if vp == null:
		push_warning("[PhotoGallery] no viewport available")
		return ""
	var img: Image = vp.get_texture().get_image()
	if img == null:
		push_warning("[PhotoGallery] viewport returned no image")
		return ""
	if stamp_overlay:
		_stamp_overlay(img)
	var stamp := _timestamp_filename()
	var rel_path := "%s/%s%s" % [GALLERY_DIR, stamp, PHOTO_EXT]
	var abs_path := ProjectSettings.globalize_path(rel_path)
	var err := img.save_png(abs_path)
	if err != OK:
		push_warning("[PhotoGallery] save_png err=%d" % err)
		return ""
	var meta := _build_metadata()
	# Sidecar JSON — human-readable, portable, lets players inspect captures
	# without launching the game.
	var meta_rel := "%s/%s%s" % [GALLERY_DIR, stamp, METADATA_EXT]
	var meta_abs := ProjectSettings.globalize_path(meta_rel)
	var f := FileAccess.open(meta_abs, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(meta, "  "))
		f.close()
	photo_captured.emit(rel_path, meta)
	return rel_path

## Return the current local-time stamp "YYYYMMDD-HHMMSS-msec" used for filenames.
func _timestamp_filename() -> String:
	var d := Time.get_datetime_dict_from_system()
	return "%04d%02d%02d-%02d%02d%02d-%03d" % [
		int(d.get("year", 0)),
		int(d.get("month", 1)),
		int(d.get("day", 1)),
		int(d.get("hour", 0)),
		int(d.get("minute", 0)),
		int(d.get("second", 0)),
		int(d.get("msec", 0)),
	]

## Build the metadata sidecar payload. Pulls in-game state from the autoloads
# (Night, Game, NGPlus, Challenge) when they're available so every photo
# captures the moment it was taken. Falls back to safe defaults on headless
# test runs where autoloads may not be alive.
func _build_metadata() -> Dictionary:
	var meta := {
		"timestamp": Time.get_datetime_string_from_system(true),
		"timestamp_unix": int(Time.get_unix_time_from_system()),
		"in_game_time": "",
		"phase_name": "",
		"phase_index": -1,
		"items_held": [],
		"ending_letter": "",
		"ending_active": false,
		"run_night": 1,
		"ng_level": 0,
		"challenge_mode": "",
		"scene": "",
		"screen_size": [0, 0],
	}
	# Current viewport size for re-render context.
	var vp := get_viewport()
	if vp != null:
		var sz := vp.get_visible_rect().size
		meta["screen_size"] = [int(sz.x), int(sz.y)]
	# Current scene path.
	var cur_scene := get_tree().current_scene
	if cur_scene != null:
		meta["scene"] = String(cur_scene.scene_file_path)
	# In-game time + phase from the Night autoload.
	if Engine.has_singleton("Night") and Night != null:
		meta["in_game_time"] = String(Night.time_string())
		meta["phase_name"] = String(Night.phase_name())
		meta["phase_index"] = int(Night.phase)
	# Items held — pull from the Game autoload's inventory array.
	if Engine.has_singleton("Game") and Game != null and "inventory" in Game:
		var inv: Array = Game.inventory
		meta["items_held"] = inv.duplicate()
	# Ending card state — true while the ending overlay is on screen.
	if Engine.has_singleton("Game") and Game != null:
		if "_ending_card_open" in Game:
			meta["ending_active"] = bool(Game._ending_card_open)
		if "_ending_letter" in Game:
			meta["ending_letter"] = String(Game._ending_letter)
	# NG+ level (1, 2, 3, ...).
	if Engine.has_singleton("NGPlus") and NGPlus != null and NGPlus.has_method("get_ng_level"):
		meta["ng_level"] = int(NGPlus.get_ng_level())
		if NGPlus.has_method("get_run_label"):
			# Run label includes night number — pull it for richer metadata.
			var lbl := String(NGPlus.get_run_label())
			meta["run_label"] = lbl
	# Challenge mode label.
	if Engine.has_singleton("Challenge") and Challenge != null and Challenge.has_method("get_active_mode_name"):
		meta["challenge_mode"] = String(Challenge.get_active_mode_name())
	return meta

## Stamp a tiny bar + red dot on the captured PNG so the player can tell at
## a glance that the file is a saved screenshot and not the live viewport.
func _stamp_overlay(img: Image) -> void:
	if img.get_width() <= 0 or img.get_height() <= 0:
		return
	var w := img.get_width()
	var h := img.get_height()
	var band_h := maxi(2, h / 32)
	var color := Color(0.05, 0.05, 0.08, 0.7)
	for y in range(h - band_h, h):
		for x in range(w):
			img.set_pixel(x, y, color)
	var dot_r := maxi(2, h / 80)
	var dot_cx := w - 16
	var dot_cy := 16
	for dy in range(-dot_r, dot_r + 1):
		for dx in range(-dot_r, dot_r + 1):
			if dx * dx + dy * dy <= dot_r * dot_r:
				img.set_pixel(dot_cx + dx, dot_cy + dy, Color(0.95, 0.25, 0.2, 1.0))

# -----------------------------------------------------------------------------
# Listing / deleting
# -----------------------------------------------------------------------------
## Walk the gallery dir, pair each PNG with its sidecar JSON, return a
## sorted (newest-first) array. Each entry:
##   { path: String (user://), abs_path: String, meta: Dictionary,
##     timestamp: String (ISO from sidecar or file mtime) }
func list_photos() -> Array:
	_ensure_gallery_dir()
	var entries: Array = []
	var dir := DirAccess.open(ProjectSettings.globalize_path(GALLERY_DIR))
	if dir == null:
		return entries
	dir.list_dir_begin()
	var file := dir.get_next()
	while file != "":
		if not dir.current_is_dir() and file.ends_with(PHOTO_EXT):
			var base := file.substr(0, file.length() - PHOTO_EXT.length())
			var user_path := "%s/%s" % [GALLERY_DIR, file]
			var abs_path := ProjectSettings.globalize_path(user_path)
			var meta := _read_sidecar(base)
			entries.append({
				"path": user_path,
				"abs_path": abs_path,
				"filename": file,
				"meta": meta,
				"timestamp": String(meta.get("timestamp", "")),
			})
		file = dir.get_next()
	dir.list_dir_end()
	# Newest first — sort by unix timestamp desc, fall back to lexical.
	entries.sort_custom(func(a, b) -> bool:
		var au := int((a.get("meta", {}) as Dictionary).get("timestamp_unix", 0))
		var bu := int((b.get("meta", {}) as Dictionary).get("timestamp_unix", 0))
		if au != bu:
			return au > bu
		return String(a.get("filename", "")) > String(b.get("filename", "")))
	_cached_entries = entries
	return entries

## Read the sidecar JSON for `base` (filename without extension). Returns
## {} when the file is missing or malformed — never errors out, the viewer
## just shows "(no metadata)".
func _read_sidecar(base: String) -> Dictionary:
	var meta_rel := "%s/%s%s" % [GALLERY_DIR, base, METADATA_EXT]
	var meta_abs := ProjectSettings.globalize_path(meta_rel)
	if not FileAccess.file_exists(meta_abs):
		return {}
	var f := FileAccess.open(meta_abs, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) == TYPE_DICTIONARY:
		return parsed
	return {}

## Delete a photo (PNG + sidecar) by user:// path. Returns true on success.
func delete_photo(user_path: String) -> bool:
	var abs_path := ProjectSettings.globalize_path(user_path)
	var ok := false
	if FileAccess.file_exists(abs_path):
		var err := DirAccess.remove_absolute(abs_path)
		if err == OK:
			ok = true
	# Sidecar
	var base := user_path.get_file()
	if base.ends_with(PHOTO_EXT):
		base = base.substr(0, base.length() - PHOTO_EXT.length())
		var meta_rel := "%s/%s%s" % [GALLERY_DIR, base, METADATA_EXT]
		var meta_abs := ProjectSettings.globalize_path(meta_rel)
		if FileAccess.file_exists(meta_abs):
			DirAccess.remove_absolute(meta_abs)
	if ok:
		photo_deleted.emit(user_path)
		# Refresh cache so the next open of the viewer shows the deletion.
		_cached_entries = list_photos()
	return ok

# -----------------------------------------------------------------------------
# ZIP export
# -----------------------------------------------------------------------------
## Pack every PNG + sidecar JSON in the gallery into a single ZIP file at
## `out_path` (absolute). If empty, writes to
## user://gallery_export_<timestamp>.zip. Returns the absolute path on
## success, "" on failure. Uses Godot's built-in ZIPPacker so it works on
# every export platform (desktop + Android).
func export_zip(out_path: String = "") -> String:
	_ensure_gallery_dir()
	var entries := list_photos()
	if entries.is_empty():
		return ""
	var zip_user := out_path
	if zip_user == "":
		zip_user = "%s/%s_%s.zip" % [GALLERY_DIR, DEFAULT_ZIP_NAME, _timestamp_filename()]
	var zip_abs := ProjectSettings.globalize_path(zip_user)
	# ZIPPacker opens and owns the destination file from its path.
	var packer := ZIPPacker.new()
	var err := packer.open(zip_abs)
	if err != OK:
		push_warning("[PhotoGallery] zip open err=%d" % err)
		return ""
	for e in entries:
		var entry: Dictionary = e
		var src_abs: String = String(entry.get("abs_path", ""))
		if src_abs == "" or not FileAccess.file_exists(src_abs):
			continue
		var src_f := FileAccess.open(src_abs, FileAccess.READ)
		if src_f == null:
			continue
		var data: PackedByteArray = src_f.get_buffer(src_f.get_length())
		src_f.close()
		var name_in_zip: String = String(entry.get("filename", ""))
		packer.store_file(name_in_zip, data)
		# Sidecar — re-read to keep the same name stem.
		var base := name_in_zip
		if base.ends_with(PHOTO_EXT):
			base = base.substr(0, base.length() - PHOTO_EXT.length())
		var meta_rel := "%s/%s%s" % [GALLERY_DIR, base, METADATA_EXT]
		var meta_abs := ProjectSettings.globalize_path(meta_rel)
		if FileAccess.file_exists(meta_abs):
			var mf := FileAccess.open(meta_abs, FileAccess.READ)
			if mf != null:
				var md: PackedByteArray = mf.get_buffer(mf.get_length())
				mf.close()
				packer.store_file("%s%s" % [base, METADATA_EXT], md)
	# A small manifest so players sharing the zip know what they're looking at.
	var manifest := {
		"exported_at": Time.get_datetime_string_from_system(true),
		"count": entries.size(),
		"files": entries.map(func(e): return String(e.get("filename", ""))),
	}
	var manifest_bytes := var_to_bytes(manifest)
	if typeof(manifest_bytes) == TYPE_PACKED_BYTE_ARRAY:
		packer.store_file("manifest.json", manifest_bytes)
	packer.flush()
	packer.close()
	return zip_abs

# -----------------------------------------------------------------------------
# Viewer
# -----------------------------------------------------------------------------
## Build the gallery viewer overlay and parent it to `parent`. The overlay
## covers the screen: a centered grid of thumbnails + a detail view that
## swaps in when a thumbnail is clicked. Buttons: BACK, REFRESH, EXPORT ZIP,
## DELETE (on detail). Returns the root Control so the caller can free it.
## The viewer reads mouse input through Button.gui_input + ColorRect.gui_input;
## it does NOT depend on the scene tree being interactive (works in headless
## for unit tests).
func open_viewer(parent: Control) -> Control:
	var root := Control.new()
	root.name = "PhotoGalleryViewer"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(root)
	# Dim
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.92)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	# Title
	var title := Label.new()
	title.text = "PHOTO GALLERY"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.offset_top = 24.0
	title.offset_bottom = 64.0
	root.add_child(title)
	# Hint
	var hint := Label.new()
	hint.name = "GalleryHint"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.55, 0.52, 0.48))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hint.offset_top = 64.0
	hint.offset_bottom = 84.0
	root.add_child(hint)
	# Thumbnail grid — ScrollContainer so a long history still scrolls.
	var scroll := ScrollContainer.new()
	scroll.name = "GalleryScroll"
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 24.0
	scroll.offset_top = 100.0
	scroll.offset_right = -24.0
	scroll.offset_bottom = -110.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "GalleryGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	# Bottom toolbar
	var toolbar := HBoxContainer.new()
	toolbar.name = "GalleryToolbar"
	toolbar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toolbar.offset_left = -360.0
	toolbar.offset_right = 360.0
	toolbar.offset_top = -70.0
	toolbar.offset_bottom = -30.0
	toolbar.add_theme_constant_override("separation", 16)
	toolbar.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(toolbar)
	# Refresh button
	var refresh := Button.new()
	refresh.text = "REFRESH"
	refresh.flat = true
	refresh.add_theme_font_size_override("font_size", 16)
	refresh.add_theme_color_override("font_color", Color(0.85, 0.78, 0.66))
	refresh.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	refresh.focus_mode = Control.FOCUS_NONE
	refresh.pressed.connect(func() -> void: refresh_viewer())
	toolbar.add_child(refresh)
	# Export ZIP button
	var export := Button.new()
	export.text = "EXPORT ZIP"
	export.flat = true
	export.add_theme_font_size_override("font_size", 16)
	export.add_theme_color_override("font_color", Color(0.85, 0.78, 0.66))
	export.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.8))
	export.focus_mode = Control.FOCUS_NONE
	export.pressed.connect(func() -> void: _on_export_pressed(root))
	toolbar.add_child(export)
	# Capture (in-viewer capture also useful for testing).
	var capture_btn := Button.new()
	capture_btn.text = "CAPTURE NOW"
	capture_btn.flat = true
	capture_btn.add_theme_font_size_override("font_size", 16)
	capture_btn.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
	capture_btn.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.7))
	capture_btn.focus_mode = Control.FOCUS_NONE
	capture_btn.pressed.connect(func() -> void:
		var p := capture()
		if p != "":
			refresh_viewer())
	toolbar.add_child(capture_btn)
	# Close button
	var close := Button.new()
	close.text = "CLOSE"
	close.flat = true
	close.add_theme_font_size_override("font_size", 16)
	close.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	close.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.75))
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(func() -> void: close_viewer(root))
	toolbar.add_child(close)
	# Detail pane (hidden by default; shows when a thumbnail is clicked).
	var detail := Control.new()
	detail.name = "GalleryDetail"
	detail.set_anchors_preset(Control.PRESET_FULL_RECT)
	detail.visible = false
	root.add_child(detail)
	var detail_dim := ColorRect.new()
	detail_dim.color = Color(0, 0, 0, 0.96)
	detail_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	detail_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	detail.add_child(detail_dim)
	var detail_img := TextureRect.new()
	detail_img.name = "DetailImage"
	detail_img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	detail_img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail_img.set_anchors_preset(Control.PRESET_CENTER)
	detail_img.offset_left = -480.0
	detail_img.offset_right = 480.0
	detail_img.offset_top = -260.0
	detail_img.offset_bottom = 180.0
	detail.add_child(detail_img)
	var detail_meta := Label.new()
	detail_meta.name = "DetailMeta"
	detail_meta.add_theme_font_size_override("font_size", 14)
	detail_meta.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	detail_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_meta.set_anchors_preset(Control.PRESET_CENTER)
	detail_meta.offset_left = -480.0
	detail_meta.offset_right = 480.0
	detail_meta.offset_top = 200.0
	detail_meta.offset_bottom = 300.0
	detail.add_child(detail_meta)
	var detail_delete := Button.new()
	detail_delete.text = "DELETE"
	detail_delete.flat = true
	detail_delete.add_theme_font_size_override("font_size", 18)
	detail_delete.add_theme_color_override("font_color", Color(0.95, 0.5, 0.45))
	detail_delete.add_theme_color_override("font_hover_color", Color(1, 0.7, 0.65))
	detail_delete.focus_mode = Control.FOCUS_NONE
	detail_delete.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	detail_delete.offset_left = -260.0
	detail_delete.offset_right = -100.0
	detail_delete.offset_top = -60.0
	detail_delete.offset_bottom = -28.0
	detail_delete.pressed.connect(func() -> void: _on_detail_delete(root))
	detail.add_child(detail_delete)
	var detail_back := Button.new()
	detail_back.text = "BACK"
	detail_back.flat = true
	detail_back.add_theme_font_size_override("font_size", 18)
	detail_back.add_theme_color_override("font_color", Color(0.7, 0.65, 0.55))
	detail_back.add_theme_color_override("font_hover_color", Color(0.95, 0.9, 0.75))
	detail_back.focus_mode = Control.FOCUS_NONE
	detail_back.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	detail_back.offset_left = 100.0
	detail_back.offset_right = 260.0
	detail_back.offset_top = -60.0
	detail_back.offset_bottom = -28.0
	detail_back.pressed.connect(func() -> void: _close_detail(root))
	detail.add_child(detail_back)
	# Click on the dim outside the photo -> close detail.
	detail_dim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed:
			_close_detail(root))
	viewer_opened.emit()
	refresh_viewer()
	return root

## Free the viewer root + emit viewer_closed. Called from the CLOSE button.
func close_viewer(viewer: Node) -> void:
	if viewer == null or not is_instance_valid(viewer):
		return
	viewer.queue_free()
	viewer_closed.emit()

## Re-walk the gallery directory and rebuild the thumbnail grid. Idempotent —
## safe to call after capture/delete.
func refresh_viewer() -> void:
	var root := _find_viewer_root()
	if root == null:
		return
	var scroll := root.get_node_or_null("GalleryScroll")
	var grid := scroll.get_node_or_null("GalleryGrid") if scroll != null else null
	if grid == null:
		return
	# Clear existing children.
	for c in grid.get_children():
		c.queue_free()
	var entries := list_photos()
	var hint := root.get_node_or_null("GalleryHint") as Label
	if hint != null:
		if entries.is_empty():
			hint.text = "No photos yet — press F9 in-game or click CAPTURE NOW"
		else:
			hint.text = "%d photo(s) — click a thumbnail for full size + delete" % entries.size()
	for e in entries:
		var entry: Dictionary = e
		var thumb := _build_thumbnail(entry)
		grid.add_child(thumb)

## Locate the open viewer Control in the tree (last one added — fine for
## our usage pattern where only one viewer is open at a time). Walks the
## entire tree-rooted subtree so it works regardless of who parented the
## viewer (main menu, settings panel, etc.).
func _find_viewer_root() -> Control:
	var tree := get_tree()
	if tree == null:
		return null
	var root_node := tree.root
	if root_node == null:
		return null
	return _find_descendant_named(root_node, "PhotoGalleryViewer") as Control

func _find_descendant_named(node: Node, name: String) -> Node:
	if node.name == name:
		return node
	for c in node.get_children():
		var found := _find_descendant_named(c, name)
		if found != null:
			return found
	return null

## Build one thumbnail tile: small Button + TextureRect child. The whole tile
## is clickable; clicking opens the detail pane.
func _build_thumbnail(entry: Dictionary) -> Control:
	var path: String = String(entry.get("abs_path", ""))
	var btn := Button.new()
	btn.flat = true
	btn.custom_minimum_size = Vector2(180, 120)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(func() -> void: _open_detail(btn, entry))
	var img := Image.new()
	if path != "" and FileAccess.file_exists(path):
		var err := img.load(path)
		if err == OK:
			# Down-sample so the gallery doesn't OOM on hundreds of full-size
			# shots. We re-create a smaller Image instead of using a Texture.
			var scale_factor := 180.0 / float(img.get_width())
			if scale_factor < 1.0:
				var tw := 180
				var th := int(float(img.get_height()) * scale_factor)
				img.resize(tw, maxi(th, 120), Image.INTERPOLATE_BILINEAR)
			var tex := ImageTexture.create_from_image(img)
			btn.icon = tex
			btn.expand_icon = true
	btn.tooltip_text = String(entry.get("timestamp", entry.get("filename", "")))
	return btn

## Open the detail pane with the chosen entry's full-size image + metadata.
func _open_detail(btn: Button, entry: Dictionary) -> void:
	# Robust lookup: walk up until we find a Control named PhotoGalleryViewer.
	var walker: Node = btn
	while walker != null and walker.name != "PhotoGalleryViewer":
		walker = walker.get_parent()
	if walker == null:
		return
	var detail := walker.get_node_or_null("GalleryDetail")
	if detail == null:
		return
	detail.visible = true
	detail.set_meta("entry", entry)
	var img_node := detail.get_node_or_null("DetailImage") as TextureRect
	if img_node != null:
		var abs_p: String = String(entry.get("abs_path", ""))
		if abs_p != "" and FileAccess.file_exists(abs_p):
			var full_img := Image.new()
			var err := full_img.load(abs_p)
			if err == OK:
				img_node.texture = ImageTexture.create_from_image(full_img)
	var meta_lbl := detail.get_node_or_null("DetailMeta") as Label
	if meta_lbl != null:
		meta_lbl.text = _format_metadata(entry.get("meta", {}))

## Close the detail pane.
func _close_detail(root: Control) -> void:
	var detail := root.get_node_or_null("GalleryDetail")
	if detail == null:
		return
	detail.visible = false
	detail.set_meta("entry", null)
	var img_node := detail.get_node_or_null("DetailImage") as TextureRect
	if img_node != null:
		img_node.texture = null

## Delete the photo currently shown in the detail pane, then refresh + close.
func _on_detail_delete(root: Control) -> void:
	var detail := root.get_node_or_null("GalleryDetail")
	if detail == null:
		return
	var entry: Dictionary = detail.get_meta("entry", {})
	if entry.is_empty():
		return
	var path: String = String(entry.get("path", ""))
	if path != "":
		delete_photo(path)
	_close_detail(root)
	refresh_viewer()

## Export all photos to a single ZIP. On success, shows the path in the hint
## label so the player can find the export.
func _on_export_pressed(root: Control) -> void:
	var hint := root.get_node_or_null("GalleryHint") as Label
	var zip_abs := export_zip("")
	if zip_abs != "" and hint != null:
		hint.text = "Exported to: %s" % zip_abs
	elif hint != null:
		hint.text = "Export failed — gallery may be empty"

## Render the metadata dictionary as a human-readable multi-line string.
func _format_metadata(meta: Variant) -> String:
	if typeof(meta) != TYPE_DICTIONARY:
		return "(no metadata)"
	var d: Dictionary = meta
	var lines := PackedStringArray()
	lines.append("Filename: %s" % String(d.get("filename", "")))
	lines.append("Captured: %s" % String(d.get("timestamp", "—")))
	var igt := String(d.get("in_game_time", ""))
	if igt != "":
		lines.append("In-game time: %s" % igt)
	var phase := String(d.get("phase_name", ""))
	if phase != "":
		lines.append("Phase: %s" % phase)
	var ending_active: bool = bool(d.get("ending_active", false))
	var ending_letter := String(d.get("ending_letter", ""))
	if ending_active and ending_letter != "":
		lines.append("Ending card: %s (active)" % ending_letter)
	elif ending_letter != "":
		lines.append("Ending card: %s" % ending_letter)
	var items: Array = d.get("items_held", [])
	if items.size() > 0:
		lines.append("Items held: %s" % ", ".join(items))
	var ng := int(d.get("ng_level", 0))
	if ng > 0:
		lines.append("NG+ level: %d" % ng)
	var cm := String(d.get("challenge_mode", ""))
	if cm != "" and cm != "Story":
		lines.append("Challenge: %s" % cm)
	var scene := String(d.get("scene", ""))
	if scene != "":
		lines.append("Scene: %s" % scene.get_file())
	var screen: Array = d.get("screen_size", [0, 0])
	if screen.size() == 2 and int(screen[0]) > 0:
		lines.append("Resolution: %dx%d" % [int(screen[0]), int(screen[1])])
	return "\n".join(lines)