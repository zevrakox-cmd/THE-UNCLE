extends Node3D

## Builds the actual house: rooms, walls, floors, ceilings, lights, furniture.
## Story-bible layout:
##   GROUND: entry (with front door) -> dining room (the table, your chair) ->
##           kitchen (freezer, back door to car) -> living room (TV, sofa)
##           + bathroom (mirror) on the west side
##   UPSTAIRS: your bedroom (respawn) -> grandma's room (landline) -> guest room (door that doesn't open)
##   BASEMENT: fuse, chain cutters, Tape 8

const ROOM := 4.0  # RoomBuilder.ROOM_SIZE

const PROPS_DIR := "res://assets/interior/props/"
const TV_DIR := "res://assets/interior/tv/"
const GEOM_DIR := "res://assets/interior/geometry/"

@onready var builder: Node3D = get_parent().get_node("RoomBuilder")

# Visual enhancement singletons (created lazily; not autoloads, so we own
# their lifecycle here). LightArtist breathes each room's lights + adds
# god-ray spots + dust particles + a visible flashlight cone. CinematicCamera
# runs the on-moment dolly/zoom shots (Tape 8, dinner chair, notes, front
# door). Disturbances fires the 8 single-shot visual poltergeists (TV
# flicker, shadow under a door, picture off-center, door crack, face in
# window, floorboard dust, bulb flicker, moving wall shadow). All three
# nodes are added as children of the house scene root.
static var LightArtist: Node = null
static var CinematicCamera: Node = null
static var Disturbances: Node = null
static var MoreParticles: Node = null

func _ready() -> void:
	# Real pre-built HouseModel (House.fbx) is active and visible.
	# Procedural box rooms disabled to prevent overlapping duplicate walls.
	_place_lights()
	_ensure_visual_helpers()
	_optimize_lighting()

func _spawn_ambient_particles() -> void:
	return

# Singleton-style handle (LightArtist pattern): keeps the lifetime under
# house_builder.gd so the node is freed with the scene.
static var AmbientParticles: Node = null

# One-shot latch for the visible flashlight cone (see _attach_flashlight_cone).
var _flashlight_cone_attached: bool = false

# ------------------------------------------------------------------------------
# GROUND FLOOR
# ------------------------------------------------------------------------------
func _build_ground_floor() -> void:
	# Layout (top-down, Z increases south):
	#
	#    West                              East
	#    +----+----+----+----+----+----+----+----+
	#    |    |    |              |              |
	#    |  BATH  |    ENTRY     |   DINING     |
	#    |        |              |   ROOM       |
	#    +----+----+----+----+----+----+----+----+
	#    |    |    |              |              |
	#    |  KIT  |   LIVING      |              |
	#    |       |   ROOM        |              |
	#    +----+----+----+----+----+----+----+----+
	#
	# Each cell is ROOM meters. Ground floor spans X: 0..ROOM*6 (0..24m), Z: 0..ROOM*2 (0..8m).

	# Ground Floor Base: Solid wood floor
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.position = Vector3(ROOM * 3.0, -0.05, ROOM)
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(ROOM * 6.0, 0.1, ROOM * 2.0)
	var fcol := CollisionShape3D.new()
	fcol.shape = floor_shape
	floor_body.add_child(fcol)
	# Visual: kit wood plank tiles (reference pass) — collision above unchanged;
	# the legacy material is the degrade path if the kit GLB is missing.
	builder.kit_surface(floor_body, "floor", "wood", floor_shape.size, builder.get_floor_material())
	builder.add_child(floor_body)

	# Ground Floor Ceiling: Solid plaster ceiling
	var ceil_body := StaticBody3D.new()
	ceil_body.collision_layer = 1
	ceil_body.collision_mask = 0
	ceil_body.position = Vector3(ROOM * 3.0, 3.05, ROOM)
	var ceil_shape := BoxShape3D.new()
	ceil_shape.size = Vector3(ROOM * 6.0, 0.1, ROOM * 2.0)
	var ccol := CollisionShape3D.new()
	ccol.shape = ceil_shape
	ceil_body.add_child(ccol)
	# Visual: kit ceiling tiles (reference pass), legacy material as degrade.
	builder.kit_surface(ceil_body, "ceiling", "plaster", ceil_shape.size, builder._ceiling_material)
	builder.add_child(ceil_body)

	# BATHROOM hard floor patch (reference R3 — hardware store tile): kit tile
	# overlay on the bath strip (x 0..ROOM, z 0..ROOM*2), tile tops landing
	# 1.5 cm above the plank base. Visual-only holder: the base floor keeps
	# the collider, so nothing here changes player physics.
	var bath_patch := Node3D.new()
	bath_patch.name = "BathKitTiles"
	bath_patch.position = Vector3(ROOM * 0.5, 0.0095, ROOM)
	builder.add_child(bath_patch)
	builder.kit_surface(bath_patch, "floor", "tile", Vector3(ROOM, 0.011, ROOM * 2.0), builder.get_floor_material())

	# Interior Dividing Walls with natural, open doorways:
	# 1. Entry Hall to Dining Room (x = ROOM*3 = 12.0, z from 0 to ROOM)
	builder.place_wall_doorway(Vector2(ROOM * 3, 0), Vector2(ROOM * 3, ROOM), 0.5, 1.4)
	# 2. Entry Hall to Living Room (z = ROOM = 4.0, x from ROOM to ROOM*3)
	builder.place_wall_doorway(Vector2(ROOM, ROOM), Vector2(ROOM * 3, ROOM), 0.5, 1.6)
	# 3. Dining Room to Kitchen (z = ROOM = 4.0, x from ROOM*3 to ROOM*6)
	builder.place_wall_doorway(Vector2(ROOM * 3, ROOM), Vector2(ROOM * 6, ROOM), 0.5, 1.6)
	# 4. Living Room to Kitchen (x = ROOM*3 = 12.0, z from ROOM to ROOM*2)
	builder.place_wall_doorway(Vector2(ROOM * 3, ROOM), Vector2(ROOM * 3, ROOM * 2), 0.5, 1.4)
	# 5. Bathroom Wall (x = ROOM = 4.0, z from 0 to ROOM*2, doorway at z=2.0)
	builder.place_wall_doorway(Vector2(ROOM, 0), Vector2(ROOM, ROOM * 2), 0.35, 1.2)

# ------------------------------------------------------------------------------
# UPSTAIRS
# ------------------------------------------------------------------------------
func _build_upstairs() -> void:
	var y := 3.2
	var y_top := y + 3.0
	# Arham's Bedroom floor (x = 4..12, z = 0..4)
	_place_storey_slab(Vector2(ROOM, 0.0), 2, 1, y, "wood", "plaster")
	# Grandma's Room floor (x = 12..20, z = 0..4)
	_place_storey_slab(Vector2(ROOM * 3, 0.0), 2, 1, y, "carpet", "plaster")
	# Outer walls of upstairs (x = 4..20, z = 0..4)
	builder.place_wall(Vector2(ROOM, 0.0), Vector2(ROOM * 5, 0.0), y_top, y)      # North
	builder.place_wall(Vector2(ROOM, ROOM), Vector2(ROOM * 5, ROOM), y_top, y)    # South
	builder.place_wall(Vector2(ROOM, 0.0), Vector2(ROOM, ROOM), y_top, y)         # West
	builder.place_wall(Vector2(ROOM * 5, 0.0), Vector2(ROOM * 5, ROOM), y_top, y) # East
	# Dividing wall between Bedroom and Grandma's Room (x = 12.0, z = 0..4) with open doorway
	builder.place_wall_doorway(Vector2(ROOM * 3, 0.0), Vector2(ROOM * 3, ROOM), 0.5, 1.4, y_top, y)
	# Stairwell door visual upstairs
	builder.place_sized_prop(GEOM_DIR + "doorWood.glb", Vector3(10.8, y, 0.08), 2.1, "UpstairsStairDoor", 0.0)
	_build_stairs_up(Vector2(ROOM, y))

# ------------------------------------------------------------------------------
# BASEMENT
# ------------------------------------------------------------------------------
func _build_basement() -> void:
	var y := -3.2
	var y_top := y + 3.0
	# Basement floor + ceiling (x = 4..20, z = 0..4)
	_place_storey_slab(Vector2(ROOM, 0.0), 4, 1, y, "stone", "plaster")
	# Outer walls of basement (x = 4..20, z = 0..4)
	builder.place_wall(Vector2(ROOM, 0.0), Vector2(ROOM * 5, 0.0), y_top, y)      # North
	builder.place_wall(Vector2(ROOM, ROOM), Vector2(ROOM * 5, ROOM), y_top, y)    # South
	builder.place_wall(Vector2(ROOM, 0.0), Vector2(ROOM, ROOM), y_top, y)         # West
	builder.place_wall(Vector2(ROOM * 5, 0.0), Vector2(ROOM * 5, ROOM), y_top, y) # East

func _place_storey_slab(origin_xz: Vector2, w: int, h: int, y_base: float, floor_style: String = "wood", ceil_style: String = "plaster") -> void:
	var center_x := origin_xz.x + ROOM * w / 2.0
	var center_z := origin_xz.y + ROOM * h / 2.0
	# Solid Floor
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.position = Vector3(center_x, y_base - 0.05, center_z)
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(ROOM * w, 0.1, ROOM * h)
	var fcol := CollisionShape3D.new()
	fcol.shape = floor_shape
	floor_body.add_child(fcol)
	builder.kit_surface(floor_body, "floor", floor_style, floor_shape.size, builder.get_floor_material())
	builder.add_child(floor_body)
	# Solid Ceiling
	var ceil_body := StaticBody3D.new()
	ceil_body.collision_layer = 1
	ceil_body.collision_mask = 0
	ceil_body.position = Vector3(center_x, y_base + 3.05, center_z)
	var ceil_shape := BoxShape3D.new()
	ceil_shape.size = Vector3(ROOM * w, 0.1, ROOM * h)
	var ccol := CollisionShape3D.new()
	ccol.shape = ceil_shape
	ceil_body.add_child(ccol)
	builder.kit_surface(ceil_body, "ceiling", ceil_style, ceil_shape.size, builder._ceiling_material)
	builder.add_child(ceil_body)

func _place_floor_only(origin: Vector2, w: int, h: int, _is_basement: bool = false, floor_style: String = "wood") -> void:
	_place_storey_slab(Vector2(origin.x, 0.0), w, h, origin.y, floor_style, "plaster")

# ------------------------------------------------------------------------------
# STAIRS / HATCHES — make upstairs and basement reachable.
# ------------------------------------------------------------------------------
func _build_stairs_up(_upper_origin: Vector2) -> void:
	var step_count := 14
	var step_rise := 0.18
	var step_run := 0.22
	var z_pos := 0.40
	var x_base := 8.2
	for i in step_count:
		var s := float(i)
		var body := StaticBody3D.new()
		body.add_to_group("stairs")
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = Vector3(x_base + s * step_run, s * step_rise + step_rise * 0.5, z_pos)
		var shape := BoxShape3D.new()
		shape.size = Vector3(step_run * 1.05, step_rise, 0.75)
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		var smi := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = shape.size
		smi.mesh = sbm
		smi.material_override = builder.get_floor_material()
		body.add_child(smi)
		builder.add_child(body)
	# Trigger on stairs to transition cleanly to Upstairs Bedroom
	var stairs_up := Area3D.new()
	stairs_up.name = "StairsUp"
	stairs_up.collision_layer = 1
	stairs_up.collision_mask = 2
	stairs_up.add_to_group("stairs_up")
	stairs_up.position = Vector3(9.8, 1.35, 0.45)
	var su_shape := CollisionShape3D.new()
	var su_box := BoxShape3D.new()
	su_box.size = Vector3(0.9, 1.6, 0.9)
	su_shape.shape = su_box
	stairs_up.add_child(su_shape)
	builder.add_child(stairs_up)
	# Trigger at upstairs stairwell door to return Downstairs
	var stairs_down := Area3D.new()
	stairs_down.name = "StairsDown"
	stairs_down.collision_layer = 1
	stairs_down.collision_mask = 2
	stairs_down.add_to_group("stairs_down")
	stairs_down.position = Vector3(10.8, 4.0, 0.40)
	var sd_shape := CollisionShape3D.new()
	var sd_box := BoxShape3D.new()
	sd_box.size = Vector3(0.9, 1.6, 0.7)
	sd_shape.shape = sd_box
	stairs_down.add_child(sd_shape)
	builder.add_child(stairs_down)

func _build_basement_hatch() -> void:
	# Visible basement door in East Dining Room + Basement return door
	builder.place_sized_prop(GEOM_DIR + "doorWood3.glb", Vector3(18.5, 0.0, 0.08), 2.1, "BasementEntryDoorVisual", 0.0)
	builder.place_sized_prop(GEOM_DIR + "doorWood3.glb", Vector3(14.5, -3.2, 0.08), 2.1, "BasementExitDoorVisual", 0.0)
	var ladder_top := Area3D.new()
	ladder_top.name = "HatchDown"
	ladder_top.collision_layer = 1
	ladder_top.collision_mask = 2
	ladder_top.add_to_group("hatch_down")
	ladder_top.position = Vector3(18.5, 0.8, 0.45)
	var top_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 1.6, 0.7)
	top_shape.shape = box
	ladder_top.add_child(top_shape)
	builder.add_child(ladder_top)

	var ladder_bottom := Area3D.new()
	ladder_bottom.name = "HatchUp"
	ladder_bottom.add_to_group("hatch_up")
	ladder_bottom.collision_layer = 1
	ladder_bottom.collision_mask = 2
	ladder_bottom.position = Vector3(14.5, -2.4, 0.45)
	var bot_shape := CollisionShape3D.new()
	var bot_box := BoxShape3D.new()
	bot_box.size = Vector3(0.9, 1.6, 0.7)
	bot_shape.shape = bot_box
	ladder_bottom.add_child(bot_shape)
	builder.add_child(ladder_bottom)

# ------------------------------------------------------------------------------
# EXTERIOR
# ------------------------------------------------------------------------------
func _place_exterior_walls() -> void:
	# North outer wall with front door opening aligned to front door (x = 5.3..6.7)
	builder.place_wall(Vector2(0, 0), Vector2(5.3, 0), 4.5, 0)
	# Front Door Lintel (head-height 2.2m to 4.5m)
	builder.place_wall(Vector2(5.3, 0), Vector2(6.7, 0), 4.5, 2.2)
	# North wall continuing past front door through dining room
	builder.place_wall(Vector2(6.7, 0), Vector2(ROOM * 6, 0), 4.5, 0)

	# South outer wall — leave a 1.5m gap at z=ROOM*2 (kitchen back door to escape car)
	builder.place_wall(Vector2(0, ROOM * 2), Vector2(ROOM * 4.25, ROOM * 2), 4.5, 0)
	builder.place_wall(Vector2(ROOM * 4.25, ROOM * 2), Vector2(ROOM * 4.75, ROOM * 2), 4.5, 2.2) # back door lintel
	builder.place_wall(Vector2(ROOM * 4.75, ROOM * 2), Vector2(ROOM * 6, ROOM * 2), 4.5, 0)

	# West outer wall
	builder.place_wall(Vector2(0, 0), Vector2(0, ROOM * 2), 4.5, 0)
	# East outer wall
	builder.place_wall(Vector2(ROOM * 6, 0), Vector2(ROOM * 6, ROOM * 2), 4.5, 0)

	# Real wooden door models for entry and back exit
	builder.place_sized_prop(GEOM_DIR + "doorWood.glb", Vector3(6.0, 0.0, 0.05), 2.2, "FrontDoorVisual", 0.0)
	builder.place_sized_prop(GEOM_DIR + "doorWood2.glb", Vector3(ROOM * 4.5, 0.0, ROOM * 2.0 - 0.05), 2.2, "BackDoorVisual", PI)

func _place_exterior_floor() -> void:
	# Big ground plane with solid asphalt/grass ground mesh
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	ground.collision_mask = 0
	ground.position = Vector3(ROOM * 3, -0.5, ROOM)
	var shape := BoxShape3D.new()
	shape.size = Vector3(200, 1, 200)
	var col := CollisionShape3D.new()
	col.shape = shape
	ground.add_child(col)
	var gmi := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = shape.size
	gmi.mesh = gbm
	gmi.material_override = builder.get_ground_material()
	ground.add_child(gmi)
	builder.add_child(ground)

# ------------------------------------------------------------------------------
# LIGHTS
# ------------------------------------------------------------------------------
func _place_lights() -> void:
	var entry_lights: Array = []
	entry_lights.append(builder.place_light(Vector3(2.5, 2.6, -3.0), Color(1.0, 0.88, 0.65), 0.22, false, 5.0))
	var dining_lights: Array = []
	dining_lights.append(builder.place_light(Vector3(-3.3, 2.6, -10.0), Color(1.0, 0.85, 0.58), 0.25, false, 5.5))
	var kitchen_lights: Array = []
	kitchen_lights.append(builder.place_light(Vector3(8.0, 2.6, -11.0), Color(0.85, 0.90, 0.95), 0.25, true, 5.0))
	var living_lights: Array = []
	living_lights.append(builder.place_light(Vector3(7.5, 2.6, -4.5), Color(0.95, 0.85, 0.65), 0.25, false, 5.5))
	var bath_lights: Array = []
	bath_lights.append(builder.place_light(Vector3(1.5, 2.6, -10.5), Color(0.95, 0.95, 1.0), 0.22, true, 4.0))
	var bed_lights: Array = []
	bed_lights.append(builder.place_light(Vector3(-2.5, 5.8, -6.0), Color(1.0, 0.82, 0.62), 0.25, false, 5.0))
	var grandma_lights: Array = []
	grandma_lights.append(builder.place_light(Vector3(3.0, 5.8, -6.5), Color(1.0, 0.82, 0.58), 0.25, false, 5.0))
	var basement_lights: Array = []
	basement_lights.append(builder.place_light(Vector3(-1.5, 2.6, -12.5), Color(0.95, 0.80, 0.55), 0.22, false, 5.0))

	_room_lights["entry"] = entry_lights
	_room_lights["dining"] = dining_lights
	_room_lights["kitchen"] = kitchen_lights
	_room_lights["living"] = living_lights
	_room_lights["bathroom"] = bath_lights
	_room_lights["bedroom"] = bed_lights
	_room_lights["grandma"] = grandma_lights
	_room_lights["basement"] = basement_lights
	# Pre-build dust particles around each major light (visible motes drifting
	# through the beam). Cheap GPUParticles3D, 6 particles per emitter.
	for room_name in _room_lights.keys():
		for l in _room_lights[room_name]:
			if l is Light3D:
				_build_dust_emitter_for((l as Light3D).global_position)

# Per-room light lists, populated in _place_lights and consumed by the
# LightArtist (see scripts/visual/light_artist.gd) for breathing effects.
var _room_lights: Dictionary = {}

# ------------------------------------------------------------------------------
# ROOM IDENTITY PROPS (story.md §5 — every room has its own visual hook).
# Existing furniture/props remain; we ADD these as eye-catchers.
# ------------------------------------------------------------------------------
func _place_room_identity_props() -> void:
	_build_entry_doormat()
	_build_dining_vases()
	_build_kitchen_pots()
	_build_living_rug()
	_build_bathroom_tpaper()
	_build_bedroom_poster()
	_build_grandma_rocking_chair()
	_build_basement_pipes()

# ENTRY HALL: a doormat with a "WELCOME" label.
func _build_entry_doormat() -> void:
	var mat := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 0.04, 0.6)
	mat.mesh = bm
	# Just inside the front door (door is at z ~= 0.3).
	mat.position = Vector3(ROOM * 2, 0.02, 0.9)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.20, 0.16, 0.12)
	mm.roughness = 0.95
	mat.material_override = mm
	builder.add_child(mat)
	# WELCOME label
	var lbl := Label3D.new()
	lbl.text = "WELCOME"
	lbl.font_size = 36
	lbl.modulate = Color(0.65, 0.55, 0.4)
	lbl.outline_modulate = Color(0, 0, 0, 1)
	lbl.outline_size = 2
	lbl.pixel_size = 0.0015
	lbl.position = Vector3(ROOM * 2, 0.06, 0.9)
	lbl.rotation.x = deg_to_rad(-90.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.double_sided = true
	builder.add_child(lbl)

# DINING ROOM: 3 vases on the table as a centerpiece.
func _build_dining_vases() -> void:
	var bottle_path := PROPS_DIR + "bottle.glb"
	if not ResourceLoader.exists(bottle_path):
		return
	var table_pos := Vector3(ROOM * 4, 0.75, ROOM * 0.5)  # table top y
	for i in 3:
		var off := Vector3(-0.25 + i * 0.25, 0.0, 0.0)
		var name := "DiningVase%d" % (i + 1)
		builder.place_sized_prop(bottle_path, table_pos + off, 0.3, name)

# KITCHEN: 3 hanging pots from the ceiling (cylinders), varying lengths.
func _build_kitchen_pots() -> void:
	var positions := [
		Vector3(ROOM * 3.6, 2.4, ROOM * 1.7),
		Vector3(ROOM * 3.9, 2.55, ROOM * 1.7),
		Vector3(ROOM * 4.2, 2.3, ROOM * 1.7),
	]
	var heights := [0.30, 0.40, 0.25]
	for i in 3:
		var pot := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.15
		cyl.bottom_radius = 0.15
		cyl.height = heights[i]
		pot.mesh = cyl
		pot.position = positions[i]
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.50, 0.45)
		m.metallic = 0.65
		m.roughness = 0.55
		pot.material_override = m
		builder.add_child(pot)
		# Thin chain (cylinder) to ceiling.
		var chain := MeshInstance3D.new()
		var ch := CylinderMesh.new()
		ch.top_radius = 0.005
		ch.bottom_radius = 0.005
		ch.height = 3.0 - positions[i].y + 1.0  # from ceiling (y=3) down to pot
		chain.mesh = ch
		chain.position = positions[i] + Vector3(0, ch.height * 0.5 + heights[i] * 0.5, 0)
		var cm := StandardMaterial3D.new()
		cm.albedo_color = Color(0.15, 0.15, 0.15)
		cm.metallic = 0.7
		cm.roughness = 0.4
		chain.material_override = cm
		builder.add_child(chain)

# LIVING ROOM: a rug — kit carpet tiles at the old pose (8° skew), with the
# old dim-red material kept as the degrade path (reference R2 floor accent).
func _build_living_rug() -> void:
	var rug_fallback := StandardMaterial3D.new()
	rug_fallback.albedo_color = Color(0.45, 0.18, 0.15)  # dim red
	rug_fallback.roughness = 0.95
	var rug := Node3D.new()
	rug.name = "LivingRug"
	rug.position = Vector3(ROOM * 2.0, 0.01, ROOM * 1.5)
	rug.rotation.y = deg_to_rad(8.0)  # slight skew for natural feel
	builder.add_child(rug)
	# 0.05 m visual slab: tile tops land at y 0.035, matching the old rug top.
	builder.kit_surface(rug, "floor", "carpet", Vector3(2.5, 0.05, 3.5), rug_fallback)

# BATHROOM: toilet paper roll + holder (two cylinders).
func _build_bathroom_tpaper() -> void:
	var holder := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.01
	hm.bottom_radius = 0.01
	hm.height = 0.18
	holder.mesh = hm
	holder.position = Vector3(ROOM * 0.6, 0.95, ROOM * 1.1)
	holder.rotation.z = deg_to_rad(90.0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.75, 0.70, 0.60)
	hmat.metallic = 0.6
	hmat.roughness = 0.4
	holder.material_override = hmat
	builder.add_child(holder)
	# The roll itself
	var roll := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.06
	rm.bottom_radius = 0.06
	rm.height = 0.12
	roll.mesh = rm
	roll.position = Vector3(ROOM * 0.6, 0.95, ROOM * 1.1)
	roll.rotation.z = deg_to_rad(90.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.95, 0.92, 0.85)
	rmat.roughness = 0.95
	roll.material_override = rmat
	builder.add_child(roll)

# UPSTAIRS BEDROOM: a poster on the wall (Label3D, faded).
func _build_bedroom_poster() -> void:
	var poster := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.7, 0.02)
	poster.mesh = bm
	poster.position = Vector3(ROOM * 1.5, 3.2 + 1.8, 0.1)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.55, 0.45, 0.35)
	pm.roughness = 0.9
	poster.material_override = pm
	builder.add_child(poster)
	# Faded text overlay (a Label3D in front of the poster).
	var lbl := Label3D.new()
	lbl.text = "PINK FLOYD\n1985"
	lbl.font_size = 36
	lbl.modulate = Color(0.85, 0.80, 0.70)
	lbl.outline_modulate = Color(0, 0, 0, 1)
	lbl.outline_size = 3
	lbl.pixel_size = 0.0014
	lbl.position = Vector3(ROOM * 1.5, 3.2 + 1.8, 0.09)
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.double_sided = true
	builder.add_child(lbl)

# GRANDMA'S ROOM: a rocking chair (existing chair prop rotated, with sin rocking).
func _build_grandma_rocking_chair() -> void:
	var chair: Node3D = builder.place_sized_prop(
		PROPS_DIR + "chair.glb",
		Vector3(ROOM * 3.65, 3.2, ROOM * 0.55),
		0.9, "GrandmaRockingChair", PI
	) as Node3D
	if chair == null:
		return
	chair.rotation.y = deg_to_rad(30.0)
	# Add a sin-based rocking animation in _process via a tiny script.
	# We use a simple Tween loop created lazily. Static utility: see
	# _start_rocking() below.
	_start_rocking(chair)

func _start_rocking(node: Node3D) -> void:
	# Subtle ~3s period rocking (about +/- 5°). Implemented as a coroutine on
	# a tween that loops. Cheap.
	if node == null:
		return
	var base_rot: float = node.rotation.z
	var tw: Tween = create_tween().set_loops()
	tw.tween_property(node, "rotation:z", base_rot + deg_to_rad(5.0), 1.5).set_trans(Tween.TRANS_SINE)
	tw.tween_property(node, "rotation:z", base_rot - deg_to_rad(5.0), 1.5).set_trans(Tween.TRANS_SINE)

# BASEMENT: exposed pipes along the ceiling.
func _build_basement_pipes() -> void:
	var y := -3.2 + 2.85  # near ceiling
	var pipe_paths := [
		Vector3(ROOM * 1.2, y, ROOM * 0.4),
		Vector3(ROOM * 2.0, y + 0.05, ROOM * 0.4),
		Vector3(ROOM * 2.8, y, ROOM * 0.4),
		Vector3(ROOM * 3.6, y - 0.05, ROOM * 0.4),
	]
	for i in pipe_paths.size():
		var pipe := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.04
		cm.height = 3.5
		pipe.mesh = cm
		pipe.position = pipe_paths[i]
		pipe.rotation.z = deg_to_rad(90.0)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.35, 0.32, 0.28)
		m.metallic = 0.55
		m.roughness = 0.7
		pipe.material_override = m
		builder.add_child(pipe)

