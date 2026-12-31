"""Export the closed PO-22 coupe. Run on a copy in background Blender, never save the blend."""
from collections import defaultdict
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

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
    'Stud', 'Roof bolt', 'Strike screw', 'Clip band', 'Cable clip',
    'Keeper', 'Seal lip', 'Spar flange', 'Web relief', 'Witness ring', 'Display screw',
    'Cover screw', 'Slotted screw', 'Rivet', 'Insulator', 'Latch guide', 'Thread',
    'Cable tie', 'Readout', 'Quarter-turn', 'Knurl', 'Index light', 'Fastener',
)
# Fractions apply to distinct pieces. A single reduction over a joined car closes the
# air intakes, damages the lamp strip and merges the skins at the roof.
RATIOS = {
    'Pressing Fixed': .20, 'Pressing ': .15, 'Inner pressing': .042, 'Glass ': .115,
    'Windscreen seal': .08, 'Backlight seal': .08, 'Windscreen': .13, 'Backlight': .13,
    'Slotted deck': .38, 'Tail ribbon': .085, 'Light seal': .065,
    'Aperture rail': .032, 'Aperture welt': .029, 'Door return': .15,
    'Window surround': .16, 'Window seal': .04, 'Door gasket': .033,
    'Reveal lip': .04, 'Hem bead': .02, 'Body rebate': .043,
    'Daylight strip': .24, 'Main projector': .22, 'Auxiliary': .17,
    'Upper intake': .45, 'Bonnet shut': .09, 'Deck joint': .24,
    'Valance split': .065, 'Nose shut': .1, 'Cowl': .31, 'Band': .25,
    'Hot rim': .29, 'Bellmouth': .28, 'Blade': .28,
    'pipilazio ordinata': .77,
    'Front undertray': .78, 'Duct fence': 1, 'Inlet wing': .73,
    'Roof bed': 1, 'Carrier bed': 1,
    'Return manifold': .18, 'Load arm': .15, 'Oil line': .15, 'Guard lip': .14,
}


def part(obj):
    """Take both door assemblies from their actual hinge ancestry, never collection names."""
    parent = obj
    while parent:
        n = parent.name
        if n in ('Chest rig', 'Reference holdall'):
            return None
        if n == 'Yoke | roll':
            return 'Yoke'
        if parent.parent and parent.parent.name == 'Pedestal' and n in (
                'Bearing', 'Marker', 'Control shaft'):
            return 'Column'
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
        # A collapse across a thin closed hoop can put its vertices beyond the
        # bearing. Retain the section and halve the 80 source intervals instead.
        if obj.name.startswith('Lip') and obj.parent and obj.parent.name.startswith('Duct '):
            curve = obj.data
            ring = curve.splines[0]
            assert len(ring.points) == 81
            points = [tuple(p.co) for p in ring.points][:-1:2]
            curve.splines.remove(ring)
            hoop = curve.splines.new('POLY')
            hoop.points.add(len(points) - 1)
            for point, pos in zip(hoop.points, points):
                point.co = pos
            hoop.use_cyclic_u = True


def reduce_mesh(source, mesh):
    name = source.name
    if name.startswith('Lip') and source.parent and source.parent.name.startswith('Duct '):
        return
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


def continuous_skin():
    """Read the mirror and subdivision *before* the lamp and engine boolean cuts."""
    cage = scene.objects['pipilazio ordinata  |  PO-16'].copy()
    scene.collection.objects.link(cage)
    for modifier in list(cage.modifiers):
        if modifier.type not in ('MIRROR', 'SUBSURF'):
            cage.modifiers.remove(modifier)
    bpy.context.view_layer.update()
    skin = cage.evaluated_get(graph).data
    points = [v.co.copy() for v in skin.vertices]
    normals = [v.normal.copy() for v in skin.vertices]
    faces = [tuple(t.vertices) for t in skin.loop_triangles]
    tree = BVHTree.FromPolygons(points, faces, all_triangles=True)
    bpy.data.objects.remove(cage, do_unlink=True)

    def sample(p):
        # Only the original wings. The roof, sills and rear deck have been reworked.
        if abs(p.x) < .37 or abs(p.y) < .945 or p.z < .24:
            return None
        q, _, index, _ = tree.find_nearest(p, .001)
        if index is None:
            return None
        tri = faces[index]
        return barycentric_transform(q, *[points[i] for i in tri],
                                     *[normals[i] for i in tri]).normalized()
    return sample


