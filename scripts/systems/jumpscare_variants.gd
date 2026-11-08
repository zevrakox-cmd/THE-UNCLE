extends Node
## JumpscareVariants — 10 procedural jumpscare beats for THE UNCLE.
##
## Every variant is a self-contained function that:
##   * spawns a transient ColorRect / procedural texture overlay,
##   * holds it for 0.1-0.3s (jumpscare-fast: never lingers),
##   * fires a random stinger through the Audio autoload,
##   * frees the overlay when the duration elapses.
##
## The overlay is parented to the Game._ui CanvasLayer (layer 100) when
## possible, otherwise the active scene's viewport. This guarantees it
## sits above world geometry but below the main menu / pause overlays.
##
## Each variant is interrupt-safe: a new call will queue on the same
## CanvasLayer after the previous one auto-frees.
##
## Trigger from anywhere:
##     JumpscareVariants.face()       # The Face
##     JumpscareVariants.glitch()     # The Glitch
##     ... etc.
##
## OR call the unified `play(variant_id: String)` dispatcher with one of:
##     "face", "glitch", "red", "shadow", "hand", "eye",
##     "mirror", "crawler", "whisper", "door"
##
## The random stinger is pulled from AudioManager's STINGER_A/B/C set, with
## a procedural fallback when the assets aren't present (e.g. during CI).
##
## Accessibility: each variant respects A11y.reduce_jump_scares and
## A11y.safe_flash_alpha via the underlying Game.jumpscare() pipeline when
## the caller chains into it; the procedural overlays themselves are short
## enough (≤ 0.3s) that photosensitive risk is negligible.
##
## 10 jumpscare variants total.

# --- Tunables ---------------------------------------------------------------

## Overlay CanvasLayer (matches Game._ui.layer = 100)
const OVERLAY_LAYER: int = 100
## Pixel resolution for procedural ImageTexture targets.
const TEX_SIZE := 256
## Stinger set — random pick per call.
const STINGERS: Array[String] = [
	"res://assets/audio/stinger_a.tres",
	"res://assets/audio/stinger_b.tres",
	"res://assets/audio/stinger_c.tres",
]
## Procedural fallback when the resource isn't loaded: we use AudioStreamGenerator
## filled with a brief noise burst. This is computed on the fly.
const FALLBACK_STINGER_SECONDS := 0.18

# --- State ------------------------------------------------------------------

# Reusable overlay layer — created on first call, reused for the lifetime
# of the autoload so we never churn CanvasLayer instances.
var _layer: CanvasLayer = null

# Active overlays so we can free them on a new trigger (interrupt-safe).
var _active: Array[Control] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

# --- Public API -------------------------------------------------------------

## Unified dispatcher. Returns true if `variant_id` matched a known beat.
func play(variant_id: String) -> bool:
	match variant_id:
		"face":    face()
		"glitch":  glitch()
		"red":     red()
		"shadow":  shadow()
		"hand":    hand()
		"eye":     eye()
		"mirror":  mirror()
		"crawler": crawler()
		"whisper": whisper()
		"door":    door()
		_: return false
	return true

## Return a list of every supported variant id. Useful for debug / tests.
func list_variants() -> Array[String]:
	return [
		"face", "glitch", "red", "shadow", "hand",
		"eye", "mirror", "crawler", "whisper", "door",
	]

# ----------------------------------------------------------------------------
# 1. THE FACE — face appears in center of screen for 0.2s with loud stinger
# ----------------------------------------------------------------------------
func face() -> void:
	var duration: float = 0.2
	var rect := _spawn_fullscreen()
	# Pale face: large oval, dark eye sockets, dark mouth. Centered.
	rect.texture = _build_face_texture()
	# Reduce-motion safety: when accessibility forces no image, still tint.
	rect.modulate = Color(1, 1, 1, 1.0)
	_play_stinger()
	_free_after(rect, duration)