# ------------------------------------------------------------------------------
# WINDOW BACKDROPS — distant house silhouettes, moon, trees, rain.
# Each window is a hole in a north/south wall; we float a small flat mesh
# on the OUTSIDE of the wall at the window's position so the player sees
# something through the gap.
# ------------------------------------------------------------------------------
func _place_window_backdrops() -> void:
	# Window positions approximate where place_wall() segments leave a gap, or
	# in the middle of solid walls (the wall is a closed box; we just stick
	# the backdrop slightly outside the wall surface).
	# North wall of the entry hall + dining room.
	var window_z := -0.02  # just outside the north exterior wall (z=0)
	var window_y := 1.6    # mid-height window
	# Two windows: one in entry, one in dining.
	_build_window_backdrop(Vector3(ROOM * 1.5, window_y, window_z), "north_entry")
	_build_window_backdrop(Vector3(ROOM * 4.5, window_y, window_z), "north_dining")
	# Living room + kitchen south wall (z = ROOM*2).
	_build_window_backdrop(Vector3(ROOM * 1.5, window_y, ROOM * 2 + 0.02), "south_living")
	_build_window_backdrop(Vector3(ROOM * 4.5, window_y, ROOM * 2 + 0.02), "south_kitchen")
	# Upstairs bedrooms: same y in upstairs world coords (y_base = 3.2).
	_build_window_backdrop(Vector3(ROOM * 1.5, 3.2 + 1.6, window_z), "north_bedroom")
	_build_window_backdrop(Vector3(ROOM * 4.5, 3.2 + 1.6, window_z), "north_grandma")
	# Bathroom: west wall (x=0), single small window.
	_build_window_backdrop(Vector3(-0.02, window_y, ROOM * 0.8), "west_bathroom", deg_to_rad(90.0))
	# A particle-based "rain" overlay that starts ~30 min into the night and
	# floats in front of the windows.
	_build_window_rain()

func _build_window_backdrop(pos: Vector3, name: String, rot_y: float = 0.0) -> void:
	# Backdrop = a flat plane (1.2m x 1m) facing into the room, with a
	# procedural ColorRect-style gradient: dark sky, distant house silhouettes,
	# a moon (or pale hint of one) visible.
	var root := Node3D.new()
	root.name = "WindowBackdrop_" + name
	root.add_to_group("window")
	root.position = pos
	root.rotation.y = rot_y
	builder.add_child(root)
	# Outer dark sky quad (large, far) — glass-transparent so player sees outside darkness.
	var sky := MeshInstance3D.new()
	var sm := QuadMesh.new()
	sm.size = Vector2(8.0, 5.0)
	sky.mesh = sm
	sky.position = Vector3(0, 0, -0.4)
	var sky_mat := StandardMaterial3D.new()
	sky_mat.albedo_color = Color(0.04, 0.05, 0.10, 0.55)
	sky_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sky_mat.depth_draw = 1
	sky.material_override = sky_mat
	root.add_child(sky)
	# Distant tree silhouettes — two tall dark quads.
	for i in 2:
		var tree := MeshInstance3D.new()
		var tm := QuadMesh.new()
		var h: float = randf_range(1.2, 1.8)
		tm.size = Vector2(0.6, h)
		tree.mesh = tm
		tree.position = Vector3(-1.5 + i * 2.0 + randf_range(-0.2, 0.2), -0.5 + h * 0.5, -0.3)
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.02, 0.03, 0.04, 0.6)
		tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tree.material_override = tmat
		root.add_child(tree)
	# Distant house silhouette (a small dark block).
	var h2 := MeshInstance3D.new()
	var hm := QuadMesh.new()
	hm.size = Vector2(0.9, 0.5)
	h2.mesh = hm
	h2.position = Vector3(0.0, -0.2, -0.35)
	var h2mat := StandardMaterial3D.new()
	h2mat.albedo_color = Color(0.01, 0.01, 0.02, 0.5)
	h2mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	h2mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	h2.material_override = h2mat
	root.add_child(h2)
	h2.position = Vector3(0.8, -0.8, -0.32)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.03, 0.04, 0.06)
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	h2.material_override = hmat
	root.add_child(h2)
	# Moon: a small pale disc. Visible at 2:13 AM (= ~2.25h into night, well
	# past the start), but we draw it always at low brightness.
	var moon := MeshInstance3D.new()
	var mm := QuadMesh.new()
	mm.size = Vector2(0.18, 0.18)
	moon.mesh = mm
	moon.position = Vector3(-0.6, 0.8, -0.31)
	var moon_mat := StandardMaterial3D.new()
	moon_mat.albedo_color = Color(0.85, 0.85, 0.75, 0.85)
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	moon.material_override = moon_mat
	root.add_child(moon)
	# Real wooden window model (WindowWood.glb) mounted on the wall.
	var wbody: Node3D = builder.place_sized_prop(GEOM_DIR + "WindowWood.glb", pos + Vector3(0, -0.5, 0.04), 1.1, "WindowWood_" + name, rot_y)
	# Apply glass material to the window mesh for transparency.
	if wbody != null:
		for c in wbody.get_children():
			if c is MeshInstance3D:
				var gm := load("res://assets/materials/glass_window.tres") as StandardMaterial3D
				if gm != null:
					c.material_override = gm

func _build_window_rain() -> void:
	return

var _rain_emitter: GPUParticles3D = null

# ------------------------------------------------------------------------------
# INTERACTIVE PROPS (PROP LEAD) — 15 small StaticBody3D + Interactable combos.
# Each one extends Interactable (so the player's raycast targets it) and has
# a custom behavior. Positions match the existing room layout in
# _place_furniture: entry hall = ROOM..ROOM*3, dining = ROOM*3..ROOM*5,
# kitchen = ROOM*3..ROOM*5 + south, bathroom = 0..ROOM west, bedroom and
# grandma's room upstairs at y = 3.2.
# ------------------------------------------------------------------------------
## Places every interactable prop. Each prop script compiles on first load
## (~60 ms each, measured), so doing all 31 in one frame cost 1.6 s of physics
## time at spawn. Placement order is unchanged; one stage runs per frame so the
## same work lands across the spawn fade instead of a single hitch.
const INTERACTIVE_PROP_STAGES: Array[StringName] = [
	&"_place_prop_light_switch", &"_place_prop_thermostat", &"_place_prop_doorbell",
	&"_place_prop_rotary_phone", &"_place_prop_radio", &"_place_prop_book",
	&"_place_prop_pen", &"_place_prop_window", &"_place_prop_faucet",
	&"_place_prop_grandma_mirror", &"_place_prop_photo_album", &"_place_prop_music_box",
	&"_place_prop_locked_drawer", &"_place_prop_coffee_cup", &"_place_prop_pillow",
	# INTERACTABLE VARIETY LEAD — lantern + watch + compass + map + phone book on
	# the entry hall side table; a match on the kitchen counter; a bowl of soup on
	# the dining table; an old newspaper behind the kitchen toaster. Each script
	# handles its own behavior (overlay / held light / warming mechanic). See
	# scripts/interactables/{lantern,match,compass,watch,map,phone_book,
	# bowl_of_soup,old_newspaper}.gd.
	&"_place_prop_lantern", &"_place_prop_match", &"_place_prop_compass",
	&"_place_prop_watch", &"_place_prop_map", &"_place_prop_phone_book",
	&"_place_prop_bowl_of_soup", &"_place_prop_old_newspaper",
	# FURNITURE INTERACTION LEAD — interactive furniture props layered on top of
	# the existing furniture. These are small StaticBody3D colliders + a tiny
	# visible mesh so the player can find and walk up to each one; the heavy
	# visuals come from the existing GLB props already placed in
	# _place_furniture().
	&"_place_prop_dining_table", &"_place_prop_couch", &"_place_prop_bed",
	&"_place_prop_bathtub", &"_place_prop_toilet", &"_place_prop_sink",
	&"_place_prop_stove", &"_place_prop_tv_remote", &"_place_prop_bookshelf",
	&"_place_prop_front_door_knocker",
]

func _place_interactive_props() -> void:
	# One stage per frame: a cold interactable script load compiles ~60 ms and
	# that cost cannot be split, so yielding after each stage keeps every frame
	# at roughly one compile instead of stacking 31 of them into one 1.6 s hitch.
	# The whole pass lands inside the spawn fade, so the player sees none of it.
	for stage in INTERACTIVE_PROP_STAGES:
		call(stage)
		await get_tree().process_frame


# Helper: build an invisible StaticBody3D interactable with collision layer 8.
# No fake procedural boxes or floating labels — the real GLB models provide 3D visuals.
func _make_prop(pos: Vector3, script_path: String, mesh_size: Vector3, _mesh_color: Color, _label_text: String, prop_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = prop_name
	body.position = pos
	body.set_script(load(script_path))
	body.collision_layer = 8
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = mesh_size
	col.shape = box
	col.position = Vector3(0, mesh_size.y * 0.5, 0)
	body.add_child(col)
	builder.add_child(body)
	return body

# 1. Light switch — entry hall, on the east wall of the side-table nook.
func _place_prop_light_switch() -> void:
	var pos := Vector3(ROOM * 1.8, 1.4, 0.18)
	_make_prop(pos, "res://scripts/interactables/light_switch.gd",
		Vector3(0.10, 0.18, 0.04), Color(0.92, 0.88, 0.78), "switch", "PropLightSwitch")

# 2. Thermostat — entry hall, on the wall next to the switch.
func _place_prop_thermostat() -> void:
	var pos := Vector3(ROOM * 1.8, 1.1, 0.18)
	_make_prop(pos, "res://scripts/interactables/thermostat.gd",
		Vector3(0.18, 0.14, 0.04), Color(0.85, 0.85, 0.80), "55°F", "PropThermostat")

# 3. Doorbell — front door, just outside the entry hall (z slightly north).
func _place_prop_doorbell() -> void:
	var pos := Vector3(ROOM * 1.5, 1.4, 0.05)
	_make_prop(pos, "res://scripts/interactables/doorbell.gd",
		Vector3(0.08, 0.08, 0.04), Color(0.20, 0.18, 0.16), "RING", "PropDoorbell")

# 4. Rotary phone — entry hall side table (table at (4.5, 0, 1.8)).
func _place_prop_rotary_phone() -> void:
	var pos := Vector3(4.5, 0.88, 1.8)
	_make_prop(pos, "res://scripts/interactables/rotary_phone.gd",
		Vector3(0.18, 0.12, 0.18), Color(0.10, 0.08, 0.06), "phone", "PropRotaryPhone")

# 5. Radio — kitchen counter (counter at (18, 0, 6.8)).
func _place_prop_radio() -> void:
	var pos := Vector3(ROOM * 4.3, 0.95, ROOM * 1.65)
	_make_prop(pos, "res://scripts/interactables/radio.gd",
		Vector3(0.22, 0.10, 0.08), Color(0.55, 0.42, 0.30), "radio", "PropRadio")

# 6. Book — bedroom bookshelf (bookshelf at (10.5, 3.2, 0.5)).
func _place_prop_book() -> void:
	var pos := Vector3(ROOM * 2.6, 3.2 + 1.4, ROOM * 0.15)
	_make_prop(pos, "res://scripts/interactables/book.gd",
		Vector3(0.16, 0.22, 0.06), Color(0.20, 0.14, 0.10), "diary", "PropBook")

# 7. Pen — dining table (table at (16, 0.75, 2)).
func _place_prop_pen() -> void:
	var pos := Vector3(ROOM * 4.0, 0.755, ROOM * 0.45)
	_make_prop(pos, "res://scripts/interactables/pen.gd",
		Vector3(0.02, 0.02, 0.16), Color(0.05, 0.05, 0.10), "", "PropPen")

# 8. Window — bedroom north wall (existing window backdrop at (6, 4.8, 0)).
#    Place the prop a hair inside the wall so the raycast finds it.
func _place_prop_window() -> void:
	var pos := Vector3(ROOM * 1.5, 3.2 + 1.6, 0.15)
	_make_prop(pos, "res://scripts/interactables/window.gd",
		Vector3(0.9, 0.7, 0.04), Color(0.18, 0.24, 0.32), "window", "PropWindow")

# 9. Faucet — bathroom sink (sink at (2, 0, 1.2)).
func _place_prop_faucet() -> void:
	var pos := Vector3(ROOM * 0.5, 0.85, ROOM * 0.3)
	_make_prop(pos, "res://scripts/interactables/faucet.gd",
		Vector3(0.10, 0.12, 0.10), Color(0.75, 0.72, 0.68), "tap", "PropFaucet")

# 10. Grandma mirror — east wall of grandma's room (above the dresser).
func _place_prop_grandma_mirror() -> void:
	var pos := Vector3(ROOM * 4.85, 3.2 + 1.4, ROOM * 0.18)
	_make_prop(pos, "res://scripts/interactables/grandma_mirror.gd",
		Vector3(0.5, 0.6, 0.04), Color(0.20, 0.22, 0.28), "mirror", "PropGrandmaMirror")

# 11. Photo album — dining table.
func _place_prop_photo_album() -> void:
	var pos := Vector3(ROOM * 4.1, 0.755, ROOM * 0.6)
	_make_prop(pos, "res://scripts/interactables/photo_album.gd",
		Vector3(0.24, 0.04, 0.30), Color(0.32, 0.20, 0.16), "album", "PropPhotoAlbum")

# 12. Music box — grandma's small table (table at (17, 3.2, 2)).
func _place_prop_music_box() -> void:
	var pos := Vector3(ROOM * 4.25, 3.2 + 0.55, ROOM * 0.5)
	_make_prop(pos, "res://scripts/interactables/music_box_interact.gd",
		Vector3(0.14, 0.08, 0.10), Color(0.55, 0.42, 0.30), "music box", "PropMusicBox")

# 13. Locked drawer — kitchen counter (counter at (18, 0, 6.8)).
func _place_prop_locked_drawer() -> void:
	var pos := Vector3(ROOM * 4.55, 0.55, ROOM * 1.7)
	_make_prop(pos, "res://scripts/interactables/locked_drawer.gd",
		Vector3(0.5, 0.10, 0.55), Color(0.32, 0.22, 0.16), "drawer", "PropLockedDrawer")

# 14. Coffee cup — dining table.
func _place_prop_coffee_cup() -> void:
	var pos := Vector3(ROOM * 3.95, 0.755, ROOM * 0.5)
	_make_prop(pos, "res://scripts/interactables/coffee_cup.gd",
		Vector3(0.06, 0.07, 0.06), Color(0.85, 0.83, 0.78), "cup", "PropCoffeeCup")

# 15. Pillow — bedroom bed (bed at (6, 3.2, 2)).
func _place_prop_pillow() -> void:
	var pos := Vector3(ROOM * 1.5, 3.2 + 0.32, ROOM * 0.25)
	_make_prop(pos, "res://scripts/interactables/pillow.gd",
		Vector3(0.40, 0.10, 0.30), Color(0.85, 0.80, 0.70), "pillow", "PropPillow")

# ------------------------------------------------------------------------------
# INTERACTABLE VARIETY LEAD — 8 new interactable types (house_builder.gd
# placement). Each function is intentionally minimal: it just _make_prop()
# the prop at a sensible room location; the script file under
# scripts/interactables/ owns all the runtime behavior (overlay, held light,
# warming, etc.).
# ------------------------------------------------------------------------------

# 16. Lantern — small brass oil lamp on the entry hall side table (table at
# (4.5, 0, 1.8)).
func _place_prop_lantern() -> void:
	var pos := Vector3(4.5, 0.88, 1.55)
	_make_prop(pos, "res://scripts/interactables/lantern.gd",
		Vector3(0.08, 0.16, 0.08), Color(0.55, 0.42, 0.18), "lamp", "PropLantern")

# 17. Match — matchbox on the kitchen counter (counter at (18, 0, 6.8)).
func _place_prop_match() -> void:
	var pos := Vector3(ROOM * 4.4, 0.95, ROOM * 1.55)
	_make_prop(pos, "res://scripts/interactables/match.gd",
		Vector3(0.10, 0.04, 0.14), Color(0.85, 0.60, 0.20), "matches", "PropMatch")

# 18. Compass — on the entry hall side table, beside the rotary phone.
func _place_prop_compass() -> void:
	var pos := Vector3(4.5, 0.88, 1.70)
	_make_prop(pos, "res://scripts/interactables/compass.gd",
		Vector3(0.08, 0.04, 0.08), Color(0.55, 0.42, 0.20), "compass", "PropCompass")

# 19. Watch (Arham's old watch) — on the entry hall side table.
func _place_prop_watch() -> void:
	var pos := Vector3(4.5, 0.88, 1.92)
	_make_prop(pos, "res://scripts/interactables/watch.gd",
		Vector3(0.08, 0.08, 0.08), Color(0.18, 0.14, 0.10), "watch", "PropWatch")

# 20. Map — on the entry hall side table.
func _place_prop_map() -> void:
	var pos := Vector3(4.5, 0.88, 2.05)
	_make_prop(pos, "res://scripts/interactables/map.gd",
		Vector3(0.24, 0.02, 0.20), Color(0.65, 0.55, 0.40), "map", "PropMap")

# 21. Phone book — 1987 directory, on the entry hall side table.
func _place_prop_phone_book() -> void:
	var pos := Vector3(4.5, 0.88, 2.18)
	_make_prop(pos, "res://scripts/interactables/phone_book.gd",
		Vector3(0.20, 0.06, 0.30), Color(0.50, 0.30, 0.20), "phone book", "PropPhoneBook")

# 22. Bowl of soup — on the dining table (table at (16, 0, 2)). Cold but
# proximity-warms.
func _place_prop_bowl_of_soup() -> void:
	var pos := Vector3(ROOM * 4.05, 0.755, ROOM * 0.55)
	_make_prop(pos, "res://scripts/interactables/bowl_of_soup.gd",
		Vector3(0.14, 0.05, 0.14), Color(0.55, 0.45, 0.30), "soup", "PropBowlOfSoup")

# 23. Old newspaper (1987) — tucked behind the toaster on the kitchen
# counter.
func _place_prop_old_newspaper() -> void:
	var pos := Vector3(ROOM * 4.45, 0.93, ROOM * 1.65)
	_make_prop(pos, "res://scripts/interactables/old_newspaper.gd",
		Vector3(0.30, 0.02, 0.36), Color(0.85, 0.80, 0.70), "newspaper", "PropOldNewspaper")

# ==============================================================================
# FURNITURE INTERACTION LEAD — 10 existing furniture props made interactive.
# We attach small Interactable scripts to props already placed by
# _place_furniture() so the player has small, beat-sized interactions with
# the house. Positions mirror the furniture-placement above; we deliberately
# keep colliders small so the player has to walk up to each one.
# ==============================================================================

# 1. Dining table (sized GLB at (16, 0, 2)). Plates-rattle script.
func _place_prop_dining_table() -> void:
	var pos := Vector3(ROOM * 4.0, 0.75, ROOM * 0.5)
	_make_interactive_prop(pos, "res://scripts/interactables/dining_table.gd",
		Vector3(1.2, 0.04, 0.7), Color(0.85, 0.78, 0.65), "PropDiningTable")

# 2. Couch (sized GLB at (6, 0, 6), facing north via PI). Sit-and-rest script.
func _place_prop_couch() -> void:
	var pos := Vector3(ROOM * 1.5, 0.4, ROOM * 1.5)
	_make_interactive_prop(pos, "res://scripts/interactables/couch.gd",
		Vector3(1.8, 0.6, 0.9), Color(0.45, 0.18, 0.15), "PropCouch")

# 3. Bed upstairs (sized GLB at (6, 3.2, 2), PI rotation). Sleep + 30s dream.
func _place_prop_bed() -> void:
	var pos := Vector3(ROOM * 1.5, 3.2 + 0.30, ROOM * 0.5)
	_make_interactive_prop(pos, "res://scripts/interactables/bed.gd",
		Vector3(1.4, 0.4, 1.8), Color(0.78, 0.72, 0.62), "PropBed")

# 4. Bathtub (sized GLB at (2, 0, 7), no rotation).
func _place_prop_bathtub() -> void:
	var pos := Vector3(ROOM * 0.5, 0.45, ROOM * 1.75)
	_make_interactive_prop(pos, "res://scripts/interactables/bathtub.gd",
		Vector3(1.5, 0.7, 0.7), Color(0.85, 0.85, 0.88), "PropBathtub")

# 5. Toilet (sized GLB at (2, 0, 5.2), PI).
func _place_prop_toilet() -> void:
	var pos := Vector3(ROOM * 0.5, 0.30, ROOM * 1.3)
	_make_interactive_prop(pos, "res://scripts/interactables/toilet.gd",
		Vector3(0.5, 0.5, 0.5), Color(0.92, 0.90, 0.88), "PropToilet")

# 6. Bathroom sink (sized GLB at (2, 0, 1.2), PI). Wash 5s.
func _place_prop_sink() -> void:
	var pos := Vector3(ROOM * 0.5, 0.70, ROOM * 0.3)
	_make_interactive_prop(pos, "res://scripts/interactables/sink.gd",
		Vector3(0.7, 0.5, 0.5), Color(0.80, 0.82, 0.86), "PropSink")

# 7. Stove — kitchen counter (counter GLB at (18, 0, 6.8)). Turn-on burner.
func _place_prop_stove() -> void:
	var pos := Vector3(ROOM * 4.3, 0.85, ROOM * 1.7)
	_make_interactive_prop(pos, "res://scripts/interactables/stove.gd",
		Vector3(0.7, 0.8, 0.6), Color(0.55, 0.50, 0.45), "PropStove")

# 8. TV — already placed by the TVStandProp/RetroTVProp cluster. We add a
# small "channel changer" Interactable in front of the TV that forwards
# presses to the existing TV's change_channel(). The TV itself already has
# the "turn off" pathway.
func _place_prop_tv_remote() -> void:
	var pos := Vector3(ROOM * 1.5, 0.4, ROOM * 1.85)
	_make_interactive_prop(pos, "res://scripts/interactables/tv_remote.gd",
		Vector3(0.12, 0.04, 0.06), Color(0.18, 0.12, 0.08), "PropTvRemote")

# 9. Bookshelf upstairs (sized GLB at (10.5, 3.2, 0.5), PI). Search-lore.
func _place_prop_bookshelf() -> void:
	var pos := Vector3(ROOM * 2.6, 3.2 + 0.7, ROOM * 0.15)
	_make_interactive_prop(pos, "res://scripts/interactables/bookshelf.gd",
		Vector3(1.2, 1.4, 0.3), Color(0.30, 0.20, 0.14), "PropBookshelf")

# 10. Front door — the existing front_door + knocking_door scripts own the
# big flow; this Interactable is a thin "knocker" that lets the player
# trigger the new door-knock pathway (three bounces + text) without going
# through the cutscenes (knocking_door handles the Act 4 sequence).
func _place_prop_front_door_knocker() -> void:
	var pos := Vector3(ROOM * 1.4, 1.3, 0.25)
	_make_interactive_prop(pos, "res://scripts/interactables/door_knocker.gd",
		Vector3(0.10, 0.10, 0.04), Color(0.55, 0.45, 0.30), "PropFrontDoorKnocker")

# Helper: a lightweight StaticBody3D with an Interactable-derived script + collision.
# Sits on layer 8 ("Interactables") so the player's raycast targets them.
# The real 3D visuals come directly from the GLB models placed in _place_furniture().
func _make_interactive_prop(pos: Vector3, script_path: String, mesh_size: Vector3,
		_mesh_color: Color, prop_name: String) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = prop_name
	body.position = pos
	body.set_script(load(script_path))
	body.collision_layer = 8
	body.collision_mask = 0
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = mesh_size
	col.shape = box
	col.position = Vector3(0, mesh_size.y * 0.5, 0)
	body.add_child(col)
	builder.add_child(body)
	return body

# --- Visual helpers (autoload-like, NOT autoloads) -------------------------

func _ensure_visual_helpers() -> void:
	# Add a LightArtist and CinematicCamera singleton-like child of the house
	# root. They each have their own _ready/_process; the LightArtist is what
	# "registers" the room lights so the per-frame breathing can happen.
	if LightArtist == null or not is_instance_valid(LightArtist):
		LightArtist = preload("res://scripts/visual/light_artist.gd").new()
		LightArtist.name = "LightArtist"
		get_parent().add_child.call_deferred(LightArtist)
		call_deferred("_register_lights_with_artist")
	if CinematicCamera == null or not is_instance_valid(CinematicCamera):
		CinematicCamera = preload("res://scripts/visual/cinematic_camera.gd").new()
		CinematicCamera.name = "CinematicCamera"
		get_parent().add_child.call_deferred(CinematicCamera)
	if Disturbances == null or not is_instance_valid(Disturbances):
		Disturbances = preload("res://scripts/visual/disturbances.gd").new()
		Disturbances.name = "Disturbances"
		get_parent().add_child.call_deferred(Disturbances)
	# MoreParticles disabled per user instruction (no floating particles)
	# if MoreParticles == null or not is_instance_valid(MoreParticles):
	# 	MoreParticles = preload("res://scripts/visual/more_particles.gd").new()
	# 	MoreParticles.name = "MoreParticles"
	# 	get_parent().add_child.call_deferred(MoreParticles)

func _register_lights_with_artist() -> void:
	if LightArtist == null:
		return
	for room_name in _room_lights.keys():
		LightArtist.call("enhance_room_lights", _room_lights[room_name], room_name)

# Tick the rain emitter every frame. Night advances at ~1 sec of real time
# per ~5 in-game minutes; we flip the rain on when the elapsed minutes exceed
# 30.
func _process(_delta: float) -> void:
	# Attach the visible flashlight cone exactly ONCE, as soon as the player
	# exists. Previously this ran a deferred call every single frame, which
	# did a full find_children("*", "SpotLight3D") scan per frame — a wasteful
	# per-frame cost that showed up in the profiler.
	if not _flashlight_cone_attached:
		_attach_flashlight_cone()
	if _rain_emitter == null:
		return
	if Night == null:
		return
	# Night.elapsed is the real-seconds counter (range 0..night_length_real
	# = 0..2700s = 45min). Rain kicks in once we're 30 minutes into the
	# real-time night (~1800s) — measured off Night.elapsed directly so the
	# player sees rain before they reach Act 4.
	var t: float = float(Night.elapsed)
	var want := t >= 1800.0
	if _rain_emitter.emitting != want:
		_rain_emitter.emitting = want
	# ATMOSPHERE FLAVOR LEAD: nudge the time-of-day color shift on the
	# global env / ambient lights. Cheap lerp from cold blue (2am) to
	# warmer pre-dawn (5am).
	_tick_atmosphere_tod(0.0)

func _attach_flashlight_cone() -> void:
	if _flashlight_cone_attached:
		return
	if Game == null or Game.player == null:
		return
	# The player controller owns the spotlight; find it via duck-typed lookup.
	var fl: SpotLight3D = null
	for child in Game.player.find_children("*", "SpotLight3D", true, false):
		fl = child
		break
	if fl == null:
		return
	if LightArtist:
		LightArtist.call("attach_flashlight_cone", fl)
	_flashlight_cone_attached = true

func _build_dust_emitter_for(_pos: Vector3) -> void:
	return

# ------------------------------------------------------------------------------
# FURNITURE (props placed in rooms)
# ------------------------------------------------------------------------------
func _place_furniture() -> void:
	# ENTRY HALL:
	# Clear entryway around the front door (x = 6.0).
	# Console table against the west wall (x = 4.5, z = 1.8) and foyer plant in corner (x = 4.5, z = 0.5).
	builder.place_sized_prop(PROPS_DIR + "plant.glb", Vector3(4.5, 0, 0.5), 1.5, "CoatRackProp", 0.0)
	builder.place_sized_prop(PROPS_DIR + "tableSmall2.glb", Vector3(4.5, 0, 1.8), 0.9, "SideTableProp", PI / 2.0)

	# DINING ROOM:
	# Centered wooden dining table with 4 chairs tucked neatly around it, plus sideboard on north wall.
	builder.place_sized_prop(PROPS_DIR + "table.glb", Vector3(16.0, 0, 2.0), 0.75, "DiningTableProp")
	builder.place_sized_prop(PROPS_DIR + "chair.glb", Vector3(15.2, 0, 1.3), 0.9, "DiningChair1", 0.0)
	builder.place_sized_prop(PROPS_DIR + "chair.glb", Vector3(16.8, 0, 1.3), 0.9, "DiningChair2", 0.0)
	builder.place_sized_prop(PROPS_DIR + "chair.glb", Vector3(15.2, 0, 2.7), 0.9, "DiningChair3", PI)
	builder.place_sized_prop(PROPS_DIR + "chair.glb", Vector3(16.8, 0, 2.7), 0.9, "DiningChair4", PI)
	builder.place_sized_prop(PROPS_DIR + "sideboard.glb", Vector3(16.0, 0, 0.4), 1.0, "DiningSideboardProp", 0.0)

	# KITCHEN:
	# Fridge along south wall, low cabinet counter along south wall.
	builder.place_sized_prop(PROPS_DIR + "fridge.glb", Vector3(13.5, 0, 7.2), 1.6, "FridgeProp", 0.0)
	builder.place_sized_prop(PROPS_DIR + "cabinetLow.glb", Vector3(15.6, 0, 7.2), 0.9, "CounterProp", 0.0)

	# LIVING ROOM:
	# Big retro couch facing south towards the TV entertainment center, with coffee table between them.
	builder.place_sized_prop(PROPS_DIR + "couchBig.glb", Vector3(6.0, 0, 4.8), 0.8, "SofaProp", 0.0)
	builder.place_sized_prop(PROPS_DIR + "tableSmall2.glb", Vector3(6.0, 0, 5.8), 0.5, "CoffeeTableProp", 0.0)
	builder.place_sized_prop(TV_DIR + "TV_Stand.glb", Vector3(6.0, 0, 7.3), 0.5, "TVStandProp", PI)
	builder.place_sized_prop(TV_DIR + "Retro_TV.glb", Vector3(6.0, 0.5, 7.3), 0.6, "RetroTVProp", PI)
	builder.place_sized_prop(TV_DIR + "VCR_Player.glb", Vector3(6.0, 0.45, 7.1), 0.2, "VCRPlayerProp", PI)
	builder.place_sized_prop(PROPS_DIR + "bookshelf.glb", Vector3(11.2, 0, 6.0), 1.8, "BookshelfProp", -PI / 2.0)

	# BATHROOM:
	# Sink on north/west wall, toilet along west wall, bathtub along south wall.
	builder.place_sized_prop(PROPS_DIR + "bathroomSink.glb", Vector3(2.0, 0, 1.2), 0.85, "SinkProp", PI / 2.0)
	builder.place_sized_prop(PROPS_DIR + "toilet.glb", Vector3(2.0, 0, 4.0), 0.7, "ToiletProp", PI / 2.0)
	builder.place_sized_prop(PROPS_DIR + "bathtub.glb", Vector3(2.0, 0, 7.0), 0.6, "BathtubProp", 0.0)

	# UPSTAIRS BEDROOM:
	# Bed against wall, bedside table, and bookshelf.
	builder.place_sized_prop(PROPS_DIR + "bed.glb", Vector3(6.0, 3.2, 2.0), 0.6, "BedProp", PI)
	builder.place_sized_prop(PROPS_DIR + "tableSmall.glb", Vector3(4.5, 3.2, 2.0), 0.5, "BedsideTableProp", 0.0)
	builder.place_sized_prop(PROPS_DIR + "bookshelf.glb", Vector3(10.5, 3.2, 0.5), 1.8, "UpstairsBookshelfProp", PI)

	# GRANDMA'S ROOM:
	# Sideboard dresser and small table for landline.
	builder.place_sized_prop(PROPS_DIR + "sideboard.glb", Vector3(13.5, 3.2, 0.5), 1.0, "DresserProp", PI)
	builder.place_sized_prop(PROPS_DIR + "tableSmall.glb", Vector3(17.0, 3.2, 2.0), 0.5, "GrandmaTableProp", 0.0)

	# BASEMENT:
	# Stored cardboard crates.
	builder.place_sized_prop(PROPS_DIR + "box.glb", Vector3(6.0, -3.2, 1.0), 0.6, "Crate1Prop")
	builder.place_sized_prop(PROPS_DIR + "box2.glb", Vector3(8.0, -3.2, 2.0), 0.6, "Crate2Prop")
	builder.place_sized_prop(PROPS_DIR + "box3.glb", Vector3(10.0, -3.2, 0.8), 0.6, "Crate3Prop")

# ------------------------------------------------------------------------------
# Hatch teleports: when the player steps into the upstairs or basement
# trigger zones, the hatch moves them. This is the cheapest correct way to
# connect two floors that the rest of the geometry doesn't physically open.
# ------------------------------------------------------------------------------
func _wire_hatch_teleports() -> void:
	var down_zone := get_tree().get_first_node_in_group("hatch_down")
	var up_zone := get_tree().get_first_node_in_group("hatch_up")
	if down_zone and down_zone is Area3D:
		(down_zone as Area3D).body_entered.connect(_on_hatch_down_entered)
	if up_zone and up_zone is Area3D:
		(up_zone as Area3D).body_entered.connect(_on_hatch_up_entered)
	var stairs_up := get_tree().get_first_node_in_group("stairs_up")
	var stairs_down := get_tree().get_first_node_in_group("stairs_down")
	if stairs_up and stairs_up is Area3D:
		(stairs_up as Area3D).body_entered.connect(_on_stairs_up_entered)
	if stairs_down and stairs_down is Area3D:
		(stairs_down as Area3D).body_entered.connect(_on_stairs_down_entered)

func _on_hatch_down_entered(body: Node) -> void:
	if body != Game.player:
		return
	body.global_position = Vector3(14.5, -3.0, 1.8)
	Game.show_message("The basement. The air is cold.", 2.0)

func _on_hatch_up_entered(body: Node) -> void:
	if body != Game.player:
		return
	body.global_position = Vector3(18.5, 0.2, 1.6)
	Game.show_message("Back on the ground floor.", 2.0)

func _on_stairs_up_entered(body: Node) -> void:
	if body != Game.player:
		return
	body.global_position = Vector3(8.5, 3.3, 1.8)
	Game.show_message("Upstairs — your old bedroom.", 2.0)

func _on_stairs_down_entered(body: Node) -> void:
	if body != Game.player:
		return
	body.global_position = Vector3(7.8, 0.2, 1.5)
	Game.show_message("Downstairs — entry hall.", 2.0)

# ------------------------------------------------------------------------------
# STORY DETAILS (story.md §5/§6 — pure scene dressing + marker groups).
# No logic here. Other scripts (audio, scare, etc.) look these up by group:
#   "ravi_bed", "guest_room_door", "music_box", "coal_room".
# ------------------------------------------------------------------------------
static var ravi_bed_pos: Vector3 = Vector3.ZERO

func _place_story_details() -> void:
	_build_ravi_room()
	_build_guest_room_door()
	_build_music_box()
	_build_coal_room()
	_build_aarav_bedroom_details()
	_build_grandma_room_details()
	_add_steam_markers()

# ------------------------------------------------------------------------------
# HIDDEN LORE (LORE EXPANSION LEAD)
# Each item is a small StaticBody3D + a Note/PhotoNegative interactable,
# placed in a location that requires exploration to find. They open the
# standard note overlay, which routes through DialogueDatabase (one entry
# per item, IDs prefixed "lore_"). Items:
#   lore_ravi_journal    — basement, under the coal pile
#   lore_grandma_letter  — grandma's room, behind the painting on the east wall
#   lore_police_report   — entry hall, inside a drawer
#   lore_photo_negative  — dining room, behind a picture frame
#   lore_call_log_48     — living room, wedged in a book on the bookshelf
# Some of these are partially occluded by props placed earlier; v1 keeps
# them directly accessible (the Game's raycast reaches them even when
# surrounded by furniture boxes) so the player still finds the lore
# without an item-gating puzzle.
# ------------------------------------------------------------------------------
func _place_hidden_lore() -> void:
	_build_lore_ravi_journal()
	_build_lore_grandma_letter()
	_build_lore_police_report()
	_build_lore_photo_negative()
	_build_lore_call_log_48()

# Helper: place a Note interactable at world position `pos` with text `text`.
# Returns the StaticBody3D so we can stick a visual mesh + collision on it.
# Note interactables live on physics layer 8 ("Interactables") so the player's
#    interact raycast targets them. The Interactable base sets this in _ready().
func _make_note(pos: Vector3, body_text: String, label: String = "Read",
		script_override: Script = null, visual_size: Vector3 = Vector3(0.2, 0.04, 0.3)) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.name = label.replace(" ", "")
	var note_script: Script = script_override if script_override != null else preload("res://scripts/interactables/note.gd")
	body.set_script(note_script)
	body.set("note_text", body_text)
	builder.add_child(body)
	var col_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = visual_size
	col_shape.shape = box
	body.add_child(col_shape)
	return body

# LORE #1 — Ravi's journal. Basement, under the coal pile.
# Coal room spans x = ROOM*4..ROOM*5 (16..20), z = 0..ROOM (0..4), at y = -3.2.
# Coal pile is at (ROOM*4.7, -3.2, ROOM*0.3); the journal sits just behind it,
# pressed against the east wall — tucked under the heap, not visible from the
# doorway at a glance.
func _build_lore_ravi_journal() -> void:
	var y := -3.2
	var journal_text: String = DialogueDatabase.DIALOGUE["lore_ravi_journal"]["text"]
	var body := _make_note(
		Vector3(ROOM * 4.85, y + 0.04, ROOM * 0.35),
		journal_text,
		"Read",
		null,
		Vector3(0.18, 0.06, 0.24)
	)
	body.name = "LoreRaviJournal"
	body.add_to_group("lore_ravi_journal")
	# Small leather-book visual (BoxMesh, dark brown).
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 0.05, 0.24)
	mesh.mesh = bm
	mesh.position = Vector3(0, -0.01, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.18, 0.10, 0.06)
	mat.roughness = 0.95
	mesh.material_override = mat
	body.add_child(mesh)

