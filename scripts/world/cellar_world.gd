extends Node3D
## The cellar under the back garden, rebuilt from the supplied PSX retro interior pack (TheUncle_Assets/11_psx-retro-interior-pack):
## an open basement stairwell (areaway) with concrete side walls, the pack's stone steps, and at the bottom a brick wall with the
## house's wooden door, padlocked. Behind it a low brick room with a bare bulb, shelves, a pallet and boxes.
##
## Footprint is unchanged from the old box cellar so the ground-slab hole (HouseCollisionBuilder.CELLAR_HOLE_*), the gore decals and
## the Guest navigation still fit: stairwell x 4..6, z -19.2..-23.2 (ground top y 0.4 -> y -2.4); room x 2..8, z -23.2..-26.0,
## floor y -2.4, ceiling y -0.05.
##
## The yard ground mesh comes from the house model and has no hole, so `cut_ground_hole()` swaps the materials of the ground meshes
## over the stairwell for a copy that discards fragments inside the opening (shaders/ground_hole.gdshader).

const GROUND_Y := 0.4
const FLOOR_Y := -2.4
const CEIL_Y := -0.05
const Z_TOP := -19.2
const Z_BOTTOM := -23.2
const DOOR_HINGE := Vector3(4.5, FLOOR_Y, -23.25)
const DOOR_W := 1.0
const DOOR_H := 2.1

const TEX_BRICK := "res://assets/interior/geometry/wallBrick_albedo.png"
const TEX_STONE := "res://assets/interior/geometry/floorStone_albedo.png"
const TEX_CONCRETE := "res://assets/interior/geometry/ceilingConcrete_albedo.png"
const TEX_WOOD := "res://assets/interior/geometry/floorWood_albedo.png"
const STAIRS := "res://assets/interior/geometry/stairsStone.glb"
const DOOR := "res://assets/models/doors/door_wood_01.glb"
const PROPS := "res://assets/interior/props/"
const BENCH_TOP := -1.505   # top of the workbench planks (-1.54 + 0.07 / 2)
const BULB_Z := -25.1        # the bulb hangs over the front of the bench: the box is lit and your own shadow falls behind you
const BELONGINGS := "res://assets/textures/props/cellar/"
## What he takes out of the box, in the order Arham names them: texture, real size in metres (w along X, d along Z), spot on the
## bench (x, z) and yaw. The flap torn off the box comes first (that is how the box is opened).
const BELONGING_ITEMS := [
	["box_label.png", Vector2(0.16, 0.137), Vector2(5.78, -25.62), -14.0],
	["id_card_boy.png", Vector2(0.086, 0.058), Vector2(4.78, -25.58), 9.0],
	["bus_pass.png", Vector2(0.10, 0.065), Vector2(4.62, -25.80), -21.0],
	["photo_arham.png", Vector2(0.10, 0.15), Vector2(4.38, -25.62), 4.0],
]

var door_pivot: Node3D = null
var padlock: Node3D = null
var bulb_light: OmniLight3D = null
var belongings_box: Node3D = null
var _mats := {}
var _laid := 0


func build() -> void:
	name = "CellarWorld"
	_build_collision()
	_build_stairwell()
	_build_room()
	_build_door()
	_dress_room()
	_build_lights()


# ---------------------------------------------------------------------------------------------------------------------------
# collision (same boxes the old cellar used, plus waist-high concrete walls around the opening so nobody falls in)
func _build_collision() -> void:
	var zl := (Z_TOP + Z_BOTTOM) * 0.5
	_col(Vector3(6.0, 0.2, 2.8), Vector3(5.0, -2.5, -24.6))                 # room floor
	_col(Vector3(2.0, 0.2, 4.0), Vector3(5.0, -2.5, zl))                    # under the steps
	_col(Vector3(0.2, 3.9, 4.2), Vector3(3.9, -0.65, zl - 0.1))             # stairwell west wall + curb
	_col(Vector3(0.2, 3.9, 4.2), Vector3(6.1, -0.65, zl - 0.1))             # stairwell east wall + curb
	_col(Vector3(6.4, 3.0, 0.2), Vector3(5.0, -1.1, -26.1))                 # room north wall
	_col(Vector3(0.2, 3.0, 3.0), Vector3(1.9, -1.1, -24.7))                 # room west wall
	_col(Vector3(0.2, 3.0, 3.0), Vector3(8.1, -1.1, -24.7))                 # room east wall
	_col(Vector3(2.0, 3.0, 0.2), Vector3(3.0, -1.1, Z_BOTTOM - 0.1))        # room south wall, west of the stairwell
	_col(Vector3(2.0, 3.0, 0.2), Vector3(7.0, -1.1, Z_BOTTOM - 0.1))        # room south wall, east of the stairwell
	_col(Vector3(0.5, 2.35, 0.2), Vector3(4.25, -1.225, Z_BOTTOM - 0.1))    # door jamb west
	_col(Vector3(0.5, 2.35, 0.2), Vector3(5.75, -1.225, Z_BOTTOM - 0.1))    # door jamb east
	_col(Vector3(2.2, 1.6, 0.2), Vector3(5.0, 0.5, Z_BOTTOM - 0.1))         # wall above the door up to the curb top
	_col(Vector3(1.0, 0.25, 0.2), Vector3(5.0, -0.175, Z_BOTTOM - 0.1))     # door header
	var ang := atan2(GROUND_Y - FLOOR_Y, Z_TOP - Z_BOTTOM)
	var ramp := _col(Vector3(2.0, 0.2, 4.883), Vector3(5.0, -1.082, zl + 0.057))
	ramp.rotation.x = -ang
	_col(Vector3(2.0, 0.9, 0.6), Vector3(5.0, -1.95, -25.7))               # workbench
	_col(Vector3(0.9, 0.9, 0.9), Vector3(2.9, -1.95, -25.4))               # boxes on the pallet (west)
	_col(Vector3(0.8, 0.7, 0.8), Vector3(7.3, -2.05, -24.2))               # boxes (east)
	_col(Vector3(2.2, 1.9, 0.55), Vector3(7.0, -1.45, -25.7))              # shelves


