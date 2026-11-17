extends Node3D
const I18N := preload("res://scripts/systems/i18n.gd")
## KitchenAppliances: the physical fridge door and the upper-right microwave of the house model.
## Doors are the imported leaves (Refrigerator_Door_001, Microwave_door_02) swung about their real hinge edge (a vertical axis through the
## leaf origin) from their imported closed pose, so mirrored/negative scales never matter. The microwave gets a turntable, an interior lamp
## and a readable countdown. State machine (microwave): see MW_* constants; the story director owns prompts and objectives and reads/writes
## `micro_state` / `fridge_open` (both saved by story_checkpoint.gd).
##   var k := KitchenAppliances.new(); add_child(k); k.setup(house_model)

signal fridge_changed(open: bool)
signal micro_door_changed(open: bool)
signal cook_finished

const MW_CLOSED_EMPTY := 0
const MW_OPEN_EMPTY := 1
const MW_OPEN_FOOD := 2
const MW_CLOSED_FOOD := 3
const MW_COOKING := 4
const MW_DONE_CLOSED := 5
const MW_DONE_OPEN := 6

const FRIDGE_HINGE := Vector3(8.665, 0.0, -9.702)   # the door's FRONT corner (the old mid-thickness pivot swung the back of the door through the body)
const FRIDGE_OPEN_DEG := -108.0
const MW_HINGE := Vector3(9.231, 0.0, -10.324)
const MW_OPEN_DEG := -98.0
const MW_CENTER := Vector3(9.085, 1.806, -10.045)
const MW_FRONT := Vector3(-0.570, 0.0, -0.822)    # outward normal of the microwave front (horizontal)
const COOK_SECONDS := 30
## Argon's CC0 microwave (assets/props/fridge_oven): a real cavity, a glass turntable and a hinged glass door replace the
## house's solid block (developer, 16 Nov: "it has no door", "the door goes invisible while it runs")
const MW_GLB := "res://assets/props/fridge_oven/oven_microwave.glb"
const MW_DOOR_OPEN_DEG := 100.0

var house: Node3D
var fridge_door: Node3D
var mw_door: Node3D
var _fridge_xf: Transform3D
var _mw_xf: Transform3D
var _fridge_angle: float = 0.0
var _mw_angle: float = 0.0
var fridge_open: bool = false
var micro_state: int = MW_CLOSED_EMPTY
var _lamp: OmniLight3D
var _turntable: MeshInstance3D
var _bowl: Node3D
var _label: Label3D
var _hud_last_t := -1
var _window_glow: MeshInstance3D
var _cook_left: float = 0.0
var _cooking: bool = false
var _hum: AudioStreamPlayer3D
var _tween_f: Tween
var _tween_m: Tween
var _mw_model: Node3D = null      # Argon's microwave, when it loaded (else the house's own door swings)
var _mw_door_pivot: Node3D = null
var freezer_door: Node3D = null
var _freezer_xf: Transform3D
var _freezer_angle := 0.0
var freezer_open := false
var _tween_z: Tween


func setup(house_model: Node3D) -> void:
	house = house_model
	name = "KitchenAppliances"
	fridge_door = house.find_child("Refrigerator_Door_001", true, false) as Node3D
	freezer_door = house.find_child("Refrigerator_Door_01_001", true, false) as Node3D
	mw_door = house.find_child("Microwave_door_02", true, false) as Node3D
	if fridge_door != null:
		_fridge_xf = fridge_door.global_transform
		_two_sided(fridge_door)
	if freezer_door != null:
		_freezer_xf = freezer_door.global_transform
		_two_sided(freezer_door)
	if mw_door != null:
		_mw_xf = mw_door.global_transform
	_build_microwave_interior()
	_build_fridge_interior()
	_swap_microwave()


