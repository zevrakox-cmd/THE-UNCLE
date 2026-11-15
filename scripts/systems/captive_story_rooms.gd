extends Node
## CaptiveStoryRooms: two rooms in the captive house that tell you what this place is (no new mechanics).
##   the "family" room, upstairs: three MISSING posters on the wall, a chair turned to face them, their things boxed up,
##     and a row of Polaroids with a name under each in Chacha's hand - the last pin is empty, and under it: ARHAM.
##   the workshop, in the basement: a table with real tools laid out (the CC0 PBR tool pack), a bucket, a dark stain.
## Placed on walls the flood fill can reach (the house layout differs per seed of the escape, so nothing is hand-placed).
## Models: supplied retro interior props + "Set of 18 PBR Tools" (CC0); posters are paper with printed text.

const I18N := preload("res://scripts/systems/i18n.gd")
const EscapeItems := preload("res://scripts/systems/escape_items.gd")
const PropKit := preload("res://scripts/world/prop_kit.gd")
const RETRO := "res://assets/interior/props/"
const TOOLS := "res://assets/items/tools/pbr/tools_pack.fbx"
const STAIN := "res://assets/fx/blood/stains/stain_03.png"
const MISSING := [["BILAL AHMED, 17", "delivery rider", "bilal"], ["SANA RIAZ, 22", "student", "sana"], ["IMRAN SHAH, 31", "electrician", "imran"]]
## photos from docs/prompts/IMAGE_TASKS.md (used when present; plain dark squares until then)
const ART := "res://assets/story_art/"

var cap: Node = null
var sqd: Node = null
var _rng := RandomNumberGenerator.new()
var _empty_polaroid: Node3D = null
var _family_note: Node3D = null
var _own_photo_pinned: bool = false
var _portrait_view: SubViewport = null
const FAMILY_EMPTY: String = "Polaroids pinned in a neat row, a name written under each in Chachu's careful hand: BILAL. SANA. IMRAN. Under every name, the same word: FAMILY. The last pin holds nothing yet. Under it, in fresh ink: NOOR."
const FAMILY_TAKEN: String = "BILAL. SANA. IMRAN. NOOR. The empty pin has a photograph now. Your face fills the frame. You look dazed, still wearing the clothes you woke up in. Under your name, in Chachu's careful hand: FAMILY. He took this after he caught you."
const SANA_PHONE_TEXT: String = "A cracked screen. A faded student sticker: SANA RIAZ.\n\nOUTBOX\nDon't eat anything he cooks.\nYou're at his house, aren't you?\n\nThe sender number is the unknown number on your own phone. Sana tried to warn you. The battery icon is empty. The message timestamps are tonight."



func setup(captive: Node, cells: Array[Vector3], seed_v: int) -> void:
	cap = captive
	sqd = captive.get("sqd")
	name = "CaptiveStoryRooms"
	_rng.seed = seed_v ^ 0x51ed
	var upper: Array[Vector3] = []
	var base: Array[Vector3] = []
	var house: Node = captive.get("house")
	var hb: AABB = house.get("house_aabb")
	var hw := AABB(house.call("to_world", hb.position), hb.size)
	for c in cells:
		if c.y < -2.0:
			base.append(c)   # the cellar runs out under the yard: no footprint test down there
			continue
		if not Rect2(hw.position.x, hw.position.z, hw.size.x, hw.size.z).has_point(Vector2(c.x, c.z)):
			continue
		if c.y > 2.0:
			upper.append(c)
	_family_room(upper)
	_workshop(base)
	if int(sqd.get("_captive_catches")) > 0:
		on_caught()


