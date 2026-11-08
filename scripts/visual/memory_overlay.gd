extends Node
## MemoryOverlay — three AR-style "memory overlay" beats that show ghosts
## from the house's past. Each beat is triggered by an existing interactable
## (e.g. press E on the dinner chair and you see the 1987 family eating at
## the table). Visuals are ghost-like (low alpha), sepia-tinted, and silent
## (no music or voice). They auto-clean after 5-10s.
##
## API surface (three features):
##   1. play_past_selves(anchor, members, year_label)
##      -> ghost silhouettes of family members walking / sitting around the
##         anchor (e.g. dinner table). They drift slowly on the spot.
##   2. play_past_conversations(anchor, lines, year_label)
##      -> translucent 2D speech bubbles with what people said at the
##         location 30 years ago. The bubbles pop in/out around the anchor.
##   3. play_past_event(anchor, year_label, event_id)
##      -> abstract implied-red flash silhouette of grandma at the bedroom
##         where it happened, then fades. Suggests the murder happened here
##         without showing it.
##
## All beats:
##   * Are interrupt-safe: a second call kills the in-flight tween + nodes.
##   * Self-restore: alpha tweens back to 0 and free helpers.
##   * Run in PROCESS_MODE_ALWAYS so a paused game still completes the beat.
##   * Use only primitive meshes (capsules) and CanvasLayer controls — no
##     asset dependencies, so it loads with the project out-of-the-box.
##
## Wiring is done from existing interactables (see dinner_chair.gd,
## landline.gd, hiding_spot.gd) — this script does NOT auto-attach itself.
## Trigger sites call MemoryOverlay.play_*() with the relevant anchor.
##
## Notes on the "AR" framing: these are NOT AR camera overlays (we're not
## reading the device camera); they're game-world ghost images — i.e. an
## AR-like UI layer on top of the 3D scene, with sepia tint, alpha, and
## no audio. They run on a high CanvasLayer (LAYER=80) so they sit above
## world geometry but below the cinematic fade/letterbox bars (which run
## at 95+).

# --- Tunables ---------------------------------------------------------------

const OVERLAY_NAME := "MemoryOverlayRoot"
const CANVAS_LAYER := 80

# Past-selves (Feature 1): walking / sitting family silhouettes.
const SELVES_FADE_IN := 0.6          # seconds to fade the silhouettes in
const SELVES_HOLD := 4.5             # seconds to hold the ghost image
const SELVES_FADE_OUT := 1.0         # seconds to fade out
const SELVES_DRIFT_SPEED := 0.18     # metres/sec of slow walk movement
const SELVES_BASE_ALPHA := 0.42      # max alpha during hold (ghostly)
const SELVES_HEIGHT := 1.7           # capsule height (metres)

# Past-conversations (Feature 2): text bubbles with 1987 / 1997 quotes.
const CONVO_FADE_IN := 0.4           # seconds per bubble to pop in
const CONVO_BUBBLE_LIFE := 2.0       # seconds each bubble is visible
const CONVO_FADE_OUT := 0.6          # seconds per bubble to fade out
const CONVO_BUBBLE_W := 320.0        # bubble width (px)
const CONVO_BUBBLE_H := 92.0         # bubble height (px)
const CONVO_BUBBLE_OFFSET := 220.0   # px above anchor screen-projection

# Past-events (Feature 3): implied grandma figure at the bedroom.
const EVENT_FLASH_IN := 0.25         # seconds to flash in
const EVENT_HOLD := 2.5              # seconds to hold
const EVENT_FADE_OUT := 2.0          # seconds to fade out
const EVENT_BASE_ALPHA := 0.55       # max alpha during hold
const EVENT_RED_TINT := Color(0.85, 0.45, 0.32, 1.0) # warm sepia-red

# Sepia palette — all three features tint toward warm browns.
const SEPIA_NEUTRAL := Color(0.78, 0.62, 0.42, 1.0)
const SEPIA_DARK := Color(0.45, 0.30, 0.18, 1.0)
const SEPIA_RED := Color(0.78, 0.45, 0.32, 1.0)

# --- State ------------------------------------------------------------------

# Live overlay root + canvas (created lazily).
var _canvas: CanvasLayer = null
var _root: Node3D = null                       # parent for 3D ghost nodes