# ---------------------------------------------------------------------------------------------------------------------------
func _build_stairwell() -> void:
	var zl := (Z_TOP + Z_BOTTOM) * 0.5
	# side walls: brick below ground, concrete curb above it
	for x in [3.9, 6.1]:
		_vis(Vector3(0.2, GROUND_Y - FLOOR_Y, 4.2), Vector3(x, (GROUND_Y + FLOOR_Y) * 0.5, zl - 0.1), TEX_BRICK, Color(0.55, 0.47, 0.44), 0.5)
		_vis(Vector3(0.24, 0.9, 4.24), Vector3(x, GROUND_Y + 0.45, zl - 0.1), TEX_CONCRETE, Color(0.58, 0.57, 0.55), 0.6)
		_vis(Vector3(0.32, 0.06, 4.3), Vector3(x, GROUND_Y + 0.93, zl - 0.1), TEX_CONCRETE, Color(0.5, 0.5, 0.48), 0.6)   # cap
	# far end: brick down to the door, concrete curb on top
	_vis(Vector3(2.2, 0.45, 0.24), Vector3(5.0, (GROUND_Y + CEIL_Y) * 0.5, Z_BOTTOM - 0.1), TEX_BRICK, Color(0.55, 0.47, 0.44), 0.5)
	_vis(Vector3(2.44, 0.9, 0.24), Vector3(5.0, GROUND_Y + 0.45, Z_BOTTOM - 0.1), TEX_CONCRETE, Color(0.58, 0.57, 0.55), 0.6)
	_vis(Vector3(2.5, 0.06, 0.32), Vector3(5.0, GROUND_Y + 0.93, Z_BOTTOM - 0.1), TEX_CONCRETE, Color(0.5, 0.5, 0.48), 0.6)
	# the pack's stone steps, squeezed to this stairwell: 2 m wide, 2.8 m drop over 4 m
	if ResourceLoader.exists(STAIRS):
		var st := (load(STAIRS) as PackedScene).instantiate() as Node3D
		add_child(st)
		st.position = Vector3(5.0, GROUND_Y, Z_TOP)
		st.scale = Vector3(0.98, (GROUND_Y - FLOOR_Y) / 4.0, (Z_TOP - Z_BOTTOM) / 8.0)
		_dim(st, Color(0.62, 0.6, 0.58))
	# a little stone landing in front of the door
	_vis(Vector3(2.0, 0.06, 0.5), Vector3(5.0, FLOOR_Y - 0.03, Z_BOTTOM + 0.25), TEX_STONE, Color(0.45, 0.43, 0.41), 0.7)