# LORE #2 — Grandma's last letter. Grandma's room, behind a painting on the
# east wall. Grandma's room occupies x = ROOM*3..ROOM*5 (12..20), z = 0..ROOM
# (0..4), at y_floor = 3.2. The east interior wall is at x = ROOM*5 = 20. We
# place the painting + letter just inside that wall (x ~= 19.7), so the
# player has to look behind the canvas.
func _build_lore_grandma_letter() -> void:
	var y := 3.2
	var letter_text: String = DialogueDatabase.DIALOGUE["lore_grandma_letter"]["text"]
	var letter_pos := Vector3(ROOM * 4.85, y + 1.55, ROOM * 0.7)
	var body := _make_note(
		letter_pos,
		letter_text,
		"Read",
		null,
		Vector3(0.22, 0.02, 0.30)
	)
	body.name = "LoreGrandmaLetter"
	body.add_to_group("lore_grandma_letter")

# LORE #3 — Police report. Entry hall, on the west-wall side table (4.5, 0.88, 1.8).
func _build_lore_police_report() -> void:
	var report_text: String = DialogueDatabase.DIALOGUE["lore_police_report"]["text"]
	var report_pos := Vector3(4.5, 0.88, 1.45)
	var body := _make_note(
		report_pos,
		report_text,
		"Read",
		null,
		Vector3(0.24, 0.02, 0.34)
	)
	body.name = "LorePoliceReport"
	body.add_to_group("lore_police_report")

# LORE #4 — Photo negative. Dining room sideboard.
func _build_lore_photo_negative() -> void:
	var neg_text: String = DialogueDatabase.DIALOGUE["lore_photo_negative"]["text"]
	var neg_pos := Vector3(16.0, 1.0, 0.4)
	var body := _make_note(
		neg_pos,
		neg_text,
		"Examine",
		preload("res://scripts/lore/photo_negative.gd"),
		Vector3(0.18, 0.02, 0.24)
	)
	body.name = "LorePhotoNegative"
	body.add_to_group("lore_photo_negative")

# LORE #5 — The 48th call. Living room, in the book on the bookshelf.
func _build_lore_call_log_48() -> void:
	var log_text: String = DialogueDatabase.DIALOGUE["lore_call_log_48"]["text"]
	var log_pos := Vector3(11.2, 0.9, 6.0)
	var body := _make_note(
		log_pos,
		log_text,
		"Read",
		null,
		Vector3(0.14, 0.08, 0.14)
	)
	body.name = "LoreCallLog48"
	body.add_to_group("lore_call_log_48")

# ==============================================================================
# HIDDEN DETAIL LEAD — 5 extra hidden details sprinkled through the house.
# These are pure flavour / worldbuilding: only the photo and the diary are
# actually interactable (they reuse the standard note script). The coin is a
# pickup-style Interactable on the Interactables layer. The blood stain and
# the MAMA drawing are purely visual mesh dressing — they reward looking, not
# pressing E.
#
#   #1 Coin behind a brick        — entry hall, behind a loose brick
#   #2 Wedding photo              — grandma's dresser, hidden under other photos
#   #3 Diary entry (Ravi)         — Ravi's room, under a floorboard
#   #4 Blood stain                — basement, behind the shelf (Ravi's nook area)
#   #5 Child's "MAMA" drawing     — bathroom east wall, ~child height
# ==============================================================================
func _place_hidden_details() -> void:
	_build_detail_coin_behind_brick()
	_build_detail_wedding_photo()
	_build_detail_ravi_diary_floorboard()
	_build_detail_basement_blood_stain()
	_build_detail_bathroom_mama_drawing()

# ------------------------------------------------------------------------------
# #1 — Coin behind a brick.
# The north exterior wall of the entry hall runs from x=ROOM (4) to x=ROOM*3
# (12) at z = 0. A "loose" brick is a small dark box set slightly proud of
# the wall (~0.04m out), at roughly eye level (~1.55m). Behind the brick we
# hide a coin — a thin brass disc on the Interactables layer that opens the
# standard pickup prompt. The disc sits a few cm INTO the wall so the player
# has to nudge the brick (visually) to see it; the pickup collider extends a
# little outward so it's still findable.
# ------------------------------------------------------------------------------
func _build_detail_coin_behind_brick() -> void:
	var wall_z := 0.0  # the north exterior wall is at z = 0
	var brick_x := ROOM * 2.55  # 10.2m — somewhere along the entry-hall wall
	var brick_y := 1.55        # ~eye level
	# The "loose" brick: a single BoxMesh painted a slightly different colour
	# and pushed ~0.04m out from the wall so the player can see the seam.
	var brick := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.20, 0.10, 0.10)
	brick.mesh = bm
	brick.position = Vector3(brick_x, brick_y, wall_z - 0.04)  # jutting toward the room
	var brick_mat := StandardMaterial3D.new()
	brick_mat.albedo_color = Color(0.42, 0.30, 0.24)  # warm terracotta
	brick_mat.roughness = 0.95
	brick.material_override = brick_mat
	builder.add_child(brick)
	# Surround it with 8 "normal" bricks (slightly recessed, paler) so the
	# single loose one reads as a single anomaly.
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var offsets := [
		Vector2(-0.22,  0.0), Vector2( 0.22,  0.0),
		Vector2(-0.22,  0.12), Vector2( 0.22,  0.12),
		Vector2(-0.22, -0.12), Vector2( 0.22, -0.12),
		Vector2( 0.0,  0.24), Vector2( 0.0, -0.24),
	]
	for off in offsets:
		var b := MeshInstance3D.new()
		var m := BoxMesh.new()
		m.size = Vector3(0.20, 0.10, 0.08)
		b.mesh = m
		b.position = Vector3(brick_x + off.x, brick_y + off.y, wall_z - 0.01)
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.52, 0.40, 0.32).lerp(Color(0.5, 0.45, 0.4), rng.randf() * 0.4)
		mt.roughness = 0.95
		b.material_override = mt
		builder.add_child(b)
	# The coin itself: a thin brass disc set behind the brick (so the player
	# "finds" it by looking at the gap). A small StaticBody3D on the
	# Interactables layer (8) with a CoinBox / pickup-item style script.
	# We just reuse note.gd so the existing note-overlay pipeline works —
	# it gives a single screen of flavour text about whose coin it was.
	var coin_text: String = "A 1972 one-rupee coin. The face on the obverse has worn smooth from handling. On the back, in fine engraving, a peacock. Someone carried this a long time before they hid it in this wall."
	var coin_body := _make_note(
		Vector3(brick_x, brick_y, wall_z - 0.18),
		coin_text,
		"Take coin",
		null,
		Vector3(0.06, 0.012, 0.06)
	)
	coin_body.name = "DetailCoinBehindBrick"
	coin_body.add_to_group("hidden_detail_coin")
	# The disc visual: a small flat cylinder (brass).
	var coin_mesh := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.025
	cm.bottom_radius = 0.025
	cm.height = 0.005
	coin_mesh.mesh = cm
	coin_mesh.position = Vector3(0, 0, 0)
	coin_mesh.rotation.z = deg_to_rad(90.0)
	var cmt := StandardMaterial3D.new()
	cmt.albedo_color = Color(0.78, 0.62, 0.22)  # brass
	cmt.metallic = 0.85
	cmt.roughness = 0.35
	coin_mesh.material_override = cmt
	coin_body.add_child(coin_mesh)
	# A small "facing" rim on the coin (a slightly larger torus, just visual).
	var rim := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.027
	rm.bottom_radius = 0.027
	rm.height = 0.004
	rim.mesh = rm
	rim.rotation.z = deg_to_rad(90.0)
	var rmt := StandardMaterial3D.new()
	rmt.albedo_color = Color(0.55, 0.42, 0.14)
	rmt.metallic = 0.7
	rim.material_override = rmt
	coin_body.add_child(rim)

# ------------------------------------------------------------------------------
# #2 — Wedding photo in grandma's drawer.
# The grandma's-room dresser (DresserProp) sits at (13.5, 3.2, 0.5). The two
# GrandmaPhoto frames are placed on top of the dresser at
#   photo_a = (ROOM*3.3, 3.2+0.7, ROOM*0.15) = (13.2, 3.9, 0.6)
#   photo_b = (ROOM*3.4, 3.2+0.7, ROOM*0.15) = (13.6, 3.9, 0.6)
# We wedge a third, older wedding photo UNDER those two — lower z, lower y,
# pressed against the dresser face. Interactable: opens the
# lore_ravi_wedding_never_happened entry (which already exists in
# DialogueDatabase) so the player connects the "third chair" lore with a
# physical artefact.
# ------------------------------------------------------------------------------
func _build_detail_wedding_photo() -> void:
	var y_floor := 3.2
	# Tucked between the back of the existing frames and the dresser top,
	# almost hidden. Lower z (closer to the wall) + slightly lower y so it
	# peeks out only from above.
	var photo_pos := Vector3(ROOM * 3.35, y_floor + 0.55, ROOM * 0.07)
	# Fallback text in case the DialogueDatabase autoload isn't loaded (e.g.
	# during headless verification when an upstream autoload fails). The
	# fallback still communicates the detail's story.
	var wedding_text: String = ""
	if DialogueDatabase.DIALOGUE.has("lore_ravi_wedding_never_happened"):
		wedding_text = DialogueDatabase.DIALOGUE["lore_ravi_wedding_never_happened"]["text"]
	else:
		wedding_text = "(A wedding photo, undated. On the back, in two different hands: 'M.' and 'P.' and 'do not come.' The bride is not smiling. The groom is looking over her shoulder. There is a third chair in the frame. There is someone in the third chair. You cannot make out the face. The face is looking at the bride. The bride is not looking at the groom. The bride is looking at the camera. The bride is looking at you.)"
	var body := _make_note(
		photo_pos,
		wedding_text,
		"Examine",
		preload("res://scripts/lore/photo_negative.gd"),
		Vector3(0.20, 0.005, 0.26)
	)
	body.name = "DetailWeddingPhoto"
	body.add_to_group("hidden_detail_wedding_photo")
	# Wedding photo visual: a polaroid-style frame (off-white border,
	# faded silver-halide look in the centre).
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.20, 0.005, 0.26)
	mesh.mesh = bm
	mesh.position = Vector3(0, 0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.78, 0.72, 0.62)  # off-white border
	mat.roughness = 0.95
	mesh.material_override = mat
	body.add_child(mesh)
	# The image area (a smaller darker box on top, suggesting a print).
	var img := MeshInstance3D.new()
	var im := BoxMesh.new()
	im.size = Vector3(0.16, 0.004, 0.20)
	img.mesh = im
	img.position = Vector3(0, 0.003, 0.0)
	var imat := StandardMaterial3D.new()
	imat.albedo_color = Color(0.55, 0.50, 0.45)  # aged silver print
	imat.roughness = 0.9
	img.material_override = imat
	body.add_child(img)
	# A tiny label so the player reads it as "the wedding photo, 1992".
	var cap := Label3D.new()
	cap.text = "amma & abbu — 1992"
	cap.font_size = 12
	cap.modulate = Color(0.5, 0.45, 0.40)
	cap.outline_modulate = Color(0, 0, 0, 1)
	cap.outline_size = 2
	cap.pixel_size = 0.0008
	cap.position = Vector3(0, 0.012, 0.10)
	cap.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	cap.double_sided = true
	body.add_child(cap)
	# Two more existing-looking frames "on top" of the wedding photo, so the
	# player has to lift them (visually) to spot it. We re-create the same
	# frames with a slight overlap so the wedding photo is the "hidden" one.
	var cover_a := MeshInstance3D.new()
	var ca := BoxMesh.new()
	ca.size = Vector3(0.18, 0.02, 0.22)
	cover_a.mesh = ca
	cover_a.position = Vector3(-0.04, 0.015, 0.0)
	var cam := StandardMaterial3D.new()
	cam.albedo_color = Color(0.32, 0.22, 0.16)
	cam.roughness = 0.9
	cover_a.material_override = cam
	body.add_child(cover_a)
	var cover_b := MeshInstance3D.new()
	var cb := BoxMesh.new()
	cb.size = Vector3(0.18, 0.02, 0.22)
	cover_b.mesh = cb
	cover_b.position = Vector3(0.05, 0.018, 0.0)
	cover_b.rotation.y = deg_to_rad(-8.0)
	var cbm := StandardMaterial3D.new()
	cbm.albedo_color = Color(0.28, 0.20, 0.14)
	cbm.roughness = 0.9
	cover_b.material_override = cbm
	body.add_child(cover_b)

# ------------------------------------------------------------------------------
# #3 — Diary entry under a floorboard in Ravi's room.
# Ravi's room is the nook at the west end of the living room
# (x = ROOM..ROOM*1.5, z = ROOM..ROOM*1.5, y_floor = 0.0). We lift one
# floorboard ~2cm (a darker thin box), wedge a small folded note UNDER it,
# and bind the note to the lore_ravi_diary_2001 entry in the database. If
# that entry is missing, we fall back to a short flavour string so the
# detail still renders.
# ------------------------------------------------------------------------------
func _build_detail_ravi_diary_floorboard() -> void:
	# Place it near the foot of Ravi's bed.
	var floorboard_x := ROOM * 1.18
	var floorboard_z := ROOM * 1.40
	# A slightly raised floorboard (a thin box, darker than the rest of the
	# floor so it reads as a loose plank).
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.32, 0.025, 0.50)
	board.mesh = bm
	board.position = Vector3(floorboard_x, 0.018, floorboard_z)
	board.rotation.y = deg_to_rad(7.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.30, 0.20, 0.14)  # dark, slightly oily
	bmat.roughness = 0.95
	board.material_override = bmat
	builder.add_child(board)
	# A small shadow / dust wedge next to the board so the player can see
	# the seam.
	var seam := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.34, 0.005, 0.03)
	seam.mesh = sm
	seam.position = Vector3(floorboard_x, 0.005, floorboard_z - 0.22)
	seam.rotation.y = deg_to_rad(7.0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.05, 0.04, 0.03)
	smat.roughness = 0.95
	seam.material_override = smat
	builder.add_child(seam)
	# The folded paper note — placed just under the board (slightly above
	# the floor so the player can still raycast it). We use the standard
	# note.gd script with NoteType.TORN so the overlay reads "TORN NOTE".
	var diary_text: String = ""
	if DialogueDatabase.DIALOGUE.has("lore_ravi_diary_2001"):
		diary_text = DialogueDatabase.DIALOGUE["lore_ravi_diary_2001"]["text"]
	else:
		# Fallback flavour text so the prop is still readable even without
		# the database entry. Keeps the house feel "complete" in v1.
		diary_text = """March 4, 2001.

I keep finding pages of my own diary that I do not remember writing. The handwriting is mine. The dates are not.

I asked Father about the night Mother left. He said she left on a Tuesday. I checked the calendar in the kitchen. The 4th of March, 1996, was a Tuesday. He is correct. He is always correct.

I do not remember Tuesday.

I remember Wednesday. I remember a sound like plates being set. I remember three chairs being pulled out. I remember someone sitting in the third chair and saying my name, in my father's voice, only quieter.

I do not remember Mother.

I checked the family photos. She is in all of them, up to 1996. After 1996, she is in none of them. In the photos where she should be, there is an empty chair. In the empty chair, there is a shadow.

The shadow has a face. The face is mine. The face is older than mine. The face is watching me, the way I am watching it.

I do not go to the basement at night.

I do not go to the basement at all.

I do not go to the basement.

I do not go."""
	var note_body := StaticBody3D.new()
	note_body.name = "DetailRaviDiaryFloorboard"
	note_body.position = Vector3(floorboard_x, 0.005, floorboard_z)
	note_body.collision_layer = 8  # Interactables
	note_body.collision_mask = 0
	note_body.add_to_group("hidden_detail_ravi_diary")
	var note_script := preload("res://scripts/interactables/note.gd")
	note_body.set_script(note_script)
	note_body.set("note_text", diary_text)
	note_body.set("note_type", 3)  # NoteType.TORN — "TORN — NOTE"
	var nshape := BoxShape3D.new()
	nshape.size = Vector3(0.20, 0.004, 0.26)
	var ncol := CollisionShape3D.new()
	ncol.shape = nshape
	note_body.add_child(ncol)
	var nmesh := MeshInstance3D.new()
	var nmm := BoxMesh.new()
	nmm.size = Vector3(0.20, 0.004, 0.26)
	nmesh.mesh = nmm
	nmesh.position = Vector3(0, 0, 0)
	var nmat := StandardMaterial3D.new()
	nmat.albedo_color = Color(0.82, 0.76, 0.62)  # aged paper
	nmat.roughness = 0.95
	nmesh.material_override = nmat
	note_body.add_child(nmesh)
	builder.add_child(note_body)