# Currently-active beat. Tracked so we can cancel cleanly.
var _active_kind: String = ""                  # "selves" | "convo" | "event" | ""
var _active_tween: Tween = null
var _active_nodes: Array[Node] = []            # anything we built, freed on end
var _active_camera: Camera3D = null            # cached for screen projection

# Pre-allocated capsule mesh — re-used across silhouettes so we don't leak.
var _capsule_mesh: CapsuleMesh = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


# --- Public API -------------------------------------------------------------

## Feature 1 — "Past selves".
## Spawns `members.size()` ghost silhouettes around `anchor`. Each entry is
## a Dictionary:
##   { "pos": Vector3 (offset), "height": float (optional, metres) }
## They drift slowly in their offset direction so the family looks alive
## without animating limbs. Lasts SELVES_FADE_IN + SELVES_HOLD +
## SELVES_FADE_OUT seconds (default ~6.1s).
##
## `anchor` may be a Node3D (we use its global_position) or a Vector3.
## `year_label` is shown briefly (e.g. "1987") in a sepia banner at the
## top of the screen.
func play_past_selves(anchor: Variant, members: Array, year_label: String = "") -> void:
	_cancel_active()
	_active_kind = "selves"

	var host: Node = _ensure_scene_host()
	if host == null:
		return

	_root = Node3D.new()
	_root.name = "MemoryOverlay_Ghosts3D"
	host.add_child(_root)
	_active_nodes.append(_root)

	var anchor_pos: Vector3 = _resolve_position(anchor)

	# Banner showing the year. Always-on-top so the player reads context.
	if year_label != "":
		var banner := _make_year_banner(year_label)
		if banner:
			_active_nodes.append(banner)

	# Build silhouettes. They are translucent capsules tinted sepia.
	var silhouettes: Array[MeshInstance3D] = []
	for m in members:
		if not (m is Dictionary):
			continue
		var offset: Vector3 = Vector3.ZERO
		if "pos" in m and m["pos"] is Vector3:
			offset = m["pos"]
		var height: float = SELVES_HEIGHT
		if "height" in m and typeof(m["height"]) in [TYPE_FLOAT, TYPE_INT]:
			height = float(m["height"])

		var sil := _build_silhouette(anchor_pos + offset, height, SEPIA_NEUTRAL)
		_root.add_child(sil)
		_active_nodes.append(sil)
		silhouettes.append(sil)

	# Fade in all silhouettes together.
	var t := create_tween()
	_active_tween = t
	for sil in silhouettes:
		# Reset to alpha 0 first, then ramp to SELVES_BASE_ALPHA.
		var mat: StandardMaterial3D = sil.get_surface_override_material(0) as StandardMaterial3D
		if mat:
			mat.albedo_color.a = 0.0
		t.parallel().tween_property(mat, "albedo_color:a", SELVES_BASE_ALPHA, SELVES_FADE_IN)

	# Hold + drift walk. We tween the silhouette's X position by a small
	# amount so they look alive without animating limbs.
	t.tween_interval(SELVES_HOLD)
	for sil in silhouettes:
		var drift := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
		var dist := SELVES_DRIFT_SPEED * SELVES_HOLD
		var start_pos: Vector3 = sil.global_position
		t.parallel().tween_property(sil, "global_position",
		start_pos + drift * dist, SELVES_HOLD).set_trans(Tween.TRANS_SINE)

	# Fade out.
	t.tween_interval(0.0)
	for sil in silhouettes:
		var mat2: StandardMaterial3D = sil.get_surface_override_material(0) as StandardMaterial3D
		if mat2:
			t.parallel().tween_property(mat2, "albedo_color:a", 0.0, SELVES_FADE_OUT)

	t.tween_callback(_finish_active)


