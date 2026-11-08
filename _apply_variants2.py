import os
path = 'scripts/enemy/guest_ai.gd'
with open(path, 'r', encoding='utf-8') as f:
    content = f.read()

# Replace the stub block with full implementations
old = '''## Pick a variant for this run (stub: the full SAVE/random logic was
## stripped \u2014 we just mark assigned and keep the WATCHER default).
func _assign_variant_for_run() -> void:
\tif _variant_assigned:
\t\treturn
\t_variant_assigned = true

## Apply variant visuals to the model (stub \u2014 no-op so the file parses).
func _apply_variant() -> void:
\tpass

## Per-frame variant tick (stub: HIDER flicker would go here in the full
## build; we no-op so the file parses cleanly).
func _tick_variant(_delta: float) -> void:
\tpass

## Variant-aware patrol speed multiplier (stub returns neutral 1.0).
func _variant_patrol_mult() -> float:
\treturn 1.0

## Variant-aware chase speed multiplier (stub returns neutral 1.0).
func _variant_chase_mult() -> float:
\treturn 1.0
'''
new = '''## Number of Guest variants. Used for clamp + random selection so adding
## a 10th variant is a single line.
const VARIANT_COUNT: int = 9

## Pick a variant for this run. Honours a pre-set _variant (save/load), or
## picks by variant_selection (random per run, or day-of-week). Applies the
## result immediately via _apply_variant().
func _assign_variant_for_run() -> void:
	if _variant_assigned:
		_apply_variant()
		return
	if variant_selection == VARIANT_SELECTION_DAY_OF_WEEK:
		var d: int = (int(Time.get_unix_time_from_system() / 86400.0)) % VARIANT_COUNT
		_variant = d as GuestVariant
	else:
		_variant = (randi() % VARIANT_COUNT) as GuestVariant
	_variant_assigned = true
	_apply_variant()

## Apply the active variant: visual scale/rotation, model tint, view/hearing
## multipliers, line swap, twin-model activation, salute clock. Idempotent.
func _apply_variant() -> void:
	if _visual:
		if VARIANT_SCALE.has(_variant):
			_visual.scale = VARIANT_SCALE[_variant]
		if VARIANT_ROTATION_X.has(_variant):
			_visual.rotation.x = VARIANT_ROTATION_X[_variant]
		_visual.rotation.y = 0.0
		_visual.rotation.z = 0.0
	if _model and VARIANT_TINT.has(_variant):
		_model.modulate = VARIANT_TINT[_variant]
	if VARIANT_CATCH_LINES.has(_variant):
		line_catch = VARIANT_CATCH_LINES[_variant]
	# Per-variant sense multipliers (sense radius/quality).
	if _variant == GuestVariant.CRAWLER:
		view_distance *= CRAWLER_VIEW_DISTANCE_MULT
	elif _variant == GuestVariant.TALL_ONE:
		hearing_radius *= TALL_ONE_HEARING_MULT
	elif _variant == GuestVariant.OLD_MAN:
		hearing_radius *= OLD_MAN_HEARING_MULT
	elif _variant == GuestVariant.BRIDE:
		hearing_radius *= BRIDE_HEARING_MULT
	elif _variant == GuestVariant.SOLDIER:
		view_distance *= SOLDIER_VIEW_DISTANCE_MULT
	elif _variant == GuestVariant.CHILD:
		view_distance *= CHILD_VIEW_DISTANCE_MULT
	elif _variant == GuestVariant.TWIN:
		view_distance *= TWIN_VIEW_DISTANCE_MULT
	# Reset HIDER flicker clock on (re)apply.
	_hider_flicker_timer = 0.0
	_hider_visible = true
	if _model:
		_model.visible = true
	# Reset TWIN flicker + SOLDIER salute clock on (re)apply.
	_twin_flicker_timer = 0.0
	_twin_visible = true
	_soldier_salute_timer = 0.0
	# Show/hide the twin model sibling depending on the active variant.
	var twin: Node3D = get_node_or_null("Visual/Twin")
	if twin:
		twin.visible = (_variant == GuestVariant.TWIN)
		# Hallucination copy is offset slightly and partially translucent.
		if _variant == GuestVariant.TWIN and _model:
			twin.scale = _model.scale * Vector3(1.0, 1.0, 1.0)
			var base_tint: Color = VARIANT_TINT.get(_variant, Color(0.88, 0.82, 0.95, 1.0))
			twin.modulate = Color(base_tint.r, base_tint.g, base_tint.b, 0.55)
			twin.position = _model.position + Vector3(0.6, 0.0, 0.0)
	print("[Guest] variant=%s scale=%s rot_x=%.3f tint=%s" % [
		VARIANT_NAMES.get(_variant, "?"),
		str(_visual.scale if _visual else Vector3.ONE),
		(_visual.rotation.x if _visual else 0.0),
		str(VARIANT_TINT.get(_variant, Color.WHITE)),
	])

## Per-frame variant tick. HIDER flickers, TWIN flickers the sibling, and
## SOLDIER runs a brief salute rotation when first sighting the player.
func _tick_variant(delta: float) -> void:
	# HIDER visibility flicker.
	if _variant == GuestVariant.HIDER and _model:
		_hider_flicker_timer += delta
		if _hider_flicker_timer >= HIDER_VISIBLE_DURATION:
			_hider_flicker_timer = 0.0
			_hider_visible = not _hider_visible
			_model.visible = _hider_visible
	# TWIN hallucination flicker (the second model).
	if _variant == GuestVariant.TWIN:
		var twin: Node3D = get_node_or_null("Visual/Twin")
		if twin:
			_twin_flicker_timer += delta
			if _twin_flicker_timer >= TWIN_FLICKER_DURATION:
				_twin_flicker_timer = 0.0
				_twin_visible = not _twin_visible
				twin.visible = _twin_visible
	# SOLDIER salute beat: when first sighting player, snap a brief Z-rotation.
	if _variant == GuestVariant.SOLDIER and _soldier_salute_timer > 0.0:
		_soldier_salute_timer -= delta
		var t: float = clamp(1.0 - (_soldier_salute_timer / SOLDIER_SALUTE_DURATION), 0.0, 1.0)
		if _model:
			# Half-sine wave, peaks at t=0.5 then returns to 0.
			_model.rotation.z = sin(t * PI) * 0.35
		if _soldier_salute_timer <= 0.0 and _model:
			_model.rotation.z = 0.0

## Variant-aware patrol speed multiplier. Reads VARIANT_PATROL_MULT.
func _variant_patrol_mult() -> float:
	if VARIANT_PATROL_MULT.has(_variant):
		return float(VARIANT_PATROL_MULT[_variant])
	return 1.0

## Variant-aware chase speed multiplier. Reads VARIANT_CHASE_MULT.
func _variant_chase_mult() -> float:
	if VARIANT_CHASE_MULT.has(_variant):
		return float(VARIANT_CHASE_MULT[_variant])
	return 1.0

## Public: kick off the SOLDIER salute (called from the player-seen path).
func trigger_soldier_salute() -> void:
	if _variant == GuestVariant.SOLDIER:
		_soldier_salute_timer = SOLDIER_SALUTE_DURATION

## Public: pin a specific variant (used by save/load or debug tools).
func set_variant(v: int) -> void:
	_variant = clamp(v, 0, VARIANT_COUNT - 1) as GuestVariant
	_variant_assigned = true
	_apply_variant()
'''
assert old in content, "old stub block not found"
content = content.replace(old, new, 1)

tmp = path + '.tmp'
with open(tmp, 'w', encoding='utf-8') as f:
    f.write(content)
os.replace(tmp, path)
print('OK, file size:', os.path.getsize(path))