func _build_room() -> void:
	var brick := Color(0.46, 0.38, 0.35)
	_vis(Vector3(6.0, 0.08, 2.8), Vector3(5.0, FLOOR_Y - 0.04, -24.6), TEX_STONE, Color(0.42, 0.4, 0.38), 0.7)   # top = collider top
	_vis(Vector3(6.4, 0.08, 3.0), Vector3(5.0, CEIL_Y, -24.7), TEX_CONCRETE, Color(0.36, 0.35, 0.34), 0.6)
	_vis(Vector3(6.4, 2.4, 0.2), Vector3(5.0, -1.2, -26.1), TEX_BRICK, brick, 0.5)
	_vis(Vector3(0.2, 2.4, 3.0), Vector3(1.9, -1.2, -24.7), TEX_BRICK, brick, 0.5)
	_vis(Vector3(0.2, 2.4, 3.0), Vector3(8.1, -1.2, -24.7), TEX_BRICK, brick, 0.5)
	_vis(Vector3(2.0, 2.4, 0.2), Vector3(3.0, -1.2, Z_BOTTOM - 0.1), TEX_BRICK, brick, 0.5)
	_vis(Vector3(2.0, 2.4, 0.2), Vector3(7.0, -1.2, Z_BOTTOM - 0.1), TEX_BRICK, brick, 0.5)
	# door jambs and header: brick on both faces
	_vis(Vector3(0.5, 2.35, 0.24), Vector3(4.25, -1.225, Z_BOTTOM - 0.1), TEX_BRICK, brick, 0.5)
	_vis(Vector3(0.5, 2.35, 0.24), Vector3(5.75, -1.225, Z_BOTTOM - 0.1), TEX_BRICK, brick, 0.5)
	_vis(Vector3(1.0, 0.25, 0.24), Vector3(5.0, -0.175, Z_BOTTOM - 0.1), TEX_CONCRETE, Color(0.4, 0.39, 0.37), 0.6)
	# rough timber frame round the opening
	var frame := Color(0.32, 0.22, 0.14)
	_vis(Vector3(0.08, DOOR_H, 0.3), Vector3(4.46, FLOOR_Y + DOOR_H * 0.5, Z_BOTTOM - 0.1), TEX_WOOD, frame, 1.2)
	_vis(Vector3(0.08, DOOR_H, 0.3), Vector3(5.54, FLOOR_Y + DOOR_H * 0.5, Z_BOTTOM - 0.1), TEX_WOOD, frame, 1.2)
	_vis(Vector3(1.16, 0.08, 0.3), Vector3(5.0, FLOOR_Y + DOOR_H + 0.04, Z_BOTTOM - 0.1), TEX_WOOD, frame, 1.2)


func _build_door() -> void:
	door_pivot = Node3D.new()
	door_pivot.name = "CellarDoorPivot"
	add_child(door_pivot)
	door_pivot.position = DOOR_HINGE
	if ResourceLoader.exists(DOOR):
		var leaf := (load(DOOR) as PackedScene).instantiate() as Node3D
		door_pivot.add_child(leaf)
		leaf.scale = Vector3(DOOR_W / 1.64, DOOR_H / 2.54, 0.55)
		_dim(leaf, Color(0.55, 0.45, 0.38))   # old, dark, damp
	else:
		_vis_in(door_pivot, Vector3(DOOR_W, DOOR_H, 0.08), Vector3(DOOR_W * 0.5, DOOR_H * 0.5, 0), TEX_WOOD, Color(0.4, 0.3, 0.2), 1.0)
	var body := StaticBody3D.new()
	body.name = "CellarDoorBody"
	door_pivot.add_child(body)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(DOOR_W, DOOR_H, 0.1)
	cs.shape = bs
	cs.position = Vector3(DOOR_W * 0.5, DOOR_H * 0.5, 0)
	body.add_child(cs)
	# hasp and padlock on the stair side, by the latch edge
	padlock = Node3D.new()
	padlock.name = "Padlock"
	door_pivot.add_child(padlock)
	padlock.position = Vector3(DOOR_W - 0.1, 1.05, 0.07)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.22, 0.21, 0.2)
	iron.metallic = 0.7
	iron.roughness = 0.5
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.62, 0.48, 0.2)
	brass.metallic = 0.85
	brass.roughness = 0.35
	_mesh_in(padlock, _box(Vector3(0.26, 0.05, 0.015)), Vector3(-0.05, 0.03, 0), iron)                     # hasp strap
	_mesh_in(padlock, _box(Vector3(0.06, 0.07, 0.03)), Vector3(0.11, 0.03, 0.005), iron)                   # staple plate (on the frame side)
	var body_m := _box(Vector3(0.07, 0.08, 0.028))
	_mesh_in(padlock, body_m, Vector3(0.09, -0.04, 0.03), brass)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.018
	torus.outer_radius = 0.026
	var shackle := _mesh_in(padlock, torus, Vector3(0.09, 0.005, 0.03), iron)
	shackle.rotation_degrees = Vector3(90, 0, 0)
	shackle.scale = Vector3(1.0, 1.0, 1.25)


