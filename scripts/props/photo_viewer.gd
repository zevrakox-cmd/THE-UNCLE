extends Node

## Photo Viewer — fullscreen overlay showing a single "photo" plus its caption.
## Used by the per-Act photos on the dining-room east wall (story_details.gd)
## so the player can zoom into each one. Lives as a CanvasLayer autoload-style
## singleton registered to "PhotoViewer" via _ready.
##
## Why this isn't in Game: Game is owned by another agent and is the source of
## the note overlay (text only). The photo overlay needs an image + caption,
## so we run our own minimal version here. It cooperates with Game.is_ui_open()
## (no nested overlays) and listens for interact / ui_cancel to close.

signal closed

var _canvas: CanvasLayer
var _dim: ColorRect
var _frame: ColorRect
var _image_rect: TextureRect
var _caption: Label
var _title: Label
var _open: bool = false

## Builds the overlay UI, registers the photo_viewer group, and runs in pause mode.
func _ready() -> void:
	_build_ui()
	add_to_group("photo_viewer")
	process_mode = Node.PROCESS_MODE_ALWAYS

## Creates the dim, frame, image, title, and caption nodes on the overlay CanvasLayer.
func _build_ui() -> void:
	_canvas = CanvasLayer.new()
	_canvas.layer = 105  # above note overlay (100)
	_canvas.visible = false
	add_child(_canvas)

	# Dim background
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.94)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_dim)

	# The "frame" — a dim cream rectangle behind the image
	_frame = ColorRect.new()
	_frame.color = Color(0.92, 0.88, 0.78, 0.95)
	_frame.set_anchors_preset(Control.PRESET_CENTER)
	_frame.anchor_left = 0.5
	_frame.anchor_right = 0.5
	_frame.anchor_top = 0.5
	_frame.anchor_bottom = 0.5
	_frame.offset_left = -360.0
	_frame.offset_right = 360.0
	_frame.offset_top = -260.0
	_frame.offset_bottom = 260.0
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_frame)

	# The image inside the frame
	_image_rect = TextureRect.new()
	_image_rect.set_anchors_preset(Control.PRESET_CENTER)
	_image_rect.anchor_left = 0.5
	_image_rect.anchor_right = 0.5
	_image_rect.anchor_top = 0.5
	_image_rect.anchor_bottom = 0.5
	_image_rect.offset_left = -340.0
	_image_rect.offset_right = 340.0
	_image_rect.offset_top = -240.0
	_image_rect.offset_bottom = 240.0
	_image_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_image_rect)

	# Title above the frame
	_title = Label.new()
	_title.text = ""
	_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_title.anchor_left = 0.5
	_title.anchor_top = 0.5
	_title.anchor_right = 0.5
	_title.anchor_bottom = 0.5
	_title.offset_left = -300.0
	_title.offset_right = 300.0
	_title.offset_top = -310.0
	_title.offset_bottom = -270.0
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	_title.add_theme_constant_override("shadow_offset_y", 2)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_title)

	# Caption below the frame
	_caption = Label.new()
	_caption.text = ""
	_caption.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_caption.anchor_left = 0.5
	_caption.anchor_top = 0.5
	_caption.anchor_right = 0.5
	_caption.anchor_bottom = 0.5
	_caption.offset_left = -360.0
	_caption.offset_right = 360.0
	_caption.offset_top = 280.0
	_caption.offset_bottom = 330.0
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_caption.add_theme_font_size_override("font_size", 20)
	_caption.add_theme_color_override("font_color", Color(0.78, 0.74, 0.66))
	_caption.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_caption.add_theme_constant_override("shadow_offset_y", 2)
	_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_caption)

func is_open() -> bool:
	return _open

## Open the photo viewer with a procedurally generated photo (so we don't need
## external textures). The "photo" is a noisy sepia quad drawn at runtime.
##
## title  - title shown above (e.g. "PHOTO 1 — BEFORE")
## caption - small sentence under the photo
## seed   - integer seed for the procedural noise
## tint   - Color used as the dominant tone (sepia, cold blue, black, etc.)
func open_texture(title: String, caption: String, texture_path: String) -> void:
	_open = true
	_title.text = title
	_caption.text = caption
	if ResourceLoader.exists(texture_path):
		_image_rect.texture = load(texture_path)
	_canvas.visible = true
	if Game:
		Game._mirror_open = true

func open_procedural(title: String, caption: String, seed_val: int, tint: Color) -> void:
	_open = true
	_title.text = title
	_caption.text = caption
	_image_rect.texture = _generate_procedural_photo(seed_val, tint)
	_canvas.visible = true
	if Game:
		Game._mirror_open = true

## Close the viewer (called by the close handler in story_details).
func close() -> void:
	_open = false
	_canvas.visible = false
	_image_rect.texture = null
	_title.text = ""
	_caption.text = ""
	if Game:
		Game._mirror_open = false
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()

## Generate a small ImageTexture with grainy noise, a darker silhouette-ish
## shape (a few shaded rectangles), and a tinted overlay. Cheap to compute and
## no external texture dependencies.
func _generate_procedural_photo(seed_val: int, tint: Color) -> ImageTexture:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var w: int = 256
	var h: int = 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	# Base washed-out cream
	for y in h:
		for x in w:
			var n: float = rng.randf_range(0.05, 0.18)
			img.set_pixel(x, y, Color(n, n * 0.95, n * 0.85, 1.0))

	# A vague silhouette: 1-2 darker shape clusters
	var shapes: int = 2 + rng.randi_range(0, 2)
	for s in shapes:
		var cx: int = rng.randi_range(40, w - 40)
		var cy: int = rng.randi_range(60, h - 60)
		var rx: int = rng.randi_range(20, 50)
		var ry: int = rng.randi_range(40, 90)
		var dark: float = rng.randf_range(0.05, 0.18)
		for y in range(max(0, cy - ry), min(h, cy + ry)):
			for x in range(max(0, cx - rx), min(w, cx + rx)):
				var fy: float = float(y - cy) / float(ry)
				var fx: float = float(x - cx) / float(rx)
				var fall: float = clampf(1.0 - sqrt(fx * fx + fy * fy), 0.0, 1.0)
				if fall > 0.0:
					var cur := img.get_pixel(x, y)
					img.set_pixel(x, y, Color(cur.r * (1.0 - fall) + dark * fall,
						cur.g * (1.0 - fall) + dark * fall,
						cur.b * (1.0 - fall) + dark * fall, 1.0))

	# Final tint pass
	for y in h:
		for x in w:
			var p := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(
				clampf(p.r * (0.5 + tint.r), 0.0, 1.0),
				clampf(p.g * (0.5 + tint.g), 0.0, 1.0),
				clampf(p.b * (0.5 + tint.b), 0.0, 1.0),
				1.0))

	# Add film grain last
	for y in h:
		for x in w:
			var p := img.get_pixel(x, y)
			var grain: float = rng.randf_range(-0.04, 0.04)
			img.set_pixel(x, y, Color(
				clampf(p.r + grain, 0.0, 1.0),
				clampf(p.g + grain, 0.0, 1.0),
				clampf(p.b + grain, 0.0, 1.0),
				1.0))

	return ImageTexture.create_from_image(img)