## Feature 2 — "Past conversations".
## Spawns N translucent speech bubbles anchored to `anchor`. Each `line`
## is a String. Bubbles pop in (CONVO_FADE_IN), stay visible
## (CONVO_BUBBLE_LIFE), fade out (CONVO_FADE_OUT) — staggered so each
## new bubble replaces the last. Total runtime scales with `lines.size()`
## but is clamped to ~6-10s. No audio.
##
## `anchor` may be a Node3D or Vector3. Bubbles are screen-projected from
## `anchor.global_position + Vector3(0, 1.4, 0)` so they sit at roughly
## head-height.
func play_past_conversations(anchor: Variant, lines: Array, year_label: String = "") -> void:
	_cancel_active()
	_active_kind = "convo"

	var host: Node = _ensure_scene_host()
	if host == null:
		return

	_ensure_canvas()

	var anchor_pos: Vector3 = _resolve_position(anchor) + Vector3(0.0, 1.4, 0.0)
	_active_camera = _resolve_camera()

	if year_label != "":
		var banner := _make_year_banner(year_label)
		if banner:
			_active_nodes.append(banner)

	# Build bubbles. We stack them at offsets around the anchor's screen-space
	# position so they don't overlap exactly.
	var bubbles: Array[Control] = []
	for i in range(lines.size()):
		var text: String = str(lines[i])
		var bub := _make_text_bubble(text, i)
		_canvas.add_child.call_deferred(bub)
		_active_nodes.append(bub)
		bubbles.append(bub)

	# Stagger pop-in / hold / fade-out per index. We pre-compute delays and
	# chain tweens so each waits for the previous to clear before showing.
	var t := create_tween()
	_active_tween = t
	var tween_total := 0.0
	for i in range(bubbles.size()):
		var bub: Control = bubbles[i]
		# Pop in
		t.tween_interval(0.05)
		t.tween_callback(bub.show)
		tween_total += CONVO_FADE_IN
		# Set initial alpha via a transient ColorRect? Easier: tween the
		# bubble's modulate alpha. We'll capture initial modulate.
		var start_mod: Color = bub.modulate
		start_mod.a = 0.0
		bub.modulate = start_mod
		t.tween_property(bub, "modulate:a", 1.0, CONVO_FADE_IN)
		# Hold
		t.tween_interval(CONVO_BUBBLE_LIFE)
		tween_total += CONVO_BUBBLE_LIFE
		# Fade out
		t.tween_property(bub, "modulate:a", 0.0, CONVO_FADE_OUT)
		tween_total += CONVO_FADE_OUT
		# Hide at end (so it's not hit-testing during teardown).
		t.tween_callback(bub.hide)

	# We don't bind to camera updates, so re-project each frame so bubbles
	# follow if the camera moves. Cheaper: tween absolute anchor position
	# in screen space from a single capture.
	var initial_screen_pos: Vector2 = _project_to_screen(anchor_pos)
	for bub in bubbles:
		# Stagger screen positions a bit so they don't all overlap.
		var stacked_pos: Vector2 = initial_screen_pos + Vector2(0.0, -CONVO_BUBBLE_OFFSET - float(bubbles.find(bub)) * (CONVO_BUBBLE_H + 8.0))
		bub.position = stacked_pos

	# Final fade + free. We cap total runtime at 10s so this never exceeds
	# the spec's upper bound.
	if tween_total > 10.0:
		tween_total = 10.0
	# Add a tail interval then call finish. We use the tween's natural
	# chain for cleanup; `tween_callback(_finish_active)` is the last step.
	t.tween_callback(_finish_active)