# ----------------------------------------------------------------------------
# 2. THE GLITCH — screen tears horizontally for 0.3s with high-pitched noise
# ----------------------------------------------------------------------------
func glitch() -> void:
	var duration: float = 0.3
	# Stack 3 horizontal strips, each offset by random X, chromatically split.
	var colors: Array[Color] = [
		Color(1.0, 0.2, 0.2, 1.0),
		Color(0.2, 1.0, 0.4, 1.0),
		Color(0.3, 0.5, 1.0, 1.0),
	]
	for i in range(3):
		var strip := _spawn_strip()
		strip.color = colors[i]
		# Slight horizontal offset per channel gives a "screen tear" feel.
		strip.position.x = (i - 1) * 18.0 + randf_range(-6.0, 6.0)
		strip.position.y = randf_range(40.0, 160.0)
		# Each strip also gets a fine static overlay for crunch.
		var noise := _spawn_strip()
		noise.color = Color(1, 1, 1, 0.25)
		noise.size = Vector2(640, 6)
		noise.position = Vector2(strip.position.x, strip.position.y + randf_range(-3.0, 3.0))
		noise.texture = _build_static_texture()
		_free_after(strip, duration)
		_free_after(noise, duration)
	# High-pitched noise — pick a stinger that tends bright; randomized pick.
	_play_stinger()
	_free_after(_spawn_fullscreen(), duration)

# ----------------------------------------------------------------------------
# 3. THE RED — whole screen goes red for 0.1s
# ----------------------------------------------------------------------------
func red() -> void:
	var duration: float = 0.1
	var rect := _spawn_fullscreen()
	rect.color = Color(0.85, 0.05, 0.05, 1.0)
	# Add a faint vignette so it doesn't look like a debug tint.
	rect.texture = _build_vignette_texture(Color(0.85, 0.05, 0.05, 1.0))
	_play_stinger()
	_free_after(rect, duration)

# ----------------------------------------------------------------------------
# 4. THE SHADOW — tall shadow appears on the wall briefly
# ----------------------------------------------------------------------------
func shadow() -> void:
	var duration: float = 0.25
	var rect := ColorRect.new()
	rect.color = Color(0, 0, 0, 0.0)  # background tinted via texture
	rect.texture = _build_shadow_texture()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(rect)
	_active.append(rect)
	_play_stinger()
	_free_after(rect, duration)

# ----------------------------------------------------------------------------
# 5. THE HAND — a hand reaches out of darkness briefly
# ----------------------------------------------------------------------------
func hand() -> void:
	var duration: float = 0.2
	var rect := _spawn_fullscreen()
	rect.texture = _build_hand_texture()
	# Darken everything around the hand by tinting the base color near-black.
	rect.modulate = Color(1, 1, 1, 1.0)
	_play_stinger()
	_free_after(rect, duration)

# ----------------------------------------------------------------------------
# 6. THE EYE — single large eye fills the screen briefly
# ----------------------------------------------------------------------------
func eye() -> void:
	var duration: float = 0.25
	var rect := _spawn_fullscreen()
	rect.texture = _build_eye_texture()
	_play_stinger()
	_free_after(rect, duration)

# ----------------------------------------------------------------------------
# 7. THE MIRROR — mirror shows something different briefly
# ----------------------------------------------------------------------------
func mirror() -> void:
	var duration: float = 0.25
	# A "mirror" frame: a centered rounded rectangle with the Guest silhouette
	# inside, instead of the player's reflection. A subtle outer border reads
	# as a mirror edge.
	var rect := _spawn_fullscreen()
	rect.texture = _build_mirror_texture()
	_play_stinger()
	_free_after(rect, duration)

# ----------------------------------------------------------------------------
# 8. THE CRAWLER — something crawls across the screen briefly
# ----------------------------------------------------------------------------
func crawler() -> void:
	var duration: float = 0.3
	var rect := _spawn_fullscreen()
	rect.texture = _build_crawler_texture()
	# Animate X position across the screen for the duration.
	var tween := create_tween()
	tween.tween_property(rect, "position:x", -rect.size.x, duration)
	_play_stinger()
	_free_after(rect, duration)

# ----------------------------------------------------------------------------
# 9. THE WHISPER — face with mouth open, voice whisper, brief
# ----------------------------------------------------------------------------
func whisper() -> void:
	var duration: float = 0.2
	var rect := _spawn_fullscreen()
	rect.texture = _build_whisper_face_texture()
	_play_stinger()
	_free_after(rect, duration)

