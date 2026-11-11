import bpy,json
from pathlib import Path
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
bpy.ops.import_scene.fbx(filepath=r'G:\Games For Playstore\the-uncle\assets\models\weapons\SawedOffDoubleBarrelShotgun.fbx')
report=[]
for ob in bpy.context.scene.objects:
 if ob.type!='MESH': continue
 mats=[]
 for mat in ob.data.materials:
  mats.append({'name':mat.name,'textures':[n.image.filepath for n in mat.node_tree.nodes if n.type=='TEX_IMAGE' and n.image] if mat.use_nodes else []})
 report.append({'name':ob.name,'polys':len(ob.data.polygons),'materials':mats})
Path(r'G:\Games For Playstore\the-uncle\evidence\codex_2026_11_11\weapon_source_audit.json').write_text(json.dumps(report,indent=2))