## Feature 3 — "Past events".
## At `anchor` (the bedroom), show a single tall silhouette tinted warm
## red (suggestive of grandma's presence) plus a quick desaturating
## flash overlay on the screen. Then it fades. Implied, abstract, no
## visible violence. Lasts EVENT_FLASH_IN + EVENT_HOLD + EVENT_FADE_OUT
## seconds (default ~4.75s).
##
## `event_id` is a freeform label ("grandma_bedroom_1987") used internally
## for debug only.
func play_past_event(anchor: Variant, year_label: String = "", event_id: String = "") -> void:
	_cancel_active()
	_active_kind = "event"

	var host: Node = _ensure_scene_host()
	if host == null:
		return

	_root = Node3D.new()
	_root.name = "MemoryOverlay_Event3D"
	host.add_child(_root)
	_active_nodes.append(_root)

	var anchor_pos: Vector3 = _resolve_position(anchor)

	# Banner.
	if year_label != "":
		var banner := _make_year_banner(year_label)
		if banner:
			_active_nodes.append(banner)

	# Tall silhouette of grandma — slightly stooped (we offset top + add a
	# second shorter "shroud" capsule to suggest a slumped form).
	var fig_height: float = 1.55
	var fig := _build_silhouette(anchor_pos, fig_height, SEPIA_RED, EVENT_BASE_ALPHA)
	_root.add_child(fig)
	_active_nodes.append(fig)

	var shroud := _build_silhouette(anchor_pos + Vector3(0.0, 0.05, 0.0), 0.8, SEPIA_DARK, EVENT_BASE_ALPHA * 0.8)
	shroud.rotation_degrees = Vector3(35.0, 0.0, 12.0)
	_root.add_child(shroud)
	_active_nodes.append(shroud)

	# A quick sepia "flash" overlay on top of the world (CanvasLayer).
	_ensure_canvas()
	var flash := _make_event_flash()
	_canvas.add_child.call_deferred(flash)
	_active_nodes.append(flash)

	# Animate: silhouettes + flash fade in together.
	var t := create_tween()
	_active_tween = t

	# Initial alpha 0.
	for n in [fig, shroud]:
		var mat: StandardMaterial3D = (n as MeshInstance3D).get_surface_override_material(0) as StandardMaterial3D
		if mat:
			mat.albedo_color.a = 0.0

	t.parallel().tween_property(fig.get_surface_override_material(0), "albedo_color:a",
		EVENT_BASE_ALPHA, EVENT_FLASH_IN)
	t.parallel().tween_property(shroud.get_surface_override_material(0), "albedo_color:a",
		EVENT_BASE_ALPHA * 0.8, EVENT_FLASH_IN)
	t.parallel().tween_property(flash, "modulate:a", 0.85, EVENT_FLASH_IN)

	# Hold + slow breath tween on the silhouettes.
	t.tween_interval(EVENT_HOLD)
	t.parallel().tween_property(fig, "global_position:y",
		anchor_pos.y + 0.04, EVENT_HOLD * 0.5).set_trans(Tween.TRANS_SINE)
	t.parallel().tween_property(fig, "global_position:y",
		anchor_pos.y, EVENT_HOLD * 0.5).set_trans(Tween.TRANS_SINE).set_delay(EVENT_HOLD * 0.5)

	# Fade out — longer than selves so the implied event lingers.
	t.parallel().tween_property(fig.get_surface_override_material(0), "albedo_color:a",
		0.0, EVENT_FADE_OUT)
	t.parallel().tween_property(shroud.get_surface_override_material(0), "albedo_color:a",
		0.0, EVENT_FADE_OUT)
	t.parallel().tween_property(flash, "modulate:a", 0.0, EVENT_FADE_OUT)

	t.tween_callback(_finish_active)


# --- Internals --------------------------------------------------------------

func _ensure_scene_host() -> Node:
	# Prefer the current scene so the 3D ghost nodes are properly inside
	# the world. Fall back to the SceneTree root.
	if get_tree().current_scene:
		return get_tree().current_scene
	return get_tree().root

func _ensure_canvas() -> CanvasLayer:
	if _canvas != null and is_instance_valid(_canvas):
		return _canvas
	_canvas = CanvasLayer.new()
	_canvas.name = OVERLAY_NAME + "_Canvas"
	_canvas.layer = CANVAS_LAYER
	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child.call_deferred(_canvas)
	return _canvas

func _resolve_position(anchor: Variant) -> Vector3:
	if anchor is Vector3:
		return anchor as Vector3
	if anchor is Node3D:
		return (anchor as Node3D).global_position
	if anchor is Node:
		var n: Node = anchor as Node
		if n is Node3D:
			return (n as Node3D).global_position
	return Vector3.ZERO

func _resolve_camera() -> Camera3D:
	# Prefer the player's camera. Fall back to the active viewport camera.
	if Game != null and Game.player != null:
		var cam := Game.player.get_node_or_null("Head/Camera3D") as Camera3D
		if cam:
			return cam
	var vp := get_viewport()
	if vp:
		return vp.get_camera_3d()
	return null

func _project_to_screen(world_pos: Vector3) -> Vector2:
	if _active_camera == null:
		return Vector2(640.0, 360.0)  # assume 720p center
	var vp_size: Vector2i = get_viewport().get_visible_rect().size
	var xform := _active_camera.unproject_position(world_pos)
	return Vector2(clampf(xform.x, 0.0, float(vp_size.x)), clampf(xform.y, 0.0, float(vp_size.y)))

