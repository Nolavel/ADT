"""Run on a .blend of this folder to export hand edits. Each top-level collection is one rigid part."""
import bpy, os
from pathlib import Path
root = Path(bpy.data.filepath).resolve().parents[2]
scene = bpy.context.scene
parts = {c.name:list(c.objects) for c in scene.collection.children}
materials = bpy.data.materials

# Freeze modifiers and batch by moving part. Pack lamp strength and paint in COLOR_0.
for group in scene.collection.children:
    group.hide_render=group.hide_viewport=False
bpy.context.view_layer.update()
for name,obs in parts.items():
    bpy.ops.object.select_all(action='DESELECT')
    for ob in obs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active=obs[0]
    bpy.ops.object.convert(target='MESH')
    bpy.ops.object.join()
    ob=bpy.context.object
    ob.name=name
    ob.data.name=name
    me=ob.data
    colors=me.color_attributes.new(name='Paint',type='BYTE_COLOR',domain='CORNER')
    indices=[]
    for f in me.polygons:
        mat=me.materials[f.material_index]
        indices.append(int(mat.name in ('Glass','Dusk')))
        rgba=list(mat.diffuse_color)
        if mat.name=='Enamel':
            rgba[3]=.94
        rgba[3]={'Beam':.52,'Stop':.59,'Cool':.77,'Copper':.79,'Lift':.6,'LiftFar':.8,'BeamFar':.805,
            'Warm':.68,'Lit':.87,'Line':.83,'Sign':.815,'Face':.73,'Cove':.84,'Steel':.98,
            'Dusk':.886,'Unlit':.886,'Bone':.98,'Ox':.98,'Red':.40,'Blue':.44}.get(mat.name,rgba[3])
        for loop in f.loop_indices:
            colors.data[loop].color=rgba
    me.materials.clear()
    me.materials.append(materials['Carbon'])
    if any(indices):
        me.materials.append(materials['Glass'])
        for f,i in zip(me.polygons,indices):
            f.material_index=i
    print(name,len(me.loop_triangles))
materials["Carbon"].node_tree.nodes.get("Principled BSDF").inputs["Base Color"].default_value=(1,1,1,1)
name=Path(bpy.data.filepath).stem.lower()+'.glb'
bpy.ops.export_scene.gltf(filepath=str(root/'assets/vehicles'/name),export_format='GLB',
    export_vertex_color='ACTIVE',export_texcoords=False,export_cameras=False,export_lights=False)

# Optional portable preview: only the full-resolution private vehicle.
if os.environ.get('COACH_PREVIEW'):
    bpy.ops.object.select_all(action='DESELECT')
    for ob in scene.objects:
        ob.select_set(ob.name not in ('Cruise','Horizon','CabSign'))
    bpy.ops.export_scene.gltf(filepath=os.environ['COACH_PREVIEW'], use_selection=True,
        export_format='GLB',export_vertex_color='ACTIVE',export_texcoords=False)