func open_door(duration: float = 2.2) -> void:
	if door_pivot == null:
		return
	_sfx_at("res://assets/audio/foley/fs_padlock_unlock.ogg", -8.0, DOOR_HINGE + Vector3(0.9, 1.05, 0.1))
	get_tree().create_timer(0.55).timeout.connect(func() -> void:
		if is_instance_valid(self) and is_inside_tree():
			_sfx_at("res://assets/audio/foley/fs_padlock_drop.ogg", -10.0, DOOR_HINGE + Vector3(0.9, 0.05, 0.25)))
	if padlock != null:
		var pl: Node3D = padlock
		padlock = null
		# Detach from the moving door before dropping: the lock stays on the floor.
		var dropped: RigidBody3D = RigidBody3D.new()
		dropped.name = "DroppedPadlock"
		dropped.mass = 0.3
		dropped.collision_layer = 0
		dropped.collision_mask = 1
		dropped.continuous_cd = true
		add_child(dropped)
		dropped.global_transform = pl.global_transform
		pl.reparent(dropped, true)
		var collision: CollisionShape3D = CollisionShape3D.new()
		var lock_shape: BoxShape3D = BoxShape3D.new()
		lock_shape.size = Vector3(0.25, 0.18, 0.12)
		collision.shape = lock_shape
		collision.position = Vector3(0.09, -0.02, 0.03)
		dropped.add_child(collision)
		dropped.angular_velocity = Vector3(1.4, 0.4, 0.8)
	# heavy, sticking door: a short shove, a stop, then the long swing into the room
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(door_pivot, "rotation_degrees:y", 9.0, 0.35).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_property(door_pivot, "rotation_degrees:y", 96.0, duration).set_ease(Tween.EASE_IN_OUT)


func _sfx_at(path: String, db: float, at: Vector3) -> void:
	if not ResourceLoader.exists(path):
		return
	var p := AudioStreamPlayer3D.new()
	p.stream = load(path)
	p.bus = "SFX"
	p.volume_db = db
	p.finished.connect(p.queue_free)
	add_child(p)
	p.global_position = at
	p.play()


func close_door_instant() -> void:
	if door_pivot != null:
		door_pivot.rotation_degrees.y = 0.0


# ---------------------------------------------------------------------------------------------------------------------------
func _dress_room() -> void:
	# workbench: two planks on brick legs
	var wood := Color(0.42, 0.32, 0.22)
	_vis(Vector3(2.0, 0.07, 0.6), Vector3(5.0, -1.54, -25.7), TEX_WOOD, wood, 1.4)
	for x in [4.15, 5.85]:
		_vis(Vector3(0.22, 0.79, 0.5), Vector3(x, -1.97, -25.7), TEX_BRICK, Color(0.4, 0.33, 0.3), 0.5)
	belongings_box = _build_open_carton(Vector3(5.3, BENCH_TOP, -25.7), 8.0)   # the cardboard box with their things in it
	_prop("bucket", Vector3(4.0, FLOOR_Y, -24.6), 0.0, 0.9)
	_prop("broom", Vector3(2.25, FLOOR_Y, -23.7), 160.0, 1.0)
	_prop("pallet", Vector3(2.9, FLOOR_Y, -25.4), 7.0, 0.7)
	_prop("box2", Vector3(2.85, FLOOR_Y + 0.12, -25.45), 90.0, 1.15)
	_prop("box3", Vector3(2.95, FLOOR_Y + 0.54, -25.35), 84.0, 1.0)
	_prop("box", Vector3(7.3, FLOOR_Y, -24.2), 95.0, 1.1)
	_prop("box2", Vector3(7.25, FLOOR_Y + 0.42, -24.25), 80.0, 0.95)
	_prop("shelves", Vector3(7.0, FLOOR_Y, -25.78), 0.0, 1.0)
	_prop("trashBag", Vector3(7.6, FLOOR_Y, -23.6), 40.0, 1.0)
	# a plastic chair in the middle of the room, facing the wall: someone sat here
	_prop("chair", Vector3(6.6, FLOOR_Y, -24.3), 120.0, 1.0)