## The door meshes are single-sided: swung open, their inner side was see-through ("the door goes transparent for a moment").
static func _two_sided(n: Node3D) -> void:
	for mi in ([n] if n is MeshInstance3D else []) + n.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3 == null or m3.mesh == null:
			continue
		for si in m3.mesh.get_surface_count():
			var mat := m3.get_active_material(si)
			if mat is BaseMaterial3D:
				var d := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				d.cull_mode = BaseMaterial3D.CULL_DISABLED
				m3.set_surface_override_material(si, d)
			elif mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
				# already converted to the PS1 look: its two-sided twin shader
				var sp := (mat as ShaderMaterial).shader.resource_path
				if sp.ends_with("psx_opaque.gdshader") or sp.ends_with("psx_cutout.gdshader"):
					var d2 := (mat as ShaderMaterial).duplicate() as ShaderMaterial
					d2.shader = load(sp.replace(".gdshader", "_2s.gdshader")) as Shader
					m3.set_surface_override_material(si, d2)
		m3.set_meta("psx_two_sided", true)


func _swap_microwave() -> void:
	if not ResourceLoader.exists(MW_GLB):
		return
	var ps := load(MW_GLB) as PackedScene
	if ps == null:
		return
	_mw_model = ps.instantiate() as Node3D
	_mw_model.name = "MicrowaveCC0"
	add_child(_mw_model)
	# the house's block sits on the counter: same footprint centre, front toward the room, same height
	var old := house.find_child("Microwave_02", true, false) as MeshInstance3D
	var floor_y := 1.66
	var k := 0.97
	if old != null and old.mesh != null:
		var bb := old.global_transform * old.mesh.get_aabb()
		floor_y = bb.position.y
		k = clampf(bb.size.y / 0.31, 0.8, 1.2)
		old.visible = false
	if mw_door != null:
		(mw_door as Node3D).visible = false
	# the old block's own turntable plate stood inside it: with the block hidden it hung in mid-air
	var old_plate := house.find_child("Plate_food_001", true, false) as Node3D
	if old_plate != null:
		old_plate.visible = false
	_mw_model.global_transform = Transform3D(Basis.looking_at(MW_FRONT, Vector3.UP).scaled(Vector3.ONE * k), Vector3(MW_CENTER.x, floor_y, MW_CENTER.z) + MW_FRONT * 0.03)
	_mw_door_pivot = _mw_model.get_node_or_null("Door") as Node3D
	for n in _mw_model.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).set_meta("psx_disable", true)   # keep the glass and the enamel as authored
	# the lamp inside the cavity (only lit with the door open or while it runs)
	_lamp.global_position = _mw_model.global_transform * Vector3(0.0, 0.25, 0.02)
	_lamp.omni_range = 0.6
	if _window_glow != null:
		_window_glow.queue_free()
		_window_glow = null


## Where the bowl stands inside: on the turntable, in the middle of the cavity.
func _cavity_spot() -> Vector3:
	if _mw_model != null:
		return _mw_model.global_transform * Vector3(0.0, 0.08, 0.02)   # the bowl's centre: its foot on the turntable
	return MW_CENTER


static func _swing(node: Node3D, closed_xf: Transform3D, hinge: Vector3, deg: float) -> void:
	if node == null:
		return
	var rot := Transform3D(Basis(Vector3.UP, deg_to_rad(deg)), hinge) * Transform3D(Basis.IDENTITY, -hinge)
	node.global_transform = rot * closed_xf


func _sfx(path: String, db: float = -4.0, at: Vector3 = Vector3.INF, pitch: float = 1.0) -> void:
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.bus = "SFX"
	p.volume_db = db
	p.pitch_scale = pitch
	p.unit_size = 5.0
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = MW_CENTER if at == Vector3.INF else at
	p.play()


