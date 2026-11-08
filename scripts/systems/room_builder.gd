extends Node3D

## RoomBuilder — places walls, floors, ceilings, doors, windows for the
## Chilla's-Art-style house. Uses the PSX interior pack GLBs.
## Each room is a 4x4m square, walls are 3m tall, doors/windows 2.2m.
##
## Coordinate system:
##   - X: east (right when looking from south)
##   - Y: up
##   - Z: south (forward from origin)

const WALL_HEIGHT := 3.0
const ROOM_SIZE := 4.0
const WALL_THICKNESS := 0.15
const DOOR_WIDTH := 0.9
const WINDOW_OFFSET_Y := 1.4

var _walls: Array[StaticBody3D] = []
var _lights: Array[OmniLight3D] = []

var _wall_material: StandardMaterial3D
var _floor_material: StandardMaterial3D
var _ceiling_material: StandardMaterial3D
var _ground_material: StandardMaterial3D

func _ready() -> void:
	_ensure_materials()

func _ensure_materials() -> void:
	if _wall_material != null:
		return
	
	# Wall Material: Aged vintage wallpaper / plaster with triplanar mapping
	_wall_material = StandardMaterial3D.new()
	var plaster_tex: Texture2D = load("res://assets/environment/house/Textures/Plaster.jpg")
	if plaster_tex:
		_wall_material.albedo_texture = plaster_tex
		_wall_material.albedo_color = Color(0.85, 0.82, 0.76)
		_wall_material.uv1_scale = Vector3(0.5, 0.5, 0.5)
		_wall_material.uv1_triplanar = true
	else:
		_wall_material.albedo_color = Color(0.78, 0.74, 0.68)
	_wall_material.roughness = 0.9
	_wall_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	
	# Floor Material: Rich dark aged wood planks
	_floor_material = StandardMaterial3D.new()
	var wood_tex: Texture2D = load("res://assets/environment/house/Textures/WoodPlanks.jpg")
	if wood_tex:
		_floor_material.albedo_texture = wood_tex
		_floor_material.albedo_color = Color(0.72, 0.65, 0.55)
		_floor_material.uv1_scale = Vector3(0.5, 0.5, 0.5)
		_floor_material.uv1_triplanar = true
	else:
		_floor_material.albedo_color = Color(0.38, 0.28, 0.20)
	_floor_material.roughness = 0.8
	_floor_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	
	# Ceiling Material: Off-white vintage ceiling
	_ceiling_material = StandardMaterial3D.new()
	var ceil_tex: Texture2D = load("res://assets/environment/house/Textures/Ceiling.jpg")
	if ceil_tex:
		_ceiling_material.albedo_texture = ceil_tex
		_ceiling_material.albedo_color = Color(0.88, 0.88, 0.85)
		_ceiling_material.uv1_scale = Vector3(0.5, 0.5, 0.5)
		_ceiling_material.uv1_triplanar = true
	else:
		_ceiling_material.albedo_color = Color(0.80, 0.80, 0.78)
	_ceiling_material.roughness = 0.95
	_ceiling_material.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	
	# Ground Material: Dark asphalt / soil
	_ground_material = StandardMaterial3D.new()
	var ground_tex: Texture2D = load("res://assets/environment/house/Textures/Asphalt.jpg")
	if ground_tex:
		_ground_material.albedo_texture = ground_tex
		_ground_material.albedo_color = Color(0.28, 0.30, 0.26)
		_ground_material.uv1_scale = Vector3(0.2, 0.2, 0.2)
		_ground_material.uv1_triplanar = true
	else:
		_ground_material.albedo_color = Color(0.12, 0.14, 0.10)
	_ground_material.roughness = 0.98

func get_floor_material() -> StandardMaterial3D:
	_ensure_materials()
	return _floor_material

func get_ground_material() -> StandardMaterial3D:
	_ensure_materials()
	return _ground_material

func get_wall_material() -> StandardMaterial3D:
	_ensure_materials()
	return _wall_material

## Place a static wall segment between two world points with solid mesh.
func place_wall(from: Vector2, to: Vector2, y_top: float = WALL_HEIGHT, y_base: float = 0.0) -> StaticBody3D:
	_ensure_materials()
	var length := from.distance_to(to)
	if length < 0.05:
		return null
	var center := (from + to) / 2.0
	var body := StaticBody3D.new()
	body.collision_layer = 1  # World
	body.collision_mask = 0
	body.position = Vector3(center.x, (y_top + y_base) / 2.0, center.y)
	var angle := atan2(to.y - from.y, to.x - from.x)
	body.rotation.y = -angle
	
	var height := y_top - y_base
	var shape := BoxShape3D.new()
	shape.size = Vector3(length, height, WALL_THICKNESS)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	
	# Solid visual mesh
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = shape.size
	mi.mesh = bm
	mi.material_override = _wall_material
	body.add_child(mi)
	
	add_child(body)
	_walls.append(body)
	return body