## The box on the bench: an open carton (bottom, four walls, three flaps folded back; the fourth flap was torn off and lies on
## the bench with "گھر والے" written on it). Built like the room from thin slabs, in the pack's plain cardboard.
func _build_open_carton(pos: Vector3, yaw: float) -> Node3D:
	const W := 0.42
	const D := 0.32
	const H := 0.26
	const T := 0.006
	var tex := "res://assets/environment/cellar/Carton_plain.png"
	var outside := Color(0.62, 0.55, 0.47)
	var inside := Color(0.36, 0.32, 0.28)   # the inside sees no bulb light: darker
	var root := Node3D.new()
	root.name = "BelongingsCarton"
	add_child(root)
	root.position = pos
	root.rotation_degrees.y = yaw
	_vis_in(root, Vector3(W, T, D), Vector3(0, T * 0.5, 0), tex, inside, 2.5)
	for zs in [-1.0, 1.0]:
		_vis_in(root, Vector3(W, H, T), Vector3(0, H * 0.5, zs * (D - T) * 0.5), tex, outside, 2.5)
	for xs in [-1.0, 1.0]:
		_vis_in(root, Vector3(T, H, D - 2.0 * T), Vector3(xs * (W - T) * 0.5, H * 0.5, 0), tex, outside, 2.5)
	# back flap stands up, leaning a little back; front flap hangs over the front; left flap folded down the side
	_flap(root, Vector3(0, H, -D * 0.5), Vector3(W, T, D * 0.5), Vector3(0, 0, D * 0.25), Vector3(-100.0, 0, 0), tex, outside)
	_flap(root, Vector3(0, H, D * 0.5), Vector3(W, T, D * 0.5), Vector3(0, 0, -D * 0.25), Vector3(-150.0, 0, 0), tex, outside)
	_flap(root, Vector3(-W * 0.5, H, 0), Vector3(0.12, T, D - 0.01), Vector3(0.06, 0, 0), Vector3(0, 0, 200.0), tex, outside)
	# what stays in the bottom of the box: the boy's schoolbook, his worn shoes, and a woman's brass bangle
	var book := _prop("book2", Vector3.ZERO, 0.0, 1.0)
	if book != null:
		book.reparent(root, false)
		book.position = Vector3(0.05, T + 0.001, 0.02)
		book.rotation_degrees = Vector3(0, 8.0, 0)
	# small worn pair of school shoes sitting openly on the bench beside the carton
	# (shaped shoes, not boxes: a lofted leather upper with a round toe and heel, a rubber sole, the dark collar opening)
	var shoe_mesh := _shoe_mesh(0.16)
	for si in [-1.0, 1.0]:
		var shoe := MeshInstance3D.new()
		shoe.name = "SchoolShoe"
		shoe.mesh = shoe_mesh
		shoe.position = Vector3(-0.34 + si * 0.038, 0.0, 0.02 + si * 0.02)
		shoe.rotation_degrees = Vector3(0.0, 14.0 * si - 18.0, 0.0)
		if si > 0.0:
			shoe.scale = Vector3(-1, 1, 1)   # the right foot mirrors the left
			shoe.rotation_degrees.z = 6.0    # one shoe has fallen a little onto its side
		root.add_child(shoe)
	# woman's brass bangle resting visibly beside the ID/pass on the bench
	var bangle := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.026
	tor.outer_radius = 0.034
	tor.rings = 18
	tor.ring_segments = 10
	bangle.mesh = tor
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.84, 0.65, 0.24)
	gold.metallic = 0.88
	gold.roughness = 0.28
	bangle.material_override = gold
	bangle.position = Vector3(-0.28, 0.008, 0.15)
	bangle.rotation_degrees = Vector3(0.0, 22.0, 0.0)
	root.add_child(bangle)
	return root


func _flap(parent: Node3D, hinge: Vector3, size: Vector3, offset: Vector3, rot: Vector3, tex: String, tint: Color) -> void:
	var pivot := Node3D.new()
	parent.add_child(pivot)
	pivot.position = hinge
	pivot.rotation_degrees = rot
	_vis_in(pivot, size, offset, tex, tint, 2.5)


func _build_lights() -> void:
	# one bare bulb on a flex in the room, a weak cold spill down the stairwell from the sky
	var hang := _prop("ceilingLight", Vector3(5.0, CEIL_Y - 0.02, BULB_Z), 0.0, 0.8)
	if hang == null:
		_mesh_in(self, _box(Vector3(0.08, 0.1, 0.08)), Vector3(5.0, CEIL_Y - 0.1, BULB_Z), null)
	bulb_light = OmniLight3D.new()
	bulb_light.name = "CellarBulb"
	# [21 Nov] the cellar read as a warm, tidy storeroom: a weaker, sicklier old bulb (the blood stays readable under it)
	bulb_light.light_color = Color(1.0, 0.84, 0.6)
	bulb_light.light_energy = 1.0
	bulb_light.omni_range = 6.5
	bulb_light.omni_attenuation = 1.6
	bulb_light.shadow_enabled = true
	add_child(bulb_light)
	bulb_light.position = Vector3(5.0, CEIL_Y - 0.35, BULB_Z)
	var sky := OmniLight3D.new()
	sky.name = "StairwellSpill"
	sky.light_color = Color(0.55, 0.65, 0.85)
	sky.light_energy = 0.45
	sky.omni_range = 5.0
	add_child(sky)
	sky.position = Vector3(5.0, GROUND_Y + 0.6, -20.6)


## Where to look while reading the box: the bench between the box and the things laid out beside it.
func belongings_focus() -> Vector3:
	return Vector3(4.95, BENCH_TOP + 0.05, -25.68)


