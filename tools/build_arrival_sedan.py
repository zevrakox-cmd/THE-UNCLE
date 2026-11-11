"""Adapt supplied CC0 sedan + existing supplied cabin, preserving both originals.
Run with Blender --background --factory-startup --python this_file.
World geometry is baked in metres; game root remains uniformly scaled.
"""
import bpy, bmesh, json, math, shutil
from pathlib import Path
from mathutils import Matrix, Vector

ROOT = Path(r'G:\Games For Playstore\the-uncle')
SRC = ROOT / 'evidence/codex_2026_11_11/car_sources'
OUT = ROOT / 'assets/models/vehicles/arrival_sedan'
OUT.mkdir(exist_ok=True)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
bpy.ops.wm.obj_import(filepath=str(SRC / 'Car 05/Car5.obj'))
body = bpy.context.selected_objects[0]
body.name = 'Body'
bpy.context.view_layer.objects.active = body
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
# OBJ authored in inconsistent units. Bake a 4.42 x 1.78 x 1.45 metre sedan.
body.scale = (0.64, 0.60, 0.71)
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
bm = bmesh.new()
bm.from_mesh(body.data)
bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=0.00001)
bm.to_mesh(body.data)
bm.free()
material = body.data.materials[0]
material.name = 'SedanBrown'
material.use_nodes = True
material.use_backface_culling = False
bsdf = material.node_tree.nodes.get('Principled BSDF')
bsdf.inputs['Base Color'].default_value = (1, 1, 1, 1)
bsdf.inputs['Roughness'].default_value = .86
texture = next(n for n in material.node_tree.nodes if n.type == 'TEX_IMAGE')
texture.interpolation = 'Closest'
glass = bpy.data.materials.new('SedanGlass')
glass.use_nodes = True
g = glass.node_tree.nodes.get('Principled BSDF')
g.inputs['Base Color'].default_value = (.10, .13, .14, 1)
g.inputs['Alpha'].default_value = .14
g.inputs['Roughness'].default_value = .3
glass.surface_render_method = 'DITHERED'
glass.use_transparency_overlap = False
body.data.materials.append(glass)
img = texture.image
pixels = list(img.pixels)
width, height = img.size
uvs = body.data.uv_layers.active.data
glass_faces = 0
for poly in body.data.polygons:
    center = poly.center
    # Window UV islands are neutral grey, separate from brown body paint.
    cols = []
    for loop in poly.loop_indices:
        uv = uvs[loop].uv
        x = min(width-1, max(0, int(uv.x * width)))
        y = min(height-1, max(0, int(uv.y * height)))
        cols.append(pixels[(y*width+x)*4:(y*width+x)*4+3])
    uv = sum((uvs[loop].uv for loop in poly.loop_indices), Vector((0, 0))) / len(poly.loop_indices)
    x, y = min(width-1, max(0, int(uv.x*width))), min(height-1, max(0, int(uv.y*height)))
    rgb = pixels[(y*width+x)*4:(y*width+x)*4+3]
    if center.z > .66 and max(rgb)-min(rgb) < .025 and .01 < sum(rgb)/3 < .7 and abs(poly.normal.z) < .92:
        poly.material_index = 1
        glass_faces += 1

# Separate loose wheel islands, then put the object origin at each axle.
bpy.ops.object.mode_set(mode='EDIT')
bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.separate(type='LOOSE')
bpy.ops.object.mode_set(mode='OBJECT')
parts = list(bpy.context.selected_objects)
wheel_parts = []
for ob in parts:
    lo = Vector(tuple(min(v.co[i] for v in ob.data.vertices) for i in range(3)))
    hi = Vector(tuple(max(v.co[i] for v in ob.data.vertices) for i in range(3)))
    center = (lo + hi) / 2
    if center.z < .45 and abs(center.x) > .55 and hi.z-lo.z > .25:
        wheel_parts.append(ob)
        ob.name = ('F' if center.y < 0 else 'R') + ('LWheel' if center.x > 0 else 'RWheel')
        ob.data.transform(Matrix.Translation(-center))
        ob.location += center

# Collect remaining body islands and split the actual driver-door faces.
bpy.ops.object.select_all(action='DESELECT')
body_parts = [ob for ob in parts if ob not in wheel_parts]
for ob in body_parts: ob.select_set(True)
bpy.context.view_layer.objects.active = body_parts[0]
bpy.ops.object.join()
body = bpy.context.object
body.name = 'Body'
# The source uses long side polygons spanning multiple doors. Cut them at
# real door seams before selecting faces, otherwise the rear quarter swings.
cuts = bmesh.new()
cuts.from_mesh(body.data)
for point, normal in [(Vector((0,-.88,0)),Vector((0,1,0))), (Vector((0,.30,0)),Vector((0,1,0))),
                      (Vector((0,0,.36)),Vector((0,0,1))), (Vector((0,0,1.35)),Vector((0,0,1))),
                      (Vector((.62,0,0)),Vector((1,0,0)))]:
    bmesh.ops.bisect_plane(cuts, geom=list(cuts.verts)+list(cuts.edges)+list(cuts.faces),
                          dist=.00001, plane_co=point, plane_no=normal,
                          clear_inner=False, clear_outer=False)
