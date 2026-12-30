"""Export the closed PO-22 coupe. Run on a copy in background Blender, never save the blend."""
from collections import defaultdict
from pathlib import Path

import bpy
from mathutils import Vector

scene = bpy.context.scene
assert scene.get("PO22") and scene.frame_end == 425
scene.frame_set(1)
graph = bpy.context.evaluated_depsgraph_get()
target = Path(__file__).resolve().parents[2] / 'assets/vehicles/ordinata.glb'

# One colour stream. The alpha byte is a finish code for ordinata.gdshader.
FINISH = {
    'Porcelain': 240, 'Oiled steel': 220, 'Anodized': 220, 'Black chrome': 220,
    'Brushed silver': 220, 'Satin bronze': 220, 'Smoked optical cover': 200,
    'Rear light': 160, 'Study light': 140, 'P31': 120, 'P1': 120, 'P3': 120,
    'Screen print': 100,
}
# Keep only details that carry at shoulder distance. The ribbed shrouds, two-stage optics,
# window reveals, roof structure and actual interior are retained.
SMALL = (
    'Cap screw', 'Liner fastener', 'Plate bolt', 'Axle nut', 'Socket', 'Pivot cap',
    'Quarter turn', 'Strain relief', 'Silk', 'Trace', 'Tuner tick', 'Rheostat slot',
    'Stud', 'Roof bolt', 'Strike screw', 'Clip band', 'Cable clip', 'Return manifold',
    'Keeper', 'Seal lip', 'Spar flange', 'Web relief', 'Witness ring', 'Display screw',
    'Cover screw', 'Slotted screw', 'Rivet', 'Insulator', 'Latch guide', 'Thread',
    'Cable tie', 'Readout', 'Quarter-turn', 'Knurl', 'Index light', 'Fastener',
)
# Fractions apply to distinct pieces. A single reduction over a joined car closes the
# air intakes, damages the lamp strip and merges the skins at the roof.
RATIOS = {
    'Pressing Fixed': .155, 'Pressing ': .15, 'Inner pressing': .042, 'Glass ': .115,
    'Windscreen seal': .08, 'Backlight seal': .08, 'Windscreen': .13, 'Backlight': .13,
    'Slotted deck': .38, 'Tail ribbon': .085, 'Light seal': .065,
    'Aperture rail': .032, 'Aperture welt': .029, 'Door return': .15,
    'Window surround': .16, 'Window seal': .04, 'Door gasket': .033,
    'Reveal lip': .04, 'Hem bead': .02, 'Body rebate': .043,
    'Daylight strip': .24, 'Main projector': .22, 'Auxiliary': .17,
    'Upper intake': .45, 'Bonnet shut': .09, 'Deck joint': .24,
    'Valance split': .065, 'Nose shut': .1, 'Cowl': .31, 'Band': .25,
    'Hot rim': .29, 'Bellmouth': .28, 'Lip': .115, 'Blade': .28,
    'pipilazio ordinata': .77,
    'Front undertray': .78, 'Duct fence': 1, 'Inlet wing': .73,
    'Roof bed': 1, 'Carrier bed': 1,
}


def part(obj):
    """Take both door assemblies from their actual hinge ancestry, never collection names."""
    parent = obj
    while parent:
        n = parent.name
        if n in ('Chest rig', 'Reference holdall'):
            return None
        if (parent.type == 'EMPTY' and n.startswith(('Leaf ', 'Trunnion ', 'Duct ', 'Impeller '))
                and n.split()[-1] in ('L', 'R', 'FL', 'FR', 'RL', 'RR')):
            return n.replace(' ', '')
        if n.startswith('Boarding step '):
            return 'Step' + n[-1]
        if n.startswith('Step link '):
            return 'Link' + n[10:].replace('.', '')
        parent = parent.parent
    if obj.users_collection[0].name in ('20 | Pressure cell', '20 | Flight instruments',
                                       '20 | Luggage', '20 | Entry aids'):
        return 'Interior'
    return 'Coach'


def include(obj):
    if obj.hide_render or obj.type not in ('MESH', 'CURVE', 'FONT'):
        return False
    if obj.users_collection[0].name in ('20 | Driver', '20 | Dock 20 | stage', 'Editable openings'):
        return False
    if obj.type == 'FONT' and not obj.name.startswith('pipilazio ordinata'):
        return False
    return not obj.name.startswith(SMALL)


def prepare(obj):
    """Simplify the unsplit bevels before evaluating hardware."""
    for m in obj.modifiers:
        if m.type == 'BEVEL':
            m.segments = 1
            if m.width < .0045:
                m.show_viewport = False
                obj.data.polygons.foreach_set('use_smooth', [False] * len(obj.data.polygons))
    if obj.type == 'CURVE':
        obj.data.bevel_resolution = 0