## Take the next thing out of the box: it rises out of the opening and is laid flat on the bench (real printed paper / laminated
## card, lit by the bulb). Returns false when the box is empty.
func take_out_next_belonging() -> bool:
	if _laid >= BELONGING_ITEMS.size():
		return false
	var it: Array = BELONGING_ITEMS[_laid]
	_laid += 1
	var tex := load(BELONGINGS + String(it[0])) as Texture2D
	if tex == null:
		return true
	var size: Vector2 = it[1]
	var spot: Vector2 = it[2]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(0.86, 0.82, 0.78)   # damp cellar, same dim as the props
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 0.9 if not String(it[0]).contains("id_card") else 0.45   # the ID card is laminated
	if not String(it[0]).begins_with("photo"):   # the cut-out cards and the torn flap have transparent surrounds
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # paper turns over in the hand on the way out
	var pm := PlaneMesh.new()
	pm.size = size
	var mi := MeshInstance3D.new()
	mi.name = "Belonging_" + String(it[0]).get_basename()
	mi.mesh = pm
	mi.material_override = m
	add_child(mi)
	# start just inside the box opening, rise clear of the rim, then settle flat on the bench
	var top := Vector3(5.3, BENCH_TOP + 0.26, -25.7)   # the carton's open top
	if belongings_box != null:
		top = belongings_box.global_position + Vector3(0, 0.26, 0)
	var rest := Vector3(spot.x, BENCH_TOP + 0.002 + 0.0006 * _laid, spot.y)   # each one a hair above the last: no z-fighting
	mi.position = top - Vector3(0, 0.06, 0)
	mi.rotation_degrees = Vector3(70.0, float(it[3]) + 25.0, 0.0)
	var lift := (top + rest) * 0.5 + Vector3(0, 0.16, 0)
	var tw := create_tween()
	tw.tween_property(mi, "position", top + Vector3(0, 0.1, 0), 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "position", lift, 0.3).set_trans(Tween.TRANS_SINE)
	tw.tween_property(mi, "position", rest, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	var rt := create_tween()
	rt.tween_interval(0.25)
	rt.tween_property(mi, "rotation_degrees", Vector3(0.0, float(it[3]), 0.0), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return true


## Bulb stutter (the second before the blow).
func bulb_flicker() -> void:
	if bulb_light == null:
		return
	var tw := create_tween()
	for i in 6:
		tw.tween_property(bulb_light, "light_energy", 0.15 if i % 2 == 0 else 1.5, 0.06 + randf() * 0.08)
	tw.tween_property(bulb_light, "light_energy", 1.5, 0.1)


# ---------------------------------------------------------------------------------------------------------------------------
## Cut a real opening in the house-model yard ground over the stairwell (and in any grass tuft there).
func cut_ground_hole(scene_root: Node) -> void:
	var shader := load("res://assets/shaders/ground_hole.gdshader") as Shader
	if shader == null or scene_root == null:
		return
	var rect := Rect2(3.9, Z_BOTTOM - 0.2, 2.2, Z_TOP - Z_BOTTOM + 0.3)   # x, z, w, d
	# grass tufts / plants drawn as MultiMesh instances: drop the ones standing in the opening
	for n in scene_root.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		if mmi.multimesh == null or is_ancestor_of(mmi):
			continue
		var mm := mmi.multimesh
		for i in mm.instance_count:
			var wp: Vector3 = mmi.global_transform * mm.get_instance_transform(i).origin
			if wp.y > -0.8 and wp.y < 1.2 and rect.grow(0.35).has_point(Vector2(wp.x, wp.z)):
				mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), mm.get_instance_transform(i).origin))
	for n in scene_root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or is_ancestor_of(mi):
			continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		if bb.position.y > 0.9 or bb.end.y < -0.6:
			continue
		if not Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z).intersects(rect):
			continue
		mi.set_meta("psx_disable", true)
		mi.set_meta("static_batch_exclude", true)
		mi.add_to_group("static_batch_exclude")
		if mi.material_override != null:
			mi.material_override = _holed(mi.material_override, shader, rect)
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s)
			if m == null:
				m = mi.mesh.surface_get_material(s)
			if m != null:
				mi.set_surface_override_material(s, _holed(m, shader, rect))