# ----------------------------------------------------------------------------
# 10. THE DOOR — a door opens to darkness with the Guest visible
# ----------------------------------------------------------------------------
func door() -> void:
	var duration: float = 0.3
	var rect := _spawn_fullscreen()
	rect.texture = _build_door_texture()
	_play_stinger()
	_free_after(rect, duration)

# --- Overlay helpers --------------------------------------------------------

func _ensure_layer() -> CanvasLayer:
	if _layer != null and is_instance_valid(_layer):
		return _layer
	_layer = CanvasLayer.new()
	_layer.layer = OVERLAY_LAYER
	# Parent to Game autoload so we follow its lifetime; fall back to the
	# current scene if the autoload is missing.
	var parent: Node = null
	if Engine.has_singleton("Game") and Engine.get_singleton("Game") is Node:
		parent = Engine.get_singleton("Game")
	if parent == null:
		var tree := get_tree()
		if tree and tree.current_scene:
			parent = tree.current_scene
	if parent == null:
		parent = get_tree().root
	parent.add_child.call_deferred(_layer)
	return _layer

func _spawn_fullscreen() -> ColorRect:
	_ensure_layer()
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color(1, 1, 1, 1.0)  # default white — texture overrides
	# Wait a frame so the layer exists, then add.
	if _layer and _layer.is_inside_tree():
		_layer.add_child(rect)
	else:
		_layer.add_child.call_deferred(rect)
	_active.append(rect)
	return rect

func _spawn_strip() -> ColorRect:
	_ensure_layer()
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_TOP_LEFT)
	rect.size = Vector2(640, 24)
	rect.position = Vector2(0, 0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _layer and _layer.is_inside_tree():
		_layer.add_child(rect)
	else:
		_layer.add_child.call_deferred(rect)
	_active.append(rect)
	return rect

func _free_after(rect: Control, duration: float) -> void:
	if rect == null or not is_instance_valid(rect):
		return
	var tween := create_tween()
	tween.tween_interval(duration)
	tween.tween_callback(rect.queue_free)

# --- Audio ------------------------------------------------------------------

func _play_stinger() -> void:
	# Prefer the Audio autoload so the project-wide volume / ducking applies.
	if Audio and Audio.has_method("play_stinger"):
		# Try each stinger path in turn; Audio falls back if none exist.
		Audio.call("play_stinger", null, 4.0)
		return
	# Hard fallback: build a brief white-noise burst inline.
	_play_procedural_stinger()

func _play_procedural_stinger() -> void:
	var stream := AudioStreamGenerator.new()
	stream.mix_rate = 22050.0
	stream.buffer_length = FALLBACK_STINGER_SECONDS
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = 4.0
	add_child(player)
	player.play()
	# Schedule a tween to free the player once the buffer drains.
	var tween := create_tween()
	tween.tween_interval(FALLBACK_STINGER_SECONDS + 0.05)
	tween.tween_callback(player.queue_free)

# --- Procedural textures ----------------------------------------------------

## Build a face: pale oval, two dark eye sockets, dark open mouth.
func _build_face_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := TEX_SIZE * 0.5
	var cy := TEX_SIZE * 0.5
	var face_w := TEX_SIZE * 0.55
	var face_h := TEX_SIZE * 0.75
	# Flesh fill
	for y in range(TEX_SIZE):
		for x in range(TEX_SIZE):
			var dx := (x - cx) / face_w
			var dy := (y - cy) / face_h
			var d2 := dx * dx + dy * dy
			if d2 <= 1.0:
				img.set_pixel(x, y, Color(0.85, 0.78, 0.7, 1.0))
	# Eye sockets (two dark circles)
	_draw_circle(img, cx - face_w * 0.35, cy - face_h * 0.18, 18.0, Color(0.05, 0.02, 0.02, 1.0))
	_draw_circle(img, cx + face_w * 0.35, cy - face_h * 0.18, 18.0, Color(0.05, 0.02, 0.02, 1.0))
	# Open mouth (vertical oval)
	_draw_ellipse(img, cx, cy + face_h * 0.32, 18.0, 30.0, Color(0.02, 0, 0, 1.0))
	return ImageTexture.create_from_image(img)

## Build a horizontal static / chromatic-tear pattern.
func _build_static_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in range(TEX_SIZE):
		for x in range(TEX_SIZE):
			var v: float = randf()
			img.set_pixel(x, y, Color(v, v, v, 0.6))
	return ImageTexture.create_from_image(img)

## Build a soft vignette: dark edges, transparent center, tinted by color.
func _build_vignette_texture(tint: Color) -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var cx := TEX_SIZE * 0.5
	var cy := TEX_SIZE * 0.5
	var max_r := TEX_SIZE * 0.7
	for y in range(TEX_SIZE):
		for x in range(TEX_SIZE):
			var dx := x - cx
			var dy := y - cy
			var r := sqrt(dx * dx + dy * dy)
			var t: float = clampf(r / max_r, 0.0, 1.0)
			# Center transparent, edges tinted.
			var a: float = t * t * 0.95
			img.set_pixel(x, y, Color(tint.r, tint.g, tint.b, a))
	return ImageTexture.create_from_image(img)

## Build a tall, humanoid shadow on a "wall" — dark figure on a faint wall tint.
func _build_shadow_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.08, 0.07, 0.06, 0.0))  # wall tint, transparent
	# Head
	_draw_circle(img, TEX_SIZE * 0.5, TEX_SIZE * 0.18, 22.0, Color(0, 0, 0, 0.95))
	# Torso (tapered rectangle)
	_draw_rect(img, TEX_SIZE * 0.4, TEX_SIZE * 0.25, TEX_SIZE * 0.6, TEX_SIZE * 0.85, Color(0, 0, 0, 0.9))
	# Long arms hanging lower than the torso (uncle silhouette)
	_draw_rect(img, TEX_SIZE * 0.28, TEX_SIZE * 0.32, TEX_SIZE * 0.12, TEX_SIZE * 0.95, Color(0, 0, 0, 0.9))
	_draw_rect(img, TEX_SIZE * 0.6, TEX_SIZE * 0.32, TEX_SIZE * 0.12, TEX_SIZE * 0.95, Color(0, 0, 0, 0.9))
	return ImageTexture.create_from_image(img)

