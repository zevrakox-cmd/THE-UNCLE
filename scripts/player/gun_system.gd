extends Node
## GunSystem: Uncle's sawed-off double-barrel (PSX Shotgun Asset-Pack). Two shells, no reloading, no kills:
## a hit staggers the Guest for several seconds (blood, flinch) and buys the player time to run, hide or reach
## the gate. Created by StoryQuestDirector when the shotgun is picked up in the cellar.
##   2 / mouse-wheel-click: raise or lower the shotgun      Left mouse: fire (raises it first if lowered)

const GoreFX := preload("res://scripts/fx/gore_fx.gd")
const I18N := preload("res://scripts/systems/i18n.gd")
const GUN_SCENE := "res://assets/models/weapons/SawedOffDoubleBarrelShotgun.fbx"
const GUN_TEX := "res://assets/models/weapons/DBShotgunText.png"
const RANGE := 20.0
const STAGGER_SECONDS := 7.5
const COOLDOWN := 0.55
const REST_POSITION := Vector3(.18,-.26,-.50)

var player: CharacterBody3D
var camera: Camera3D
var ammo: int = 2
var raised: bool = false
var _cooldown_t: float = 0.0
var _model: Node3D
var _flash: OmniLight3D
var _hud_layer: CanvasLayer
var _hud_label: Label
var _hud_anchor: Control
var _kick: float = 0.0
var _equip_amount := 0.0
var _shot_stream: AudioStreamWAV
var _dry_stream: AudioStreamWAV
var _audio: AudioStreamPlayer
signal fired(hit_guest: bool)


func setup(p: CharacterBody3D) -> void:
	for action: String in ["weapon_toggle","weapon_fire"]:
		if not InputMap.has_action(action): InputMap.add_action(action)
	process_priority = -10 # update grip targets before skeleton modifiers
	player = p
	camera = p.get_node_or_null("Head/Camera3D") as Camera3D
	_build_model()
	_build_hud()
	_shot_stream = _make_shot(0.9, true)
	_dry_stream = _make_shot(0.06, false)
	_audio = AudioStreamPlayer.new()
	_audio.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_audio)
	_set_raised(false)
	player.connect("hands_needed",func() -> void: _set_raised(false))
	_update_hud()


func _build_model() -> void:
	if camera == null:
		return
	_model = Node3D.new()
	_model.name = "ShotgunViewmodel"
	camera.add_child(_model)
	var scene: PackedScene = load(GUN_SCENE) as PackedScene if ResourceLoader.exists(GUN_SCENE) else null
	var tex: Texture2D = load(GUN_TEX) as Texture2D if ResourceLoader.exists(GUN_TEX) else null
	if scene != null:
		var inst: Node3D = scene.instantiate()
		_model.add_child(inst)
		var meshes := inst.find_children("*", "MeshInstance3D", true, false)
		var aabb := AABB()
		var first := true
		for m in meshes:
			var mi := m as MeshInstance3D
			if String(mi.name).begins_with("ShellLowPoly"):
				mi.visible = false # loose cartridge props are not part of the held gun
				continue
			if mi.mesh == null:
				continue
			var mat := StandardMaterial3D.new()
			if tex != null:
				mat.albedo_texture = tex
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			mat.roughness = 0.7
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var wb: AABB = _rel_xf(mi, inst) * mi.mesh.get_aabb()
			aabb = wb if first else aabb.merge(wb)
			first = false
		if not first:
			# Orientation-independent fit: the longest axis is the barrel; lay it along the view direction and size it to ~0.6 m.
			var axis := 0
			if aabb.size.y > aabb.size[axis]: axis = 1
			if aabb.size.z > aabb.size[axis]: axis = 2
			var s := 0.6 / maxf(aabb.size[axis], 0.001)
			inst.scale = Vector3.ONE * s
			var basis_fix := Basis.IDENTITY
			if axis == 0:
				basis_fix = Basis(Vector3.UP, deg_to_rad(90.0))     # X -> -Z
			elif axis == 1:
				basis_fix = Basis(Vector3.RIGHT, deg_to_rad(-90.0)) # Y -> -Z
			inst.basis = basis_fix * Basis.from_scale(Vector3.ONE * s)
			inst.position = -(basis_fix * (aabb.get_center() * s))
	else:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.07, 0.09, 0.6)
		box.mesh = bm
		_model.add_child(box)
	_model.position = REST_POSITION
	_flash = OmniLight3D.new()
	_flash.light_color = Color(1.0, 0.75, 0.4)
	_flash.light_energy = 0.0
	_flash.omni_range = 9.0
	_flash.shadow_enabled = false
	camera.add_child(_flash)
	_flash.position = Vector3(0.22, -0.2, -1.1)


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 60
	add_child(_hud_layer)
	_hud_anchor = Control.new()
	_hud_anchor.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_hud_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(_hud_anchor)
	_hud_anchor.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hud_anchor.offset_left = -360
	_hud_anchor.offset_top = -62
	_hud_anchor.offset_right = -28
	_hud_anchor.offset_bottom = -22
	if get_tree().get_first_node_in_group("touch_controls") != null:
		_hud_anchor.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_hud_anchor.offset_left = -280
		_hud_anchor.offset_right = -24
		_hud_anchor.offset_top = 24
		_hud_anchor.offset_bottom = 76
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 20)
	_hud_label.add_theme_color_override("font_color", Color(0.85, 0.12, 0.1))
	_hud_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_hud_label.add_theme_constant_override("outline_size", 4)
	_hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hud_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_anchor.add_child(_hud_label)
	_hud_label.set_anchors_preset(Control.PRESET_FULL_RECT)