func _holed(src: Material, shader: Shader, rect: Rect2) -> Material:
	if src is ShaderMaterial and (src as ShaderMaterial).shader == shader:
		return src
	var m := ShaderMaterial.new()
	m.shader = shader
	if src is ShaderMaterial:
		var ps := src as ShaderMaterial
		var ac_v: Variant = ps.get_shader_parameter("albedo_color")
		var ac: Color = ac_v if ac_v is Color else Color.WHITE
		m.set_shader_parameter("albedo_color", ac * Color(0.5, 0.53, 0.56))
		var tex: Texture2D = ps.get_shader_parameter("albedo_tex") as Texture2D
		m.set_shader_parameter("has_tex", tex != null)
		if tex != null:
			m.set_shader_parameter("albedo_tex", tex)
		var us_v: Variant = ps.get_shader_parameter("uv_scale")
		var uo_v: Variant = ps.get_shader_parameter("uv_offset")
		m.set_shader_parameter("uv_scale", Vector2(us_v.x, us_v.y) if (us_v is Vector3 or us_v is Vector2) else Vector2.ONE)
		m.set_shader_parameter("uv_offset", Vector2(uo_v.x, uo_v.y) if (uo_v is Vector3 or uo_v is Vector2) else Vector2.ZERO)
		m.set_shader_parameter("hole_rect", Plane(rect.position.x, rect.position.y, rect.end.x, rect.end.y))
		return m
	var sm := StandardMaterial3D.new() if not (src is StandardMaterial3D) else src as StandardMaterial3D
	m.set_shader_parameter("albedo_color", sm.albedo_color * Color(0.5, 0.53, 0.56))   # the yard at night in rain: dark wet ground, not pale snow
	m.set_shader_parameter("has_tex", sm.albedo_texture != null)
	if sm.albedo_texture != null:
		m.set_shader_parameter("albedo_tex", sm.albedo_texture)
	m.set_shader_parameter("uv_scale", sm.uv1_scale)
	m.set_shader_parameter("uv_offset", sm.uv1_offset)
	m.set_shader_parameter("roughness_v", sm.roughness)
	m.set_shader_parameter("alpha_cut", sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED)
	m.set_shader_parameter("hole_rect", Vector4(rect.position.x, rect.position.y, rect.end.x, rect.end.y))
	return m