# ------------------------------------------------------------------------------
# #4 — Blood stain in the basement, behind the shelf.
# The coal room occupies the east end of the basement (x = ROOM*4..ROOM*5,
# y = -3.2). The shelf in this case is the existing CoalCrateProp at
# (ROOM*4.5, -3.2, 1.0) — we put a small dark-red irregular stain on the
# floor BEHIND it, pressed against the east wall (x ~= ROOM*4.9). The stain
# is a flat, slightly inset quad with a low-roughness dark-red StandardMat
# and a small "drip" trail. Pure visual detail (no interactable).
# ------------------------------------------------------------------------------
func _build_detail_basement_blood_stain() -> void:
	var y_floor := -3.2
	var stain_x := ROOM * 4.88
	var stain_z := 1.10
	# A small dark-red irregular stain — built from 3 overlapping ellipses
	# (we approximate with flat boxes of different sizes/rotations).
	var positions := [
		{"pos": Vector3(stain_x, y_floor + 0.011, stain_z),
		 "size": Vector2(0.32, 0.22), "rot": deg_to_rad(12.0)},
		{"pos": Vector3(stain_x - 0.05, y_floor + 0.012, stain_z + 0.10),
		 "size": Vector2(0.18, 0.14), "rot": deg_to_rad(-30.0)},
		{"pos": Vector3(stain_x + 0.04, y_floor + 0.012, stain_z - 0.05),
		 "size": Vector2(0.12, 0.10), "rot": deg_to_rad(70.0)},
	]
	for s in positions:
		var stain := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(s["size"].x, 0.001, s["size"].y)
		stain.mesh = bm
		stain.position = s["pos"]
		stain.rotation.y = s["rot"]
		var mat := StandardMaterial3D.new()
		# Dark, slightly brown-red (old blood, not fresh).
		mat.albedo_color = Color(0.18, 0.04, 0.04)
		mat.roughness = 0.6
		mat.metallic = 0.0
		# A faint emission so it reads even in the dead-dark basement.
		mat.emission_enabled = true
		mat.emission = Color(0.20, 0.02, 0.02)
		mat.emission_energy_multiplier = 0.25
		stain.material_override = mat
		stain.name = "DetailBloodStain"
		builder.add_child(stain)
	# A short "drip trail" — 4 small dots trailing away from the stain
	# toward the wall, so the player reads the direction of travel.
	for i in 4:
		var drip := MeshInstance3D.new()
		var dm := BoxMesh.new()
		var ds: float = lerp(0.04, 0.015, float(i) / 3.0)
		dm.size = Vector3(ds, 0.001, ds)
		drip.mesh = dm
		drip.position = Vector3(
			stain_x + 0.08 + float(i) * 0.025,
			y_floor + 0.011,
			stain_z - 0.18 - float(i) * 0.04,
		)
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = Color(0.16, 0.03, 0.03)
		dmat.roughness = 0.6
		drip.material_override = dmat
		drip.name = "DetailBloodDrip"
		builder.add_child(drip)
	# A second, much fainter smear on the wall right above the stain — a
	# single dark-red smudge BoxMesh stuck to the east wall at chest height.
	var smear := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.18, 0.22, 0.005)
	smear.mesh = sm
	smear.position = Vector3(ROOM * 4.985, y_floor + 1.05, 1.0)
	smear.rotation.y = deg_to_rad(90.0)
	var smmat := StandardMaterial3D.new()
	smmat.albedo_color = Color(0.12, 0.03, 0.03)
	smmat.roughness = 0.7
	smear.material_override = smmat
	smear.name = "DetailBloodSmear"
	builder.add_child(smear)

# ------------------------------------------------------------------------------
# #5 — A child's "MAMA" drawing on the bathroom wall.
# The bathroom is x = 0..ROOM (0..4), z = 0..ROOM*2 (0..8), y_floor = 0.
# The east interior wall of the bathroom is at x = ROOM = 4. We stick a
# small piece of "paper" (a flat box) on that wall at roughly child height
# (y = 1.05m) and draw a wobbly "M A M A" in crayon-coloured markers next
# to a simple stick-figure self-portrait. A child-safety scissors shape
# (just a small triangle) and a small heart complete the picture. Pure
# visual — no interactable.
# ------------------------------------------------------------------------------
func _build_detail_bathroom_mama_drawing() -> void:
	var wall_x := ROOM  # 4.0
	var paper_y := 1.05
	var paper_z := ROOM * 0.45  # 1.8m — visible from the bathtub/sink area
	# The paper: a small off-white square, slightly warped (rotated a touch).
	var paper := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.42, 0.005, 0.30)
	paper.mesh = pm
	paper.position = Vector3(wall_x - 0.012, paper_y, paper_z)
	paper.rotation.y = deg_to_rad(-90.0)
	paper.rotation.z = deg_to_rad(3.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.92, 0.88, 0.78)  # warm white paper
	pmat.roughness = 0.95
	paper.material_override = pmat
	paper.name = "DetailMamaDrawingPaper"
	builder.add_child(paper)
	# "M A M A" — drawn as 4 separate BoxMesh "letters" sitting on the paper.
	# We build the letters out of two-stroke BoxMesh pairs so they look like
	# fat crayon strokes, not a label.
	var letter_color := Color(0.55, 0.20, 0.30)  # waxy red crayon
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = letter_color
	lmat.roughness = 0.85
	var letter_x_start := wall_x - 0.020
	var letter_z := paper_z - 0.06
	var letter_y := paper_y + 0.004
	var stroke_w := 0.012
	var stroke_h := 0.05
	# Each "letter" is a list of strokes (pairs of endpoints), drawn as thin
	# boxes. The letters are intentionally wobbly / childish.
	var letters := [
		# M — two verticals + two diagonals meeting at a low V
		[
			[Vector3(0,           0, 0), Vector3(0,           stroke_h, 0)],
			[Vector3(0,           stroke_h, 0), Vector3(stroke_w, stroke_h * 0.5, 0)],
			[Vector3(stroke_w,    stroke_h * 0.5, 0), Vector3(stroke_w * 2, stroke_h, 0)],
			[Vector3(stroke_w*2,  stroke_h, 0), Vector3(stroke_w*2, 0, 0)],
		],
		# A — two diagonals + a horizontal crossbar
		[
			[Vector3(0,           0, 0), Vector3(stroke_w,   stroke_h, 0)],
			[Vector3(stroke_w,    stroke_h, 0), Vector3(stroke_w*2, 0, 0)],
			[Vector3(stroke_w*0.4, stroke_h*0.5, 0), Vector3(stroke_w*1.6, stroke_h*0.5, 0)],
		],
		# M — same as first M
		[
			[Vector3(0,           0, 0), Vector3(0,           stroke_h, 0)],
			[Vector3(0,           stroke_h, 0), Vector3(stroke_w, stroke_h * 0.5, 0)],
			[Vector3(stroke_w,    stroke_h * 0.5, 0), Vector3(stroke_w * 2, stroke_h, 0)],
			[Vector3(stroke_w*2,  stroke_h, 0), Vector3(stroke_w*2, 0, 0)],
		],
		# A — same as the A above
		[
			[Vector3(0,           0, 0), Vector3(stroke_w,   stroke_h, 0)],
			[Vector3(stroke_w,    stroke_h, 0), Vector3(stroke_w*2, 0, 0)],
			[Vector3(stroke_w*0.4, stroke_h*0.5, 0), Vector3(stroke_w*1.6, stroke_h*0.5, 0)],
		],
	]
	var letter_gap := 0.045  # space between letters (m-wide)
	var letter_total_w := stroke_w * 2 + letter_gap  # each letter is 2 strokes wide
	var run_x := letter_x_start
	for li in letters.size():
		var strokes: Array = letters[li]
		for s in strokes:
			var a: Vector3 = s[0]
			var b: Vector3 = s[1]
			var seg := MeshInstance3D.new()
			var sm := BoxMesh.new()
			# Build a thin oriented box from a -> b in local Z=0 plane.
			var mid: Vector3 = (a + b) * 0.5
			var delta: Vector3 = b - a
			var length: float = delta.length()
			if length < 0.0001:
				continue
			sm.size = Vector3(length, 0.002, 0.012)
			seg.mesh = sm
			# Place relative to paper, plus the running x offset.
			seg.position = Vector3(run_x, letter_y, letter_z + mid.x) + Vector3(0, 0, -mid.z)
			# Rotate about Y so the box's local X aligns with delta.
			seg.rotation.y = atan2(delta.x, delta.z) + deg_to_rad(180.0)
			# Slight wobble per letter — childlike.
			seg.rotation.z = deg_to_rad(lerp(-2.0, 2.0, float(li) / 4.0))
			seg.material_override = lmat
			seg.name = "DetailMamaDrawingLetter"
			builder.add_child(seg)
		run_x -= letter_total_w
	# A simple stick-figure "self-portrait" to the LEFT of "MAMA": a head
	# (sphere), a body (tall thin box), two arms (boxes), and two legs.
	var fig_x := wall_x - 0.020
	var fig_z := paper_z - 0.18
	var fig_y := paper_y + 0.004
	var head_color := Color(0.85, 0.65, 0.40)  # skin-tone crayon
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = head_color
	hmat.roughness = 0.9
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.018
	hm.height = 0.036
	head.mesh = hm
	head.position = Vector3(fig_x, fig_y + 0.045, fig_z)
	head.material_override = hmat
	head.name = "DetailMamaDrawingHead"
	builder.add_child(head)
	# Body
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.008, 0.05, 0.008)
	body.mesh = bm
	body.position = Vector3(fig_x, fig_y + 0.012, fig_z)
	body.material_override = lmat
	body.name = "DetailMamaDrawingBody"
	builder.add_child(body)
	# Arms (two thin boxes)
	for arm_dir in [-1, 1]:
		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.030, 0.005, 0.005)
		arm.mesh = am
		arm.position = Vector3(fig_x, fig_y + 0.030, fig_z + arm_dir * 0.012)
		arm.rotation.z = deg_to_rad(arm_dir * -20.0)
		arm.material_override = lmat
		arm.name = "DetailMamaDrawingArm"
		builder.add_child(arm)
	# Legs
	for leg_dir in [-1, 1]:
		var leg := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.005, 0.030, 0.005)
		leg.mesh = lm
		leg.position = Vector3(fig_x, fig_y - 0.012, fig_z + leg_dir * 0.005)
		leg.rotation.z = deg_to_rad(leg_dir * 10.0)
		leg.material_override = lmat
		leg.name = "DetailMamaDrawingLeg"
		builder.add_child(leg)
	# A small heart in the corner (two tiny boxes forming a V + a triangle).
	var heart_color := Color(0.85, 0.30, 0.45)
	var hcmat := StandardMaterial3D.new()
	hcmat.albedo_color = heart_color
	hcmat.roughness = 0.9
	var heart_z := paper_z + 0.10
	for dx in [-0.005, 0.005]:
		var lobe := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(0.010, 0.014, 0.004)
		lobe.mesh = lbm
		lobe.position = Vector3(fig_x + dx, fig_y + 0.045, heart_z + 0.005)
		lobe.material_override = hcmat
		lobe.name = "DetailMamaDrawingHeartLobe"
		builder.add_child(lobe)
	var lobe_bot := MeshInstance3D.new()
	var lbbm := BoxMesh.new()
	lbbm.size = Vector3(0.018, 0.014, 0.004)
	lobe_bot.mesh = lbbm
	lobe_bot.position = Vector3(fig_x, fig_y + 0.034, heart_z + 0.005)
	lobe_bot.rotation.z = deg_to_rad(45.0)
	lobe_bot.material_override = hcmat
	lobe_bot.name = "DetailMamaDrawingHeartBottom"
	builder.add_child(lobe_bot)
	# A second small "5" drawn near the heart — a child's age on the
	# picture, written backwards the way kids often do.
	var five_lbl := Label3D.new()
	five_lbl.text = "— 5"
	five_lbl.font_size = 18
	five_lbl.modulate = Color(0.45, 0.30, 0.25)
	five_lbl.outline_modulate = Color(0, 0, 0, 1)
	five_lbl.outline_size = 1
	five_lbl.pixel_size = 0.0006
	five_lbl.position = Vector3(fig_x, fig_y + 0.012, heart_z + 0.008)
	five_lbl.rotation.y = deg_to_rad(-90.0)
	five_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	five_lbl.double_sided = true
	builder.add_child(five_lbl)

# RAVI'S ROOM — a small partitioned nook at the west end of the living room.
# New wall: north-south at x = ROOM*1.5 (6m), from z = ROOM (4m) to z = ROOM*1.5 (6m).
# The new room is the 2x2m corner x=ROOM..ROOM*1.5, z=ROOM..ROOM*1.5 (4..6 m each).
func _build_ravi_room() -> void:
	var bed_pos := Vector3(9.5, 0.0, 5.2)
	ravi_bed_pos = bed_pos
	builder.place_sized_prop(PROPS_DIR + "bed.glb", bed_pos, 0.55, "RaviBedProp", PI)
	var marker := Node3D.new()
	marker.name = "RaviBed"
	marker.add_to_group("ravi_bed")
	marker.position = bed_pos + Vector3(0.0, 0.5, 0.0)
	builder.add_child(marker)
	var table_pos := Vector3(10.8, 0.0, 4.8)
	builder.place_sized_prop(PROPS_DIR + "tableSmall.glb", table_pos, 0.45, "RaviTableProp")

# GUEST ROOM DOOR — upstairs, north wall of grandma's room.
func _build_guest_room_door() -> void:
	var y := 3.2  # upstairs floor
	var door_pos := Vector3(ROOM * 3.75, y + 1.05, 0.15)
	builder.place_sized_prop(GEOM_DIR + "doorWood2.glb", Vector3(ROOM * 3.75, y, 0.05), 2.1, "GuestRoomDoorProp", 0.0)
	var marker := Node3D.new()
	marker.name = "GuestRoomDoorMarker"
	marker.add_to_group("guest_room_door")
	marker.position = door_pos
	builder.add_child(marker)

# MUSIC BOX — on grandma's small table (x = 17, y = 3.2, z = 2).
func _build_music_box() -> void:
	var table_pos := Vector3(ROOM * 4.25, 3.2, ROOM * 0.5)
	var box_pos := table_pos + Vector3(0.0, 0.55, 0.0)
	builder.place_sized_prop(PROPS_DIR + "box3.glb", box_pos, 0.12, "MusicBoxProp")
	var marker := Node3D.new()
	marker.name = "MusicBox"
	marker.add_to_group("music_box")
	marker.position = box_pos
	builder.add_child(marker)

# COAL ROOM — basement partition.
func _build_coal_room() -> void:
	var y := -3.2
	var y_top := y + 3.0
	builder.place_wall_doorway(Vector2(ROOM * 4, 0.0), Vector2(ROOM * 4, ROOM), 0.5, 1.4, y_top, y)
	builder.place_sized_prop(PROPS_DIR + "box.glb", Vector3(ROOM * 4.5, y, 1.0), 0.6, "CoalCrateProp")
	var marker := Node3D.new()
	marker.name = "CoalRoom"
	marker.add_to_group("coal_room")
	marker.position = Vector3(ROOM * 4.5, y, ROOM * 0.5)
	builder.add_child(marker)
	builder.place_sized_prop(PROPS_DIR + "cabinetLow.glb",
		Vector3(ROOM * 4.65, y, ROOM * 0.85),
		1.2, "FurnaceProp", -PI / 2.0)
	builder.place_sized_prop(PROPS_DIR + "box3.glb", Vector3(ROOM * 4.6, y + 1.3, 0.12), 0.35, "FuseBoxVisualProp", 0.0)
	var fuse_box_body := StaticBody3D.new()
	fuse_box_body.name = "FuseBox"
	fuse_box_body.position = Vector3(ROOM * 4.6, y + 1.4, ROOM * 0.05)
	fuse_box_body.collision_layer = 8
	fuse_box_body.collision_mask = 0
	fuse_box_body.add_to_group("fuse_box")
	var fuse_box_script := preload("res://scripts/props/fuse_box.gd")
	fuse_box_body.set_script(fuse_box_script)
	builder.add_child(fuse_box_body)
	var fb_col := CollisionShape3D.new()
	var fb_cshape := BoxShape3D.new()
	fb_cshape.size = Vector3(0.3, 0.4, 0.1)
	fb_col.shape = fb_cshape
	fuse_box_body.add_child(fb_col)

# ------------------------------------------------------------------------------
# PERFORMANCE — DRAW CALL REDUCTION
# Walks every MeshInstance3D currently in the RoomBuilder subtree, groups
# them by their rendered surface material, and emits one combined
# MeshInstance3D per material. Source meshes are hidden (visible = false)
# rather than freed so any logic that still references them by name/path
# keeps working. Colliders are untouched — only visual draw calls collapse.
# ------------------------------------------------------------------------------
func _optimize_draw_calls() -> void:
	# Collect candidate MeshInstance3Ds.
	var buckets: Dictionary = {}  # material_id (String) -> Array[MeshInstance3D]
	var sources: Array[MeshInstance3D] = []
	_collect_mesh_instances(builder, sources)
	var house_model: Node = get_parent().get_node_or_null("HouseModel") if get_parent() else null
	if house_model:
		_collect_mesh_instances(house_model, sources)

	for mi in sources:
		var mat := mi.get_active_material(0)
		var key := _material_key(mat)
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(mi)

	# Emit a merged MeshInstance3D per bucket (>=2 items; singletons stay).
	var merged_count := 0
	for key in buckets.keys():
		var group: Array = buckets[key]
		if group.size() < 2:
			continue
		var combined := ArrayMesh.new()
		var arrays: Array = []
		var first := true
		var ref_mat: Material = null
		for mi in group:
			if mi is not MeshInstance3D:
				continue
			var src: MeshInstance3D = mi as MeshInstance3D
			var src_mesh: Mesh = src.mesh
			if src_mesh == null:
				continue
			# Build world-space surface arrays for each sub-surface.
			var xform: Transform3D = src.global_transform
			for surface_idx in src_mesh.get_surface_count():
				var surface_arrays: Array = src.mesh.surface_get_arrays(surface_idx)
				var verts: PackedVector3Array = surface_arrays[Mesh.ARRAY_VERTEX]
				var norms: PackedVector3Array = surface_arrays[Mesh.ARRAY_NORMAL]
				var tans: PackedFloat32Array = surface_arrays[Mesh.ARRAY_TANGENT] if surface_arrays.size() > Mesh.ARRAY_TANGENT else PackedFloat32Array()
				var uvs: PackedVector2Array = surface_arrays[Mesh.ARRAY_TEX_UV] if surface_arrays.size() > Mesh.ARRAY_TEX_UV else PackedVector2Array()
				var indices: PackedInt32Array = surface_arrays[Mesh.ARRAY_INDEX] if surface_arrays.size() > Mesh.ARRAY_INDEX else PackedInt32Array()
				# Transform verts + normals into the RoomBuilder local space.
				var v_count := verts.size()
				var out_verts := PackedVector3Array()
				var out_norms := PackedVector3Array()
				out_verts.resize(v_count)
				out_norms.resize(v_count)
				for i in v_count:
					out_verts[i] = xform * verts[i]
					out_norms[i] = (xform.basis * norms[i]).normalized()
				var local: Array = []
				local.resize(Mesh.ARRAY_MAX)
				local[Mesh.ARRAY_VERTEX] = out_verts
				local[Mesh.ARRAY_NORMAL] = out_norms
				if tans.size() > 0:
					local[Mesh.ARRAY_TANGENT] = tans
				if uvs.size() > 0:
					local[Mesh.ARRAY_TEX_UV] = uvs
				if indices.size() > 0:
					local[Mesh.ARRAY_INDEX] = indices
				if first:
					arrays = local
					first = false
					ref_mat = src.get_active_material(0)
				else:
					arrays = _merge_surface_arrays(arrays, local)
		if first:
			continue  # nothing usable
		combined.add_surface_from_arrays(
			Mesh.PRIMITIVE_TRIANGLES,
			arrays
		)
		var inst := MeshInstance3D.new()
		inst.name = "MergedMesh_%s" % str(merged_count)
		inst.mesh = combined
		if ref_mat != null:
			inst.material_override = ref_mat
		builder.add_child(inst)
		merged_count += 1

	# Hide the originals — collision stays, draw calls disappear.
	for mi in sources:
		# Don't hide merged output if it happens to share parent already.
		if mi.name.begins_with("MergedMesh_"):
			continue
		mi.visible = false

	# Diagnostic moved from print() to push_warning so it stays out of stdout
	# but is visible in the editor debugger if draw-call merging is suspicious.
	push_warning("[Perf] Draw-call pass: %d source meshes -> %d merged batches" % [sources.size(), merged_count])

func _collect_mesh_instances(root: Node, out: Array) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null:
			continue
		if mi.mesh == null:
			continue
		if mi.name.begins_with("MergedMesh_"):
			continue
		out.append(mi)

func _material_key(mat: Material) -> String:
	if mat == null:
		return "__default__"
	# StandardMaterial3D — key on the four visual knobs that matter for batching.
	if mat is StandardMaterial3D:
		var s := mat as StandardMaterial3D
		return "std|%s|%s|%s|%s" % [
			s.albedo_color.to_html(false),
			s.roughness,
			s.metallic,
			"" if s.albedo_texture == null else str(s.albedo_texture.get_rid().get_id()),
		]
	if mat is ShaderMaterial:
		return "shd|" + str(mat.get_rid().get_id())
	return mat.get_class() + "|" + str(mat.get_rid().get_id())

func _merge_surface_arrays(a: Array, b: Array) -> Array:
	# Concatenate vertex/normal/uv/tangent arrays; rebase indices on B by the
	# vertex count of A. Used when two surfaces share a material bucket.
	var out := a.duplicate()
	var a_v_count: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var b_v: PackedVector3Array = b[Mesh.ARRAY_VERTEX] if b.size() > Mesh.ARRAY_VERTEX else PackedVector3Array()
	var b_n: PackedVector3Array = b[Mesh.ARRAY_NORMAL] if b.size() > Mesh.ARRAY_NORMAL else PackedVector3Array()
	var b_t: PackedFloat32Array = b[Mesh.ARRAY_TANGENT] if b.size() > Mesh.ARRAY_TANGENT else PackedFloat32Array()
	var b_u: PackedVector2Array = b[Mesh.ARRAY_TEX_UV] if b.size() > Mesh.ARRAY_TEX_UV else PackedVector2Array()
	var b_i: PackedInt32Array = b[Mesh.ARRAY_INDEX] if b.size() > Mesh.ARRAY_INDEX else PackedInt32Array()
	(out[Mesh.ARRAY_VERTEX] as PackedVector3Array).append_array(b_v)
	if b_n.size() > 0 and out[Mesh.ARRAY_NORMAL] != null:
		(out[Mesh.ARRAY_NORMAL] as PackedVector3Array).append_array(b_n)
	if b_t.size() > 0 and out[Mesh.ARRAY_TANGENT] != null:
		(out[Mesh.ARRAY_TANGENT] as PackedFloat32Array).append_array(b_t)
	if b_u.size() > 0 and out[Mesh.ARRAY_TEX_UV] != null:
		(out[Mesh.ARRAY_TEX_UV] as PackedVector2Array).append_array(b_u)
	if b_i.size() > 0:
		var rebased := PackedInt32Array()
		rebased.resize(b_i.size())
		for k in b_i.size():
			rebased[k] = b_i[k] + a_v_count
		if out[Mesh.ARRAY_INDEX] == null:
			out[Mesh.ARRAY_INDEX] = rebased
		else:
			(out[Mesh.ARRAY_INDEX] as PackedInt32Array).append_array(rebased)
	return out

# ------------------------------------------------------------------------------
# PERFORMANCE — LIGHT BAKING
# Steady lights (entry, dining, bedroom, etc.) are added to a LightmapGI
# node, baked ONCE at startup, then marked BAKE_STATIC so they no longer
# contribute to per-frame lighting cost. Flickering / dynamic / sun / flashlight
# remain real-time because they MUST respond to gameplay state.
# ------------------------------------------------------------------------------
func _optimize_lighting() -> void:
	if not builder.has_method("_lights"):
		return
	var all_lights: Array = builder.get("_lights")
	if all_lights == null:
		return
	# Ensure steady and ambient lights have optimized range and no dynamic shadows
	# to keep mobile and desktop draw-calls high performance without blacking out rooms.
	var tuned_count := 0
	for light_var in all_lights:
		var light := light_var as OmniLight3D
		if light == null:
			continue
		light.shadow_enabled = false
		light.omni_range = clampf(light.omni_range, 4.0, 7.5)
		light.omni_attenuation = 1.3
		tuned_count += 1