# ---- fridge ------------------------------------------------------------------------------------------------------------------------
func set_fridge(open: bool, animate: bool = true) -> void:
	if fridge_door == null:
		fridge_open = open
		fridge_changed.emit(open)
		return
	fridge_open = open
	if _fridge_inside != null:
		_fridge_inside.visible = open
		_fridge_light.light_energy = 0.32 if open else 0.0
	var target := FRIDGE_OPEN_DEG if open else 0.0
	if _tween_f != null and _tween_f.is_valid():
		_tween_f.kill()
	if not animate:
		_fridge_angle = target
		_swing(fridge_door, _fridge_xf, FRIDGE_HINGE, target)
		fridge_changed.emit(open)
		return
	_sfx("res://assets/audio/foley/fs_fridge_door.ogg", -9.0, Vector3(8.8, 1.4, -9.7), 1.0 if open else 0.92)
	_tween_f = create_tween()
	var set_a := func(a: float) -> void:
		_fridge_angle = a
		_swing(fridge_door, _fridge_xf, FRIDGE_HINGE, a)
	if open:
		# the seal lets go, the door swings out and drifts a few degrees past before settling
		_tween_f.tween_method(set_a, _fridge_angle, -10.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_tween_f.tween_method(set_a, -10.0, target - 6.0, 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween_f.tween_method(set_a, target - 6.0, target, 0.35).set_trans(Tween.TRANS_SINE)
	else:
		_tween_f.tween_method(set_a, _fridge_angle, 0.0, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween_f.tween_callback(func() -> void: fridge_changed.emit(open))


## The freezer (the top door of the same fridge): opens on its own, frost and a little cold light inside.
var _freezer_inside: Node3D = null

func set_freezer(open: bool) -> void:
	if freezer_door == null:
		return
	freezer_open = open
	if _freezer_inside == null:
		_freezer_inside = Node3D.new()
		_freezer_inside.name = "FreezerInterior"
		add_child(_freezer_inside)
		_freezer_inside.global_position = Vector3(8.93, 2.42, -9.24)
		var frost := StandardMaterial3D.new()
		frost.albedo_color = Color(0.78, 0.84, 0.88)
		frost.roughness = 0.5
		for part in [[Vector3(0.02, 0.5, 0.84), Vector3(0.0, 0, 0)], [Vector3(0.26, 0.02, 0.84), Vector3(-0.13, -0.24, 0)], [Vector3(0.26, 0.02, 0.84), Vector3(-0.13, 0.24, 0)]]:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = part[0]
			mi.mesh = bm
			mi.material_override = frost
			mi.position = part[1]
			_freezer_inside.add_child(mi)
		# an ice tray and a frosted bag
		var tray := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.2, 0.035, 0.11)
		tray.mesh = tm
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.85, 0.9, 0.95, 0.75)
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tray.material_override = tmat
		tray.position = Vector3(-0.12, -0.21, -0.2)
		_freezer_inside.add_child(tray)
		var cold := OmniLight3D.new()
		cold.name = "FreezerLight"
		cold.light_color = Color(0.85, 0.92, 1.0)
		cold.light_energy = 0.2
		cold.omni_range = 0.9
		cold.position = Vector3(-0.25, 0.15, 0)
		_freezer_inside.add_child(cold)
	_freezer_inside.visible = open
	if _tween_z != null and _tween_z.is_valid():
		_tween_z.kill()
	_sfx("res://assets/audio/foley/fs_fridge_door.ogg", -11.0, Vector3(8.8, 2.4, -9.7), 1.12 if open else 1.02)
	var set_a := func(a: float) -> void:
		_freezer_angle = a
		_swing(freezer_door, _freezer_xf, FRIDGE_HINGE, a)
	_tween_z = create_tween()
	if open:
		_tween_z.tween_method(set_a, _freezer_angle, FRIDGE_OPEN_DEG + 8.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		_tween_z.tween_method(set_a, _freezer_angle, 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


# ---- microwave -----------------------------------------------------------------------------------------------------------------------
func _build_microwave_interior() -> void:
	# A dark cavity panel just in front of the imported (solid) body so an open door reveals an inside, a glass turntable and the bowl
	var basis := Basis.looking_at(-MW_FRONT, Vector3.UP)
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.85, 0.55)
	_lamp.light_energy = 0.0
	_lamp.omni_range = 1.4
	_lamp.shadow_enabled = false
	add_child(_lamp)
	_lamp.global_position = MW_CENTER + MW_FRONT * 0.34 + Vector3(0, 0.05, 0)
	_label = Label3D.new()
	_label.text = ""
	_label.font_size = 56
	_label.pixel_size = 0.0012
	_label.modulate = Color(0.45, 1.0, 0.55)
	_label.outline_size = 0
	_label.no_depth_test = false
	_label.visible = false   # the countdown moved to the HUD
	add_child(_label)
	var side := MW_FRONT.cross(Vector3.UP).normalized()
	_label.global_transform = Transform3D(basis, MW_CENTER + MW_FRONT * 0.43 - side * 0.15 + Vector3(0, 0.07, 0))
	# warm glow in the door window while cooking (the lit interior seen through the glass)
	_window_glow = MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(0.27, 0.19)
	_window_glow.mesh = gq
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(1.0, 0.7, 0.3, 0.55)
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.62, 0.22)
	gm.emission_energy_multiplier = 0.9
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	_window_glow.material_override = gm
	_window_glow.visible = false
	_window_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_window_glow)
	_window_glow.global_transform = Transform3D(basis, MW_CENTER + MW_FRONT * 0.215 + Vector3(0.0, 0.0, 0.0) - MW_FRONT.cross(Vector3.UP).normalized() * 0.055)
	_hum = AudioStreamPlayer3D.new()
	if ResourceLoader.exists("res://assets/audio/foley/fs_microwave_run.ogg"):
		_hum.stream = load("res://assets/audio/foley/fs_microwave_run.ogg")   # recorded (Freesound CC0)
		if _hum.stream is AudioStreamOggVorbis:
			(_hum.stream as AudioStreamOggVorbis).loop = true
	_hum.bus = "SFX"
	_hum.volume_db = -16.0
	_hum.unit_size = 3.0
	add_child(_hum)
	_hum.global_position = MW_CENTER
	# the fridge itself hums, quietly, only near it
	if ResourceLoader.exists("res://assets/audio/ambience/fs_fridge_hum.ogg"):
		var fh := AudioStreamPlayer3D.new()
		fh.name = "FridgeHum"
		fh.stream = load("res://assets/audio/ambience/fs_fridge_hum.ogg")
		if fh.stream is AudioStreamOggVorbis:
			(fh.stream as AudioStreamOggVorbis).loop = true
		fh.bus = "Ambient"
		fh.volume_db = -24.0
		fh.unit_size = 1.2
		fh.max_distance = 9.0
		add_child(fh)
		fh.global_position = Vector3(8.6, 1.2, -9.25)
		fh.play(randf() * 10.0)


