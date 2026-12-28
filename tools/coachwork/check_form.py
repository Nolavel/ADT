"""Measure the evaluated clay without styling guides. See README for invocation."""
import bpy
import bmesh
from mathutils.bvhtree import BVHTree

scene = bpy.context
shell = next(o for o in scene.scene.objects if o.name.startswith("pipilazio ordinata  |  PO-"))
obj = shell.evaluated_get(scene.evaluated_depsgraph_get())
mesh = bmesh.new()
mesh.from_mesh(obj.data)
mesh.faces.ensure_lookup_table()
assert all(e.is_manifold and e.is_contiguous for e in mesh.edges), "Open or reversed edge"
tree = BVHTree.FromBMesh(mesh)
for i, j in tree.overlap(tree):
    if i < j and set(mesh.faces[i].verts).isdisjoint(mesh.faces[j].verts):
        raise ValueError(f"Overlapping nonadjacent faces {i} and {j}")


def height(x, y):
    point, _, _, _ = tree.ray_cast((x / 1000, y / 1000, 3), (0, 0, -1))
    if point is None:
        raise ValueError(f"Missing surface at {x}, {y} mm")
    return 1000 * point.z


# Regression limits reference this study, not physical measurements of the concept.
rear, front = -1380, 1415
for side in (-1, 1):
    for lateral in (780, 820, 850, 870):
        x = side * lateral
        a, b = height(x, rear), height(x, front)
        worst = min(height(x, y) - (a + (b-a)*(y-rear)/(front-rear))
                    for y in range(rear, front+1, 5))
        print(f"Shoulder X={x} mm, minimum offset {worst:.2f} mm")
        assert worst >= -8, "Waist drops below shoulder tolerance"
    for y in range(1415, 1801, 5):
        assert height(0, y) >= height(side*850, y) - 2, "Hood centre below fender"

# Keep the leading edge from standing upright again. Sample short chords
# above the inlet, clear of the bevel where the skin turns underneath.
for y in range(2190, 2250, 5):
    drop = height(0, y) - height(0, y + 5)
    assert 0 < drop <= 5 * 2.1, f"Unexpected bonnet slope at Y={y} mm"

# PO-11 section limits in mm. Test the actual subdivided skin.
for side in (-1, 1):
    channel = min(height(side*x, 1950) for x in range(400, 681, 5))
    assert 820 <= channel <= 842, "Lamp channel lost its shallow relief"
    point, _, _, _ = tree.ray_cast((3*side, 0, .38), (-side, 0, 0))
    assert point is not None and .83 < side*point.x < .87, "Check rocker taper"
for y in range(-100, 451, 5):
    sag = height(0, y) - (height(0, y-100) + height(0, y+100))/2
    assert 0 < sag < 4.5, f"Check screen to roof transition at Y={y} mm"

# PO-12. Compare the same horizontal cut through the door and rear arch.
for side in (-1, 1):
    def beam(y):
        point, _, _, _ = tree.ray_cast((3*side, y, .82), (-side, 0, 0))
        assert point is not None
        return side*point.x
    assert .205 < beam(-1.38) - beam(0) < .235, "Check door to rear arch sweep"

# PO-14. Keep the shoulder from rising into a second ridge above the rear well.
for side in (-1, 1):
    crest = height(side*940, -1380) - height(side*780, -1380)
    assert -15 < crest < 10, "Check rear quarter crown"
    point, _, _, _ = tree.ray_cast((3*side, -1.85, .38), (-side, 0, 0))
    assert point is not None and .98 < side*point.x < 1.01, "Check bumper span"

# The C-pillar should flow outwards without a deep trough before the haunch.
for side in (-1, 1):
    for y in range(-1350, -999, 25):
        section = [height(side*x, y) for x in range(750, 921, 5)]
        assert section[-1] - min(section) < 3, "Check rear pillar valley"
mesh.free()

# Plan dimensions of the generated glazing guide, measured in model space.
glass = scene.scene.objects["Backlight"].data
axis = [v.co.y for v in glass.vertices if abs(v.co.x) < .001]
span = max(abs(v.co.x) for v in glass.vertices)
assert .449 < max(axis) - min(axis) < .459, "Check backlight length"
assert .587 < span < .594, "Check backlight width"
assert all(poly.normal.z > 0 for poly in glass.polygons), "Folded glass"
reveal = scene.scene.objects["Deck reveal"].data
# Each cross-section of the reveal is a six-point profile. Measure one
# section at a time so curvature along the perimeter does not add width.
assert len(reveal.vertices) % 6 == 0
widths = []
for start in range(0, len(reveal.vertices), 6):
    xs = [v.co.x for v in reveal.vertices[start:start+6]]
    widths.append(max(xs) - min(xs))
assert .0059 < max(widths) < .0061, "Check grille surround"

# Compare the pocket floor with the same shell before the cut.
samples = [(x, y) for x in (-360, 0, 360) for y in (-1620, -1780)]
floor = [height(x, y) for x, y in samples]
cut = shell.modifiers['Deck pocket']
enabled = cut.show_viewport
try:
    cut.show_viewport = False
    scene.view_layer.update()
    skin = shell.evaluated_get(scene.evaluated_depsgraph_get())
    for (x, y), z in zip(samples, floor):
        hit, point, _, _ = skin.ray_cast((x/1000, y/1000, 3), (0, 0, -1))
        assert hit and 22 < point.z*1000 - z < 24, "Check deck pocket depth"
finally:
    cut.show_viewport = enabled
    scene.view_layer.update()