cuts.normal_update()
cuts.to_mesh(body.data)
cuts.free()
body.data.update()
# The source has long window polygons spanning the door seams. Reclassify
# their cut faces using the actual window UVs; the old centre sample hit a
# bright trim pixel and left the driver's side pane opaque from the cabin.
for poly in body.data.polygons:
    uv = sum((body.data.uv_layers.active.data[loop].uv for loop in poly.loop_indices), Vector((0,0))) / len(poly.loop_indices)
    x, y = min(width-1,max(0,int(uv.x*width))), min(height-1,max(0,int(uv.y*height)))
    rgb = pixels[(y*width+x)*4:(y*width+x)*4+3]
    if poly.center.z > .9 and abs(poly.normal.z) < .8 and max(rgb)-min(rgb) < .045 and .015 < sum(rgb)/3 < .7:
        if poly.material_index != 1: glass_faces += 1
        poly.material_index = 1
door_faces = []
for poly in body.data.polygons:
    c = poly.center
    if c.x > .62 and -.88 < c.y < .30 and .36 < c.z < 1.35 and poly.normal.x > .3:
        door_faces.append(poly.index)
if door_faces:
    door_mesh = body.data.copy()
    dbm = bmesh.new()
    dbm.from_mesh(door_mesh)
    dbm.faces.ensure_lookup_table()
    bmesh.ops.delete(dbm, geom=[f for f in dbm.faces if f.index not in door_faces], context='FACES')
    dbm.to_mesh(door_mesh)
    dbm.free()
    dbm = bmesh.new()
    dbm.from_mesh(body.data)
    dbm.faces.ensure_lookup_table()
    bmesh.ops.delete(dbm, geom=[f for f in dbm.faces if f.index in door_faces], context='FACES')
    dbm.to_mesh(body.data)
    dbm.free()
    door = bpy.data.objects.new('LDoor', door_mesh)
    bpy.context.collection.objects.link(door)
    hinge = Vector((.83, -.88, .68))
    door.data.transform(Matrix.Translation(-hinge))
    door.location += hinge

assert len(wheel_parts) == 4, 'Must identify all four wheel islands'
assert door_faces, 'Must identify a real animated driver door'
assert glass_faces >= 4, 'Opaque window faces must become see-through glass'

new_parts = set(bpy.context.scene.objects)
bpy.ops.import_scene.gltf(filepath=str(ROOT / 'assets/models/vehicles/suvinterior.glb'))
keep = {'Interior', 'SteeringWheel', 'Brake', 'Clutch', 'PBrake', 'Shifter', 'Throttle', 'TransfercaseShifter', 'LDoor'}
for ob in list(bpy.context.scene.objects):
    if ob in new_parts: continue
    if ob.type != 'MESH' or ob.name.split('.')[0] not in keep:
        bpy.data.objects.remove(ob, do_unlink=True)
        continue
    transform = Matrix.Translation(Vector((0, -.06, .10))) @ Matrix.Diagonal(Vector((1.14, 1.08, 1.08, 1)))
    # Bake world position into mesh so semantic nodes retain stable local axes.
    ob.data.transform(transform @ ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)
    if ob.name.split('.')[0] == 'LDoor':
        # Only the inward-facing supplied door lining travels with the new
        # outer door. Do not duplicate the old exterior or its glass.
        lining = bmesh.new()
        lining.from_mesh(ob.data)
        window_slots = {i for i, mat in enumerate(ob.data.materials) if mat and 'window' in mat.name.lower()}
        bmesh.ops.delete(lining, geom=[f for f in lining.faces if f.normal.x > -.25 or f.material_index in window_slots], context='FACES')
        lining.to_mesh(ob.data)
        lining.free()
        ob.name = 'DoorLining'
        ob.data.transform(Matrix.Translation(-hinge))
        ob.parent = door
    if ob.name == 'SteeringWheel':
        center = sum((v.co for v in ob.data.vertices), Vector())/len(ob.data.vertices)
        ob.data.transform(Matrix.Translation(-center))
        ob.location = center
    for mat in ob.data.materials:
        if not mat: continue
        mat.use_backface_culling = False
        for node in mat.node_tree.nodes:
            if node.type == 'TEX_IMAGE':
                node.interpolation = 'Closest'
                if node.image and 'pixelated' in node.image.name.lower():
                    recolor = bpy.data.images.load(str(OUT / 'source_art/cabin_brown.png'), check_existing=True)
                    recolor.scale(256, 256)
                    node.image = recolor

bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=str(OUT / 'arrival_sedan.glb'), export_format='GLB', use_selection=True,
                          export_cameras=False, export_lights=False, export_animations=False)
report = {'body_length_m':4.42,'body_width_m':1.78,'body_height_m':1.45,
          'window_faces':glass_faces,'driver_door_faces':len(door_faces),
          'wheel_nodes':[ob.name for ob in wheel_parts],
          'nodes':[ob.name for ob in bpy.context.scene.objects]}
(OUT / 'adaptation.json').write_text(json.dumps(report, indent=2))
print('[SEDAN]', json.dumps(report))