## Fridge: the imported body is solid, so an open door would show a flat grey front. A pale interior back panel, two shelves and a light
## are shown while the door is open; the leftovers stand on the upper shelf.
var _fridge_inside: Node3D
var _fridge_light: OmniLight3D
const FRIDGE_SHELF_TOP := 1.50

func _build_fridge_interior() -> void:
	_fridge_inside = Node3D.new()
	_fridge_inside.name = "FridgeInterior"
	add_child(_fridge_inside)
	_fridge_inside.global_position = Vector3(8.93, 1.38, -9.24)
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.62, 0.63, 0.6)   # 0.86 white under the light blew out to pure white
	white.roughness = 0.75
	var back := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.02, 1.38, 0.84)
	back.mesh = bm
	back.material_override = white
	_fridge_inside.add_child(back)
	for sy in [-0.3, 0.12, 0.5]:
		var sh := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.26, 0.015, 0.82)
		sh.mesh = sm
		var gl := StandardMaterial3D.new()
		gl.albedo_color = Color(0.7, 0.85, 0.9, 0.6)
		gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sh.material_override = gl
		sh.position = Vector3(-0.13, sy, 0)
		_fridge_inside.add_child(sh)
	for sz in [-0.41, 0.41]:
		var wall := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.26, 1.38, 0.02)
		wall.mesh = wm
		wall.material_override = white
		wall.position = Vector3(-0.13, 0, sz)
		_fridge_inside.add_child(wall)
	_fridge_light = OmniLight3D.new()
	_fridge_light.light_color = Color(1.0, 0.86, 0.6)   # an old fridge bulb: warm yellow, dim
	_fridge_light.light_energy = 0.0
	_fridge_light.omni_range = 1.5
	_fridge_light.shadow_enabled = false
	_fridge_inside.add_child(_fridge_light)
	_fridge_light.position = Vector3(-0.3, 0.55, 0)   # at the front edge: it lights the shelves and spills out of the door
	_fridge_inside.visible = false