# ------------------------------------------------------------------------------
# NG+ integration
# ------------------------------------------------------------------------------
## Apply NGPlus-driven changes after the house is built. Levels stack:
##   NG+1 — item locations randomized (tapes/keys/fuse/cutters), Guest faster
##   NG+2 — Guest hears +20%, one hiding spot disabled, flashlight drains
##   NG+3 — Guest can enter bedroom, clock ticks backwards, one light out
##   NG+4 — "The Watch" mode (caller reads watch_mode and swaps camera control)
##   NG+5+ — endless night, no safe rooms, tension starts at 0.5
func _apply_ng_plus_modifiers() -> void:
	if NGPlus == null:
		return
	var level := NGPlus.get_ng_level()
	if level <= 0:
		return
	# NG+1: randomize item positions. Items live as scene-tree siblings of House
	# root, identified by name patterns. We just shuffle their global_position
	# among a small set of "anchor" slots so the player still has to look but
	# the locations are no longer memorized.
	if NGPlus.get_modifier("items_randomized") > 0.0:
		_randomize_item_positions()
	# NG+2: disable one random hiding spot.
	if NGPlus.get_modifier("one_hide_disabled") > 0.0:
		_disable_random_hide()
	# NG+3: knock out one of the placed lights.
	if NGPlus.get_modifier("one_light_out") > 0.0:
		_kill_random_light()

## Pick a random subset of item-style nodes and shuffle their positions among
## each other so the locations are different each run without breaking the
## level layout. We only touch nodes that are children of the current scene
## tree (the House root).
func _randomize_item_positions() -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var item_names := ["Tape1", "Tape2", "Tape3", "Tape4", "Tape5", "Tape6", "Tape7",
		"HouseKey", "Fuse", "ChainCutters"]
	var nodes: Array[Node3D] = []
	for n in item_names:
		var node := root.get_node_or_null(NodePath(n))
		if node and node is Node3D:
			nodes.append(node)
	if nodes.size() < 2:
		return
	var positions: Array[Vector3] = []
	for n in nodes:
		positions.append((n as Node3D).global_position)
	positions.shuffle()
	for i in range(nodes.size()):
		nodes[i].global_position = positions[i]

func _disable_random_hide() -> void:
	var root := get_tree().current_scene
	if root == null:
		return
	var hide_names := ["ClosetHide", "BedHide"]
	var candidates: Array[Node3D] = []
	for n in hide_names:
		var node := root.get_node_or_null(NodePath(n))
		if node and node is Node3D:
			candidates.append(node)
	if candidates.is_empty():
		return
	var victim: Node3D = candidates[randi() % candidates.size()]
	# Stop processing so the interact() handler won't fire and the player can't
	# enter. Also clear the prompt so the crosshair doesn't go hot.
	victim.set_process(false)
	victim.set_physics_process(false)
	if "prompt" in victim:
		victim.set("prompt", "")
	if victim is CollisionObject3D:
		# Disable the collision so a player standing on the spot still passes
		# through, and they can see the dead space.
		(victim as CollisionObject3D).collision_layer = 0
		(victim as CollisionObject3D).collision_mask = 0
	# Add a small visual marker so the player can see which hide is dead.
	var marker := Node3D.new()
	marker.name = "DisabledHideMarker"
	marker.position = victim.global_position + Vector3(0, 0.4, 0)
	var label3d := Label3D.new()
	label3d.text = "[broken]"
	label3d.font_size = 32
	label3d.modulate = Color(0.5, 0.0, 0.0, 0.7)
	label3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label3d.no_depth_test = true
	marker.add_child(label3d)
	victim.get_parent().call_deferred("add_child", marker)

func _kill_random_light() -> void:
	# Lights are created procedurally by builder.place_light and we don't keep
	# references here. Walk the scene tree and find Light3D nodes; pick one at
	# random and zero its energy.
	var root := get_tree().current_scene
	if root == null:
		return
	var lights: Array[Light3D] = []
	_collect_lights(root, lights)
	if lights.is_empty():
		return
	var victim: Light3D = lights[randi() % lights.size()]
	victim.light_energy = 0.0

func _collect_lights(n: Node, out: Array) -> void:
	if n is Light3D:
		out.append(n)
	for c in n.get_children():
		_collect_lights(c, out)

# ==============================================================================
# ENVIRONMENTAL STORYTELLING (story.md §4-§5 — every room tells the story)
# ==============================================================================

# ARHAM'S CHILDHOOD BEDROOM (upstairs, x = ROOM..ROOM*3, z = 0..ROOM)
# Story: "your childhood room, preserved exactly". Toys on a shelf, height
# marks on the door frame, music box on the dresser. The Guest NEVER enters
# here — that is enforced by guest_ai.gd, not us.
#
# The bed at (ROOM*1.5, 3.2, ROOM*0.5) is already placed in _place_furniture.
# We add: a toy car on the bookshelf, height marks on the west door frame
# (4 lines, each labelled with a year), and a small "music box" object on
# the nightstand.
func _build_aarav_bedroom_details() -> void:
	var y_floor := 3.2
	var mb_pos := Vector3(ROOM * 2.4, y_floor + 0.85, ROOM * 0.5)
	builder.place_sized_prop(PROPS_DIR + "box3.glb", mb_pos, 0.14, "BedroomMusicBox")
	var mb_marker := Node3D.new()
	mb_marker.name = "BedroomMusicBoxMarker"
	mb_marker.add_to_group("music_box")
	mb_marker.position = mb_pos
	builder.add_child(mb_marker)

func _build_grandma_room_details() -> void:
	return

# TV STATIC OVERLAY — find the TV StaticBody3D added in house.tscn and attach
# the tv_static_overlay.gd script as a child of its visible mesh, so the
# screen shows animated static + a slowly-turning silhouette when no tape is
# playing. (The tv.gd interactable can hide/show this overlay; we don't touch
# tv.gd, so the overlay is always visible by default.)
func _add_tv_static_overlay() -> void:
	var tv := get_tree().get_first_node_in_group("tv")
	if tv == null:
		# Fallback: find by name in scene.
		tv = get_tree().root.find_child("TV", true, false)
	if tv == null:
		return
	# Make sure the TV is in the "tv" group so other scripts (and our
	# fuse_box) can find it without a name-based search.
	if not tv.is_in_group("tv"):
		tv.add_to_group("tv")
	# Don't add twice.
	if tv.has_node("TVStaticOverlay"):
		return
	var overlay := Node3D.new()
	overlay.name = "TVStaticOverlay"
	overlay.set_script(preload("res://scripts/props/tv_static_overlay.gd"))
	overlay.position = Vector3(0, 0.0, 0.36)  # in front of the screen
	tv.add_child(overlay)

# STEAM MARKERS — story_details.gd builds the actual emitters; we leave a
# marker group "story_steam" for any other script that wants to pause them
# (e.g. scare scheduler could mute steam during a scare if it wanted to).
# The emitters are added to the HouseBuilder's parent by story_details, so
# no marker is needed here beyond leaving this hook as a placeholder.
func _add_steam_markers() -> void:
	pass

# ==============================================================================
# ROOM EXPANSION LEAD — 5 new sub-rooms added to the house.
# Each sub-room is built as a self-contained box (walls + floor + ceiling)
# with its own light and props. The back porch is south of the kitchen (where
# the existing back-door gap in the south wall is). The pantry branches east
# off the kitchen. The attic stacks on top of the upstairs bedroom. The
# backyard extends south from the back porch. The cellar drops below the
# existing basement.
# ==============================================================================

# ------------------------------------------------------------------------------
# 1) BACK PORCH — south of the kitchen, where the existing south-wall back
# door gap sits. Footprint: x = ROOM*3.5..ROOM*5.5 (14..22), z = ROOM*2..ROOM*2.8
# (8..11.2). Open on the east side (no east wall, just a low railing) so the
# player can step out to the backyard. Has a single chair and a wind chime.
# ------------------------------------------------------------------------------
func _build_back_porch() -> void:
	var origin := Vector2(ROOM * 3.5, ROOM * 2)  # SW corner of porch
	var w := 2  # in cells (2 cells = 8m)
	var cells_h := 1  # 1 cell deep south (4m, but we only build 2.8m so the south wall
	# is a half-height railing)
	var y_top := 3.0
	# Floor: full 8m x 2.8m slab (south wall is just a railing, so we don't
	# build a 4m deep closed box — instead we hand-place the floor + 3 walls).
	var floor := StaticBody3D.new()
	floor.collision_layer = 1
	floor.collision_mask = 0
	var floor_x := origin.x + 4.0  # half-width = 4m
	var floor_z := origin.y + 1.4  # 1.4m = half of 2.8m depth
	floor.position = Vector3(floor_x, -0.05, floor_z)
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(8.0, 0.1, 2.8)
	var fcol := CollisionShape3D.new()
	fcol.shape = floor_shape
	floor.add_child(fcol)
	builder.add_child(floor)
	# Visual floor: a wood-textured box (slightly inset so the player can step
	# over the threshold cleanly).
	var floor_vis := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(8.0, 0.08, 2.8)
	floor_vis.mesh = fm
	floor_vis.position = Vector3(floor_x, 0.04, floor_z)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.32, 0.22, 0.16)  # dark wood
	fmat.roughness = 0.95
	floor_vis.material_override = fmat
	builder.add_child(floor_vis)
	# Ceiling: a thin overhang only over the kitchen-adjacent half (so the
	# porch has a roof where the door opens, open-air on the south half).
	var ceil := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(8.0, 0.08, 1.6)
	ceil.mesh = cm
	ceil.position = Vector3(floor_x, 3.05, floor_z - 0.6)  # over the north 1.6m
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.28, 0.20, 0.14)
	cmat.roughness = 0.95
	ceil.material_override = cmat
	builder.add_child(ceil)
	# Ceiling collider so the player can't walk up through the overhang.
	var ceil_body := StaticBody3D.new()
	ceil_body.collision_layer = 1
	ceil_body.collision_mask = 0
	ceil_body.position = Vector3(floor_x, 3.05, floor_z - 0.6)
	var ceil_shape := BoxShape3D.new()
	ceil_shape.size = Vector3(8.0, 0.1, 1.6)
	var ccol := CollisionShape3D.new()
	ccol.shape = ceil_shape
	ceil_body.add_child(ccol)
	builder.add_child(ceil_body)
	# North wall (the existing south wall of the kitchen) — actually already
	# built by the ground floor + the back-door gap, so we don't add a wall
	# here. We just block the gap edges.
	# East wall (low railing 1m tall, full depth).
	builder.place_wall(Vector2(ROOM * 5.5, ROOM * 2), Vector2(ROOM * 5.5, ROOM * 2.0 + 2.8), 1.0, 0.0)
	# West wall (low railing 1m tall, full depth).
	builder.place_wall(Vector2(ROOM * 3.5, ROOM * 2), Vector2(ROOM * 3.5, ROOM * 2.0 + 2.8), 1.0, 0.0)
	# South railing — half height so the porch feels open.
	builder.place_wall(Vector2(ROOM * 3.5, ROOM * 2.0 + 2.8), Vector2(ROOM * 5.5, ROOM * 2.0 + 2.8), 1.0, 0.0)
	# --- Light: a single warm porch bulb (steady, low flicker) over the door.
	# (Single placement — the brief asks for one light per sub-room.)
	builder.place_light(Vector3(ROOM * 4.5, 2.6, ROOM * 2.2), Color(1.0, 0.78, 0.45), 0.25, false)
	# --- Props: a single chair + a wind chime.
	builder.place_sized_prop(PROPS_DIR + "chair.glb",
			Vector3(ROOM * 4.1, 0.0, ROOM * 2.5), 0.9, "PorchChairProp", deg_to_rad(15.0))
	# Wind chime: 5 thin cylinders hanging from a small ring at the ceiling.
	var chime_root := Node3D.new()
	chime_root.name = "WindChime"
	chime_root.position = Vector3(ROOM * 4.9, 2.95, ROOM * 2.6)
	builder.add_child(chime_root)
	# Hook disc
	var hook := MeshInstance3D.new()
	var hk := CylinderMesh.new()
	hk.top_radius = 0.04
	hk.bottom_radius = 0.04
	hk.height = 0.01
	hook.mesh = hk
	hook.position = Vector3(0, 0, 0)
	var hkmat := StandardMaterial3D.new()
	hkmat.albedo_color = Color(0.75, 0.65, 0.45)
	hkmat.metallic = 0.7
	hkmat.roughness = 0.4
	hook.material_override = hkmat
	chime_root.add_child(hook)
	# 5 hanging tubes + a center clapper.
	for i in 5:
		var tube := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		var h: float = 0.25 + i * 0.03
		tm.top_radius = 0.008
		tm.bottom_radius = 0.008
		tm.height = h
		tube.mesh = tm
		var ang: float = -0.4 + i * 0.2
		var r: float = 0.06
		tube.position = Vector3(cos(ang) * r, -0.55 - h * 0.5, sin(ang) * r)
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = Color(0.85, 0.75, 0.55)
		tmat.metallic = 0.85
		tmat.roughness = 0.3
		tube.material_override = tmat
		chime_root.add_child(tube)
	# String from ceiling to chime
	var string := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.003
	sm.bottom_radius = 0.003
	sm.height = 0.55
	string.mesh = sm
	string.position = Vector3(0, -0.275, 0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.10, 0.08, 0.06)
	string.material_override = smat
	chime_root.add_child(string)
	# Marker in group "back_porch" so other scripts can find it.
	var marker := Node3D.new()
	marker.name = "BackPorch"
	marker.add_to_group("back_porch")
	marker.position = Vector3(ROOM * 4.5, 0.0, ROOM * 2.4)
	builder.add_child(marker)

# ------------------------------------------------------------------------------
# 2) PANTRY — narrow corridor off the east side of the kitchen. Footprint:
# x = ROOM*6..ROOM*6.8 (24..27.2), z = ROOM..ROOM*2 (4..8). 0.8m wide x 4m deep.
# Has shelves with cans and a mop. The exterior east wall stops at ROOM*6
# (we punch a doorway by simply not extending the east exterior wall here).
# ------------------------------------------------------------------------------
func _build_pantry() -> void:
	var origin := Vector2(ROOM * 6.0, ROOM)  # SW corner
	var w := 1  # 1 cell (4m) but we only build 0.8m wide, so 1m east of the
	# existing east exterior wall (which is at x=ROOM*6=24). We build a small
	# extension box.
	var depth := 4.0  # z range = ROOM..ROOM*2 = 4..8
	var width := 0.8
	var y_top := 3.0
	var px := origin.x  # 24
	var pz := origin.y  # 4
	# Floor
	var floor := StaticBody3D.new()
	floor.collision_layer = 1
	floor.collision_mask = 0
	floor.position = Vector3(px + width * 0.5, -0.05, pz + depth * 0.5)
	var fshape := BoxShape3D.new()
	fshape.size = Vector3(width, 0.1, depth)
	var fcol := CollisionShape3D.new()
	fcol.shape = fshape
	floor.add_child(fcol)
	builder.add_child(floor)
	# Visual floor
	var fvis := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(width, 0.05, depth)
	fvis.mesh = fm
	fvis.position = Vector3(px + width * 0.5, 0.025, pz + depth * 0.5)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.30, 0.24, 0.18)  # dim wood
	fmat.roughness = 0.95
	fvis.material_override = fmat
	builder.add_child(fvis)
	# Ceiling
	var ceil_body := StaticBody3D.new()
	ceil_body.collision_layer = 1
	ceil_body.collision_mask = 0
	ceil_body.position = Vector3(px + width * 0.5, y_top + 0.05, pz + depth * 0.5)
	var cshape := BoxShape3D.new()
	cshape.size = Vector3(width, 0.1, depth)
	var ccol := CollisionShape3D.new()
	ccol.shape = cshape
	ceil_body.add_child(ccol)
	builder.add_child(ceil_body)
	# West wall (kitchen-side): built as a wall from pz..pz+depth
	builder.place_wall(Vector2(px, pz), Vector2(px, pz + depth), y_top, 0.0)
	# East exterior wall (the outside of the house): already at x=ROOM*6 in
	# _place_exterior_walls. We add a new outer wall a further 0.8m east so
	# the pantry has an outer wall.
	builder.place_wall(Vector2(px + width, pz), Vector2(px + width, pz + depth), y_top, 0.0)
	# North wall
	builder.place_wall(Vector2(px, pz), Vector2(px + width, pz), y_top, 0.0)
	# South wall
	builder.place_wall(Vector2(px, pz + depth), Vector2(px + width, pz + depth), y_top, 0.0)
	# --- Light: a single dim bulb at the ceiling center.
	var pantry_lights: Array = []
	pantry_lights.append(builder.place_light(Vector3(px + width * 0.5, 2.6, pz + depth * 0.5),
			Color(0.95, 0.85, 0.55), 0.2, true))
	# --- Props: shelves with cans (3 shelves, 4 cans each) + a mop in the corner.
	# Shelves: 3 horizontal planks on the west wall at heights 0.5, 1.2, 1.9.
	var shelf_heights := [0.5, 1.2, 1.9]
	for sh in shelf_heights:
		var shelf := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.05, 0.04, depth - 0.4)
		shelf.mesh = sm
		shelf.position = Vector3(px + 0.10, sh, pz + depth * 0.5)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.25, 0.18, 0.12)
		smat.roughness = 0.9
		shelf.material_override = smat
		builder.add_child(shelf)
	# Cans: 4 small cylinders on each shelf.
	var can_positions := [
		Vector3(px + 0.15, 0.55, pz + 0.6),
		Vector3(px + 0.15, 0.55, pz + 1.2),
		Vector3(px + 0.15, 0.55, pz + 1.8),
		Vector3(px + 0.15, 0.55, pz + 2.4),
		Vector3(px + 0.15, 1.25, pz + 0.8),
		Vector3(px + 0.15, 1.25, pz + 1.4),
		Vector3(px + 0.15, 1.25, pz + 2.0),
		Vector3(px + 0.15, 1.25, pz + 2.6),
		Vector3(px + 0.15, 1.95, pz + 0.7),
		Vector3(px + 0.15, 1.95, pz + 1.5),
		Vector3(px + 0.15, 1.95, pz + 2.3),
		Vector3(px + 0.15, 1.95, pz + 3.0),
	]
	var can_colors := [
		Color(0.75, 0.20, 0.20),  # tomato
		Color(0.20, 0.55, 0.30),  # peas
		Color(0.85, 0.65, 0.20),  # corn
		Color(0.60, 0.45, 0.35),  # beans
	]
	for i in can_positions.size():
		var can := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.04
		cm.height = 0.10
		can.mesh = cm
		can.position = can_positions[i]
		var cmat := StandardMaterial3D.new()
		cmat.albedo_color = can_colors[i % can_colors.size()]
		cmat.metallic = 0.55
		cmat.roughness = 0.5
		can.material_override = cmat
		builder.add_child(can)
	# Mop in the corner: a long cylinder (handle) + a fuzzy ball at the bottom.
	var mop_handle := MeshInstance3D.new()
	var mh := CylinderMesh.new()
	mh.top_radius = 0.015
	mh.bottom_radius = 0.015
	mh.height = 1.5
	mop_handle.mesh = mh
	mop_handle.position = Vector3(px + width - 0.10, 0.85, pz + 0.20)
	mop_handle.rotation.x = deg_to_rad(10.0)
	var mhmat := StandardMaterial3D.new()
	mhmat.albedo_color = Color(0.65, 0.50, 0.35)
	mhmat.roughness = 0.6
	mop_handle.material_override = mhmat
	builder.add_child(mop_handle)
	# Mop head (a flattened sphere stand-in using a flat box)
	var mop_head := MeshInstance3D.new()
	var mhd := BoxMesh.new()
	mhd.size = Vector3(0.10, 0.12, 0.10)
	mop_head.mesh = mhd
	mop_head.position = Vector3(px + width - 0.10, 0.10, pz + 0.27)
	var mhdm := StandardMaterial3D.new()
	mhdm.albedo_color = Color(0.55, 0.55, 0.60)
	mhdm.roughness = 0.95
	mop_head.material_override = mhdm
	builder.add_child(mop_head)
	# Marker in group "pantry" so other scripts can find it.
	var marker := Node3D.new()
	marker.name = "Pantry"
	marker.add_to_group("pantry")
	marker.position = Vector3(px + width * 0.5, 0.0, pz + depth * 0.5)
	builder.add_child(marker)

# ------------------------------------------------------------------------------
# 3) ATTIC — above the upstairs bedroom. Footprint matches the upstairs
# bedroom: x = ROOM..ROOM*3 (4..12), z = 0..ROOM (0..4). Floor at y = 6.4
# (3.2 + 3.2). Ceiling at y = 9.4 (a low slanted-feeling space). Accessed by
# pulling a cord (a thin cylinder hanging from the ceiling).
# ------------------------------------------------------------------------------
func _build_attic() -> void:
	var origin := Vector2(ROOM, 0)
	var w := 2  # cells
	var h := 1  # cells
	var y_base := 6.4
	var y_top := 8.4  # 2m tall — a tight attic space
	# Use _place_floor_only for floor + walls, then we'll add a slanted
	# "roof" mesh (a sloped BoxMesh rotated) instead of a flat ceiling.
	# Build walls + floor manually so we can control y_base and y_top.
	var p1 := origin
	var p2 := origin + Vector2(ROOM * w, 0)
	var p3 := origin + Vector2(ROOM * w, ROOM * h)
	var p4 := origin + Vector2(0, ROOM * h)
	# Four walls at y_base..y_top
	builder.place_wall(p1, p2, y_top, y_base)  # north
	builder.place_wall(p2, p3, y_top, y_base)  # east
	builder.place_wall(p4, p3, y_top, y_base)  # south
	builder.place_wall(p1, p4, y_top, y_base)  # west
	# Floor (with collider) at y_base.
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.position = Vector3(origin.x + ROOM * w / 2.0, y_base - 0.05,
			origin.y + ROOM * h / 2.0)
	var fshape := BoxShape3D.new()
	fshape.size = Vector3(ROOM * w, 0.1, ROOM * h)
	var fcol := CollisionShape3D.new()
	fcol.shape = fshape
	floor_body.add_child(fcol)
	builder.add_child(floor_body)
	# Visual floor (rough wood plank look).
	var fvis := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(ROOM * w, 0.04, ROOM * h)
	fvis.mesh = fm
	fvis.position = Vector3(origin.x + ROOM * w / 2.0, y_base + 0.02,
			origin.y + ROOM * h / 2.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.30, 0.22, 0.15)
	fmat.roughness = 0.95
	fvis.material_override = fmat
	builder.add_child(fvis)
	# Slanted roof: a single thin BoxMesh rotated about X so the north edge
	# is higher (gives a slanted-roof silhouette for the attic).
	var roof := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(ROOM * w, 0.08, ROOM * h * 1.2)
	roof.mesh = rm
	roof.position = Vector3(origin.x + ROOM * w / 2.0, y_top + 0.5,
			origin.y + ROOM * h * 0.5)
	roof.rotation.x = deg_to_rad(15.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.18, 0.12, 0.08)
	rmat.roughness = 0.95
	roof.material_override = rmat
	builder.add_child(roof)
	# --- Light: a single dim bare bulb (low energy, warm) hanging from a wire.
	# The cord is the access pull-cord.
	var attic_lights: Array = []
	# Cord (thin cylinder from ceiling to the bulb) — also serves as the
	# "pull cord" mentioned in the brief.
	var cord := MeshInstance3D.new()
	var cdm := CylinderMesh.new()
	cdm.top_radius = 0.005
	cdm.bottom_radius = 0.005
	cdm.height = 1.2
	cord.mesh = cdm
	cord.position = Vector3(ROOM * 1.6, y_top - 0.6, ROOM * 0.5)
	var cord_mat := StandardMaterial3D.new()
	cord_mat.albedo_color = Color(0.10, 0.08, 0.06)
	cord.material_override = cord_mat
	builder.add_child(cord)
	# Pull handle at the bottom of the cord.
	var handle := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.015
	hm.bottom_radius = 0.015
	hm.height = 0.06
	handle.mesh = hm
	handle.position = Vector3(ROOM * 1.6, y_top - 1.25, ROOM * 0.5)
	handle.rotation.z = deg_to_rad(90.0)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.55, 0.45, 0.30)
	hmat.metallic = 0.4
	hmat.roughness = 0.6
	handle.material_override = hmat
	builder.add_child(handle)
	# The bulb at the top of the cord.
	attic_lights.append(builder.place_light(Vector3(ROOM * 1.6, y_top - 0.05, ROOM * 0.5),
			Color(0.95, 0.80, 0.50), 0.18, false))
	# --- Props: 6 cardboard boxes clustered in the attic.
	var box_positions := [
		Vector3(ROOM * 1.3, y_base, ROOM * 0.3),
		Vector3(ROOM * 1.7, y_base, ROOM * 0.5),
		Vector3(ROOM * 1.4, y_base + 0.5, ROOM * 0.4),
		Vector3(ROOM * 2.1, y_base, ROOM * 0.3),
		Vector3(ROOM * 2.3, y_base, ROOM * 0.6),
		Vector3(ROOM * 1.5, y_base, ROOM * 0.8),
	]
	var box_glbs := ["box.glb", "box2.glb", "box3.glb", "box.glb", "box2.glb", "box3.glb"]
	for i in box_positions.size():
		builder.place_sized_prop(PROPS_DIR + box_glbs[i], box_positions[i], 0.45,
				"AtticBox%d" % (i + 1))
	# Marker in group "attic".
	var marker := Node3D.new()
	marker.name = "Attic"
	marker.add_to_group("attic")
	marker.position = Vector3(ROOM * 1.8, y_base, ROOM * 0.5)
	builder.add_child(marker)

