"""Blender background geometry census; never changes source assets."""
import bpy, json, zipfile
from pathlib import Path
from mathutils import Vector

root = Path(r'G:\Games For Playstore\the-uncle')
source = Path(r'G:\Games For Playstore\TheUncle_Assets')
staging = root / 'evidence/codex_2026_11_11/car_sources'
staging.mkdir(exist_ok=True)
with zipfile.ZipFile(source / 'new/PSX_Style_Cars_by_GGBot_(August2023).zip') as z:
    for item in z.infolist():
        if item.filename.startswith(('Car 05/', 'Wheel/', 'Sound effects/')):
            z.extract(item, staging)

report = {}
for name, path in [('sedan', staging / 'Car 05/Car5.obj'),
                   ('suv_interior', source / '19_Red Suv - PSX Car/suvinterior.glb'),
                   ('suv_exterior', source / '19_Red Suv - PSX Car/suv.glb')]:
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    if path.suffix == '.obj': bpy.ops.wm.obj_import(filepath=str(path))
    else: bpy.ops.import_scene.gltf(filepath=str(path))
    rows = []
    for ob in bpy.context.scene.objects:
        if ob.type != 'MESH': continue
        vertices = [ob.matrix_world @ v.co for v in ob.data.vertices]
        lo = [min(v[i] for v in vertices) for i in range(3)]
        hi = [max(v[i] for v in vertices) for i in range(3)]
        rows.append({'name': ob.name, 'vertices':len(vertices), 'polygons':len(ob.data.polygons),
                     'min':lo, 'max':hi, 'materials':[m.name for m in ob.data.materials]})
    report[name] = rows
(staging.parent / 'vehicle_geometry_audit.json').write_text(json.dumps(report, indent=2))
print(json.dumps(report, indent=2))