## Place a wall with an open doorway in the middle so player and guest can pass freely.
func place_wall_doorway(from: Vector2, to: Vector2, door_pos_norm: float = 0.5, door_width: float = 1.3, y_top: float = WALL_HEIGHT, y_base: float = 0.0) -> void:
	var total_len := from.distance_to(to)
	if total_len <= door_width + 0.2:
		# Wall too short for doorway, place header only
		place_wall(from, to, y_top, y_base + 2.2)
		return
	var dir := (to - from).normalized()
	var d_center := total_len * door_pos_norm
	var d_start := maxf(0.0, d_center - door_width * 0.5)
	var d_end := minf(total_len, d_center + door_width * 0.5)
	
	# Left wall segment
	if d_start > 0.1:
		place_wall(from, from + dir * d_start, y_top, y_base)
	# Right wall segment
	if total_len - d_end > 0.1:
		place_wall(from + dir * d_end, to, y_top, y_base)
	# Lintel header above door (head height 2.2m to ceiling)
	place_wall(from + dir * d_start, from + dir * d_end, y_top, y_base + 2.2)

## Place a closed room (4 walls + floor + ceiling) at given grid coordinates.
## origin = south-west corner on the ground plane.
## w/h = rooms in x/z (each room is ROOM_SIZE meters).
## floor_style / ceiling_style pick a user-provided kit piece family
## (see KIT_FLOOR_STYLES / KIT_CEILING_STYLES); unknown styles fall back to
## the family defaults, and a missing GLB degrades to the legacy material
## visual — never a crash.
func place_room(origin: Vector2, w: int, h: int, floor_style: String = "wood", ceiling_style: String = "plaster") -> void:
	_ensure_materials()
	var p1 := origin
	var p2 := origin + Vector2(ROOM_SIZE * w, 0)
	var p3 := origin + Vector2(ROOM_SIZE * w, ROOM_SIZE * h)
	var p4 := origin + Vector2(0, ROOM_SIZE * h)
	
	# Walls
	place_wall(p1, p2)
	place_wall(p2, p3)
	place_wall(p4, p3)
	place_wall(p1, p4)
	
	# Floor (solid wood plank mesh + collision)
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.position = Vector3(origin.x + ROOM_SIZE * w / 2.0, -0.05, origin.y + ROOM_SIZE * h / 2.0)
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(ROOM_SIZE * w, 0.1, ROOM_SIZE * h)
	var fcol := CollisionShape3D.new()
	fcol.shape = floor_shape
	floor_body.add_child(fcol)
	
	# Floor: kit tiles replace the legacy single-mesh visual; the solid
	# BoxShape collider above stays the only collision authority. The legacy
	# material is the degrade path when a kit GLB is missing.
	kit_surface(floor_body, "floor", floor_style, floor_shape.size, _floor_material)
	add_child(floor_body)
	
	# Ceiling (solid off-white plaster mesh + collision)
	var ceil_body := StaticBody3D.new()
	ceil_body.collision_layer = 1
	ceil_body.collision_mask = 0
	ceil_body.position = Vector3(origin.x + ROOM_SIZE * w / 2.0, WALL_HEIGHT + 0.05, origin.y + ROOM_SIZE * h / 2.0)
	var ceil_shape := BoxShape3D.new()
	ceil_shape.size = Vector3(ROOM_SIZE * w, 0.1, ROOM_SIZE * h)
	var ccol := CollisionShape3D.new()
	ccol.shape = ceil_shape
	ceil_body.add_child(ccol)
	
	# Ceiling: kit tiles on the visual only; collider untouched.
	kit_surface(ceil_body, "ceiling", ceiling_style, ceil_shape.size, _ceiling_material)
	add_child(ceil_body)

## Add a doorway (gap) in a wall by removing or splitting walls.
## Not implemented for v1 - the player can still walk through.
## (For v1, doors are visual open/close only.)

## Place a flickering ceiling light at position. The light has a parent mesh + bulb + spot.
## pool_m is the reach of the light pool (reference pass: one dominant light per
## room, dying to black well before the far wall). Omitted = the historical 6.0 m.
func place_light(pos: Vector3, color: Color = Color(1.0, 0.85, 0.5), energy: float = 0.35, flicker: bool = true, pool_m: float = 6.0) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = maxf(1.0, pool_m)
	light.shadow_enabled = false
	light.omni_attenuation = 1.4
	add_child(light)
	if flicker:
		light.set_script(preload("res://scripts/systems/flicker_light.gd"))
		light.flicker_strength = 0.3
	_lights.append(light)
	return light