## [cell, wall_dir (unit, toward the wall), wall hit point] for cells with a wall within 0.8 m, shuffled.
func _wall_spots(cells: Array[Vector3]) -> Array:
	var space := (sqd.get("player") as Node3D).get_world_3d().direct_space_state
	var out: Array = []
	for c in cells:
		for dv in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var d: Vector3 = dv
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.5, 0), c + Vector3(0, 1.5, 0) + d * 0.8, 1))
			if hit.is_empty():
				continue
			# a real wall: also solid at knee height and clear behind the player (not a shelf or a doorway edge)
			var low := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 0.5, 0), c + Vector3(0, 0.5, 0) + d * 0.8, 1))
			var back := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.2, 0), c + Vector3(0, 1.2, 0) - d * 1.4, 1))
			if low.is_empty() or not back.is_empty():
				continue
			out.append([c, d, hit.position])
			break
	for i in range(out.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t = out[i]
		out[i] = out[j]
		out[j] = t
	return out


func _family_room(upper: Array[Vector3]) -> void:
	var spots := _wall_spots(upper)
	if spots.is_empty():
		return
	var s: Array = spots[0]
	var cell: Vector3 = s[0]
	var d: Vector3 = s[1]
	var hit: Vector3 = s[2]
	var along := Vector3(-d.z, 0, d.x)
	var face := Basis(Vector3.UP, atan2(-d.x, -d.z))   # +Z away from the wall, into the room
	# three posters in a row, and the Polaroids under them
	for i in MISSING.size():
		var p := _poster(String(MISSING[i][0]), String(MISSING[i][1]), ART + "missing_%s.png" % String(MISSING[i][2]))
		add_child(p)
		p.global_transform = Transform3D(face, Vector3(hit.x, cell.y + 1.75, hit.z) - d * 0.015 + along * (float(i) - 1.0) * 0.55)
	for i in 4:
		var key := String(MISSING[i][2]) if i < 3 else "room"
		var ph := _polaroid(i == 3, "" if i == 3 else ART + "polaroid_%s.png" % key)
		if i == 3:
			_empty_polaroid = ph
		add_child(ph)
		ph.global_transform = Transform3D(face, Vector3(hit.x, cell.y + 1.2, hit.z) - d * 0.012 + along * (float(i) - 1.5) * 0.3)
	# the readable note: the Polaroid row
	var N := load("res://scripts/lore/authored_note.gd") as GDScript
	var note: Node3D = N.new()
	note.set("entry", {"id": "family-polaroids", "title_en": "A row of Polaroids", "text_en": FAMILY_EMPTY})
	_family_note = note
	note.name = "Note_family_polaroids"
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.3, 0.35, 0.25)
	cs.shape = bs
	note.add_child(cs)
	add_child(note)
	note.call("set_available", true)
	note.global_transform = Transform3D(face, Vector3(hit.x, cell.y + 1.2, hit.z) - d * 0.1)
	# their things boxed up along the wall, to one side (nothing in front of the wall itself)
	for i in 2:
		var bx := _prop(RETRO + ("box.glb" if i == 0 else "box2.glb"), 0.42)
		if bx != null:
			bx.global_transform = Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)), Vector3(hit.x, cell.y, hit.z) - d * 0.3 + along * (1.25 + float(i) * 0.5))
	var phone_at: Vector3 = Vector3(hit.x, cell.y + 0.44, hit.z) - d * 0.3 + along * 1.25
	var phone: Node3D = EscapeItems.make_model("phone", sqd)
	phone.name = "SanasCrackedPhone"
	add_child(phone)
	phone.global_position = phone_at
	phone.rotation_degrees = Vector3(90, 0, 12)
	# Fine fracture lines catch the torch over the black screen.
	for fracture: int in 3:
		sqd.call("_prop_box", phone, Vector3(0.001, 0.075, 0.001), Vector3(float(fracture - 1) * 0.012, 0, 0.009), Color(0.48, 0.49, 0.46))
	var phone_note: Node3D = _evidence_note("sana-phone", "Sana's phone", SANA_PHONE_TEXT, phone_at)
	phone_note.name = "ReadSanasPhone"



func _workshop(base: Array[Vector3]) -> void:
	var spots := _wall_spots(base)
	if spots.is_empty():
		return
	var s: Array = spots[spots.size() - 1]
	var cell: Vector3 = s[0]
	var d: Vector3 = s[1]
	var hit: Vector3 = s[2]
	var along := Vector3(-d.z, 0, d.x)
	var table := _prop(RETRO + "table.glb", 0.78, true)
	var top_y := cell.y + 0.78
	if table != null:
		table.global_transform = Transform3D(Basis(Vector3.UP, atan2(-d.x, -d.z)), Vector3(hit.x, cell.y, hit.z) - d * 0.5)
		var sz: Vector3 = table.get_meta("size", Vector3(1, 0.78, 1))
		top_y = cell.y + sz.y
	var tools := [["Hatchet", 0.42], ["Sledgehammer", 0.7], ["Chisel", 0.22], ["Machete", 0.55]]
	for i in tools.size():
		var t := PropKit.piece(TOOLS, [String(tools[i][0])], float(tools[i][1]), true)
		add_child(t)
		# lying flat on the table top
		t.global_transform = Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.3, 0.3)) * Basis(Vector3.RIGHT, PI * 0.5), Vector3(hit.x, top_y + 0.02, hit.z) - d * 0.5 + along * (float(i) - 1.5) * 0.24)
	var bucket := _prop(RETRO + "bucket.glb", 0.35)
	if bucket != null:
		bucket.global_transform = Transform3D(Basis.IDENTITY, Vector3(hit.x, cell.y, hit.z) - d * 0.35 + along * 0.95)
	# the stain on the floor in front of the table (a flat textured quad - decals are not in GL Compatibility)
	if ResourceLoader.exists(STAIN):
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.3, 1.1)
		qm.orientation = PlaneMesh.FACE_Y
		q.mesh = qm
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(STAIN)
		m.albedo_color = Color(0.32, 0.03, 0.03, 0.9)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.35
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(q)
		q.global_position = cell - d * 0.2 + Vector3(0, 0.012, 0)