func set_bowl(bowl: Node3D) -> void:
	_bowl = bowl


func _place_bowl_inside(on: bool) -> void:
	if _bowl == null:
		return
	if _mw_model == null:
		# the house's own microwave is a solid block: the bowl is simply "in" it (never drawn floating outside)
		_bowl.visible = false
		return
	if not on:
		return
	# into the cavity, onto the turntable (from wherever it is: Noor's hands, or snapped on a Continue)
	var at := _cavity_spot()
	if _bowl.get_parent() != self:
		var g := _bowl.global_transform
		_bowl.get_parent().remove_child(_bowl)
		add_child(_bowl)
		_bowl.global_transform = g
	_bowl.visible = true
	var tw := create_tween()
	tw.tween_property(_bowl, "global_position", at, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _set_lamp() -> void:
	var open := micro_state in [MW_OPEN_EMPTY, MW_OPEN_FOOD, MW_DONE_OPEN]
	_lamp.light_energy = (0.7 if _mw_model != null else 0.9) if (open or micro_state == MW_COOKING) else 0.0
	# the imported body is solid: the tray and bowl are only shown while the door is open (inside is never visible through a closed door)
	if _window_glow != null:
		_window_glow.visible = micro_state == MW_COOKING


func set_micro_door(open: bool, animate: bool = true) -> void:
	if mw_door == null:
		micro_door_changed.emit(open)
		return
	var target := MW_OPEN_DEG if open else 0.0
	if _tween_m != null and _tween_m.is_valid():
		_tween_m.kill()
	var swing_to := func(a: float) -> void:
		_mw_angle = a
		if _mw_door_pivot != null:
			_mw_door_pivot.rotation_degrees.y = MW_DOOR_OPEN_DEG * (a / MW_OPEN_DEG)
		else:
			_swing(mw_door, _mw_xf, MW_HINGE, a)
	if not animate:
		swing_to.call(target)
		micro_door_changed.emit(open)
		return
	_sfx("res://assets/audio/real/cc0/microwave_door.tres", -6.0, Vector3.INF, 1.0 if open else 0.92)
	_tween_m = create_tween()
	_tween_m.tween_method(swing_to, _mw_angle, target, 0.55 if open else 0.4).set_trans(Tween.TRANS_CUBIC if open else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT if open else Tween.EASE_IN)
	_tween_m.tween_callback(func() -> void: micro_door_changed.emit(open))


## Advance the microwave by one player action; returns the new state.
func interact_microwave(has_food: bool) -> int:
	match micro_state:
		MW_CLOSED_EMPTY:
			micro_state = MW_OPEN_EMPTY
			set_micro_door(true)
		MW_OPEN_EMPTY:
			if has_food:
				micro_state = MW_OPEN_FOOD
				_place_bowl_inside(true)
				_sfx("res://assets/audio/sfx/glass_clink.tres", -8.0)
			else:
				micro_state = MW_CLOSED_EMPTY
				set_micro_door(false)
		MW_OPEN_FOOD:
			micro_state = MW_CLOSED_FOOD
			set_micro_door(false)
		MW_CLOSED_FOOD:
			start_cooking()
		MW_DONE_CLOSED:
			micro_state = MW_DONE_OPEN
			set_micro_door(true)
		MW_DONE_OPEN:
			# food taken: bowl leaves the oven, door stays open
			_place_bowl_inside(false)
	_set_lamp()
	return micro_state


func start_cooking() -> void:
	if micro_state != MW_CLOSED_FOOD:
		return
	micro_state = MW_COOKING
	_cooking = true
	_cook_left = float(COOK_SECONDS)
	_set_lamp()
	_sfx("res://assets/audio/foley/fs_light_switch.ogg", -12.0, Vector3.INF, 1.35)   # the start button
	if _hum != null and _hum.stream != null:
		_hum.play()


var _sqd_cache: Node = null

func _process(delta: float) -> void:
	if micro_state == MW_COOKING and _cooking:
		if _mw_model != null and _bowl != null and _bowl.visible:
			_bowl.rotate_y(delta * 0.9)
		_cook_left = maxf(0.0, _cook_left - delta)
		var t := int(ceil(_cook_left))
		# the countdown is on the HUD (developer, 16 Nov), not floating text in the world
		if t != _hud_last_t:
			_hud_last_t = t
			_hud_timer("%s  %d:%02d" % [I18N.t("Microwave"), t / 60, t % 60])
		if _hud_layer != null:
			# found once, not every frame (a whole-scene search per frame while the food cooks was a phone hitch)
			if (_sqd_cache == null or not is_instance_valid(_sqd_cache)) and get_tree().current_scene != null:
				_sqd_cache = get_tree().current_scene.find_child("StoryQuestDirector", true, false)
			var sqd := _sqd_cache
			var dlg := sqd.get("_audio_dialogue") as AudioStreamPlayer if sqd != null else null
			var talk_active := dlg != null and dlg.playing
			var door_scene := sqd != null and int(sqd.get("current_stage")) == 10 # POLICE_ENCOUNTER
			_hud_layer.visible = not talk_active and not door_scene
		if _cook_left <= 0.0:
			_finish_cook()
	elif _label != null:
		_label.text = ""
		_hud_timer("")


var _hud_layer: CanvasLayer = null
var _hud_lbl: Label = null

## A small timer at the top centre of the screen while the microwave runs ("" hides it).
func _hud_timer(text: String) -> void:
	if text == "":
		if _hud_layer != null:
			_hud_layer.visible = false
		return
	if _hud_layer == null:
		_hud_layer = CanvasLayer.new()
		_hud_layer.layer = 60
		add_child(_hud_layer)
		_hud_lbl = Label.new()
		_hud_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_hud_lbl.offset_top = 64.0
		_hud_lbl.offset_left = -160.0
		_hud_lbl.offset_right = 160.0
		_hud_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_hud_lbl.add_theme_font_size_override("font_size", 22)
		_hud_lbl.add_theme_color_override("font_color", Color(0.95, 0.92, 0.85))
		_hud_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		_hud_lbl.add_theme_constant_override("shadow_offset_x", 2)
		_hud_lbl.add_theme_constant_override("shadow_offset_y", 2)
		_hud_layer.add_child(_hud_lbl)
	_hud_layer.visible = true
	_hud_lbl.text = text


func _finish_cook() -> void:
	_cooking = false
	micro_state = MW_DONE_CLOSED
	if _hum != null:
		_hum.stop()
	_sfx("res://assets/audio/foley/fs_microwave_ping.ogg", -8.0)
	_set_lamp()
	cook_finished.emit()


func cooking_done() -> bool:
	return micro_state >= MW_DONE_CLOSED


## Snap to a saved state (cold Continue).
func apply_state(fridge_is_open: bool, mw_state: int, bowl: Node3D) -> void:
	_bowl = bowl
	set_fridge(fridge_is_open, false)
	micro_state = mw_state
	var open := mw_state in [MW_OPEN_EMPTY, MW_OPEN_FOOD, MW_DONE_OPEN]
	set_micro_door(open, false)
	_place_bowl_inside(mw_state in [MW_OPEN_FOOD, MW_CLOSED_FOOD, MW_COOKING, MW_DONE_CLOSED])
	if mw_state == MW_COOKING:
		_cooking = true
		_cook_left = 8.0   # resumed mid-cook: short remainder
	_set_lamp()