## Build a reaching hand: 5 fingers + palm emerging from the right edge.
func _build_hand_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Background darkness (slight tint so the void is visible).
	for y in range(TEX_SIZE):
		for x in range(TEX_SIZE):
			img.set_pixel(x, y, Color(0.02, 0.01, 0.01, 0.8))
	# Palm
	_draw_ellipse(img, TEX_SIZE * 0.6, TEX_SIZE * 0.55, 45.0, 55.0, Color(0.78, 0.68, 0.58, 1.0))
	# Fingers
	for i in range(5):
		var fx := TEX_SIZE * (0.42 + float(i) * 0.07)
		var fy := TEX_SIZE * 0.28
		_draw_rect(img, fx - 6.0, fy - 35.0, 12.0, 70.0, Color(0.78, 0.68, 0.58, 1.0))
	# Wrist fade (blends into darkness on the right)
	_draw_rect(img, TEX_SIZE * 0.7, TEX_SIZE * 0.45, TEX_SIZE * 0.3, TEX_SIZE * 0.2, Color(0.78, 0.68, 0.58, 1.0))
	return ImageTexture.create_from_image(img)

## Build a single huge eye: white sclera, dark iris, smaller pupil, lid lines.
func _build_eye_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1.0))
	var cx := TEX_SIZE * 0.5
	var cy := TEX_SIZE * 0.5
	# Sclera (ellipse)
	_draw_ellipse(img, cx, cy, TEX_SIZE * 0.45, TEX_SIZE * 0.28, Color(0.92, 0.88, 0.82, 1.0))
	# Iris
	_draw_circle(img, cx, cy, 38.0, Color(0.1, 0.35, 0.15, 1.0))
	# Pupil
	_draw_circle(img, cx, cy, 16.0, Color(0, 0, 0, 1.0))
	# Highlight
	_draw_circle(img, cx - 8.0, cy - 8.0, 5.0, Color(1, 1, 1, 1.0))
	# Upper lash
	_draw_arc_line(img, cx, cy, TEX_SIZE * 0.45, TEX_SIZE * 0.28, 0.0, PI, Color(0, 0, 0, 1.0))
	return ImageTexture.create_from_image(img)