func _prop(path: String, height: float, solid := false) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var n := ps.instantiate() as Node3D
	var holder := Node3D.new()
	holder.add_child(n)
	add_child(holder)
	var bb := AABB()
	var first := true
	for c in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null:
			continue
		var b := (n.global_transform.affine_inverse() * mi.global_transform) * mi.mesh.get_aabb()
		bb = b if first else bb.merge(b)
		first = false
	if not first:
		var k := height / maxf(bb.size.y, 0.001)
		n.scale = Vector3.ONE * k
		n.position = Vector3(-bb.get_center().x * k, -bb.position.y * k, -bb.get_center().z * k)
		holder.set_meta("size", bb.size * k)
	if not solid:
		return holder   # small things never block a path (the house layout is random)
	# solid furniture: a simple box so the player and Chacha walk around it
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var sz: Vector3 = holder.get_meta("size", Vector3(0.4, height, 0.4))
	bs.size = Vector3(maxf(sz.x, 0.2), maxf(sz.y, 0.2), maxf(sz.z, 0.2))
	cs.shape = bs
	cs.position = Vector3(0, bs.size.y * 0.5, 0)
	body.add_child(cs)
	holder.add_child(body)
	return holder


func _art(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _poster(name_line: String, job: String, photo_path: String = "") -> Node3D:
	var root := Node3D.new()
	var paper := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.42, 0.56)
	paper.mesh = q
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.84, 0.82, 0.74)
	pm.roughness = 1.0
	paper.material_override = pm
	root.add_child(paper)
	var photo := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(0.26, 0.22)
	photo.mesh = pq
	var phm := StandardMaterial3D.new()
	phm.albedo_color = Color(0.18, 0.17, 0.16)
	var tex := _art(photo_path)
	if tex != null:
		phm.albedo_color = Color(0.92, 0.9, 0.86)
		phm.albedo_texture = tex
		phm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		pq.size = Vector2(0.26, 0.3)
		photo.position = Vector3(0, 0.03, 0.002)
	photo.material_override = phm
	photo.position = Vector3(0, 0.05, 0.002)
	root.add_child(photo)
	var top := Label3D.new()
	top.text = I18N.t("MISSING")
	top.font = I18N.font_for(I18N.ui_lang())
	top.font_size = 40
	top.pixel_size = 0.0022
	top.modulate = Color(0.45, 0.04, 0.04)
	top.outline_size = 0
	top.position = Vector3(0, 0.22, 0.004)
	root.add_child(top)
	var bottom := Label3D.new()
	bottom.text = I18N.t(name_line) + "\n" + I18N.t(job)
	bottom.font = I18N.font_for(I18N.ui_lang())
	bottom.font_size = 22
	bottom.pixel_size = 0.0018
	bottom.modulate = Color(0.08, 0.08, 0.08)
	bottom.outline_size = 0
	bottom.position = Vector3(0, -0.17, 0.004)
	root.add_child(bottom)
	return root


