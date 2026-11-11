import bpy, json
from pathlib import Path
ROOT = Path(r'G:\Games For Playstore\the-uncle')
bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.gltf(filepath=str(ROOT/'assets/models/vehicles/arrival_sedan/arrival_sedan.glb'))
rows=[]
for ob in bpy.context.scene.objects:
    if ob.type != 'MESH' or ob.name not in ('Body','LDoor'): continue
    for face in ob.data.polygons:
        point=ob.matrix_world@face.center
        if not (.68 < point.z < 1.38): continue
        mat=ob.data.materials[face.material_index]
        tex=next((n.image for n in mat.node_tree.nodes if n.type=='TEX_IMAGE'),None)
        rgb=None
        if tex:
            uv=sum((ob.data.uv_layers.active.data[i].uv for i in face.loop_indices),__import__('mathutils').Vector((0,0)))/len(face.loop_indices)
            x=min(tex.size[0]-1,max(0,int(uv.x*tex.size[0])))
            y=min(tex.size[1]-1,max(0,int(uv.y*tex.size[1])))
            rgb=list(tex.pixels[(y*tex.size[0]+x)*4:(y*tex.size[0]+x)*4+3])
        rows.append({'mesh':ob.name,'face':face.index,'center':list(point),'normal':list(face.normal),'material':mat.name,'rgb':rgb})
(ROOT/'evidence/codex_2026_11_11/sedan_glass_faces.json').write_text(json.dumps(rows,indent=2))
print('Inspected',len(rows),'upper body faces')