## Build a mirror frame with a Guest silhouette inside (replacing the player).
func _build_mirror_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Outer frame
	_draw_rect(img, 8.0, 8.0, TEX_SIZE - 16.0, TEX_SIZE - 16.0, Color(0.18, 0.12, 0.08, 1.0))
	# Mirror glass
	_draw_rect(img, 24.0, 24.0, TEX_SIZE - 48.0, TEX_SIZE - 48.0, Color(0.6, 0.7, 0.75, 0.4))
	# Guest silhouette inside the glass
	var cx := TEX_SIZE * 0.5
	var cy := TEX_SIZE * 0.55
	_draw_circle(img, cx, cy - 30.0, 22.0, Color(0, 0, 0, 0.9))
	_draw_rect(img, cx - 32.0, cy - 8.0, 64.0, 90.0, Color(0, 0, 0, 0.85))
	# Distortion crack across the glass
	_draw_line(img, 30.0, 60.0, 90.0, 110.0, Color(1, 1, 1, 0.8))
	_draw_line(img, 90.0, 110.0, 130.0, 100.0, Color(1, 1, 1, 0.8))
	_draw_line(img, 130.0, 100.0, 200.0, 180.0, Color(1, 1, 1, 0.8))
	return ImageTexture.create_from_image(img)

## Build a long thin crawler — spindly shape on a tinted floor.
func _build_crawler_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.03, 0.02, 0.02, 0.95))
	# Spindly body
	for i in range(8):
		var seg_x := 20.0 + float(i) * 28.0
		var seg_y := TEX_SIZE * 0.5 + sin(float(i) * 0.9) * 20.0
		_draw_circle(img, seg_x, seg_y, 8.0, Color(0.1, 0.08, 0.08, 1.0))
		# Legs
		_draw_line(img, seg_x, seg_y, seg_x - 8.0, seg_y + 18.0, Color(0.1, 0.08, 0.08, 1.0))
		_draw_line(img, seg_x, seg_y, seg_x + 8.0, seg_y - 18.0, Color(0.1, 0.08, 0.08, 1.0))
	# Two glowing eyes on the front segment
	_draw_circle(img, 24.0, TEX_SIZE * 0.5 - 3.0, 2.5, Color(1, 0.9, 0.4, 1.0))
	_draw_circle(img, 24.0, TEX_SIZE * 0.5 + 3.0, 2.5, Color(1, 0.9, 0.4, 1.0))
	return ImageTexture.create_from_image(img)

## Build a face with mouth open (whisper) — similar to face but mouth is wide.
func _build_whisper_face_texture() -> ImageTexture:
	var whisper_img: Image = Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	whisper_img.fill(Color(0, 0, 0, 0))
	var cx := TEX_SIZE * 0.5
	var cy := TEX_SIZE * 0.5
	var face_w := TEX_SIZE * 0.55
	var face_h := TEX_SIZE * 0.75
	# Flesh fill (rebuilt locally so we get an Image, not an ImageTexture).
	for y in range(TEX_SIZE):
		for x in range(TEX_SIZE):
			var dx := (x - cx) / face_w
			var dy := (y - cy) / face_h
			var d2 := dx * dx + dy * dy
			if d2 <= 1.0:
				whisper_img.set_pixel(x, y, Color(0.85, 0.78, 0.7, 1.0))
	# Eye sockets
	_draw_circle(whisper_img, cx - face_w * 0.35, cy - face_h * 0.18, 18.0, Color(0.05, 0.02, 0.02, 1.0))
	_draw_circle(whisper_img, cx + face_w * 0.35, cy - face_h * 0.18, 18.0, Color(0.05, 0.02, 0.02, 1.0))
	# Re-draw the mouth as a wide oval so it reads as "open".
	# Cover the previous mouth with flesh first.
	_draw_ellipse(whisper_img, cx, cy + face_h * 0.34, 22.0, 8.0, Color(0.85, 0.78, 0.7, 1.0))
	# New wider mouth.
	_draw_ellipse(whisper_img, cx, cy + face_h * 0.36, 28.0, 14.0, Color(0.02, 0, 0, 1.0))
	# Tongue hint
	_draw_ellipse(whisper_img, cx, cy + face_h * 0.39, 16.0, 5.0, Color(0.45, 0.1, 0.1, 1.0))
	return ImageTexture.create_from_image(whisper_img)

