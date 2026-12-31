"""Compare the shipped GLB to the closed PO-22 outer surfaces in Blender, in metres."""
from pathlib import Path
import json

import bpy
import numpy as np
from mathutils import Matrix
from mathutils.bvhtree import BVHTree
from mathutils.geometry import barycentric_transform

# Read the uncompressed, tightly packed buffers written by ordinata.py. Do not change
# normals, part names or material slots by running them through another importer.
path = Path(__file__).resolve().parents[2] / 'assets/vehicles/ordinata.glb'
glb = path.read_bytes()
size = int.from_bytes(glb[12:16], 'little')
model = json.loads(glb[20:20 + size])
buffers = memoryview(glb)[28 + size:]
scene = bpy.context.scene
assert scene.get('PO22')
scene.frame_set(1)
graph = bpy.context.evaluated_depsgraph_get()


def data(index):
    a = model['accessors'][index]
    view = model['bufferViews'][a['bufferView']]
    dtype = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}[a['componentType']]
    columns = {'SCALAR': 1, 'VEC3': 3, 'VEC4': 4}[a['type']]
    assert 'byteStride' not in view and 'sparse' not in a
    offset = view.get('byteOffset', 0) + a.get('byteOffset', 0)
    return np.frombuffer(buffers, dtype, a['count'] * columns, offset).reshape((-1, columns))


def compare(name, shell, glass, limit_mm):
    # This is a one-way bound on sampled source vertices, not a continuous
    # Hausdorff distance. Do not measure unpainted wheel wells against paint.
    for label in name:
        source = scene.objects[label].evaluated_get(graph)
        mesh = source.data
        vertices = {k for poly in mesh.polygons
                    if glass or mesh.materials[poly.material_index].name == 'Porcelain'
                    for k in poly.vertices}
        deviation = max(shell.find_nearest(source.matrix_world @ mesh.vertices[k].co)[3]
                        for k in vertices) * 1000
        print(label, len(vertices), 'vertices, largest offset %.4f mm' % deviation)
        assert deviation <= limit_mm, (label, deviation, limit_mm)


def wing_normals(verts, normals, painted):
    # Distance to the pressing alone will miss a rake line breaking at the cut.
    # Use a fresh copy of the continuous surface, not the exported normal field.
    donor = scene.objects['pipilazio ordinata  |  PO-16'].copy()
    scene.collection.objects.link(donor)
    for modifier in list(donor.modifiers)[2:]:
        donor.modifiers.remove(modifier)
    bpy.context.view_layer.update()
    skin = donor.evaluated_get(graph).data
    points = [v.co.copy() for v in skin.vertices]
    faces = [tuple(t.vertices) for t in skin.loop_triangles]
    tree = BVHTree.FromPolygons(points, faces, all_triangles=True)
    for sign in (-1, 1):
        angles = []
        for index in painted:
            x, y, z = verts[index]
            if not (sign*x > .55 and .98 < y < 2.18 and z > .42):
                continue
            q, _, face, _ = tree.find_nearest(verts[index], .001)
            if face is None:
                continue
            ids = faces[face]
            expected = barycentric_transform(q, *[points[i] for i in ids],
                                             *[skin.vertices[i].normal for i in ids])
            angles.append(np.degrees(expected.angle(normals[index])))
        print('Wing', sign, len(angles), 'samples, largest angular error (deg)', max(angles))
        assert len(angles) > 300 and max(angles) < 1.0
    bpy.data.objects.remove(donor, do_unlink=True)


def roof_gap(shell, fittings):
    # Orthographic samples over both hinge beds where the two strips showed up.
    for side in (-1, 1):
        def gap(x, y):
            ray = ((side * x / 1000, y / 1000, 1.5), (0, 0, -1))
            roof = shell.ray_cast(*ray)[0]
            bed = fittings.ray_cast(*ray)[0]
            assert roof and bed, (side, x, y)
            return (roof.z - bed.z) * 1000

        minimum = min(gap(x, y) for x in range(322, 393, 2) for y in range(-466, -36, 2))
        print('Hinge bed', side, 'smallest vertical gap %.4f mm' % minimum)
        assert minimum > 3, (side, minimum)