def reduce_mesh(source, mesh):
    name = source.name
    count = len(mesh.loop_triangles)
    ratio = next((v for k, v in RATIOS.items() if name.startswith(k)), .09)
    if count < 18:
        return
    # Tiny boxes use their original corners. Keep enough sections for a shaft.
    ratio = min(1, max(ratio, (12 if count <= 50 else 22) / count))
    if ratio >= 1:
        return
    staged = bpy.data.objects.new('Bake_' + name, mesh)
    scene.collection.objects.link(staged)
    staged.matrix_world = source.matrix_world
    cut = staged.modifiers.new('Reduction', 'DECIMATE')
    cut.ratio = ratio
    cut.use_collapse_triangulate = True
    if name.startswith(('Pressing ', 'Glass ', 'Windscreen', 'Backlight', 'Slotted deck')):
        # Interpolate the unsimplified normals across the fixed roof and both leaves.
        transfer = staged.modifiers.new('Pressing normals', 'DATA_TRANSFER')
        transfer.object = source
        transfer.use_loop_data = True
        transfer.data_types_loops = {'CUSTOM_NORMAL'}
        transfer.loop_mapping = 'POLYINTERP_NEAREST'
    return staged


sources = [o for o in scene.objects if include(o) and part(o)]
for obj in sources:
    prepare(obj)
bpy.context.view_layer.update()
evaluated = [(obj, bpy.data.meshes.new_from_object(obj.evaluated_get(graph), depsgraph=graph))
             for obj in sources]
jobs = [(part(obj), obj, reduce_mesh(obj, mesh), mesh) for obj, mesh in evaluated]
bpy.context.view_layer.update()
pivots = {'Coach': Vector(), 'Interior': Vector()}
for obj in scene.objects:
    if obj.type == 'EMPTY' and obj.name.startswith(('Leaf ', 'Trunnion ', 'Duct ', 'Impeller ',
                                                   'Step link ', 'Boarding step ')):
        key = part(obj)
        if key not in ('Coach', 'Interior', None):
            pivots[key] = obj.matrix_world.translation.copy()

groups = defaultdict(list)
for key, obj, staged, original in jobs:
    mesh = original if staged is None else staged.evaluated_get(graph).data
    if not mesh.polygons:
        raise ValueError('Empty ' + obj.name)
    groups[key].append((obj, mesh))

# Stage one mesh per pivot and a separate glass surface on the only three that need it.
opaque = bpy.data.materials.new('Alloy')
tint = bpy.data.materials.new('Laminate')
for mat in [opaque, tint]:
    mat.diffuse_color = (1, 1, 1, 1)


def batch(name, pieces):
    origin = pivots[name]
    verts, faces, colors, normals, slots = [], [], [], [], []
    for obj, mesh in pieces:
        matrix = obj.matrix_world.copy()
        # The very thin bond line on the study can vanish at the first engine LOD.
        # Recess the concealed brackets into their spars, keeping both hinge axes.
        if obj.name.startswith(('Roof bed', 'Carrier bed')):
            matrix.translation.z -= .004
        transform = matrix.to_3x3().inverted().transposed()
        offset = len(verts)
        verts.extend(matrix @ v.co - origin for v in mesh.vertices)
        palette = []
        for mat in mesh.materials:
            rgb = list(mat.diffuse_color[:3])
            palette.append((rgb + [FINISH.get(mat.name, 255)/255], mat.name == 'Glazing study'))
        vertex_normals = [(transform @ n.vector).normalized() for n in mesh.corner_normals]
        for tri in mesh.loop_triangles:
            if tri.area < 1e-13:
                continue
            rgba, pane = palette[tri.material_index]
            faces.append(tuple(offset + j for j in tri.vertices))
            normals.extend(vertex_normals[j] for j in tri.loops)
            colors.extend(rgba * 3)
            slots.append(int(pane))
    result = bpy.data.meshes.new(name)
    result.from_pydata(verts, [], faces)
    result.materials.append(opaque)
    if any(slots):
        result.materials.append(tint)
        result.polygons.foreach_set('material_index', slots)
    result.polygons.foreach_set('use_smooth', [True] * len(faces))
    result.update()
    result.normals_split_custom_set(normals)
    attr = result.color_attributes.new(name='Finish', type='BYTE_COLOR', domain='CORNER')
    attr.data.foreach_set('color', colors)
    obj = bpy.data.objects.new(name, result)
    scene.collection.objects.link(obj)
    obj.location = origin
    obj.select_set(True)
    print(name, len(faces), list(round(i, 5) for i in origin))
    return len(faces)


bpy.ops.object.select_all(action='DESELECT')
triangles = sum(batch(key, values) for key, values in sorted(groups.items()))
print('TOTAL', triangles, 'parts', len(groups))
assert {'LeafL', 'LeafR', 'Coach', 'Interior', 'DuctFL', 'StepL', 'StepR'} <= groups.keys()
bpy.ops.export_scene.gltf(filepath=str(target), export_format='GLB', use_selection=True,
    export_vertex_color='ACTIVE', export_texcoords=False, export_animations=False,
    export_cameras=False, export_lights=False)