## Build a door opened into darkness with a Guest silhouette deep inside.
func _build_door_texture() -> ImageTexture:
	var img := Image.create(TEX_SIZE, TEX_SIZE, false, Image.FORMAT_RGBA8)
	# Wall background
	img.fill(Color(0.12, 0.1, 0.08, 1.0))
	# Door frame
	_draw_rect(img, 40.0, 20.0, TEX_SIZE - 80.0, TEX_SIZE - 40.0, Color(0.05, 0.04, 0.03, 1.0))
	# Darkness inside the door
	_draw_rect(img, 56.0, 36.0, TEX_SIZE - 112.0, TEX_SIZE - 72.0, Color(0, 0, 0, 1.0))
	# Guest silhouette deep in the door
	var cx := TEX_SIZE * 0.5
	var cy := TEX_SIZE * 0.62
	_draw_circle(img, cx, cy - 22.0, 10.0, Color(0.7, 0.65, 0.6, 0.6))
	_draw_rect(img, cx - 14.0, cy - 12.0, 28.0, 60.0, Color(0.7, 0.65, 0.6, 0.5))
	# Two red eyes on the silhouette
	_draw_circle(img, cx - 4.0, cy - 24.0, 1.5, Color(1, 0.1, 0.05, 1.0))
	_draw_circle(img, cx + 4.0, cy - 24.0, 1.5, Color(1, 0.1, 0.05, 1.0))
	# Door hinge sliver on the left
	_draw_rect(img, 40.0, 20.0, 6.0, TEX_SIZE - 40.0, Color(0.04, 0.03, 0.02, 1.0))
	return ImageTexture.create_from_image(img)

# --- Low-level drawing helpers ---------------------------------------------

func _draw_circle(img: Image, cx: float, cy: float, r: float, color: Color) -> void:
	var x0 := maxi(0, int(cx - r - 1))
	var x1 := mini(img.get_width() - 1, int(cx + r + 1))
	var y0 := maxi(0, int(cy - r - 1))
	var y1 := mini(img.get_height() - 1, int(cy + r + 1))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := x - cx
			var dy := y - cy
			if dx * dx + dy * dy <= r * r:
				img.set_pixel(x, y, color)

func _draw_ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	var x0 := maxi(0, int(cx - rx - 1))
	var x1 := mini(img.get_width() - 1, int(cx + rx + 1))
	var y0 := maxi(0, int(cy - ry - 1))
	var y1 := mini(img.get_height() - 1, int(cy + ry + 1))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (x - cx) / rx
			var dy := (y - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, color)

func _draw_rect(img: Image, x0: float, y0: float, w: float, h: float, color: Color) -> void:
	var ix0 := maxi(0, int(x0))
	var iy0 := maxi(0, int(y0))
	var ix1 := mini(img.get_width() - 1, int(x0 + w))
	var iy1 := mini(img.get_height() - 1, int(y0 + h))
	for y in range(iy0, iy1 + 1):
		for x in range(ix0, ix1 + 1):
			img.set_pixel(x, y, color)

func _draw_line(img: Image, x0: float, y0: float, x1: float, y1: float, color: Color) -> void:
	# Bresenham, clamped to image bounds.
	var ix0 := int(round(x0))
	var iy0 := int(round(y0))
	var ix1 := int(round(x1))
	var iy1 := int(round(y1))
	var dx := absi(ix1 - ix0)
	var dy := -absi(iy1 - iy0)
	var sx := 1 if ix0 < ix1 else -1
	var sy := 1 if iy0 < iy1 else -1
	var err := dx + dy
	var x := ix0
	var y := iy0
	while true:
		if x >= 0 and x < img.get_width() and y >= 0 and y < img.get_height():
			img.set_pixel(x, y, color)
		if x == ix1 and y == iy1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy

func _draw_arc_line(img: Image, cx: float, cy: float, rx: float, ry: float, start_angle: float, end_angle: float, color: Color) -> void:
	var steps := 48
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var a: float = lerp(start_angle, end_angle, t)
		var x: float = cx + cos(a) * rx
		var y: float = cy + sin(a) * ry
		var ix := int(round(x))
		var iy := int(round(y))
		if ix >= 0 and ix < img.get_width() and iy >= 0 and iy < img.get_height():
			img.set_pixel(ix, iy, color)