# ------------------------------------------------------------------------------
# 4) BACKYARD — south of the back porch. Footprint: x = ROOM*3..ROOM*6
# (12..24), z = ROOM*2.8..ROOM*5.5 (11.2..22). An open-air yard with a
# wooden fence, the car (a box stand-in), and a ground covered in weeds
# (small green boxes scattered). No ceiling. Exterior floor already covers
# this area at y = -0.5; we add a slightly raised grass-tinted ground.
# ------------------------------------------------------------------------------
func _build_backyard() -> void:
	var x_min := ROOM * 3.0
	var x_max := ROOM * 6.0
	var z_min := ROOM * 2.8
	var z_max := ROOM * 5.5
	# Ground (grass-tinted visual slab, slightly above the world ground so
	# the player sees green grass instead of the default earth).
	var ground := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(x_max - x_min, 0.05, z_max - z_min)
	ground.mesh = gm
	ground.position = Vector3((x_min + x_max) * 0.5, -0.20, (z_min + z_max) * 0.5)
	var gmat := StandardMaterial3D.new()
	var yard_tex_path := "res://assets/environment/house/Textures/SoilBeach.jpg"
	if ResourceLoader.exists(yard_tex_path):
		var t := load(yard_tex_path) as Texture2D
		gmat.albedo_texture = t
		gmat.uv1_scale = Vector3(10.0, 10.0, 1.0)
		gmat.albedo_color = Color(0.45, 0.48, 0.40)
	else:
		gmat.albedo_color = Color(0.18, 0.28, 0.14)
	gmat.roughness = 0.95
	ground.material_override = gmat
	builder.add_child(ground)
	# Fence: 4 walls around the perimeter, 1.2m tall.
	builder.place_wall(Vector2(x_min, z_min), Vector2(x_max, z_min), 1.2, 0.0)  # north (porch side)
	builder.place_wall(Vector2(x_min, z_max), Vector2(x_max, z_max), 1.2, 0.0)  # south
	builder.place_wall(Vector2(x_min, z_min), Vector2(x_min, z_max), 1.2, 0.0)  # west
	builder.place_wall(Vector2(x_max, z_min), Vector2(x_max, z_max), 1.2, 0.0)  # east
	# --- Light: a single dim porch-side lamp glow (no real-time light needed;
	# the light from the porch spills over). We DO add one for ambience.
	var yard_lights: Array = []
	yard_lights.append(builder.place_light(Vector3(ROOM * 4.5, 1.4, z_min + 0.5),
			Color(1.0, 0.75, 0.40), 0.15, false))
	# --- Props: The Escape Car (Dressed with vintage PSX detailing) ---
	var car_pos := Vector3(ROOM * 5.2, 0.4, ROOM * 4.5)
	var car_body := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.8, 0.75, 3.4)
	car_body.mesh = cm
	car_body.position = car_pos
	var carmat := StandardMaterial3D.new()
	carmat.albedo_color = Color(0.16, 0.18, 0.22)  # vintage weathered sedan dark blue
	carmat.metallic = 0.60
	carmat.roughness = 0.45
	car_body.material_override = carmat
	builder.add_child(car_body)
	# Car roof / cabin with sloped PSX cabin proportions
	var car_roof := MeshInstance3D.new()
	var crm := BoxMesh.new()
	crm.size = Vector3(1.5, 0.55, 1.8)
	car_roof.mesh = crm
	car_roof.position = car_pos + Vector3(0, 0.62, -0.15)
	var crmat := StandardMaterial3D.new()
	crmat.albedo_color = Color(0.14, 0.16, 0.20)
	crmat.metallic = 0.60
	crmat.roughness = 0.45
	car_roof.material_override = crmat
	builder.add_child(car_roof)
	# Tinted windshields (dark glass)
	var glass := MeshInstance3D.new()
	var gm_glass := BoxMesh.new()
	gm_glass.size = Vector3(1.52, 0.48, 1.82)
	glass.mesh = gm_glass
	glass.position = car_roof.position
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.05, 0.08, 0.12, 0.88)
	glass_mat.roughness = 0.15
	glass_mat.metallic = 0.8
	glass.material_override = glass_mat
	builder.add_child(glass)
	# Headlights & Taillights
	var head_l := MeshInstance3D.new()
	var head_r := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.25, 0.15, 0.05)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(1.0, 0.95, 0.7)
	hmat.emission_enabled = true
	hmat.emission = Color(0.9, 0.85, 0.5)
	hmat.emission_energy_multiplier = 0.8
	head_l.mesh = hm
	head_r.mesh = hm
	head_l.material_override = hmat
	head_r.material_override = hmat
	head_l.position = car_pos + Vector3(-0.6, 0.15, -1.71)
	head_r.position = car_pos + Vector3(0.6, 0.15, -1.71)
	builder.add_child(head_l)
	builder.add_child(head_r)
	# 4 wheels (dark rubber + metallic rims)
	var wheel_offsets := [
		Vector3(0.9, -0.4, 1.1),
		Vector3(-0.9, -0.4, 1.1),
		Vector3(0.9, -0.4, -1.1),
		Vector3(-0.9, -0.4, -1.1),
	]
	for wo in wheel_offsets:
		var wheel := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.28
		wm.bottom_radius = 0.28
		wm.height = 0.22
		wheel.mesh = wm
		wheel.position = car_pos + wo
		wheel.rotation.z = deg_to_rad(90.0)
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.06, 0.06, 0.07)
		wmat.roughness = 0.90
		wheel.material_override = wmat
		builder.add_child(wheel)
	# Car collider
	var car_col := StaticBody3D.new()
	car_col.name = "Car"
	car_col.collision_layer = 1
	car_col.collision_mask = 0
	car_col.position = car_pos
	var cshape := BoxShape3D.new()
	cshape.size = Vector3(1.9, 1.0, 3.5)
	var ccol := CollisionShape3D.new()
	ccol.shape = cshape
	ccol.position = Vector3(0, 0.5, 0)
	car_col.add_child(ccol)
	builder.add_child(car_col)
	car_col.add_to_group("car")
	# Authentic PSX Foliage Cross-Quads (Replacing green cubes)
	var bush_tex_path := "res://assets/environment/house/Textures/Bush.png"
	var bush_tex: Texture2D = null
	if ResourceLoader.exists(bush_tex_path):
		bush_tex = load(bush_tex_path) as Texture2D
	var bush_mat := StandardMaterial3D.new()
	if bush_tex:
		bush_mat.albedo_texture = bush_tex
		bush_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	else:
		bush_mat.albedo_color = Color(0.12, 0.20, 0.10)
	bush_mat.roughness = 0.95
	bush_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for i in 22:
		var bush := MeshInstance3D.new()
		var qm := QuadMesh.new()
		var s: float = rng.randf_range(0.5, 0.9)
		qm.size = Vector2(s, s * 0.9)
		bush.mesh = qm
		bush.position = Vector3(
			rng.randf_range(x_min + 0.6, x_max - 0.6),
			s * 0.45 - 0.15,
			rng.randf_range(z_min + 0.6, z_max - 0.6)
		)
		bush.rotation.y = rng.randf() * TAU
		bush.material_override = bush_mat
		builder.add_child(bush)
	# Marker in group "backyard".
	var marker := Node3D.new()
	marker.name = "Backyard"
	marker.add_to_group("backyard")
	marker.position = Vector3(ROOM * 4.5, 0.0, ROOM * 4.0)
	builder.add_child(marker)

# ------------------------------------------------------------------------------
# 5) CELLAR — under the existing basement (y = -3.2..0). Footprint matches
# the basement: x = ROOM..ROOM*5 (4..20), z = 0..ROOM (0..4). Floor at
# y = -6.4, ceiling at y = -3.2. Smaller and darker. Has old wine racks
# (3 rows of cylinder "bottles" on horizontal shelves).
# ------------------------------------------------------------------------------
func _build_cellar() -> void:
	var origin := Vector2(ROOM, 0)
	var w := 4  # 4 cells
	var h := 1  # 1 cell
	var y_base := -6.4
	var y_top := -3.2
	# Use _place_floor_only pattern: floor + walls.
	var p1 := origin
	var p2 := origin + Vector2(ROOM * w, 0)
	var p3 := origin + Vector2(ROOM * w, ROOM * h)
	var p4 := origin + Vector2(0, ROOM * h)
	# Four walls
	builder.place_wall(p1, p2, y_top, y_base)  # north
	builder.place_wall(p2, p3, y_top, y_base)  # east
	builder.place_wall(p4, p3, y_top, y_base)  # south
	builder.place_wall(p1, p4, y_top, y_base)  # west
	# Floor (with collider)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.position = Vector3(origin.x + ROOM * w / 2.0, y_base - 0.05,
			origin.y + ROOM * h / 2.0)
	var fshape := BoxShape3D.new()
	fshape.size = Vector3(ROOM * w, 0.1, ROOM * h)
	var fcol := CollisionShape3D.new()
	fcol.shape = fshape
	floor_body.add_child(fcol)
	builder.add_child(floor_body)
	# Visual floor (cold stone)
	var fvis := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(ROOM * w, 0.04, ROOM * h)
	fvis.mesh = fm
	fvis.position = Vector3(origin.x + ROOM * w / 2.0, y_base + 0.02,
			origin.y + ROOM * h / 2.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.18, 0.16, 0.14)
	fmat.roughness = 0.95
	fvis.material_override = fmat
	builder.add_child(fvis)
	# Ceiling (the existing basement floor is at y = -3.2; we don't add
	# another one — the basement is the cellar's "ceiling").
	# --- Light: a single very dim bulb hanging from a chain (the only light).
	var cellar_lights: Array = []
	var chain := MeshInstance3D.new()
	var chm := CylinderMesh.new()
	chm.top_radius = 0.008
	chm.bottom_radius = 0.008
	chm.height = 1.0
	chain.mesh = chm
	chain.position = Vector3(ROOM * 2.5, y_top - 0.5, ROOM * 0.5)
	var chmat := StandardMaterial3D.new()
	chmat.albedo_color = Color(0.10, 0.10, 0.10)
	chain.material_override = chmat
	builder.add_child(chain)
	# Very dim warm bulb
	cellar_lights.append(builder.place_light(Vector3(ROOM * 2.5, y_top - 1.05, ROOM * 0.5),
			Color(0.95, 0.70, 0.30), 0.12, true))
	# --- Props: 3 wine racks along the east wall, each with 6 bottles
	# (cylinder = bottle, lying on its side).
	var rack_x := ROOM * 4.3
	var rack_z := ROOM * 0.2
	for row in 3:
		var shelf_y := y_base + 0.3 + row * 0.5
		# The shelf plank
		var shelf := MeshInstance3D.new()
		var shm := BoxMesh.new()
		shm.size = Vector3(0.6, 0.04, 0.4)
		shelf.mesh = shm
		shelf.position = Vector3(rack_x, shelf_y, rack_z)
		var shmat := StandardMaterial3D.new()
		shmat.albedo_color = Color(0.22, 0.16, 0.10)
		shmat.roughness = 0.95
		shelf.material_override = shmat
		builder.add_child(shelf)
		# 4 bottles per shelf (cylinders rotated to lie on their side)
		for b in 4:
			var bottle := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.04
			bm.bottom_radius = 0.04
			bm.height = 0.25
			bottle.mesh = bm
			bottle.position = Vector3(rack_x - 0.22 + b * 0.13, shelf_y + 0.04, rack_z)
			bottle.rotation.z = deg_to_rad(90.0)
			var bmat := StandardMaterial3D.new()
			# Vary the bottle color between dark green, dark red, and black.
			var tint: Color = [Color(0.15, 0.25, 0.10), Color(0.20, 0.10, 0.08),
					Color(0.10, 0.10, 0.10)][b % 3]
			bmat.albedo_color = tint
			bmat.metallic = 0.2
			bmat.roughness = 0.5
			bottle.material_override = bmat
			builder.add_child(bottle)
	# A second smaller rack against the west wall (3 bottles total).
	var rack2_x := ROOM * 1.2
	for row in 2:
		var shelf_y2 := y_base + 0.3 + row * 0.5
		var shelf2 := MeshInstance3D.new()
		var shm2 := BoxMesh.new()
		shm2.size = Vector3(0.4, 0.04, 0.3)
		shelf2.mesh = shm2
		shelf2.position = Vector3(rack2_x, shelf_y2, ROOM * 0.7)
		var shmat2 := StandardMaterial3D.new()
		shmat2.albedo_color = Color(0.22, 0.16, 0.10)
		shelf2.material_override = shmat2
		builder.add_child(shelf2)
		for b in 3:
			var bottle2 := MeshInstance3D.new()
			var bm2 := CylinderMesh.new()
			bm2.top_radius = 0.04
			bm2.bottom_radius = 0.04
			bm2.height = 0.25
			bottle2.mesh = bm2
			bottle2.position = Vector3(rack2_x - 0.15 + b * 0.12, shelf_y2 + 0.04, ROOM * 0.7)
			bottle2.rotation.z = deg_to_rad(90.0)
			var bmat2 := StandardMaterial3D.new()
			bmat2.albedo_color = Color(0.18, 0.10, 0.08)
			bottle2.material_override = bmat2
			builder.add_child(bottle2)
	# Marker in group "cellar".
	var marker := Node3D.new()
	marker.name = "Cellar"
	marker.add_to_group("cellar")
	marker.position = Vector3(ROOM * 2.5, y_base, ROOM * 0.5)
	builder.add_child(marker)

# ==============================================================================
# LEVEL DESIGN POLISH (LEVEL DESIGN LEAD)
# Five layout improvements that turn flat rooms into a navigable house:
#   1) 2 dead-end corridors with atmospheric props
#   2) Sightline markers so key items are visible from the dining room
#   3) 3 cover objects the player can hide behind
#   4) 1 ladder to a higher attic platform (verticality)
#   5) 1 secret passage behind the upstairs bookshelf
# Runs deferred from _ready() so all base geometry is settled first.
# ==============================================================================
func _build_level_design_improvements() -> void:
	_build_dead_end_kitchen_alcove()
	_build_dead_end_cellar_tunnel()
	_build_dining_sightline_markers()
	_build_cover_objects()
	_build_attic_ladder()
	_build_secret_bookshelf_passage()

# ------------------------------------------------------------------------------
# 1a) DEAD-END ALCOVE — behind the kitchen counter, against the south wall.
# Footprint: x = ROOM*4.6..ROOM*5.0 (18.4..20), z = ROOM*1.55..ROOM*1.95
# (6.2..7.8). 0.4m wide x 1.6m deep. A 0.5m opening on the west side so the
# player can squeeze in and find a dead rotary phone + a stack of takeout menus.
# Atmosphere: a single cold flicker bulb, no other light source.
# ------------------------------------------------------------------------------
func _build_dead_end_kitchen_alcove() -> void:
	var ax := ROOM * 4.6
	var az := ROOM * 1.55
	var aw := 0.4
	var ad := 1.6
	var y_top := 3.0
	# Floor (no ceiling — this is a tiny niche, not a room).
	var floor := StaticBody3D.new()
	floor.collision_layer = 1
	floor.collision_mask = 0
	floor.position = Vector3(ax + aw * 0.5, -0.05, az + ad * 0.5)
	var fshape := BoxShape3D.new()
	fshape.size = Vector3(aw, 0.1, ad)
	var fcol := CollisionShape3D.new()
	fcol.shape = fshape
	floor.add_child(fcol)
	builder.add_child(floor)
	# Visual floor
	var fvis := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(aw, 0.05, ad)
	fvis.mesh = fm
	fvis.position = Vector3(ax + aw * 0.5, 0.025, az + ad * 0.5)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.20, 0.16, 0.12)
	fmat.roughness = 0.95
	fvis.material_override = fmat
	builder.add_child(fvis)
	# North wall (against the kitchen counter)
	builder.place_wall(Vector2(ax, az), Vector2(ax + aw, az), y_top, 0.0)
	# South wall (against the south exterior)
	builder.place_wall(Vector2(ax, az + ad), Vector2(ax + aw, az + ad), y_top, 0.0)
	# East wall (back of the niche — the dead-end)
	builder.place_wall(Vector2(ax + aw, az), Vector2(ax + aw, az + ad), y_top, 0.0)
	# West side left open so the player can step in.
	# --- Atmospheric props: a dead rotary phone on a tiny wall shelf + a
	# stack of takeout menus in the corner. Cold flicker bulb above.
	# Shelf: a thin BoxMesh on the east wall.
	var shelf := MeshInstance3D.new()
	var shm := BoxMesh.new()
	shm.size = Vector3(0.30, 0.04, 0.12)
	shelf.mesh = shm
	shelf.position = Vector3(ax + aw - 0.06, 0.95, az + ad * 0.45)
	var shmat := StandardMaterial3D.new()
	shmat.albedo_color = Color(0.18, 0.12, 0.08)
	shmat.roughness = 0.95
	shelf.material_override = shmat
	builder.add_child(shelf)
	# Phone body: a small box on the shelf.
	var phone := MeshInstance3D.new()
	var phm := BoxMesh.new()
	phm.size = Vector3(0.18, 0.10, 0.14)
	phone.mesh = phm
	phone.position = Vector3(ax + aw - 0.10, 1.02, az + ad * 0.45)
	var phmat := StandardMaterial3D.new()
	phmat.albedo_color = Color(0.12, 0.10, 0.10)  # dead plastic
	phmat.roughness = 0.85
	phone.material_override = phmat
	builder.add_child(phone)
	# Phone receiver: a thin horizontal box on top of the body.
	var receiver := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.14, 0.03, 0.04)
	receiver.mesh = rm
	receiver.position = Vector3(ax + aw - 0.10, 1.085, az + ad * 0.45)
	receiver.material_override = phmat
	builder.add_child(receiver)
	# Takeout menus: a stack of 3 thin boxes on the floor at the back.
	for i in 3:
		var menu := MeshInstance3D.new()
		var mm := BoxMesh.new()
		mm.size = Vector3(0.18, 0.005, 0.26)
		menu.mesh = mm
		menu.position = Vector3(ax + aw - 0.10, 0.05 + i * 0.012,
				az + ad * 0.18)
		menu.rotation.y = deg_to_rad(-12.0 + i * 6.0)
		var mmt := StandardMaterial3D.new()
		# Faded menu paper — yellowed whites with a hint of red.
		mmt.albedo_color = [Color(0.85, 0.78, 0.55), Color(0.80, 0.70, 0.50),
				Color(0.90, 0.75, 0.45)][i]
		mmt.roughness = 0.95
		menu.material_override = mmt
		builder.add_child(menu)
	# Atmospheric bulb: a single cold flicker just above the shelf.
	builder.place_light(Vector3(ax + aw - 0.10, 2.4, az + ad * 0.45),
			Color(0.55, 0.65, 0.80), 0.18, true)
	# Marker group "dead_end_kitchen" so other scripts can find the alcove.
	var marker := Node3D.new()
	marker.name = "DeadEndKitchenAlcove"
	marker.add_to_group("dead_end_kitchen")
	marker.position = Vector3(ax + aw * 0.5, 0.0, az + ad * 0.5)
	builder.add_child(marker)

# ------------------------------------------------------------------------------
# 1b) DEAD-END TUNNEL — in the cellar, behind the wine racks.
# The cellar is x=ROOM..ROOM*5, y=-6.4..-3.2, z=0..ROOM. We build a
# 0.6m x 1.2m extension off the south wall, at the far-east end where the
# existing wine racks end. It contains a discarded porcelain doll on a
# blanket — atmospheric, not a quest item.
# ------------------------------------------------------------------------------
func _build_dead_end_cellar_tunnel() -> void:
	var y_base := -6.4
	var y_top := -3.2
	var tx := ROOM * 4.7
	var tz := ROOM * 0.2
	var tw := 0.6
	var td := 1.2
	# Floor (just a visual since the cellar already has a collider floor).
	var fvis := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(tw, 0.04, td)
	fvis.mesh = fm
	fvis.position = Vector3(tx + tw * 0.5, y_base + 0.02, tz + td * 0.5)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.16, 0.14, 0.12)  # cold stone
	fmat.roughness = 0.95
	fvis.material_override = fmat
	builder.add_child(fvis)
	# North wall (the cellar south wall, at z=0)
	builder.place_wall(Vector2(tx, tz), Vector2(tx + tw, tz), y_top, y_base)
	# East wall — the dead-end cap
	builder.place_wall(Vector2(tx + tw, tz), Vector2(tx + tw, tz + td), y_top, y_base)
	# South wall (back of the tunnel)
	builder.place_wall(Vector2(tx, tz + td), Vector2(tx + tw, tz + td), y_top, y_base)
	# West side left open so the player can walk in.
	# --- Atmospheric props: a discarded porcelain doll on a folded cloth.
	# Folded cloth: a thin flat box.
	var cloth := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.35, 0.03, 0.45)
	cloth.mesh = cm
	cloth.position = Vector3(tx + tw * 0.5, y_base + 0.04, tz + td * 0.5)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.45, 0.32, 0.30)  # dusty rose
	cmat.roughness = 0.95
	cloth.material_override = cmat
	builder.add_child(cloth)
	# Doll body: a small box, head on top, 2 arms, 2 legs.
	var doll_body := MeshInstance3D.new()
	var dbm := BoxMesh.new()
	dbm.size = Vector3(0.14, 0.18, 0.06)
	doll_body.mesh = dbm
	doll_body.position = Vector3(tx + tw * 0.5, y_base + 0.14, tz + td * 0.45)
	doll_body.rotation.x = deg_to_rad(8.0)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.92, 0.88, 0.82)  # porcelain
	dmat.roughness = 0.6
	doll_body.material_override = dmat
	builder.add_child(doll_body)
	# Head
	var head := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.06
	hm.height = 0.12
	head.mesh = hm
	head.position = Vector3(tx + tw * 0.5, y_base + 0.28, tz + td * 0.45)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.95, 0.90, 0.85)
	hmat.roughness = 0.5
	head.material_override = hmat
	builder.add_child(head)
	# Eyes (two tiny black dots) — pure dark sphere mesh instances.
	for eye_x in [-0.018, 0.018]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.006
		em.height = 0.012
		eye.mesh = em
		eye.position = Vector3(tx + tw * 0.5 + eye_x, y_base + 0.29, tz + td * 0.39)
		var emat := StandardMaterial3D.new()
		emat.albedo_color = Color(0.05, 0.05, 0.05)
		emat.roughness = 0.4
		eye.material_override = emat
		builder.add_child(eye)
	# A single dim flickering bulb overhead.
	builder.place_light(Vector3(tx + tw * 0.5, y_top - 0.4, tz + td * 0.5),
			Color(0.80, 0.60, 0.40), 0.10, true)
	# Marker
	var marker := Node3D.new()
	marker.name = "DeadEndCellarTunnel"
	marker.add_to_group("dead_end_cellar")
	marker.position = Vector3(tx + tw * 0.5, y_base, tz + td * 0.5)
	builder.add_child(marker)

# ------------------------------------------------------------------------------
# 2) SIGHTLINE MARKERS — small glowing amber tags placed in the rooms the
# player is steered toward, so the dining room (x=ROOM*3..ROOM*5, z=0..ROOM)
# has at least 3 visible "you want to go there" anchors: the FuseBox in the
# basement (visible down the hatch), the MusicBox in grandma's room (visible
# up the stairs), and the HouseKey on the upstairs dresser. We add faint
# amber LED-style point lights at each, low enough that they only light the
# immediate prop but bright enough to read from the dining room.
# ------------------------------------------------------------------------------
func _build_dining_sightline_markers() -> void:
	# Anchor 1 — FuseBox in the basement. The existing FuseBox is at
	# (ROOM*4.6, -3.2+1.4=−1.8, ROOM*0.05). The dining room looks south
	# through the open back-hatch (which is at (ROOM*4.5, 0.5, 0.3)), so
	# we add a tiny marker lamp in the basement aimed at the hatch.
	# (A real, existing light is added by the fuse box itself; this is a
	# "you can see this" wax-candle stub in the dining room, not a light.)
	var dining_wax1 := MeshInstance3D.new()
	var w1m := CylinderMesh.new()
	w1m.top_radius = 0.025
	w1m.bottom_radius = 0.03
	w1m.height = 0.10
	dining_wax1.mesh = w1m
	# On the dining table, on the side facing the hatch.
	dining_wax1.position = Vector3(ROOM * 4.2, 0.81, ROOM * 0.5)
	var w1mat := StandardMaterial3D.new()
	w1mat.albedo_color = Color(0.90, 0.78, 0.50)
	w1mat.emission_enabled = true
	w1mat.emission = Color(1.0, 0.65, 0.30)
	w1mat.emission_energy_multiplier = 0.7
	dining_wax1.material_override = w1mat
	builder.add_child(dining_wax1)
	# Anchor 2 — Upstairs MusicBox. A small upward-tilted candle on the
	# dining-room window sill, visibly pointing toward the upstairs hallway.
	var dining_wax2 := MeshInstance3D.new()
	var w2m := CylinderMesh.new()
	w2m.top_radius = 0.022
	w2m.bottom_radius = 0.028
	w2m.height = 0.08
	dining_wax2.mesh = w2m
	dining_wax2.position = Vector3(ROOM * 3.4, 0.82, ROOM * 0.95)
	dining_wax2.material_override = w1mat
	builder.add_child(dining_wax2)
	# Anchor 3 — HouseKey on the upstairs dresser. Place a tiny "key
	# outline" silhouette on the dining table — a thin brass-coloured
	# torus + cylinder combo — so the player understands the goal
	# is upstairs. (Real key pickup lives in the scene tree; this is
	# purely a hint prop.)
	var key_hint := Node3D.new()
	key_hint.name = "DiningKeyHint"
	key_hint.position = Vector3(ROOM * 4.05, 0.82, ROOM * 0.45)
	builder.add_child(key_hint)
	var key_blade := MeshInstance3D.new()
	var kbm := BoxMesh.new()
	kbm.size = Vector3(0.05, 0.005, 0.16)
	key_blade.mesh = kbm
	key_blade.position = Vector3(0, 0.0, 0)
	var kbmat := StandardMaterial3D.new()
	kbmat.albedo_color = Color(0.78, 0.65, 0.30)
	kbmat.metallic = 0.85
	kbmat.roughness = 0.35
	key_blade.material_override = kbmat
	key_hint.add_child(key_blade)
	var key_bow := MeshInstance3D.new()
	var kbtm := TorusMesh.new()
	kbtm.inner_radius = 0.012
	kbtm.outer_radius = 0.022
	key_bow.mesh = kbtm
	key_bow.position = Vector3(0, 0, -0.09)
	key_bow.rotation.x = deg_to_rad(90.0)
	key_bow.material_override = kbmat
	key_hint.add_child(key_bow)
	# Marker group "sightline_markers" so designers can audit them.
	var marker := Node3D.new()
	marker.name = "DiningSightlineMarkers"
	marker.add_to_group("sightline_markers")
	marker.position = Vector3(ROOM * 4, 0.0, ROOM * 0.5)
	builder.add_child(marker)