wing_normal = continuous_skin()
sources = [o for o in scene.objects if include(o) and part(o)]
for obj in sources:
    prepare(obj)
bpy.context.view_layer.update()
evaluated = [(obj, bpy.data.meshes.new_from_object(obj.evaluated_get(graph), depsgraph=graph))
             for obj in sources]
jobs = [(part(obj), obj, reduce_mesh(obj, mesh), mesh) for obj, mesh in evaluated]
bpy.context.view_layer.update()
pivots = {'Coach': Vector(), 'Interior': Vector(), 'Column': Vector(), 'Sleeves': Vector(),
          'Yoke': scene.objects['Yoke | roll'].matrix_world.translation.copy(),
          'Shoes': Vector()}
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

def landing_gear():
    """Twin telescopes inboard of the trunnions, with two 193 mm stages."""
    # Clipped corners and sloping shoulders keep light on each edge at ground level.
    def forging(group, material, x, y, profiles):
        vertices, faces = [], []
        for z, w, length, cut in profiles:
            first = len(vertices)
            for a, b in ((w, length-cut), (w-cut, length), (cut-w, length), (-w, length-cut),
                         (-w, cut-length), (cut-w, -length), (w-cut, -length), (w, cut-length)):
                vertices.append((x+a, y+b, z))
            if first:
                for i in range(8):
                    a, b = first+i, first+(i+1) % 8
                    faces.append((a-8, b-8, b, a))
        faces.extend([tuple(reversed(range(8))), tuple(range(first, first+8))])
        mesh = bpy.data.meshes.new('Landing strut')
        mesh.from_pydata(vertices, [], faces)
        mesh.materials.append(bpy.data.materials[material])
        mesh.update()
        groups[group].append((bpy.data.objects.new('Forging', mesh), mesh))

    for end in ('FL', 'FR', 'RL', 'RR'):
        centre = pivots['Trunnion'+end]
        x, y = (.574 if centre.x > 0 else -.574), centre.y
        forging('Coach', 'Oiled steel', x, y, [(.163,.069,.151,.018), (.178,.076,.162,.02),
                                               (.245,.076,.162,.02), (.28,.04,.12,.012)])
        forging('Shoes', 'Moulded elastomer', x, y,
                [(-.300,.102,.172,.039), (-.274,.109,.186,.044)])
        forging('Shoes', 'Anodized', x, y, [(-.274,.108,.184,.041), (-.258,.108,.184,.041),
                                            (-.250,.082,.161,.035), (-.241,.056,.138,.03)])
        forging('Shoes', 'Satin bronze', x, y, [(-.264,.109,.185,.042), (-.256,.109,.185,.042)])
        for offset in (-.082,.082):
            def shaft(group, mat, low, high, r):
                forging(group, mat, x, y+offset, [(z,r,r,r*.5858) for z in (low, high)])
            # At full stow the shoe collar ends at .149, the sleeve starts
            # at .155 and the fixed gland at .158. Both rods remain engaged.
            shaft('Coach', 'Anodized', .158,.398,.063)
            shaft('Coach', 'Satin bronze', .158,.167,.066)
            shaft('Sleeves', 'Anodized', -.038,.193,.049)
            shaft('Sleeves', 'Oiled steel', -.031,.016,.053)
            shaft('Sleeves', 'Satin bronze', -.038,-.028,.055)
            shaft('Shoes', 'Brushed silver', -.243,-.012,.034)
            shaft('Shoes', 'Oiled steel', -.253,-.237,.046)


landing_gear()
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
        skin = [wing_normal(matrix @ v.co) for v in mesh.vertices] if obj.name == 'Pressing Fixed' else []
        for tri in mesh.loop_triangles:
            if tri.area < 1e-13:
                continue
            rgba, pane = palette[tri.material_index]
            faces.append(tuple(offset + j for j in tri.vertices))
            for loop, index in zip(tri.loops, tri.vertices):
                # A cut wall at the same position must retain its own normal.
                guide = skin[index] if skin and mesh.materials[tri.material_index].name == 'Porcelain' else None
                normals.append(guide if guide is not None else vertex_normals[loop])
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
