"""Export a Lower Doggerland kit .blend (with LOD0 / LOD1 / LOD2) to assets/buildings/doggerland/<snake>.glb.

Run via:
  blender -b tools/doggerland_kits/TenementHive.blend --python-exit-code 1 -P tools/doggerland_kits/export_kits.py
Preserves hand edits made directly in the .blend file.
"""
import re
from pathlib import Path
import bpy

ROOT = Path(bpy.data.filepath).resolve().parents[2]
STEM = Path(bpy.data.filepath).stem
SNAKE = re.sub(r"(?<!^)(?=[A-Z])", "_", STEM).lower()
OUT_DIR = ROOT / "assets" / "buildings" / "doggerland"
OUT_DIR.mkdir(parents=True, exist_ok=True)
OUT_GLB = OUT_DIR / f"{SNAKE}.glb"

# Make all LOD collections visible and ensure single white carrier material so
# vertex Paint BYTE_COLOR exports as COLOR_0 cleanly with UVMap intact.
for col in bpy.data.collections:
    col.hide_viewport = False
    col.hide_render = False
bpy.context.view_layer.update()

carrier = bpy.data.materials.get("DoggerlandKit") or bpy.data.materials.new("DoggerlandKit")
carrier.use_nodes = True
bsdf = carrier.node_tree.nodes.get("Principled BSDF")
if bsdf is not None:
    bsdf.inputs["Base Color"].default_value = (1.0, 1.0, 1.0, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.72

export_objs = []
for lod_name in ("LOD0", "LOD1", "LOD2"):
    col = bpy.data.collections.get(lod_name)
    if col is None or not col.objects:
        continue
    obs = [o for o in col.objects if o.type == "MESH"]
    if not obs:
        continue
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.object
    ob.name = lod_name
    ob.data.name = lod_name
    me = ob.data
    if "Paint" in me.color_attributes:
        me.color_attributes.active_color = me.color_attributes["Paint"]
        me.color_attributes.render_color_index = list(me.color_attributes.keys()).index("Paint")
    me.materials.clear()
    me.materials.append(carrier)
    me.calc_loop_triangles()
    print(f"EXPORT {SNAKE} {lod_name}: {len(me.loop_triangles)} tris, uvs={len(me.uv_layers)}, cols={list(me.color_attributes.keys())}")
    export_objs.append(ob)

bpy.ops.object.select_all(action="DESELECT")
for ob in export_objs:
    ob.select_set(True)

# From Blender 4.2 on the exporter leaves vertex paint out unless a material uses it.
options = bpy.ops.export_scene.gltf.get_rna_type().properties.keys()
paint = {"export_vertex_color": "ACTIVE"} if "export_vertex_color" in options else {}

bpy.ops.export_scene.gltf(
    **paint,
    filepath=str(OUT_GLB),
    use_selection=True,
    export_format="GLB",
    export_yup=True,
    export_apply=True,
    export_texcoords=True,
    export_normals=True,
    export_attributes=True,
    export_cameras=False,
    export_lights=False,
)
print(f"WROTE {OUT_GLB} ({OUT_GLB.stat().st_size} bytes)")