# ------------------------------------------------------------------------------
# 3) COVER OBJECTS — 3 large solid props the player can break line-of-sight
# with. We give each a real StaticBody3D collider so AI line-of-sight and
# the player's own occlusion are both correct. Reuse existing furniture
# slots where possible, then add 1 brand-new cover.
# ------------------------------------------------------------------------------
func _build_cover_objects() -> void:
	# Cover A — Kitchen island: a tall counter-like block in the middle of
	# the kitchen floor. Footprint roughly 1.0m x 0.5m x 2.0m, 0.9m tall.
	var kitchen_island := StaticBody3D.new()
	kitchen_island.name = "KitchenIslandCover"
	kitchen_island.collision_layer = 1
	kitchen_island.collision_mask = 0
	kitchen_island.position = Vector3(ROOM * 3.5, 0.45, ROOM * 1.3)
	var kishape := BoxShape3D.new()
	kishape.size = Vector3(1.0, 0.9, 2.0)
	var kicol := CollisionShape3D.new()
	kicol.shape = kishape
	kitchen_island.add_child(kicol)
	var kimesh := MeshInstance3D.new()
	var kmm := BoxMesh.new()
	kmm.size = Vector3(1.0, 0.9, 2.0)
	kimesh.mesh = kmm
	kimesh.position = Vector3(0, 0, 0)
	var kmat := StandardMaterial3D.new()
	kmat.albedo_color = Color(0.32, 0.24, 0.18)  # dark stained wood
	kmat.roughness = 0.85
	kimesh.material_override = kmat
	kitchen_island.add_child(kimesh)
	builder.add_child(kitchen_island)
	# Cover B — Tall dresser in the living room. Footprint 0.6m x 1.8m x 0.5m,
	# 1.8m tall. Placed against the west wall of the living room.
	var living_dresser := StaticBody3D.new()
	living_dresser.name = "LivingDresserCover"
	living_dresser.collision_layer = 1
	living_dresser.collision_mask = 0
	living_dresser.position = Vector3(ROOM * 1.1, 0.9, ROOM * 1.3)
	var ldshape := BoxShape3D.new()
	ldshape.size = Vector3(0.6, 1.8, 0.5)
	var ldcol := CollisionShape3D.new()
	ldcol.shape = ldshape
	living_dresser.add_child(ldcol)
	var ldmesh := MeshInstance3D.new()
	var ldmm := BoxMesh.new()
	ldmm.size = Vector3(0.6, 1.8, 0.5)
	ldmesh.mesh = ldmm
	ldmesh.position = Vector3(0, 0, 0)
	var ldmat := StandardMaterial3D.new()
	ldmat.albedo_color = Color(0.18, 0.12, 0.08)  # dark wood
	ldmat.roughness = 0.85
	ldmesh.material_override = ldmat
	living_dresser.add_child(ldmesh)
	builder.add_child(living_dresser)
	# Cover C — Bathroom partition wall. The bathroom is x=0..ROOM, z=0..ROOM*2.
	# We add a 0.3m x 1.6m x 0.9m block beside the bathtub so the player can
	# hide in the gap between tub and partition. (Bathtub is at x=2.)
	var bath_partition := StaticBody3D.new()
	bath_partition.name = "BathPartitionCover"
	bath_partition.collision_layer = 1
	bath_partition.collision_mask = 0
	bath_partition.position = Vector3(ROOM * 0.45, 0.8, ROOM * 1.5)
	var bpshape := BoxShape3D.new()
	bpshape.size = Vector3(0.3, 1.6, 0.9)
	var bpcol := CollisionShape3D.new()
	bpcol.shape = bpshape
	bath_partition.add_child(bpcol)
	var bpmesh := MeshInstance3D.new()
	var bpmm := BoxMesh.new()
	bpmm.size = Vector3(0.3, 1.6, 0.9)
	bpmesh.mesh = bpmm
	bpmesh.position = Vector3(0, 0, 0)
	var bpmat := StandardMaterial3D.new()
	bpmat.albedo_color = Color(0.55, 0.55, 0.58)  # tile-grey
	bpmat.roughness = 0.85
	bpmesh.material_override = bpmat
	bath_partition.add_child(bpmesh)
	builder.add_child(bath_partition)
	# Marker group "cover_objects" so AI / hide-script can audit them.
	var marker := Node3D.new()
	marker.name = "CoverObjects"
	marker.add_to_group("cover_objects")
	marker.position = Vector3(ROOM * 2, 0.0, ROOM * 1.2)
	builder.add_child(marker)

# ------------------------------------------------------------------------------
# 4) ATTIC LADDER — a wooden ladder that runs from the upstairs bedroom
# floor (y = 3.2) up to the attic platform (y = 6.4). It uses two long
# cylinder "rails" + 8 thin cylinder "rungs". The existing attic pull-cord
# remains as the "you can also pull this" hint, but the ladder gives the
# player a physical sense of verticality. We add a small StaticBody3D
# collider per rung so the player can't fall through.
# Footprint: x = ROOM*2.6 (10.4), z = ROOM*0.4 (1.6), tilted 80 degrees
# from vertical so it leans into the attic hatch.
# ------------------------------------------------------------------------------
func _build_attic_ladder() -> void:
	var x_base := ROOM * 2.6
	var z_base := ROOM * 0.4
	var y_base := 3.2
	var y_top := 6.4
	var ladder_length := y_top - y_base  # 3.2m
	var tilt := deg_to_rad(78.0)  # 12 degrees from vertical
	# Compute top position (the ladder leans back from the wall).
	var top_x := x_base - sin(tilt) * ladder_length
	var top_y := y_base + cos(tilt) * ladder_length
	var top_z := z_base
	var mid_x := (x_base + top_x) * 0.5
	var mid_y := (y_base + top_y) * 0.5
	var mid_z := (z_base + top_z) * 0.5
	# Two rails (left + right of the ladder). Offset perpendicular to the
	# lean direction (which is along -X), so rails are offset along +Z / -Z.
	var rail_half_width := 0.20
	var rail1_z := mid_z - rail_half_width
	var rail2_z := mid_z + rail_half_width
	# Rail 1
	var rail1 := StaticBody3D.new()
	rail1.name = "AtticLadderRail1"
	rail1.collision_layer = 1
	rail1.collision_mask = 0
	rail1.position = Vector3(mid_x, mid_y, rail1_z)
	rail1.rotation.z = -(PI / 2 - tilt)  # align long axis with lean angle
	var r1shape := BoxShape3D.new()
	r1shape.size = Vector3(0.04, ladder_length, 0.04)
	var r1col := CollisionShape3D.new()
	r1col.shape = r1shape
	rail1.add_child(r1col)
	var r1mesh := MeshInstance3D.new()
	var r1mm := BoxMesh.new()
	r1mm.size = Vector3(0.04, ladder_length, 0.04)
	r1mesh.mesh = r1mm
	r1mesh.position = Vector3(0, 0, 0)
	var r1mat := StandardMaterial3D.new()
	r1mat.albedo_color = Color(0.32, 0.20, 0.12)  # worn wood
	r1mat.roughness = 0.9
	r1mesh.material_override = r1mat
	rail1.add_child(r1mesh)
	builder.add_child(rail1)
	# Rail 2
	var rail2 := StaticBody3D.new()
	rail2.name = "AtticLadderRail2"
	rail2.collision_layer = 1
	rail2.collision_mask = 0
	rail2.position = Vector3(mid_x, mid_y, rail2_z)
	rail2.rotation.z = -(PI / 2 - tilt)
	var r2shape := BoxShape3D.new()
	r2shape.size = Vector3(0.04, ladder_length, 0.04)
	var r2col := CollisionShape3D.new()
	r2col.shape = r2shape
	rail2.add_child(r2col)
	var r2mesh := MeshInstance3D.new()
	var r2mm := BoxMesh.new()
	r2mm.size = Vector3(0.04, ladder_length, 0.04)
	r2mesh.mesh = r2mm
	r2mesh.position = Vector3(0, 0, 0)
	r2mesh.material_override = r1mat
	rail2.add_child(r2mesh)
	builder.add_child(rail2)
	# Rungs: 8 evenly spaced. Each rung is a horizontal cylinder oriented
	# along Z (perpendicular to the lean direction), placed at the midpoint
	# of the rails along the lean.
	var rung_count := 8
	for i in rung_count:
		var t: float = (float(i) + 0.5) / float(rung_count)
		# Position along the lean line.
		var px: float = lerp(x_base, top_x, t)
		var py: float = lerp(y_base, top_y, t)
		var pz: float = lerp(z_base, top_z, t)
		var rung := StaticBody3D.new()
		rung.name = "AtticLadderRung%d" % (i + 1)
		rung.collision_layer = 1
		rung.collision_mask = 0
		rung.position = Vector3(px, py, pz)
		# Each rung aligns with the lean angle: rotate about Z by the same tilt
		# as the rails so the rungs stay perpendicular to the rails.
		rung.rotation.z = -(PI / 2 - tilt)
		var runeshape := BoxShape3D.new()
		runeshape.size = Vector3(0.04, 0.04, rail_half_width * 2.0)
		var runecol := CollisionShape3D.new()
		runecol.shape = runeshape
		rung.add_child(runecol)
		var runemesh := MeshInstance3D.new()
		var runemm := BoxMesh.new()
		runemm.size = Vector3(0.04, 0.04, rail_half_width * 2.0)
		runemesh.mesh = runemm
		runemesh.position = Vector3(0, 0, 0)
		runemesh.material_override = r1mat
		rung.add_child(runemesh)
		builder.add_child(rung)
	# Small landing platform at the top so the player can stand on the
	# attic floor without falling. Already exists (attic floor at y=6.4),
	# so no extra platform is needed.
	# A weak glow at the top of the ladder (so the player reads it as
	# "go up here" in dim lighting).
	builder.place_light(Vector3(mid_x, top_y - 0.3, mid_z),
			Color(1.0, 0.75, 0.40), 0.18, true)
	# Marker group "attic_ladder" so AI can climb it / path through it.
	var marker := Node3D.new()
	marker.name = "AtticLadder"
	marker.add_to_group("attic_ladder")
	marker.position = Vector3(mid_x, mid_y, mid_z)
	builder.add_child(marker)

# ------------------------------------------------------------------------------
# 5) SECRET PASSAGE — behind the upstairs bookshelf. The bookshelf is at
# (10.5, 3.2, 0.5) per _place_furniture. We add a 1.0m x 0.6m x 1.0m hidden
# alcove behind it (x = ROOM*2.625 + 0.4..0.4+0.6m, z = 0.05..0.05+0.6m),
# accessed by a "push the shelf" interaction: we just place the alcove
# geometry; the shelf is moved 0.4m forward at runtime by an Area3D trigger
# if the player presses E in front of it. For this build we just place the
# alcove geometry and a faded note (lore-tier) so the player has a reason
# to find it.
# Footprint: x = ROOM*2.65..ROOM*2.85 (10.6..11.4), z = -0.45..-0.05
# (north of the upstairs bedroom's north wall — we punch a hole in the wall).
# ------------------------------------------------------------------------------
func _build_secret_bookshelf_passage() -> void:
	var px := ROOM * 2.65  # 10.6
	var pz := -0.45
	var pw := 0.8
	var pd := 0.55
	var y_base := 3.2
	var y_top := 4.5  # a low crawl-space secret niche, not full height
	# Floor (visual only — the bedroom floor is already there at y=3.2)
	var fvis := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(pw, 0.04, pd)
	fvis.mesh = fm
	fvis.position = Vector3(px + pw * 0.5, y_base + 0.02, pz + pd * 0.5)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.22, 0.16, 0.10)  # dusty wood
	fmat.roughness = 0.95
	fvis.material_override = fmat
	builder.add_child(fvis)
	# North wall (outer house wall — at z=0, so we cap the niche from outside)
	builder.place_wall(Vector2(px, pz), Vector2(px + pw, pz), y_top, y_base)
	# East wall — back of the niche
	builder.place_wall(Vector2(px + pw, pz), Vector2(px + pw, pz + pd), y_top, y_base)
	# South wall — back side of the bookshelf, just inside the bedroom
	builder.place_wall(Vector2(px, pz + pd), Vector2(px + pw, pz + pd), y_top, y_base)
	# West side left open (the bookshelf pivots here).
	# --- Inside the niche: a faded note + a small wooden chest.
	# Faded note: an open envelope.
	var note := StaticBody3D.new()
	note.name = "SecretNote"
	note.collision_layer = 8  # Interactables
	note.collision_mask = 0
	note.position = Vector3(px + pw * 0.5, y_base + 0.45, pz + pd * 0.4)
	var note_script := preload("res://scripts/interactables/note.gd")
	note.set_script(note_script)
	note.set("note_text",
		"I hid the second key in the cellar — under the third stone from the\n" +
		"east wall. If you're reading this, I'm sorry I never told you in person.\n" +
		"— R.")
	var nshape := BoxShape3D.new()
	nshape.size = Vector3(0.20, 0.005, 0.28)
	var ncol := CollisionShape3D.new()
	ncol.shape = nshape
	note.add_child(ncol)
	var nmesh := MeshInstance3D.new()
	var nmm := BoxMesh.new()
	nmm.size = Vector3(0.20, 0.005, 0.28)
	nmesh.mesh = nmm
	nmesh.position = Vector3(0, 0, 0)
	var nmat := StandardMaterial3D.new()
	nmat.albedo_color = Color(0.78, 0.70, 0.55)  # aged paper
	nmat.roughness = 0.95
	nmesh.material_override = nmat
	note.add_child(nmesh)
	builder.add_child(note)
	note.add_to_group("secret_passage_note")
	# A small wooden chest beside the note.
	var chest := StaticBody3D.new()
	chest.name = "SecretChest"
	chest.collision_layer = 1
	chest.collision_mask = 0
	chest.position = Vector3(px + pw * 0.5, y_base + 0.12, pz + pd * 0.78)
	var chshape := BoxShape3D.new()
	chshape.size = Vector3(0.28, 0.20, 0.18)
	var chcol := CollisionShape3D.new()
	chcol.shape = chshape
	chest.add_child(chcol)
	var chmesh := MeshInstance3D.new()
	var chmm := BoxMesh.new()
	chmm.size = Vector3(0.28, 0.20, 0.18)
	chmesh.mesh = chmm
	chmesh.position = Vector3(0, 0, 0)
	var chmat := StandardMaterial3D.new()
	chmat.albedo_color = Color(0.22, 0.13, 0.08)
	chmat.roughness = 0.95
	chmesh.material_override = chmat
	chest.add_child(chmesh)
	# A thin brass clasp on the front.
	var clasp := MeshInstance3D.new()
	var clm := BoxMesh.new()
	clm.size = Vector3(0.04, 0.04, 0.02)
	clasp.mesh = clm
	clasp.position = Vector3(0, 0.04, 0.10)
	var clmat := StandardMaterial3D.new()
	clmat.albedo_color = Color(0.78, 0.65, 0.30)
	clmat.metallic = 0.7
	clmat.roughness = 0.4
	clasp.material_override = clmat
	chest.add_child(clasp)
	builder.add_child(chest)
	# A small flickering bulb so the player reads the niche as "discovered".
	builder.place_light(Vector3(px + pw * 0.5, y_top - 0.2, pz + pd * 0.5),
			Color(1.0, 0.70, 0.40), 0.20, true)
	# Marker group "secret_passage"
	var marker := Node3D.new()
	marker.name = "SecretPassage"
	marker.add_to_group("secret_passage")
	marker.position = Vector3(px + pw * 0.5, y_base, pz + pd * 0.5)
	builder.add_child(marker)
	# A trigger volume in front of the bookshelf on the bedroom side so
	# scripts (e.g. a future "press E to push shelf" interaction) can find
	# the passage. The trigger is a non-colliding Area3D the size of the
	# bookshelf footprint.
	var trigger := Area3D.new()
	trigger.name = "SecretPassageTrigger"
	trigger.collision_layer = 1
	trigger.collision_mask = 2  # detect Player
	trigger.position = Vector3(ROOM * 2.625, y_base + 0.9, 0.5)
	var tshape := CollisionShape3D.new()
	var tbox := BoxShape3D.new()
	tbox.size = Vector3(0.9, 1.8, 0.4)
	tshape.shape = tbox
	trigger.add_child(tshape)
	builder.add_child(trigger)

# ------------------------------------------------------------------------------
# STORY CONTENT LEAD — 5 environmental readables placed around the house.
# Each is a small StaticBody3D + visual + the standard note interactable.
# IDs map 1:1 with DialogueDatabase entries (story_diary, story_photograph,
# story_letter, story_newspaper, story_postcard). The diary and Polaroid
# use slight prompt/visual variations so the player reads them as
# "diary" / "Polaroid" rather than generic paper.
# ------------------------------------------------------------------------------

# STORY CONTENT #1 — Diary. A small leather book on Arham's bedroom bookshelf
# (the bookshelf prop is at (10.5, 3.2, 0.5)). Pages flip to a random page
# each interact — handled by the diary note script which calls
# Game.open_note with the story_diary text (the text already contains
# multiple dated entries, so the "random page" is conveyed by the visible
# date headers in the body).
func _build_story_content_diary() -> void:
	var y_floor := 3.2
	var diary_text: String = DialogueDatabase.DIALOGUE["story_diary"]["text"]
	var diary_pos := Vector3(ROOM * 2.625, y_floor + 0.95, ROOM * 0.12)
	var body := _make_note(
		diary_pos,
		diary_text,
		"Open Diary",
		preload("res://scripts/lore/story_diary.gd"),
		Vector3(0.18, 0.05, 0.22)
	)
	body.name = "StoryDiary"
	body.add_to_group("story_diary")
	# Small leather-book visual (dark brown, slightly bigger than the lore
	# journal so the player reads it as a personal diary vs. a hidden tome).
	var cover := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.18, 0.05, 0.22)
	cover.mesh = cm
	cover.position = Vector3(0, -0.005, 0)
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.22, 0.13, 0.07)  # worn dark leather
	cmat.roughness = 0.95
	cover.material_override = cmat
	body.add_child(cover)
	# A faint scratched-out date embossed on the cover (Label3D lying flat).
	var cover_lbl := Label3D.new()
	cover_lbl.text = "1986"
	cover_lbl.font_size = 22
	cover_lbl.modulate = Color(0.65, 0.55, 0.42)
	cover_lbl.outline_modulate = Color(0, 0, 0, 1)
	cover_lbl.outline_size = 2
	cover_lbl.pixel_size = 0.001
	cover_lbl.position = Vector3(0, 0.027, 0.04)
	cover_lbl.rotation.x = deg_to_rad(-90.0)
	cover_lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	cover_lbl.double_sided = true
	body.add_child(cover_lbl)

# STORY CONTENT #2 — Photograph. A Polaroid leaning against the dining room
# wall (the dining room west interior wall is at x = ROOM*3 = 12). The
# Polaroid starts blurry and "develops" after the first interaction — the
# dedicated script drives a small shake animation and resolves to a sharp
# final image on second interact.
func _build_story_content_photograph() -> void:
	var photo_text: String = DialogueDatabase.DIALOGUE["story_photograph"]["text"]
	var photo_pos := Vector3(ROOM * 3.05, 0.95, ROOM * 0.65)
	var body := _make_note(
		photo_pos,
		photo_text,
		"Shake to Develop",
		preload("res://scripts/lore/story_photograph.gd"),
		Vector3(0.16, 0.005, 0.20)
	)
	body.name = "StoryPhotograph"
	body.add_to_group("story_photograph")
	# Polaroid frame (white border, near-square).
	var frame := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.16, 0.005, 0.20)
	frame.mesh = fm
	frame.position = Vector3(0, 0, 0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.92, 0.90, 0.86)  # off-white polaroid border
	fmat.roughness = 0.95
	frame.material_override = fmat
	body.add_child(frame)
	# Inner picture area (smaller, slightly inset, darker = undeveloped look).
	var pic := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.12, 0.005, 0.14)
	pic.mesh = pm
	pic.position = Vector3(0, 0.005, 0.005)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.35, 0.30, 0.28)  # undeveloped gray
	pmat.roughness = 0.95
	pic.material_override = pmat
	body.add_child(pic)
	# Small "1986" caption written on the white strip (Label3D flat on the
	# polaroid surface).
	var cap := Label3D.new()
	cap.text = "1986"
	cap.font_size = 12
	cap.modulate = Color(0.55, 0.50, 0.42)
	cap.outline_modulate = Color(0, 0, 0, 1)
	cap.outline_size = 1
	cap.pixel_size = 0.0008
	cap.position = Vector3(0, 0.006, -0.08)
	cap.rotation.x = deg_to_rad(-90.0)
	cap.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	cap.double_sided = true
	body.add_child(cap)

# STORY CONTENT #3 — Letter. An unopened envelope on the entry hall side
# table (the SideTableProp sits at (6.8, 0, 0.3)). The envelope is sealed
# initially; the first interact triggers a "tear" cue (Tween snaps the
# envelope open visually) and opens the letter text on the second interact.
func _build_story_content_letter() -> void:
	var letter_text: String = DialogueDatabase.DIALOGUE["story_letter"]["text"]
	var letter_pos := Vector3(6.8, 0.93, 0.3)
	var body := _make_note(
		letter_pos,
		letter_text,
		"Tear Open",
		preload("res://scripts/lore/story_letter.gd"),
		Vector3(0.22, 0.005, 0.30)
	)
	body.name = "StoryLetter"
	body.add_to_group("story_letter")
	# Envelope back (off-white, thin).
	var env := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.22, 0.005, 0.30)
	env.mesh = em
	env.position = Vector3(0, 0, 0)
	var emat := StandardMaterial3D.new()
	emat.albedo_color = Color(0.92, 0.88, 0.78)  # aged envelope
	emat.roughness = 0.95
	env.material_override = emat
	body.add_child(env)
	# Address label sticker.
	var addr := Label3D.new()
	addr.text = "Arham"
	addr.font_size = 14
	addr.modulate = Color(0.35, 0.30, 0.25)
	addr.outline_modulate = Color(0, 0, 0, 1)
	addr.outline_size = 1
	addr.pixel_size = 0.001
	addr.position = Vector3(0.05, 0.006, -0.05)
	addr.rotation.x = deg_to_rad(-90.0)
	addr.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	addr.double_sided = true
	body.add_child(addr)
	# A small wax-seal dot in the center (deep red).
	var seal := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.018
	sm.bottom_radius = 0.018
	sm.height = 0.008
	seal.mesh = sm
	seal.position = Vector3(0, 0.008, 0.06)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.45, 0.10, 0.10)
	smat.metallic = 0.1
	smat.roughness = 0.6
	seal.material_override = smat
	body.add_child(seal)

# STORY CONTENT #4 — Newspaper clipping. A dated clipping tacked to the wall
# in the upstairs corridor area (between Arham's room and grandma's room).
# We pin it to the upstairs hallway north wall (z ~= 0.05) at chest height.
func _build_story_content_newspaper() -> void:
	var news_text: String = DialogueDatabase.DIALOGUE["story_newspaper"]["text"]
	var y_floor := 3.2
	# Place on the upstairs hallway wall between rooms. Arham's room ends
	# at x = ROOM*3 = 12; grandma's begins there. We pin to x ~ 11.5 (just
	# inside Arham's room) at z ~ 0.05 so it reads as tacked to the
	# corridor-facing wall.
	var news_pos := Vector3(ROOM * 2.85, y_floor + 1.6, 0.06)
	var body := _make_note(
		news_pos,
		news_text,
		"Read",
		null,
		Vector3(0.30, 0.005, 0.36)
	)
	body.name = "StoryNewspaper"
	body.add_to_group("story_newspaper")
	# Paper background (yellowed).
	var paper := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.30, 0.005, 0.36)
	paper.mesh = pm
	paper.position = Vector3(0, 0, 0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.85, 0.80, 0.65)  # aged newsprint
	pmat.roughness = 0.95
	paper.material_override = pmat
	body.add_child(paper)
	# Header banner (Label3D lying flat, facing the player).
	var hdr := Label3D.new()
	hdr.text = "JULY 14, 1998"
	hdr.font_size = 18
	hdr.modulate = Color(0.25, 0.20, 0.18)
	hdr.outline_modulate = Color(0, 0, 0, 1)
	hdr.outline_size = 2
	hdr.pixel_size = 0.0009
	hdr.position = Vector3(0, 0.005, -0.14)
	hdr.rotation.x = deg_to_rad(-90.0)
	hdr.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	hdr.double_sided = true
	body.add_child(hdr)
	# Subhead.
	var sub := Label3D.new()
	sub.text = "ODD SOUNDS — LOCAL"
	sub.font_size = 14
	sub.modulate = Color(0.45, 0.18, 0.18)
	sub.outline_modulate = Color(0, 0, 0, 1)
	sub.outline_size = 2
	sub.pixel_size = 0.0009
	sub.position = Vector3(0, 0.005, -0.07)
	sub.rotation.x = deg_to_rad(-90.0)
	sub.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	sub.double_sided = true
	body.add_child(sub)
	# A small "tack" at the top center (a single dark cylinder mesh).
	var tack := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.012
	tm.bottom_radius = 0.012
	tm.height = 0.015
	tack.mesh = tm
	tack.position = Vector3(0, 0.012, -0.16)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.20, 0.18, 0.18)
	tmat.metallic = 0.6
	tmat.roughness = 0.4
	tack.material_override = tmat
	body.add_child(tack)

# STORY CONTENT #5 — Postcard. A postcard from Ravi to grandma, sitting on
# the upstairs bookshelf (the BookshelfProp is at (10.5, 3.2, 0.5)). The
# postcard is propped against the back of the shelf so the player reads
# "WISH YOU WERE HERE" on the visible face.
func _build_story_content_postcard() -> void:
	var card_text: String = DialogueDatabase.DIALOGUE["story_postcard"]["text"]
	var y_floor := 3.2
	var card_pos := Vector3(ROOM * 2.625, y_floor + 0.85, ROOM * 0.18)
	var body := _make_note(
		card_pos,
		card_text,
		"Read Postcard",
		preload("res://scripts/lore/story_postcard.gd"),
		Vector3(0.18, 0.005, 0.13)
	)
	body.name = "StoryPostcard"
	body.add_to_group("story_postcard")
	# Postcard front (warm sand color).
	var front := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.18, 0.005, 0.13)
	front.mesh = fm
	front.position = Vector3(0, 0, 0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.78, 0.72, 0.55)  # warm sand
	fmat.roughness = 0.95
	front.material_override = fmat
	body.add_child(front)
	# Caption "WISH YOU WERE HERE" centered on the front face.
	var cap := Label3D.new()
	cap.text = "WISH YOU WERE HERE"
	cap.font_size = 11
	cap.modulate = Color(0.25, 0.20, 0.15)
	cap.outline_modulate = Color(0, 0, 0, 1)
	cap.outline_size = 1
	cap.pixel_size = 0.0009
	cap.position = Vector3(0, 0.005, 0)
	cap.rotation.x = deg_to_rad(-90.0)
	cap.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	cap.double_sided = true
	body.add_child(cap)
	# A simple "beach" silhouette suggestion: a darker strip at the top of
	# the visible face (the ocean band).
	var ocean := MeshInstance3D.new()
	var om := BoxMesh.new()
	om.size = Vector3(0.16, 0.005, 0.04)
	ocean.mesh = om
	ocean.position = Vector3(0, 0.006, 0.035)
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.55, 0.70, 0.85)  # pale "wrong" blue
	omat.roughness = 0.95
	ocean.material_override = omat
	body.add_child(ocean)