func _polaroid(empty: bool, photo_path: String = "") -> Node3D:
	var root := Node3D.new()
	var frame := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.19)
	frame.mesh = q
	var tex := _art(photo_path)
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.9, 0.88, 0.82) if (not empty or tex != null) else Color(0.5, 0.48, 0.45, 0.0)
	if empty and tex == null:
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frame.material_override = fm
	root.add_child(frame)
	if not empty or tex != null:
		var img := MeshInstance3D.new()
		var iq := QuadMesh.new()
		iq.size = Vector2(0.13, 0.12)
		img.mesh = iq
		var im := StandardMaterial3D.new()
		im.albedo_color = Color(0.22, 0.2, 0.19)
		if tex != null:
			im.albedo_color = Color(1, 1, 1)
			im.albedo_texture = tex
			im.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		img.material_override = im
		img.position = Vector3(0, 0.02, 0.002)
		root.add_child(img)
	var lbl := Label3D.new()
	lbl.text = I18N.t("NOOR" if empty else "FAMILY")
	lbl.font = I18N.font_for(I18N.ui_lang())
	lbl.font_size = 18
	lbl.pixel_size = 0.0016
	lbl.modulate = Color(0.12, 0.05, 0.05)
	lbl.outline_size = 0
	lbl.position = Vector3(0, -0.075 if not empty else -0.11, 0.004)
	root.add_child(lbl)
	return root


func _evidence_note(note_id: String, title_en: String, body_en: String, at: Vector3) -> Node3D:
	var note: Node3D = (load("res://scripts/lore/authored_note.gd") as GDScript).new()
	note.set("entry", {"id": note_id, "title_en": title_en, "text_en": body_en})
	var collision: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(0.38, 0.25, 0.38)
	collision.shape = box
	note.add_child(collision)
	add_child(note)
	note.global_position = at
	note.call("set_available", true)
	note.remove_meta("enabled_at")
	return note

func on_caught() -> void:
	if _own_photo_pinned or not is_instance_valid(_empty_polaroid):
		return
	_own_photo_pinned = true
	var pinned_pose: Transform3D = _empty_polaroid.global_transform
	_empty_polaroid.queue_free()
	_empty_polaroid = null
	var photograph: Node3D = _polaroid(false)
	photograph.name = "NoorsPhotograph"
	add_child(photograph)
	photograph.global_transform = pinned_pose
	var texture: Texture2D = _make_noor_portrait()
	for child: Node in photograph.get_children():
		if child is Label3D:
			(child as Label3D).text = I18N.t("NOOR")
		elif child is MeshInstance3D and child.position.z > 0.001:
			var photo_material: StandardMaterial3D = StandardMaterial3D.new()
			photo_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			photo_material.albedo_texture = texture
			(child as MeshInstance3D).material_override = photo_material
	if is_instance_valid(_family_note):
		var entry: Dictionary = _family_note.get("entry")
		entry.text_en = FAMILY_TAKEN

func _make_noor_portrait() -> Texture2D:
	_portrait_view = SubViewport.new()
	_portrait_view.name = "NoorPortraitCapture"
	_portrait_view.size = Vector2i(192, 224)
	_portrait_view.own_world_3d = true
	_portrait_view.msaa_3d = Viewport.MSAA_DISABLED
	_portrait_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_portrait_view)
	var figure: Node3D = (load("res://assets/characters/aarav/Character_12.fbx") as PackedScene).instantiate() as Node3D
	figure.set_meta("psx_disable", true)
	_portrait_view.add_child(figure)
	preload("res://scripts/characters/character_appearance.gd").apply(figure, "res://assets/characters/aarav/Character_12_aarav_baked.png")
	figure.rotation.y = PI * 0.5
	for animation_node: Node in figure.find_children("*", "AnimationPlayer", true, false):
		(animation_node as AnimationPlayer).stop()
	var skeleton: Skeleton3D = figure.find_child("Skeleton3D", true, false) as Skeleton3D
	var head_at: Vector3 = Vector3(0, 1.65, 0)
	if skeleton != null:
		var head_bone: int = skeleton.find_bone("mixamorig_Head")
		if head_bone >= 0:
			head_at = skeleton.to_global(skeleton.get_bone_global_pose(head_bone).origin)
	var camera: Camera3D = Camera3D.new()
	camera.fov = 30.0
	_portrait_view.add_child(camera)
	camera.position = head_at + Vector3(0.85, 0.02, 0.0)
	camera.look_at(head_at)
	camera.make_current()
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.light_energy = 1.4
	light.rotation_degrees = Vector3(-25, 65, 0)
	light.shadow_enabled = false
	_portrait_view.add_child(light)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.light_energy = 0.65
	fill.rotation_degrees = Vector3(10, 135, 0)
	fill.shadow_enabled = false
	_portrait_view.add_child(fill)
	return _portrait_view.get_texture()