func _update_hud() -> void:
	if _hud_label == null:
		return
	var touch := get_tree().get_first_node_in_group("touch_controls") != null
	I18N.style_text(_hud_label,"ur" if I18N.is_ur_ui() else "en",20,true)
	var count_ := "%d / 2" % ammo
	if I18N.is_ur_ui(): count_ = "\u2066"+count_+"\u2069"
	_hud_label.text = I18N.t("SHELLS")+"  "+count_+("" if raised or touch else "   "+I18N.t("[2] raise"))

func set_ammo(value: int) -> void:
	ammo = clampi(value,0,2)
	_update_hud()


func _set_raised(v: bool) -> void:
	raised = v
	if _model != null:
		_model.visible = v or _equip_amount > .01
	# the flashlight hand and the shotgun share the lower right of the view
	if player != null and (v or _equip_amount <= .01):
		player.call("set_weapon_pose",v,_model)
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if player == null or bool(player.get("cine_lock")) or Game.is_ui_open(): return
	if OS.has_feature("mobile") and event is InputEventMouseButton and event.device < 0: return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not event is InputEventAction:
		return
	if event.is_action_pressed("weapon_toggle") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_2):
		_set_raised(not raised)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_MIDDLE:
		_set_raised(not raised)
	elif event.is_action_pressed("weapon_fire") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		if not raised:
			_set_raised(true)
		else:
			_fire()


func _process(delta: float) -> void:
	_equip_amount = move_toward(_equip_amount,1.0 if raised else 0.0,delta*4.5)
	if _cooldown_t > 0.0:
		_cooldown_t -= delta
	if _flash != null and _flash.light_energy > 0.0:
		_flash.light_energy = maxf(0.0, _flash.light_energy - delta * 40.0)
	if _model != null and camera != null:
		_kick = lerpf(_kick, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		_model.position = REST_POSITION + Vector3(.03,-.48,.12)*(1.0-_equip_amount) + Vector3(0,_kick*.05,_kick*.14)
		_model.rotation.x = _kick * 0.35 + (1.0-_equip_amount)*.35
		if not raised and _equip_amount <= .01:
			_model.visible = false
			if is_instance_valid(player) and bool(player.get("weapon_raised")):
				player.call("set_weapon_pose",false)


func _fire() -> void:
	if _cooldown_t > 0.0 or camera == null or not raised or _equip_amount < .8:
		return
	if ammo <= 0:
		_play(_dry_stream)
		return
	ammo -= 1
	_cooldown_t = COOLDOWN
	_kick = 1.0
	_flash.light_energy = 0.0 if A11y.reduce_flashing else 6.0
	_play(_shot_stream)
	if player.has_method("set_look_kick"):
		player.call("set_look_kick", 0.08)
	else:
		player.set("_pitch", float(player.get("_pitch")) + 0.07)
	var from := camera.global_position
	var dir := -camera.global_transform.basis.z
	var space := camera.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * RANGE, 1 | 4 | Interactable.SOLID_BLOCK_LAYER)
	q.exclude = [player.get_rid()]
	var hit := space.intersect_ray(q)
	var hit_guest := false
	if not hit.is_empty():
		var col: Object = hit["collider"]
		var pos: Vector3 = hit["position"]
		var nrm: Vector3 = hit["normal"]
		if col != null and col.has_method("stagger"):
			hit_guest = true
			col.call("stagger", STAGGER_SECONDS, player.global_position)
			GoreFX.burst(player.get_parent(), pos, -dir.slide(Vector3.UP).normalized() + Vector3.UP * 0.4, 40)
			GoreFX.floor_splat(player.get_parent(), Vector3(pos.x, _floor_y(pos), pos.z), 1.1)
		else:
			_surface_impact(pos,nrm)
	fired.emit(hit_guest)
	_update_hud()