## Place a table-sized prop placeholder (just a box collider + small mesh).
## Returns the StaticBody3D so callers can attach interaction logic.
func place_prop(pos: Vector3, size: Vector3 = Vector3(1.0, 0.8, 0.6), script: Script = null, name: String = "Prop") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.position = pos
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0, size.y / 2.0, 0)
	body.add_child(col)
	if script:
		body.set_script(script)
	add_child(body)
	return body

## Place a prop with a visible model from a GLB. Returns the Node3D with the model
## at the given position. Collider is auto-generated from the mesh.
func place_mesh_prop(glb_path: String, pos: Vector3, scale: float = 1.0, name: String = "MeshProp") -> Node3D:
	var packed := load(glb_path) as PackedScene
	if packed == null:
		push_warning("[RoomBuilder] Missing GLB: " + glb_path)
		return null
	var inst := packed.instantiate()
	inst.name = name
	inst.position = pos
	inst.scale = Vector3.ONE * scale
	add_child(inst)
	return inst

## Place a prop from a GLB, uniformly scaled so its measured AABB height equals
## target_height_m, with the AABB bottom resting on pos.y. A box collider
## (collision_layer = 1) sized to the scaled AABB is added so the prop blocks
## the player. Returns the StaticBody3D root (also the Node3D for the model).
func place_sized_prop(glb_path: String, pos: Vector3, target_height_m: float, prop_name: String = "SizedProp", rot_y: float = 0.0) -> Node3D:
	var packed: PackedScene = load(glb_path) as PackedScene
	if packed == null:
		push_warning("[RoomBuilder] Missing GLB: " + glb_path)
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	if inst == null:
		push_warning("[RoomBuilder] GLB root is not a Node3D: " + glb_path)
		return null
	# Static body root keeps the collider unscaled while the model child scales.
	var body := StaticBody3D.new()
	body.name = prop_name
	body.position = pos
	body.rotation.y = rot_y
	body.collision_layer = 1
	body.collision_mask = 0
	inst.name = prop_name + "Model"
	body.add_child(inst)
	add_child(body)
	# Measure AFTER instancing/adding, by unioning every MeshInstance3D AABB
	# expressed relative to the instance root (rotation about Y only, no scale yet).
	var aabb: AABB = _measure_prop_aabb(inst)
	if aabb.size.y < 0.001:
		push_warning("[RoomBuilder] Degenerate GLB (AABB height ~0), skipping: " + glb_path)
		body.queue_free()
		return null
	var s: float = target_height_m / aabb.size.y
	inst.scale = Vector3(s, s, s)
	# GLB geometry is not always authored around its own origin — doorWood.glb
	# keeps its mesh 2 m off in Z — so centre the scaled bounds on the placement
	# point instead of only fixing the floor contact. Without this a prop can
	# land over a metre from where the level placed it.
	inst.position = Vector3(-aabb.get_center().x * s, -aabb.position.y * s, -aabb.get_center().z * s)
	# Box collider matching the scaled AABB (in body space, unscaled), resting on
	# pos.y like the model now does.
	var shape := BoxShape3D.new()
	shape.size = aabb.size * s
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, aabb.size.y * s * 0.5, 0.0)
	body.add_child(col)
	return body

## Union of the AABBs of all MeshInstance3D descendants of root, in root-local
## space. Assumes root has no scale applied yet and only Y rotation.
func _measure_prop_aabb(root: Node3D) -> AABB:
	var root_inv: Transform3D = root.global_transform.affine_inverse()
	var result: AABB = AABB()
	var first: bool = true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		var mi := node as MeshInstance3D
		if mi == null:
			continue
		var world_aabb: AABB = mi.global_transform * mi.get_aabb()
		var local_aabb: AABB = root_inv * world_aabb
		if first:
			result = local_aabb
			first = false
		else:
			result = result.merge(local_aabb)
	return result

# ------------------------------------------------------------------------------
# KIT SURFACES (reference pass) — floors and ceilings are tiled with the
# user-provided interior geometry kit (assets/interior/geometry). Every tile is
# an INSTANCE of a kit GLB, never authored geometry. A missing GLB degrades to
# the legacy BoxMesh material visual — no crash, no hole in the world.
# ------------------------------------------------------------------------------
const GEOMETRY_DIR := "res://assets/interior/geometry/"

