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
    'Woven seat panel': 90, 'Herringbone': 90, 'Waxed canvas': 90,
    'Seat navy': 80, 'Crash padding': 80, 'Grip leather': 70,
    'Worn gunmetal': 60, 'Phenolic resin': 50, 'Aged keyset': 50,
    'Moulded elastomer': 40,
}
# Only the duct rings use these tags. Keep the hot edge, vent mouths and
# replaceable fasteners independent of the shared paint swatches.
DUCT_FINISH = {'Band': 10, 'Cowl': 11, 'Bridge': 12, 'Cap screw': 13,
               'Cooling slot': 14, 'Bellmouth': 15, 'Hot rim': 16,
               'Caution': 17, 'Stator': 18, 'Hub': 19}
# These edges catch light in the cockpit or through an open door.
UPHOLSTERY = ('Squab', 'Bolster', 'Side roll', 'Restraint', 'Flute', 'Armrest', 'Door pad')
TOUCH = ('Keycap', 'Thumb', 'Palm sleeve', 'Knob', 'Safety cover', 'Breaker', 'Switch bezel')
# Keep only details that carry at shoulder distance. The ribbed shrouds, two-stage optics,
# window reveals, roof structure and actual interior are retained.
SMALL = (
    'Cap screw', 'Liner fastener', 'Plate bolt', 'Axle nut', 'Socket', 'Pivot cap',
    'Strain relief', 'Silk', 'Trace',
    'Roof bolt', 'Strike screw', 'Clip band', 'Cable clip',
    'Keeper', 'Seal lip', 'Spar flange', 'Web relief', 'Witness ring', 'Display screw',
    'Cover screw', 'Slotted screw', 'Rivet', 'Insulator', 'Latch guide', 'Thread',
    'Cable tie', 'Readout', 'Quarter-turn', 'Index light', 'Fastener',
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
        if n == 'Reference holdall':
            return 'Holdall'
        if n.startswith('Back') and parent.parent and parent.parent.name == 'Seat R':
            return 'FoldR'
        if n == 'Chest rig':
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
    if obj.type == 'FONT' and not obj.name.startswith(('pipilazio ordinata', 'PIPILAZIO',
                                                       'TRIM', 'VECT', 'P / O')):
        return False
    if obj.name.startswith('Cap screw') and (part(obj) or '').startswith('Duct'):
        # Only the outboard bridges have exposed fasteners. The inner half
        # of the ring swings under the fork, so its clamps stay flush.
        axis = obj.parent.parent.matrix_world.translation.x
        return abs(obj.matrix_world.translation.x) > abs(axis)
    return not obj.name.startswith(SMALL)


def prepare(obj):
    """Simplify the unsplit bevels before evaluating hardware."""
    for m in obj.modifiers:
        if m.type == 'BEVEL':
            if obj.name.startswith(UPHOLSTERY) or part(obj) == 'Holdall':
                m.segments = 3
                continue
            if obj.name.startswith(TOUCH):
                m.segments = 1
                continue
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
    if part(source) == 'Holdall':
        return
    if name.startswith(UPHOLSTERY):
        ratio = .66
    elif name.startswith(TOUCH):
        ratio = .52
    elif source.type == 'FONT':
        ratio = .82
    # Keep the paired circles aligned. Collapsing alternate corners across
    # the belt introduced diagonal highlights on the cylindrical wall.
    if name.startswith(('Band', 'Cap screw')) and part(source).startswith('Duct'):
        return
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
pivots = {'Coach': Vector(), 'Interior': Vector(), 'Column': Vector(),
          'Yoke': scene.objects['Yoke | roll'].matrix_world.translation.copy(),
          'Keel': Vector()}
for obj in scene.objects:
    if obj.type == 'EMPTY' and obj.name.startswith(('Leaf ', 'Trunnion ', 'Duct ', 'Impeller ',
                                                   'Step link ', 'Boarding step ')):
        key = part(obj)
        if key not in ('Coach', 'Interior', None):
            pivots[key] = obj.matrix_world.translation.copy()

# Rotate the passenger back about the pair of visible adjusters, not the squab.
hinges = [o.matrix_world.translation for o in sources if o.name.startswith('Seat hinge')
          and part(o) == 'FoldR']
assert len(hinges) == 2
pivots['FoldR'] = (hinges[0] + hinges[1]) * .5
pivots['Holdall'] = scene.objects['Reference holdall'].matrix_world.translation.copy()
groups = defaultdict(list)
for key, obj, staged, original in jobs:
    mesh = original if staged is None else staged.evaluated_get(graph).data
    if not mesh.polygons:
        raise ValueError('Empty ' + obj.name)
    groups[key].append((obj, mesh))





def landing_cassette():
    """A keyed belly pan on two mirrored pairs of crossing links. Dimensions in metres."""
    # Profiles are in Blender coordinates. The local longitudinal axis maps to -Z in game.
    def shell(group, material, rings):
        n = len(rings[0])
        faces = [tuple(reversed(range(n)))]
        for row in range(len(rings) - 1):
            for i in range(n):
                a, b = n * row + i, n * row + (i+1) % n
                faces.append((a, b, b+n, a+n))
        faces.append(tuple(range((len(rings)-1)*n, len(rings)*n)))
        mesh = bpy.data.meshes.new('Belly cassette')
        mesh.from_pydata([v for ring in rings for v in ring], [], faces)
        mesh.materials.append(bpy.data.materials[material])
        mesh.update()
        groups[group].append((bpy.data.objects.new('Panel', mesh), mesh))

    def bevel(group, mat, x, y, w, length, low, high, cut=.009):
        corners = ((w, length-cut), (w-cut, length), (cut-w, length), (-w, length-cut),
                   (-w, cut-length), (cut-w, -length), (w-cut, -length), (w, cut-length))
        shell(group, mat, [[(x+a, y+b, z) for a,b in corners] for z in (low, high)])

    # The waist clears the folded boarding steps. The end plates are continuous
    # with the centre web, spreading load across both traction strips.
    outline = [(.394,0), (.394,.601), (.426,.675), (.598,.764), (.632,.828),
               (.632,1.212), (.582,1.268), (.327,1.333), (0,1.344)]
    perimeter = outline + [(-x,y) for x,y in outline[-2::-1]]
    perimeter += [(x,-y) for x,y in perimeter[-2:0:-1]]

    def skin(group, mat, levels):
        shell(group, mat, [[(x*scale,y*scale,z) for x,y in perimeter] for z, scale in levels])

    # The upper pressing is built into the undertray. The moving lid nests against
    # its lip with the rubber at y=4 mm. No passenger space is borrowed.
    skin('Coach', 'Anodized', [(.109,1.015),(.118,1.03)])
    skin('Keel', 'Anodized', [(-.290,.966),(-.285,1),(-.277,1),(-.272,.98)])
    skin('Keel', 'Oiled steel', [(-.283,1.002),(-.280,1.002)])
    for s in (-1,1):
        # Longitudinal stiffeners and the two sliding tracks. The fixed bearings
        # face out from each pair. The moving ones face into the centre channel.
        bevel('Keel','Worn gunmetal',s*.079,0,.061,1.199,-.273,-.234,.037)
        bevel('Keel','Black chrome',s*.079,0,.034,1.137,-.234,-.230,.024)
        for d in (-1,1):
            y = d*1.012
            bevel('Keel','Moulded elastomer',s*.50,y,.120,.234,-.300,-.290,.045)
            bevel('Coach','Worn gunmetal',s*.397,y,.154,.273,.117,.184,.052)
            for x in (.153,.436):
                bevel('Coach','Anodized',s*x,d*.795,.012,.439,.057,.110)
                bevel('Coach','Oiled steel',s*x,d*1.147,.013,.078,.073,.083)
            for mount, length in ((.395,.043), (1.155,.081)):
                bevel('Keel','Worn gunmetal',s*.285,d*mount,.023,length,-.272,-.220)
            bevel('Keel','Oiled steel',s*.285,d*1.147,.024,.078,-.251,-.239)

    # Six nested chevron guards keep grit out of the sliding pins. Each level is
    # one rigid part shared by both ends, stepping outward as it approaches the hull.
    for i in range(6):
        group = 'Keel' if i == 0 else ('Coach' if i == 5 else 'Shield'+str(i))
        if i in range(1,5):
            pivots[group] = Vector()
        x = .492 + .024*i
        y = 1.286 + .020*i
        edge = .910 + .024*i
        base = -.272 + .062*i
        metal = 'Anodized' if i in (0,5) else 'Moulded elastomer'
        for d in (-1,1):
            # Recess the side blind behind the corner pads. Each strip rides its
            # matching guard, outside the 443 mm pin tips. Leave the centre open
            # for drainage, tapering that opening towards the fixed upper lip.
            for s in (-1,1):
                face = .462 + .012*i
                stop = .892  # Short of the innermost return at .910, even at full stow.
                start = .468 - .009*i
                def strip(z, inset, cut):
                    a, b = start + cut, stop - inset
                    w = face - inset
                    corners = ((w,a+.018),(w,b),(w-.006,b),(w-.006,a))
                    return [(s*u,d*v,z) for u,v in (corners if s*d > 0 else reversed(corners))]
                shell(group,metal,[strip(base,.002,.026),strip(base+.005,0,.024),
                                   strip(base+.062,0,.003),strip(base+.070,.002,0)])
                if i in (0,5):
                    bevel(group,'Black chrome',s*(face+.001),d*.682,.001,.158,
                          base+.017,base+.037,.0008)
                    bevel(group,'Satin bronze',s*(face+.0025),d*.578,.0005,.031,
                          base+.024,base+.030,.0004)

            def guard(z, offset):
                w, l = x+offset, y+offset
                side = [(w,edge), (w,1.209+.010*i+offset), (w-.028,1.253+.012*i+offset),
                        (.273,l-.018),(.188,l)]
                inner = [(a-.008,b) if k < 2 else (a-.005,b-.006) if k == 2 else (a,b-.008)
                         for k,(a,b) in enumerate(side)]
                path = side + [(-a,b) for a,b in reversed(side)]
                path += [(-a,b) for a,b in inner] + list(reversed(inner))
                return [(a,d*b,z) for a,b in (path if d > 0 else reversed(path))]
            shell(group,metal,[guard(base,-.004),guard(base+.006,0),guard(base+.063,0),
                               guard(base+.071,-.004)])
            shell(group,'Oiled steel' if i == 5 else 'Black chrome',
                  [guard(base+.008,.001),guard(base+.012,.001)])
            for s in (-1,1):
                if i in (0,5):
                    bevel(group,'Black chrome',s*(x+.002),d*1.132,.004,.087,
                          base+.018,base+.054,.003)
                    bevel(group,'P3' if i == 5 else 'Satin bronze',s*(x+.006),d*1.135,
                          .002,.063,base+.031,base+.040,.001)
                if i == 3:
                    for k in range(5):
                        bevel(group,'Black chrome',s*(x+.002),d*(1.024+.037*k),.003,.010,
                              base+.018,base+.051,.002)

    # The flat aerodynamic face is visible from the street on flyover. The
    # four rubber corners alone touch the deck, 3 mm below the lowest rib.
    for s in (-1,1):
        bevel('Keel','Worn gunmetal',s*.201,0,.149,1.223,-.294,-.290,.09)
        bevel('Keel','Black chrome',s*.331,0,.010,1.088,-.296,-.294,.009)
        for d in (-1,1):
            bevel('Keel','Anodized',s*.198,d*.85,.104,.292,-.296,-.294,.041)
            for k in range(6):
                bevel('Keel','Oiled steel',s*.198,d*(.718+k*.050),.061,.007,-.297,-.296,.006)

    # Each rigid blade pivots about the shared axle. Author the parked pose so the
    # imported GLB also stands on its pan outside the game. Pins slide 66 mm in Z.
    from math import cos, sin, pi, sqrt
    span, drop = .800, .319
    reach = sqrt(span**2-drop**2)
    for end, d in (('Front',1),('Rear',-1)):
        pivot = Vector((0,d*(.395+reach*.5),-.0815))
        for outer in (False,True):
            name = end + ('Outer' if outer else 'Inner')
            pivots[name] = pivot
            slope = d * (1 if outer else -1)

            def profile(mat, left, right, contour):
                # Cross-section in the blade plane, extruded along its bearing.
                shell(name, mat, [[pivot + Vector((x,(reach*u-slope*drop*v)/span,
                                                      (slope*drop*u+reach*v)/span))
                                   for u,v in contour] for x in (left,right)])

            def journal(mat, a, b, u, radius):
                profile(mat,min(a,b),max(a,b),[(u+radius*cos(i*pi/6),radius*sin(i*pi/6))
                                               for i in range(12)])

            def blade(mat, x, w, a, b, h, r):
                profile(mat,x-w,x+w,[(a+r,-h),(b-r,-h),(b,r-h),(b,h-r),
                                     (b-r,h),(a+r,h),(a,h-r),(a,r-h)])

            for s in (-1,1):
                x = s*(.350 if outer else .221)
                blade('Worn gunmetal' if outer else 'Oiled steel',x,.034,-.424,.424,.027,.015)
                # Recessed strip and separate service catches along the outboard face.
                for k in (-1,1):
                    blade('Black chrome',x+s*.035,.002,k*.202-.152,k*.202+.152,.015,.012)
                    blade('Satin bronze',x+s*.037,.001,k*.202-.119,k*.202+.119,.003,.002)
                    upper = k == slope
                    tip = x+s*((.093 if outer else -.074) if upper else (-.062 if outer else .062))
                    journal('Oiled steel',x,tip,k*.4,.016)
                    face = s if outer else -s
                    journal('Anodized',x+face*.034,x+face*.042,k*.4,.023)
                    journal('Satin bronze',x+face*.042,x+face*.044,k*.4,.010)
                if outer:
                    journal('Anodized',s*.18,s*.412,0,.029)
                    journal('Oiled steel',s*.412,s*.419,0,.023)
                    journal('Black chrome',s*.419,s*.421,0,.014)


landing_cassette()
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
        # Keep the outer seat rolls clear of the well while folding.
        if obj.name.startswith('Boot lining'):
            matrix.translation.x *= 1.033
        if name.startswith('Duct') and obj.name.startswith('Cap screw'):
            # Seat the hex heads in their bridges, with 1 mm proud of the face.
            matrix.translation -= matrix.to_3x3().col[2].normalized() * .0045
        transform = matrix.to_3x3().inverted().transposed()
        offset = len(verts)
        verts.extend(matrix @ v.co - origin for v in mesh.vertices)
        palette = []
        for mat in mesh.materials:
            rgb = list(mat.diffuse_color[:3])
            finish = FINISH.get(mat.name, 255)
            if name.startswith('Duct'):
                finish = DUCT_FINISH.get(obj.name.split('.')[0], finish)
            if name == 'Holdall':
                finish = {'Waxed canvas': 85, 'Herringbone': 86}.get(mat.name, finish)
                if obj.name.startswith('Patch pocket'):
                    finish = 87
                elif obj.name.startswith('Zip flap'):
                    finish = 88
            palette.append((rgb + [finish/255], mat.name == 'Glazing study'))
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
assert {'LeafL', 'LeafR', 'Coach', 'Interior', 'DuctFL', 'StepL', 'StepR', 'FoldR', 'Holdall'} <= groups.keys()
bpy.ops.export_scene.gltf(filepath=str(target), export_format='GLB', use_selection=True,
    export_vertex_color='ACTIVE', export_texcoords=False, export_animations=False,
    export_cameras=False, export_lights=False)