# ---------------------------------------------------------------------------------------------------------------------------
# helpers
func _col(size: Vector3, pos: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	add_child(b)
	b.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	return b


func _box(size: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = size
	return bm


func _mesh_in(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat != null:
		mi.material_override = mat
	parent.add_child(mi)
	mi.position = pos
	return mi


func _mat(tex: String, tint: Color, tscale: float) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [tex, tint.to_html(), tscale]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	if ResourceLoader.exists(tex):
		m.albedo_texture = load(tex) as Texture2D
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3(tscale, tscale, tscale)
	m.roughness = 0.95
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_mats[key] = m
	return m


func _vis(size: Vector3, pos: Vector3, tex: String, tint: Color, tscale: float) -> MeshInstance3D:
	return _mesh_in(self, _box(size), pos, _mat(tex, tint, tscale))


func _vis_in(parent: Node3D, size: Vector3, pos: Vector3, tex: String, tint: Color, tscale: float) -> MeshInstance3D:
	return _mesh_in(parent, _box(size), pos, _mat(tex, tint, tscale))


func _prop(id: String, pos: Vector3, yaw: float, s: float) -> Node3D:
	var path := PROPS + id + ".glb"
	if not ResourceLoader.exists(path):
		return null
	var p := (load(path) as PackedScene).instantiate() as Node3D
	add_child(p)
	p.position = pos
	p.rotation_degrees.y = yaw
	p.scale = Vector3.ONE * s
	_dim(p, Color(0.7, 0.66, 0.62))
	return p


## Darken a supplied model a little (damp cellar) without touching its textures.
func _dim(root: Node, tint: Color) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s) as StandardMaterial3D
			if m == null:
				continue
			var c := m.duplicate() as StandardMaterial3D
			c.albedo_color = c.albedo_color * tint
			mi.set_surface_override_material(s, c)


## A worn school shoe, made once (PSX-detail, ~150 triangles): a lofted leather upper (round toe, rounded heel, the ball
## of the foot widest), a slightly wider rubber sole, and the dark opening of the collar. Sole bottom at y 0, heel at
## -z, toe at +z, `length` long. Three surfaces: leather, rubber, the dark inside.
static func _shoe_mesh(length: float) -> ArrayMesh:
	var L := length
	var ts := [0.0, 0.08, 0.25, 0.5, 0.72, 0.88, 0.97, 1.0]
	var ws := [0.20, 0.26, 0.29, 0.36, 0.37, 0.31, 0.20, 0.06]   # width / L
	var hs := [0.25, 0.29, 0.29, 0.22, 0.15, 0.12, 0.08, 0.03]   # upper height / L
	var sole_h := 0.045 * L
	var seg := 10
	var mesh := ArrayMesh.new()
	# --- the leather upper: half-ellipse cross-sections lofted heel -> toe, capped at the heel
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for i in ts.size():
		var z: float = (float(ts[i]) - 0.5) * L
		var w: float = float(ws[i]) * L * 0.5
		var h: float = float(hs[i]) * L
		var ring: Array[Vector3] = []
		for k in seg + 1:
			var a := PI - PI * float(k) / float(seg)
			var c := cos(a)
			var s := sin(a)
			# a superellipse: fuller shoulders than a plain ellipse (leather over the foot)
			var x := signf(c) * pow(absf(c), 0.8) * w
			var y := sole_h + pow(s, 0.7) * h
			ring.append(Vector3(x, y, z))
		rings.append(ring)
	for i in rings.size() - 1:
		var r0: Array[Vector3] = rings[i]
		var r1: Array[Vector3] = rings[i + 1]
		for k in seg:
			st.add_vertex(r0[k]); st.add_vertex(r1[k]); st.add_vertex(r1[k + 1])
			st.add_vertex(r0[k]); st.add_vertex(r1[k + 1]); st.add_vertex(r0[k + 1])
	var heel: Array[Vector3] = rings[0]
	var hc := Vector3(0, sole_h + float(hs[0]) * L * 0.45, heel[0].z - 0.012 * L)
	for k in seg:
		st.add_vertex(hc); st.add_vertex(heel[k + 1]); st.add_vertex(heel[k])
	st.generate_normals()
	var leather := StandardMaterial3D.new()
	# polished school leather: a little lighter, a clear-coat shine and a rim so the shape reads from the stairs in torch
	# light instead of a black blob (17 Nov review)
	leather.albedo_color = Color(0.12, 0.085, 0.068)
	leather.roughness = 0.4
	leather.metallic_specular = 0.6
	leather.clearcoat_enabled = true
	leather.clearcoat = 0.6
	leather.clearcoat_roughness = 0.25
	leather.rim_enabled = true
	leather.rim = 0.35
	leather.rim_tint = 0.4
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(leather)
	mesh = st.commit(mesh)
	# --- the rubber sole: the same outline a little wider, a flat slab
	var so := SurfaceTool.new()
	so.begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline_l: Array[Vector3] = []
	var outline_r: Array[Vector3] = []
	for i in ts.size():
		var z2: float = (float(ts[i]) - 0.5) * L + (0.008 * L if i == ts.size() - 1 else 0.0)
		var w2: float = float(ws[i]) * L * 0.53
		outline_l.append(Vector3(-w2, 0.0, z2))
		outline_r.append(Vector3(w2, 0.0, z2))
	for i in ts.size() - 1:
		var up := Vector3(0, sole_h, 0)
		# top and bottom faces
		so.add_vertex(outline_l[i] + up); so.add_vertex(outline_l[i + 1] + up); so.add_vertex(outline_r[i + 1] + up)
		so.add_vertex(outline_l[i] + up); so.add_vertex(outline_r[i + 1] + up); so.add_vertex(outline_r[i] + up)
		so.add_vertex(outline_l[i]); so.add_vertex(outline_r[i + 1]); so.add_vertex(outline_l[i + 1])
		so.add_vertex(outline_l[i]); so.add_vertex(outline_r[i]); so.add_vertex(outline_r[i + 1])
		# the two sides
		so.add_vertex(outline_l[i]); so.add_vertex(outline_l[i + 1]); so.add_vertex(outline_l[i + 1] + up)
		so.add_vertex(outline_l[i]); so.add_vertex(outline_l[i + 1] + up); so.add_vertex(outline_l[i] + up)
		so.add_vertex(outline_r[i]); so.add_vertex(outline_r[i + 1] + up); so.add_vertex(outline_r[i + 1])
		so.add_vertex(outline_r[i]); so.add_vertex(outline_r[i] + up); so.add_vertex(outline_r[i + 1] + up)
	var e := Vector3(0, sole_h, 0)
	so.add_vertex(outline_l[0]); so.add_vertex(outline_r[0] + e); so.add_vertex(outline_r[0])
	so.add_vertex(outline_l[0]); so.add_vertex(outline_l[0] + e); so.add_vertex(outline_r[0] + e)
	so.generate_normals()
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color(0.46, 0.42, 0.36)   # an old, dirty pale sole: the light edge outlines the shoe
	rubber.roughness = 0.95
	rubber.cull_mode = BaseMaterial3D.CULL_DISABLED
	so.set_material(rubber)
	mesh = so.commit(mesh)
	# --- the collar opening: a dark ellipse over the top behind the laces
	var op := SurfaceTool.new()
	op.begin(Mesh.PRIMITIVE_TRIANGLES)
	var oc := Vector3(0, sole_h + 0.292 * L, -0.27 * L)
	var n := 14
	for k in n:
		var a0 := TAU * float(k) / float(n)
		var a1 := TAU * float(k + 1) / float(n)
		var p0 := oc + Vector3(cos(a0) * 0.105 * L, 0, sin(a0) * 0.17 * L)
		var p1 := oc + Vector3(cos(a1) * 0.105 * L, 0, sin(a1) * 0.17 * L)
		op.add_vertex(oc); op.add_vertex(p1); op.add_vertex(p0)
	op.generate_normals()
	var inside := StandardMaterial3D.new()
	inside.albedo_color = Color(0.025, 0.02, 0.018)
	inside.roughness = 1.0
	inside.cull_mode = BaseMaterial3D.CULL_DISABLED
	op.set_material(inside)
	mesh = op.commit(mesh)
	return mesh