def check_shoes():
    """Compare the four actual contact polygons with the game support probes."""
    node = next(n for n in model['nodes'] if n['name'] == 'Shoes')
    assert not {'rotation', 'matrix', 'scale', 'translation'}.intersection(node)
    primitive = model['meshes'][node['mesh']]['primitives'][0]
    vertices = data(primitive['attributes']['POSITION'])
    assert abs(vertices[:, 1].min() + .300) < .0001
    contacts = vertices[np.abs(vertices[:, 1] + .300) < .0001][:, [0, 2]]
    for x in (-.574, .574):
        for z in (-1.414, 1.38):
            relative = contacts - [x, z]
            sole = relative[np.linalg.norm(relative, axis=1) < .25]
            assert len(sole) >= 8, (x, z)
            assert np.allclose(sole.min(0), [-.102, -.172], atol=.0001)
            assert np.allclose(sole.max(0), [.102, .172], atol=.0001)
    print('Four landing pads at -300 mm, 204 x 344 mm contact bounds')


def check_duct_sweep():
    """Sample the actual runtime angles in glTF coordinates, including intermediate cant."""
    def geometry(name):
        node = next(n for n in model['nodes'] if n['name'] == name)
        assert not {'rotation', 'matrix', 'scale'}.intersection(node)
        part = model['meshes'][node['mesh']]['primitives'][0]
        return (data(part['attributes']['POSITION']), data(part['indices']).reshape(-1, 3),
                np.array(node.get('translation', [0., 0., 0.])))

    def tree(points, faces):
        return BVHTree.FromPolygons(points.tolist(), faces.tolist(), all_triangles=True)

    skin, faces, root = geometry('Coach')
    hull = tree(skin + root, faces)
    for end in ('FL', 'FR', 'RL', 'RR'):
        duct, triangles, pivot = geometry('Duct' + end)
        fork, arms, centre = geometry('Trunnion' + end)
        assert np.allclose(centre, pivot)
        # Exclude intentional journal engagement at the fore and aft bearings.
        cradle = tree(fork, arms[np.abs(fork[arms, 2].mean(axis=1)) < .326])
        side = np.sign(pivot[0])
        poses = 0
        for cant in (0., .03, .10, .16, .19, .25, .32, .39, .45):
            angle = side * (cant - np.radians(31.))
            tilted = duct @ np.array(Matrix.Rotation(angle, 3, 'Z')).T
            assert not tree(tilted, triangles).overlap(cradle), (end, 'fork', cant)
            for pitch in np.linspace(-.29, .29, 7):
                world = tilted @ np.array(Matrix.Rotation(pitch, 3, 'X')).T + pivot
                assert not tree(world, triangles).overlap(hull), (end, 'hull', cant, pitch)
                poses += 1
        print(end, poses, 'duct poses clear of the fixed coach and fork arms')


check_shoes()
check_duct_sweep()
for part in ('Coach', 'LeafL', 'LeafR'):
    node = next(n for n in model['nodes'] if n['name'] == part)
    assert not {'rotation', 'matrix', 'scale'}.intersection(node)
    surfaces = model['meshes'][node['mesh']]['primitives']
    assert len(surfaces) == 2
    fixed = part == 'Coach'
    for slot, primitive in enumerate(surfaces):
        attr = primitive['attributes']
        vertices = data(attr['POSITION']) + np.array(node.get('translation', [0., 0., 0.]))
        vertices = vertices[:, [0, 2, 1]] * [1, -1, 1]  # Godot -Z is Blender +Y.
        faces = data(primitive['indices']).reshape((-1, 3))
        if slot == 0:
            color = data(attr['COLOR_0'])
            unit = 1 if color.dtype.kind == 'f' else np.iinfo(color.dtype).max
            tag = np.rint(color[:, 3].astype(float) * (255 / unit))
            enamel = tag[faces[:, 0]] == 240
            paint = BVHTree.FromPolygons(vertices, faces[enamel], all_triangles=True)
            if fixed:
                compare(['Pressing Fixed', 'Slotted deck'], paint, False, .75)
                roof_gap(paint, BVHTree.FromPolygons(vertices, faces[~enamel], all_triangles=True))
                normals = data(attr['NORMAL'])[:, [0, 2, 1]] * [1, -1, 1]
                wing_normals(vertices, normals, np.unique(faces[enamel]))
            else:
                compare(['Pressing ' + part[-1]], paint, False, .35)
        else:
            pane = BVHTree.FromPolygons(vertices, faces, all_triangles=True)
            labels = ['Windscreen', 'Backlight'] if fixed else ['Glass ' + part[-1]]
            compare(labels, pane, True, .8 if fixed else .35)
print('Ordinata export checks passed')
