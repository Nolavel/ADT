"""Measure the evaluated clay without styling guides. See README for invocation."""
from math import atan2, degrees
import bpy
import bmesh
from mathutils.bvhtree import BVHTree

scene = bpy.context
shell = next(o for o in scene.scene.objects if o.name.startswith("pipilazio ordinata  |  PO-"))
obj = shell.evaluated_get(scene.evaluated_depsgraph_get())
assert all(p.area > 0 for p in obj.data.polygons), "Degenerate shell face"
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

    # Catch a slope reversal even if the section stays within 3 mm.
    # Compare adjacent 50 mm chords in each transverse cut.
    worst_turn = 0
    for y in range(-1410, -1049, 10):
        row = [height(side*x, y) for x in range(630, 951, 10)]
        angles = [degrees(atan2(b-a, 50)) for a, b in zip(row, row[5:])]
        worst_turn = max(worst_turn, max(abs(a-b) for a, b in zip(angles, angles[5:])))
    print(f"Rear quarter {side:+d}, largest turn over 50 mm: {worst_turn:.2f} degrees")
    assert worst_turn < 6.5, "Abrupt change of slope behind side glass"
mesh.free()

# Plan dimensions of the generated glazing guide, measured in model space.
glass = scene.scene.objects["Backlight"].data
axis = [v.co.y for v in glass.vertices if abs(v.co.x) < .001]
span = max(abs(v.co.x) for v in glass.vertices)
assert .449 < max(axis) - min(axis) < .459, "Check backlight length"
assert .587 < span < .594, "Check backlight width"
assert all(poly.normal.z > 0 for poly in glass.polygons), "Folded glass"
for name in ("Side daylight", "Side daylight.001"):
    assert all(f.normal.z > 0 for f in scene.scene.objects[name].data.polygons), name

# The deck is one closed pressed panel with 46 through slots. Test the
# openings themselves, then the metal between them and clearance to the shell.
panel = scene.scene.objects["Slotted deck"].evaluated_get(scene.evaluated_depsgraph_get())
plate = bmesh.new()
plate.from_mesh(panel.data)
plate.faces.ensure_lookup_table()
assert all(e.is_contiguous and e.is_manifold for e in plate.edges), "Open grille"
assert len(plate.verts) - len(plate.edges) + len(plate.faces) == 2 - 2*46, "Slot count"
vents = BVHTree.FromBMesh(plate)
assert not vents.overlap(tree), "Grille hits shell"
for i, j in vents.overlap(vents):
    if i < j and set(plate.faces[i].verts).isdisjoint(plate.faces[j].verts):
        raise ValueError(f"Overlapping panel faces {i} and {j}")
for i in range(46):
    x = (i - 22.5) * .025
    for offset in (-.006, -.003, 0, .003, .006):
        point, _, _, _ = vents.ray_cast((x+offset, -1.49, 2), (0, 0, -1))
        assert (point is None) == (abs(offset) < .0043), f"Blocked or wide slot {i}"
plate.free()

# Compare the pocket floor with the same shell before the cut.
samples = [(x, y) for x in (-350, 0, 350) for y in (-1620, -1780)]
floor = [height(x, y) for x, y in samples]
cut = shell.modifiers['Deck pocket']
enabled = cut.show_viewport
try:
    cut.show_viewport = False
    scene.view_layer.update()
    skin = shell.evaluated_get(scene.evaluated_depsgraph_get())
    for (x, y), z in zip(samples, floor):
        hit, point, _, _ = skin.ray_cast((x/1000, y/1000, 3), (0, 0, -1))
        assert hit, "Missing deck surface"
        top, _, _, _ = vents.ray_cast((x/1000, y/1000, 3), (0, 0, -1))
        assert top is not None and .35 < (point.z-top.z)*1000 < 1.3, "Deck panel fit"
        assert 22 < point.z*1000 - z < 24, "Check deck pocket depth"
finally:
    cut.show_viewport = enabled
    scene.view_layer.update()