func _exit_tree() -> void:
	if is_instance_valid(player) and player.is_inside_tree():
		player.call("set_weapon_pose",false)
	if is_instance_valid(_model): _model.queue_free()
	if is_instance_valid(_flash): _flash.queue_free()

func _surface_impact(position: Vector3, normal: Vector3) -> void:
	var dust := CPUParticles3D.new()
	dust.amount = 9
	dust.lifetime = .38
	dust.one_shot = true
	dust.explosiveness = 1
	dust.direction = normal.normalized()
	dust.spread = 55
	dust.initial_velocity_min = .4
	dust.initial_velocity_max = 1.4
	dust.gravity = Vector3(0,-5,0)
	var chip := PrismMesh.new()
	chip.size = Vector3(.009,.012,.006)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(.34,.31,.27)
	material.roughness = 1
	chip.material = material
	dust.mesh = chip
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.get_parent().add_child(dust)
	dust.global_position = position + normal*.015
	dust.finished.connect(dust.queue_free)
	dust.emitting = true


func _floor_y(p: Vector3) -> float:
	var space := camera.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(0, -3.0, 0), 1)
	var h := space.intersect_ray(q)
	return float(h["position"].y) if not h.is_empty() else p.y


func _play(stream: AudioStream) -> void:
	_audio.stream = stream
	_audio.volume_db = -2.0
	_audio.play()
	var g := get_node_or_null("/root/Game")
	if g != null and g.has_method("emit_noise"):
		g.call("emit_noise", player.global_position, 1.0)   # a shotgun is loud: the whole house hears it


## Procedural gunshot: noise burst + low thump + long decaying tail. No external audio needed.
static func _make_shot(length: float, loud: bool) -> AudioStreamWAV:
	var rate := 22050
	var n := int(length * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337 if loud else 7
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lp + (noise - lp) * 0.18           # low-passed rumble
		var env_hi := exp(-t * (11.0 if loud else 60.0))
		var env_lo := exp(-t * (4.5 if loud else 40.0))
		var thump := sin(TAU * 52.0 * t) * exp(-t * 14.0)
		var v: float = noise * env_hi * 0.55 + lp * env_lo * 0.9 + thump * 0.8
		v = clampf(v * (1.0 if loud else 0.4), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	return w


## World-pickup version of the shotgun model, fitted to `length` metres and centred (used for the cellar pickup).
static func make_fitted_model(length: float = 0.75) -> Node3D:
	var root := Node3D.new()
	var scene: PackedScene = load(GUN_SCENE) as PackedScene if ResourceLoader.exists(GUN_SCENE) else null
	var tex: Texture2D = load(GUN_TEX) as Texture2D if ResourceLoader.exists(GUN_TEX) else null
	if scene == null:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(length, 0.08, 0.1)
		box.mesh = bm
		root.add_child(box)
		return root
	var inst: Node3D = scene.instantiate()
	root.add_child(inst)
	var aabb := AABB()
	var first := true
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if String(mi.name).begins_with("ShellLowPoly"):
			mi.visible = false
			continue
		if mi.mesh == null:
			continue
		var mat := StandardMaterial3D.new()
		if tex != null:
			mat.albedo_texture = tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		mi.material_override = mat
		var wb: AABB = _rel_xf(mi, inst) * mi.mesh.get_aabb()
		aabb = wb if first else aabb.merge(wb)
		first = false
	if not first:
		var axis := 0
		if aabb.size.y > aabb.size[axis]: axis = 1
		if aabb.size.z > aabb.size[axis]: axis = 2
		var s := length / maxf(aabb.size[axis], 0.001)
		var fix := Basis.IDENTITY
		if axis == 1:
			fix = Basis(Vector3.FORWARD, deg_to_rad(90.0))   # lay the barrel flat (Y -> X)
		elif axis == 2:
			fix = Basis(Vector3.UP, deg_to_rad(90.0))        # Z -> X
		inst.basis = fix * Basis.from_scale(Vector3.ONE * s)
		inst.position = -(fix * (aabb.get_center() * s))
	return root


## Transform of `node` relative to `root` using local transforms only (safe before the nodes enter the tree).
static func _rel_xf(node: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var n: Node = node
	while n != null and n != root:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	return xf