const KIT_FLOOR_STYLES := {
	"wood": "floorWood.glb",
	"wood2": "floorWood2.glb",
	"carpet": "floorCarpet.glb",
	"carpet2": "floorCarpet2.glb",
	"tile": "floorTiles.glb",
	"stone": "floorStone.glb",
	"marble": "floorMarble.glb",
}

const KIT_CEILING_STYLES := {
	"plaster": "ceilingPlaster.glb",
	"plaster2": "ceilingPlaster2.glb",
	"plaster3": "ceilingPlaster3.glb",
	"tiles": "ceilingTiles.glb",
	"wood": "ceilingWood.glb",
	"concrete": "ceilingConcrete.glb",
}

# Kit tile path -> measured AABB, so each family is probed at most once.
var _kit_tile_aabb: Dictionary = {}

## Tile a floor/ceiling surface with kit GLB instances.
## parent   — node the tiles join (the floor/ceiling StaticBody3D, or a plain
##            Node3D holder for decorative patches such as the rug/bath floor).
## kind     — "floor": tile top flush with +size.y/2 (walking plane preserved);
##            "ceiling": tile bottom flush with -size.y/2 (roofline preserved);
##            any other kind tiles floor-style (used for raised patches).
## style    — family key of KIT_FLOOR_STYLES / KIT_CEILING_STYLES.
## size     — surface span in parent space (x=width, y=thickness, z=depth).
## fallback — material for the legacy BoxMesh visual when the kit GLB is gone.
func kit_surface(parent: Node3D, kind: String, style: String, size: Vector3, fallback: Material) -> void:
	var families: Dictionary = KIT_FLOOR_STYLES
	if kind == "ceiling":
		families = KIT_CEILING_STYLES
	var path: String = GEOMETRY_DIR + String(families.get(style, families.keys()[0]))
	var tile: AABB = _kit_tile_aabb.get(path, AABB())
	if not _kit_tile_aabb.has(path):
		tile = _measure_kit_tile(path)
		_kit_tile_aabb[path] = tile
	if parent == null or tile.size.x <= 0.001 or tile.size.z <= 0.001 \
			or size.x <= 0.001 or size.z <= 0.001:
		_legacy_surface(parent, size, fallback)
		return
	_fill_surface(parent, kind, size, tile, path)

## Instance the tile once (hidden), measure it, dispose it. Returns AABB() when
## the GLB cannot load — the caller then degrades to the legacy visual.
func _measure_kit_tile(path: String) -> AABB:
	var packed := load(path) as PackedScene
	if packed == null:
		push_warning("[RoomBuilder] Kit surface tile missing: " + path)
		return AABB()
	var probe: Node3D = packed.instantiate() as Node3D
	if probe == null:
		return AABB()
	probe.visible = false  # never allowed to flash in front of the camera
	add_child(probe)
	var aabb := _measure_prop_aabb(probe)
	probe.queue_free()
	return aabb

## Fill the span exactly: tiles scale <= 1 per axis so nothing pokes past room
## corners, while the walk plane / roofline stay where collision expects them.
## Only whole kit tiles are used — never re-modeled, never re-textured.
func _fill_surface(parent: Node3D, kind: String, size: Vector3, tile: AABB, path: String) -> void:
	if parent == null:
		return
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var cols := maxi(1, ceili(size.x / maxf(0.001, tile.size.x)))
	var rows := maxi(1, ceili(size.z / maxf(0.001, tile.size.z)))
	var sx: float = size.x / (float(cols) * tile.size.x)
	var sz: float = size.z / (float(rows) * tile.size.z)
	var py: float = 0.0
	if kind == "ceiling":
		py = -size.y * 0.5 + tile.size.y * 0.5
	else:
		py = size.y * 0.5 - tile.size.y * 0.5
	var center := tile.get_center()
	var step_x := tile.size.x * sx
	var step_z := tile.size.z * sz
	for r in rows:
		var pz: float = -size.z * 0.5 + step_z * (float(r) + 0.5)
		for c in cols:
			var inst: Node3D = packed.instantiate() as Node3D
			if inst == null:
				continue
			inst.scale = Vector3(sx, 1.0, sz)
			# AABB-center offset from the tile origin, XZ only (no Y stretch).
			var off := Vector3(center.x * sx, center.y, center.z * sz)
			var px: float = -size.x * 0.5 + step_x * (float(c) + 0.5)
			inst.position = Vector3(px, py, pz) - off
			parent.add_child(inst)

## The pre-kit look: one box sketch + material, exactly what these surfaces
## used before the reference pass (also the degrade path for missing tiles).
func _legacy_surface(parent: Node3D, size: Vector3, material: Material) -> void:
	if parent == null:
		return
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	if material != null:
		mi.material_override = material
	parent.add_child(mi)