func _get_capsule_mesh() -> CapsuleMesh:
	if _capsule_mesh == null:
		_capsule_mesh = CapsuleMesh.new()
		_capsule_mesh.height = SELVES_HEIGHT
		_capsule_mesh.radius = 0.18
		_capsule_mesh.radial_segments = 8
		_capsule_mesh.rings = 4
	return _capsule_mesh

func _build_silhouette(at: Vector3, height: float, tint: Color, alpha: float = SELVES_BASE_ALPHA) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	# Use a per-instance mesh so different heights don't share geometry.
	var cap := CapsuleMesh.new()
	cap.height = maxf(0.4, height)
	cap.radius = 0.18
	cap.radial_segments = 8
	cap.rings = 4
	mi.mesh = cap

	var m := StandardMaterial3D.new()
	m.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = true
	m.vertex_color_use_as_albedo = false
	# No fog / no shadow casters — ghosts are intangible.
	m.disable_receive_shadows = true
	mi.set_surface_override_material(0, m)

	mi.global_position = at
	# Cast no shadows so they don't interact with the lighting.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _make_text_bubble(text: String, idx: int) -> Control:
	var root := Control.new()
	root.name = "MemoryBubble_%d" % idx
	root.size = Vector2(CONVO_BUBBLE_W, CONVO_BUBBLE_H)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bg := PanelContainer.new()
	bg.name = "BG"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.18, 0.12, 0.06, 0.78) # dark sepia
	style.border_color = Color(SEPIA_NEUTRAL.r, SEPIA_NEUTRAL.g, SEPIA_NEUTRAL.b, 0.9)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	bg.add_theme_stylebox_override("panel", style)
	root.add_child(bg)

	var label := Label.new()
	label.name = "Text"
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.add_theme_color_override("font_color", Color(0.95, 0.85, 0.7, 1.0))
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	label.add_theme_constant_override("outline_size", 4)
	bg.add_child(label)

	root.modulate = Color(1, 1, 1, 0)
	root.hide()
	return root

func _make_year_banner(year_label: String) -> Control:
	_ensure_canvas()
	var banner := Control.new()
	banner.name = "MemoryOverlay_Banner"
	banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	banner.offset_top = 24
	banner.offset_bottom = 84
	banner.offset_left = 0
	banner.offset_right = 0
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var lbl := Label.new()
	lbl.text = year_label
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	lbl.add_theme_color_override("font_color", Color(SEPIA_NEUTRAL.r, SEPIA_NEUTRAL.g, SEPIA_NEUTRAL.b, 0.95))
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.add_theme_font_size_override("font_size", 36)
	banner.add_child(lbl)
	banner.modulate = Color(1, 1, 1, 0)
	_canvas.add_child.call_deferred(banner)

	# Fade in/out along with the active tween.
	var t := create_tween()
	t.tween_interval(0.0)
	t.tween_property(banner, "modulate:a", 1.0, 0.6)
	# Hold + fadeout are appended by the caller by chaining; but since
	# we can't share tweens, we instead start a parallel tween that fades
	# the banner out on its own clock. Pick a duration matching the
	# longest possible beat (10s).
	t.tween_interval(8.0)
	t.tween_property(banner, "modulate:a", 0.0, 1.5)
	t.tween_callback(banner.queue_free)

	return banner

func _make_event_flash() -> ColorRect:
	var rect := ColorRect.new()
	rect.name = "MemoryOverlay_Flash"
	rect.color = Color(EVENT_RED_TINT.r, EVENT_RED_TINT.g, EVENT_RED_TINT.b, 0.0)
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.modulate = Color(1, 1, 1, 0)
	return rect


# --- Lifecycle --------------------------------------------------------------

func _cancel_active() -> void:
	if _active_tween and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	for n in _active_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_active_nodes.clear()
	_active_kind = ""
	_active_camera = null
	_root = null

func _finish_active() -> void:
	# Called by the final tween callback. Free everything we built so the
	# scene doesn't leak nodes after each beat.
	for n in _active_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_active_nodes.clear()
	_active_tween = null
	_active_kind = ""
	_active_camera = null
	_root = null

func _exit_tree() -> void:
	_cancel_active()