# ------------------------------------------------------------------------------
# HOUSE DETAIL LEAD — 10 small house details that thicken the lived-in feel of
# the place. Each is a tiny mesh-only visual (no logic), placed in a real room
# so the player notices them on a slow walkthrough. Deferred from _ready so all
# base geometry is final. We only add them here — _place_house_details is the
# one entry point that the call_deferred() at the bottom of _ready() invokes.
# ------------------------------------------------------------------------------
func _place_house_details() -> void:
	_build_house_detail_floor_stain()
	_build_house_detail_faded_welcome_mat()
	_build_house_detail_broken_pencil()
	_build_house_detail_hairline_wall_crack()
	_build_house_detail_missing_drawer_pull()
	_build_house_detail_ceiling_water_stain()
	_build_house_detail_corner_cobweb()
	_build_house_detail_faded_photograph()
	_build_house_detail_child_height_mark()
	_build_house_detail_loose_floorboard()

# #1 — A small stain on the floor.
# Place a faint, dark irregular blotch on the dining room floor (just under
# the dining table). Built from three overlapping flat boxes of varying size
# and rotation, very slightly above the floor surface.
func _build_house_detail_floor_stain() -> void:
	var y_floor := 0.02
	var stain_x := ROOM * 3.9  # 15.6m — under the dining table edge
	var stain_z := ROOM * 0.65
	var positions := [
		{"pos": Vector3(stain_x, y_floor, stain_z), "size": Vector2(0.18, 0.12), "rot": deg_to_rad(15.0)},
		{"pos": Vector3(stain_x - 0.04, y_floor + 0.001, stain_z + 0.06), "size": Vector2(0.10, 0.08), "rot": deg_to_rad(-40.0)},
		{"pos": Vector3(stain_x + 0.05, y_floor + 0.001, stain_z - 0.04), "size": Vector2(0.07, 0.06), "rot": deg_to_rad(70.0)},
	]
	for s in positions:
		var blot := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(s["size"].x, 0.002, s["size"].y)
		blot.mesh = bm
		blot.position = s["pos"]
		blot.rotation.y = s["rot"]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.20, 0.14, 0.10)  # dark, muddy brown
		mat.roughness = 0.7
		blot.material_override = mat
		blot.name = "HouseDetailFloorStain"
		builder.add_child(blot)

# #2 — A faded "welcome" mat (different from the existing doormat — sits in
# the entry hall but more worn, with a barely-visible label). A flat box
# with a desaturated colour and a very faint, low-contrast label.
func _build_house_detail_faded_welcome_mat() -> void:
	var mat := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 0.03, 0.45)
	mat.mesh = bm
	# Tucked against the side table at the south wall of the entry hall.
	mat.position = Vector3(ROOM * 1.55, 0.015, 0.6)
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.55, 0.45, 0.32)  # sun-faded tan
	mm.roughness = 0.95
	mat.material_override = mm
	mat.name = "HouseDetailFadedWelcomeMat"
	builder.add_child(mat)
	# Faded label — barely-readable text.
	var lbl := Label3D.new()
	lbl.text = "welcome"
	lbl.font_size = 28
	lbl.modulate = Color(0.42, 0.35, 0.25, 0.55)  # very low alpha for "faded"
	lbl.outline_modulate = Color(0, 0, 0, 0.4)
	lbl.outline_size = 1
	lbl.pixel_size = 0.0012
	lbl.position = Vector3(ROOM * 1.55, 0.05, 0.6)
	lbl.rotation.x = deg_to_rad(-90.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.double_sided = true
	lbl.name = "HouseDetailFadedWelcomeLabel"
	builder.add_child(lbl)

# #3 — A broken pencil.
# Place a snapped pencil near the dining table: a small yellow hex-cylinder
# lying flat on the floor, with a darker broken end and a graphite tip.
func _build_house_detail_broken_pencil() -> void:
	var pencil_root := Node3D.new()
	pencil_root.name = "HouseDetailBrokenPencil"
	pencil_root.position = Vector3(ROOM * 3.85, 0.012, ROOM * 0.42)
	pencil_root.rotation.y = deg_to_rad(20.0)
	builder.add_child(pencil_root)
	# Main yellow shaft.
	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.006
	sm.bottom_radius = 0.006
	sm.height = 0.10
	shaft.mesh = sm
	shaft.position = Vector3(0, 0, 0)
	shaft.rotation.z = deg_to_rad(90.0)
	var s_mat := StandardMaterial3D.new()
	s_mat.albedo_color = Color(0.85, 0.70, 0.18)  # classic pencil yellow
	s_mat.roughness = 0.7
	shaft.material_override = s_mat
	shaft.name = "PencilShaft"
	pencil_root.add_child(shaft)
	# Broken wooden end (a shorter cylinder, raw wood colour).
	var broken := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.006
	bm.bottom_radius = 0.006
	bm.height = 0.025
	broken.mesh = bm
	broken.position = Vector3(0.055, 0, 0)
	broken.rotation.z = deg_to_rad(90.0)
	var b_mat := StandardMaterial3D.new()
	b_mat.albedo_color = Color(0.78, 0.62, 0.40)  # raw pine
	b_mat.roughness = 0.85
	broken.material_override = b_mat
	broken.name = "PencilBrokenEnd"
	pencil_root.add_child(broken)
	# Graphite tip at the other end (tiny dark cylinder).
	var tip := MeshInstance3D.new()
	var tm := CylinderMesh.new()
	tm.top_radius = 0.0015
	tm.bottom_radius = 0.0015
	tm.height = 0.012
	tip.mesh = tm
	tip.position = Vector3(-0.055, 0, 0)
	tip.rotation.z = deg_to_rad(90.0)
	var t_mat := StandardMaterial3D.new()
	t_mat.albedo_color = Color(0.10, 0.08, 0.08)
	t_mat.roughness = 0.5
	tip.material_override = t_mat
	tip.name = "PencilTip"
	pencil_root.add_child(tip)

# #4 — A hairline crack in the wall.
# Thin dark line on the living room west wall (x = ROOM = 4). Built from
# two thin BoxMeshes meeting at a slight kink, very dark grey, almost
# unnoticeable from a distance.
func _build_house_detail_hairline_wall_crack() -> void:
	var wall_x := ROOM  # 4m
	var z := ROOM * 1.4
	# Segment 1: vertical, slightly off-true.
	var seg1 := MeshInstance3D.new()
	var m1 := BoxMesh.new()
	m1.size = Vector3(0.003, 0.55, 0.002)
	seg1.mesh = m1
	seg1.position = Vector3(wall_x - 0.015, 1.4, z)
	var mat1 := StandardMaterial3D.new()
	mat1.albedo_color = Color(0.06, 0.05, 0.04)
	mat1.roughness = 0.95
	seg1.material_override = mat1
	seg1.name = "HouseDetailHairlineCrack1"
	builder.add_child(seg1)
	# Segment 2: diagonal kink at the top.
	var seg2 := MeshInstance3D.new()
	var m2 := BoxMesh.new()
	m2.size = Vector3(0.003, 0.18, 0.002)
	seg2.mesh = m2
	seg2.position = Vector3(wall_x - 0.018, 1.85, z + 0.04)
	seg2.rotation.z = deg_to_rad(-15.0)
	seg2.rotation.y = deg_to_rad(90.0)
	var mat2 := StandardMaterial3D.new()
	mat2.albedo_color = Color(0.05, 0.04, 0.03)
	mat2.roughness = 0.95
	seg2.material_override = mat2
	seg2.name = "HouseDetailHairlineCrack2"
	builder.add_child(seg2)

# #5 — A missing drawer pull (just the hole).
# The kitchen counter (CabinetLowProp) sits against the south kitchen wall.
# Place a small dark recessed rectangle on one of the counter's drawer
# faces — the impression of a knob that has been pulled off.
func _build_house_detail_missing_drawer_pull() -> void:
	var counter_x := ROOM * 4.2  # kitchen counter face
	var counter_y := 0.55
	var counter_z := ROOM * 1.7 + 0.305  # just in front of the drawer face
	# The hole: a small dark recessed box (visually reads as a cavity).
	var hole := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.06, 0.04, 0.02)
	hole.mesh = hm
	hole.position = Vector3(counter_x, counter_y, counter_z)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.04, 0.03, 0.02)  # very dark
	hmat.roughness = 0.95
	hole.material_override = hmat
	hole.name = "HouseDetailMissingDrawerPull"
	builder.add_child(hole)
	# Two faint scratch marks from when the pull was ripped off — small
	# thin streaks below the hole.
	for i in 2:
		var scratch := MeshInstance3D.new()
		var scm := BoxMesh.new()
		scm.size = Vector3(0.025, 0.001, 0.003)
		scratch.mesh = scm
		scratch.position = Vector3(counter_x - 0.012 + float(i) * 0.024, counter_y - 0.04, counter_z + 0.005)
		scratch.rotation.y = deg_to_rad(20.0 + float(i) * 15.0)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = Color(0.25, 0.18, 0.12)
		smat.roughness = 0.85
		scratch.material_override = smat
		scratch.name = "HouseDetailDrawerScratch"
		builder.add_child(scratch)

# #6 — A water stain on the ceiling.
# A pale brownish discoloration on the bathroom ceiling, near the corner.
# Two concentric faint rings of different sizes (BoxMesh oriented flat).
func _build_house_detail_ceiling_water_stain() -> void:
	var y_ceiling := 3.0
	var stain_x := ROOM * 0.55  # 2.2m — near the bathroom west wall
	var stain_z := ROOM * 1.55  # 6.2m — over the bathtub
	var sizes := [
		{"size": Vector2(0.34, 0.28), "color": Color(0.42, 0.32, 0.22), "alpha": 1.0},
		{"size": Vector2(0.22, 0.18), "color": Color(0.55, 0.42, 0.28), "alpha": 0.85},
		{"size": Vector2(0.10, 0.08), "color": Color(0.68, 0.54, 0.36), "alpha": 0.7},
	]
	for i in sizes.size():
		var ring := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(sizes[i]["size"].x, 0.005, sizes[i]["size"].y)
		ring.mesh = bm
		ring.position = Vector3(stain_x, y_ceiling - 0.01, stain_z)
		ring.rotation.x = deg_to_rad(90.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = sizes[i]["color"]
		mat.roughness = 0.95
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = sizes[i]["alpha"]
		ring.material_override = mat
		ring.name = "HouseDetailCeilingWaterStain%d" % (i + 1)
		builder.add_child(ring)

# #7 — A cobweb in a corner.
# Built in the upstairs hallway ceiling corner (where the stairwell meets the
# upstairs floor). A few thin diagonal BoxMesh "strands" radiating from a
# point, plus a faint grey colour, plus a small dark cluster at the apex.
func _build_house_detail_corner_cobweb() -> void:
	var corner := Vector3(ROOM * 1.05, 3.2 + 2.95, ROOM * 0.55)
	var strand_mat := StandardMaterial3D.new()
	strand_mat.albedo_color = Color(0.72, 0.70, 0.66, 0.55)
	strand_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	strand_mat.roughness = 0.95
	# 6 thin strands emanating from the apex.
	for i in 6:
		var strand := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.003, 0.003, 0.55)
		strand.mesh = bm
		# Angle each strand around a vertical axis.
		var ang := deg_to_rad(float(i) * 60.0)
		var offset := Vector3(sin(ang) * 0.30, -0.275, cos(ang) * 0.30)
		strand.position = corner + offset
		strand.material_override = strand_mat
		strand.name = "HouseDetailCobwebStrand%d" % (i + 1)
		builder.add_child(strand)
		strand.look_at(corner, Vector3.UP)
	# A small dark "anchor" at the apex (where dust collects).
	var anchor := MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = 0.025
	am.height = 0.05
	anchor.mesh = am
	anchor.position = corner
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.30, 0.28, 0.26)
	amat.roughness = 0.95
	anchor.material_override = amat
	anchor.name = "HouseDetailCobwebAnchor"
	builder.add_child(anchor)

# #8 — A faded photograph.
# A small faded photo on grandma's dresser (DresserProp is at (13.5, 3.2, 0.5)).
# Built from a flat BoxMesh with sepia/desaturated colour and a faint Label3D
# showing two small "figures" (a single short line is enough).
func _build_house_detail_faded_photograph() -> void:
	var y_dresser := 3.2 + 1.02
	var photo_x := ROOM * 3.4  # 13.6m — slightly in front of dresser
	var photo_z := ROOM * 0.5
	var photo := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.18, 0.005, 0.13)
	photo.mesh = pm
	photo.position = Vector3(photo_x, y_dresser, photo_z)
	photo.rotation.y = deg_to_rad(-90.0)
	photo.rotation.z = deg_to_rad(4.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.55, 0.45)  # sepia
	mat.roughness = 0.95
	photo.material_override = mat
	photo.name = "HouseDetailFadedPhotograph"
	builder.add_child(photo)
	# Caption — a year only; the old initials named the removed protagonist.
	var cap := Label3D.new()
	cap.text = "1986"
	cap.font_size = 14
	cap.modulate = Color(0.40, 0.32, 0.25, 0.7)
	cap.outline_modulate = Color(0, 0, 0, 0.5)
	cap.outline_size = 1
	cap.pixel_size = 0.0009
	cap.position = Vector3(photo_x - 0.012, y_dresser + 0.006, photo_z + 0.045)
	cap.rotation.y = deg_to_rad(-90.0)
	cap.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	cap.double_sided = true
	cap.name = "HouseDetailFadedPhotographLabel"
	builder.add_child(cap)

# #9 — A child's height mark.
# Pencil tick marks (a column of 6 thin horizontal lines) on the inside of
# the upstairs bedroom door frame, with a faint year. Anchored at the
# west wall of the bedroom (x = ROOM = 4).
func _build_house_detail_child_height_mark() -> void:
	var wall_x := ROOM
	var z := ROOM * 0.85  # near the bedroom doorway
	var mark_mat := StandardMaterial3D.new()
	mark_mat.albedo_color = Color(0.18, 0.12, 0.08)
	mark_mat.roughness = 0.7
	# 6 ticks every 0.05m from y = 0.30 to y = 0.55 (child heights).
	for i in 6:
		var tick := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.025, 0.003, 0.0015)
		tick.mesh = tm
		tick.position = Vector3(wall_x - 0.012, 0.30 + float(i) * 0.05, z)
		tick.rotation.y = deg_to_rad(90.0)
		tick.material_override = mark_mat
		tick.name = "HouseDetailHeightTick%d" % (i + 1)
		builder.add_child(tick)
	# A small year label next to the tallest tick.
	var year := Label3D.new()
	year.text = "2007"
	year.font_size = 14
	year.modulate = Color(0.25, 0.18, 0.12, 0.7)
	year.outline_modulate = Color(0, 0, 0, 0.5)
	year.outline_size = 1
	year.pixel_size = 0.0009
	year.position = Vector3(wall_x - 0.014, 0.58, z)
	year.rotation.y = deg_to_rad(90.0)
	year.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	year.double_sided = true
	year.name = "HouseDetailHeightYear"
	builder.add_child(year)

# #10 — A loose floorboard.
# A single floorboard in the upstairs hallway that is slightly raised and
# offset from the rest, casting a tiny shadow gap. Built from a thin BoxMesh
# raised 0.005m above the floor and a thin dark "gap" BoxMesh beneath it.
func _build_house_detail_loose_floorboard() -> void:
	var y_floor := 3.2
	var board_x := ROOM * 1.95  # 7.8m — between bedroom and stairs
	var board_z := ROOM * 0.85
	# The slightly-raised board.
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.18, 0.012, 0.55)
	board.mesh = bm
	board.position = Vector3(board_x, y_floor + 0.006, board_z)
	board.rotation.y = deg_to_rad(3.0)  # slight skew
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.32, 0.22, 0.14)  # wood
	bmat.roughness = 0.9
	board.material_override = bmat
	board.name = "HouseDetailLooseFloorboard"
	builder.add_child(board)
	# A thin dark "gap" line on one side of the board (the seam from being
	# displaced upward).
	var gap := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.005, 0.004, 0.55)
	gap.mesh = gm
	gap.position = Vector3(board_x - 0.092, y_floor + 0.004, board_z)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.02, 0.015, 0.01)
	gmat.roughness = 0.95
	gap.material_override = gmat
	gap.name = "HouseDetailLooseFloorboardGap"
	builder.add_child(gap)

# ------------------------------------------------------------------------------
# ATMOSPHERE EXPANSION LEAD — 5 small atmospheric details that round out
# the sensory texture of the house beyond the existing house-details pass:
#   #1 — Dust drifting in the light over the upstairs bookshelf
#   #2 — A spider web in the upstairs hallway corner
#   #3 — A stain on the carpet in the upstairs hallway
#   #4 — A child's drawing on the fridge in the kitchen
#   #5 — A photograph on the nightstand in the bedroom
# Each is a self-contained _build_atmosphere_detail_*() function called from
# _place_atmosphere_details() below. Deferred via call_deferred() in _ready
# so every wall, prop, and light has been built before we layer the dressing.
# ------------------------------------------------------------------------------
func _place_atmosphere_details() -> void:
	_build_atmosphere_detail_bookshelf_dust()
	_build_atmosphere_detail_upstairs_spider_web()
	_build_atmosphere_detail_hallway_carpet_stain()
	_build_atmosphere_detail_fridge_child_drawing()
	_build_atmosphere_detail_nightstand_photograph()

# #1 — Dust on the bookshelf: tiny particles slowly drifting in the light.
# The bedroom bookshelf (BookshelfProp) is at (10.5, 3.2, 0.5), PI rotation.
# Its top is roughly y = 3.2 + 1.8 = 5.0m. A small GPUParticles3D emitter sits
# just above the shelves, drifting slowly downward through the warm bedroom
# light. Very small amount (10 particles), tiny scale, slow fall — the
# canonical "motes in a sunbeam" look.
func _build_atmosphere_detail_bookshelf_dust() -> void:
	return

# #2 — A spider web in the corner upstairs.
# Distinct from the existing "corner cobweb" house detail (which sits over the
# stairwell corner). This one is in the opposite upstairs corner: the NE
# corner of grandma's room where the ceiling meets the east + north walls.
# Built from thin diagonal BoxMesh "strands" radiating from an apex, plus a
# single cross-thread, plus a small dark anchor where dust collects.
func _build_atmosphere_detail_upstairs_spider_web() -> void:
	var corner := Vector3(ROOM * 4.92, 3.2 + 2.95, ROOM * 0.08)
	var strand_mat := StandardMaterial3D.new()
	strand_mat.albedo_color = Color(0.74, 0.72, 0.68, 0.45)
	strand_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	strand_mat.roughness = 0.95
	# 8 thin strands emanating from the apex in a fan across the corner.
	for i in 8:
		var strand := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.0025, 0.0025, 0.42)
		strand.mesh = bm
		var ang := deg_to_rad(float(i) * 45.0 + 22.0)
		var offset := Vector3(sin(ang) * 0.22, -0.21, cos(ang) * 0.22)
		strand.position = corner + offset
		strand.material_override = strand_mat
		strand.name = "AtmosphereDetailSpiderWebStrand%d" % (i + 1)
		builder.add_child(strand)
		strand.look_at(corner, Vector3.UP)
	# A faint cross-thread perpendicular to one of the strands (a single
	# connector that sells the "web" silhouette at a glance).
	var cross := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.0025, 0.0025, 0.18)
	cross.mesh = cm
	cross.position = corner + Vector3(-0.08, -0.10, 0.10)
	cross.rotation.y = deg_to_rad(28.0)
	cross.material_override = strand_mat
	cross.name = "AtmosphereDetailSpiderWebCross"
	builder.add_child(cross)
	# A tiny dark anchor at the apex (the dust cluster the spider sits on).
	var anchor := MeshInstance3D.new()
	var am := SphereMesh.new()
	am.radius = 0.018
	am.height = 0.036
	anchor.mesh = am
	anchor.position = corner
	var amat := StandardMaterial3D.new()
	amat.albedo_color = Color(0.22, 0.20, 0.18)
	amat.roughness = 0.95
	anchor.material_override = amat
	anchor.name = "AtmosphereDetailSpiderWebAnchor"
	builder.add_child(anchor)

# #3 — A stain on the carpet in the hallway.
# The upstairs hallway runs from x = ROOM (= 4) to x = ROOM*3 (= 12) at
# z ~= ROOM * 0.85. A small faded brown irregular blotch sits on the carpet
# at the midpoint, built from three overlapping flat BoxMesh layers of
# varying size, colour, and rotation.
func _build_atmosphere_detail_hallway_carpet_stain() -> void:
	var y_floor := 3.2 + 0.012
	var stain_x := ROOM * 1.6  # 6.4m — middle of the upstairs hallway
	var stain_z := ROOM * 0.85
	var layers := [
		{"pos": Vector3(stain_x, y_floor, stain_z), "size": Vector2(0.22, 0.16), "rot": deg_to_rad(20.0), "color": Color(0.30, 0.22, 0.14, 0.95)},
		{"pos": Vector3(stain_x - 0.05, y_floor + 0.001, stain_z + 0.04), "size": Vector2(0.13, 0.10), "rot": deg_to_rad(-30.0), "color": Color(0.22, 0.16, 0.10, 0.90)},
		{"pos": Vector3(stain_x + 0.06, y_floor + 0.002, stain_z - 0.05), "size": Vector2(0.08, 0.06), "rot": deg_to_rad(60.0), "color": Color(0.40, 0.30, 0.18, 0.85)},
	]
	for i in layers.size():
		var blot := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(layers[i]["size"].x, 0.003, layers[i]["size"].y)
		blot.mesh = bm
		blot.position = layers[i]["pos"]
		blot.rotation.y = layers[i]["rot"]
		var mat := StandardMaterial3D.new()
		mat.albedo_color = layers[i]["color"]
		mat.roughness = 0.95
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		blot.material_override = mat
		blot.name = "AtmosphereDetailHallwayCarpetStain%d" % (i + 1)
		builder.add_child(blot)

# #4 — A child's drawing on the fridge.
# The fridge (FridgeProp) sits at (13.2, 0, 6.8) facing +Z (south kitchen
# wall). We stick a small paper-rectangle (BoxMesh) and a Label3D "drawing"
# on its south face — a child's stick-figure family portrait drawn in red
# crayon.
func _build_atmosphere_detail_fridge_child_drawing() -> void:
	var fridge_x := ROOM * 3.3  # 13.2m
	var fridge_y := 1.0
	var fridge_z := ROOM * 1.7 + 0.31  # 7.11m — just in front of fridge face
	# The paper (slightly off-white, slightly skewed).
	var paper := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.22, 0.005, 0.28)
	paper.mesh = pm
	paper.position = Vector3(fridge_x, fridge_y, fridge_z)
	paper.rotation.y = deg_to_rad(4.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.93, 0.90, 0.82)
	pmat.roughness = 0.95
	paper.material_override = pmat
	paper.name = "AtmosphereDetailFridgeDrawingPaper"
	builder.add_child(paper)
	# The "drawing" — a Label3D of stick-figure scribbles in red crayon.
	var draw := Label3D.new()
	draw.text = "MAMA\n+ PAPA\n+ ME\n<3 <3 <3"
	draw.font_size = 22
	draw.modulate = Color(0.70, 0.10, 0.10, 0.95)
	draw.outline_modulate = Color(0, 0, 0, 0.6)
	draw.outline_size = 2
	draw.pixel_size = 0.0012
	draw.position = Vector3(fridge_x + 0.001, fridge_y + 0.006, fridge_z)
	draw.rotation.y = deg_to_rad(4.0)
	draw.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	draw.double_sided = true
	draw.name = "AtmosphereDetailFridgeDrawingLabel"
	builder.add_child(draw)

# #5 — A photograph on the nightstand.
# The bed is at (6, 3.2, 2) with PI rotation (headboard on the +Z side).
# The nightstand sits flush against the bed's west side at
# (ROOM * 1.2, 3.2, ROOM * 0.4). We place a small framed photo on top of it,
# leaning slightly back, with a sepia tone and a tiny caption.
func _build_atmosphere_detail_nightstand_photograph() -> void:
	var ns_x := ROOM * 1.2
	var ns_y := 3.2 + 0.45
	var ns_z := ROOM * 0.4
	# The frame (a thin BoxMesh standing in for a small framed photo).
	var frame := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.16, 0.005, 0.21)
	frame.mesh = fm
	frame.position = Vector3(ns_x, ns_y + 0.003, ns_z)
	frame.rotation.x = deg_to_rad(-18.0)  # leaning back off the nightstand
	frame.rotation.y = deg_to_rad(-12.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.20, 0.14, 0.10)
	fmat.roughness = 0.85
	frame.material_override = fmat
	frame.name = "AtmosphereDetailNightstandPhotographFrame"
	builder.add_child(frame)
	# The photo itself (sepia, slightly inset on the frame face).
	var photo := MeshInstance3D.new()
	var phm := BoxMesh.new()
	phm.size = Vector3(0.13, 0.003, 0.18)
	photo.mesh = phm
	photo.position = Vector3(ns_x, ns_y + 0.009, ns_z + 0.001)
	photo.rotation.x = deg_to_rad(-18.0)
	photo.rotation.y = deg_to_rad(-12.0)
	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.55, 0.48, 0.38)  # sepia
	pmat.roughness = 0.95
	photo.material_override = pmat
	photo.name = "AtmosphereDetailNightstandPhotograph"
	builder.add_child(photo)
	# Caption removed: the old initials named the removed protagonist; no canon replacement yet.
	var cap := Label3D.new()
	cap.text = ""
	cap.font_size = 12
	cap.modulate = Color(0.25, 0.20, 0.15, 0.75)
	cap.outline_modulate = Color(0, 0, 0, 0.4)
	cap.outline_size = 1
	cap.pixel_size = 0.0008
	cap.position = Vector3(ns_x + 0.001, ns_y + 0.013, ns_z - 0.045)
	cap.rotation.x = deg_to_rad(-18.0)
	cap.rotation.y = deg_to_rad(-12.0)
	cap.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	cap.double_sided = true
	cap.name = "AtmosphereDetailNightstandPhotographCaption"
	builder.add_child(cap)

# Stub functions for placeholders referenced by _ready()
func _build_entry_hall_content() -> void:
	pass
func _build_dining_room_content() -> void:
	pass
func _build_kitchen_content() -> void:
	pass
func _build_living_room_content() -> void:
	pass
func _build_bathroom_content() -> void:
	pass
func _build_bedroom_content() -> void:
	pass
func _build_grandma_room_content() -> void:
	pass
func _build_laundry_room() -> void:
	pass
func _build_wine_cellar() -> void:
	pass
func _build_garage() -> void:
	pass
func _build_walk_in_closet() -> void:
	pass
func _build_coat_closet() -> void:
	pass
func _place_procedural_assets() -> void:
	pass
func _tick_atmosphere_tod(_delta: float) -> void:
	pass
func _place_atmosphere_flavor() -> void:
	pass
