"""PO-20. Build an articulated lighting study from apertures.py's Press.blend."""
import os
from pathlib import Path
from math import cos, sin, radians as rad, pi, tau
import random
import bpy as b
import bmesh
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

out = Path(os.environ['OUT']).resolve()
out.mkdir(exist_ok=True, parents=True)
sc = b.context.scene
assert sc.get('PO20 apertures')
sc.frame_start, sc.frame_end = 1, 240
sc.render.fps = 24
# The parked two-seat study shares the PO-20 shell. The default still
# builds the original take for the PO-20 geometry and optics regressions.
driver_take = os.getenv('DRIVER', '0') == '1'
deck_z = -.30 if driver_take else -.42
zero = (0, 0, 0)
X, Y = (0, pi/2, 0), (pi/2, 0, 0)
rng = random.Random(17)


def group(name):
    c = b.data.collections.new('20 | '+name)
    sc.collection.children.link(c)
    return c


def make(name, data, loc, parent=None, rot=zero):
    ob = b.data.objects.new(name, data)
    (parent.users_collection[0] if parent else current).objects.link(ob)
    ob.parent = parent
    ob.location = loc
    ob.rotation_euler = rot
    return ob


def pivot(name, loc, parent=None, rot=zero):
    o = make(name, None, loc, parent, rot)
    o.empty_display_size = .045
    o.empty_display_type = 'ARROWS'
    return o


def surface(name, rgb, rough=.38, metal=0, glow=0, grain=0):
    m = b.data.materials.get(name) or b.data.materials.new(name)
    m.use_nodes = True
    m.diffuse_color = (*rgb, 1)
    m.cycles.emission_sampling = "NONE"
    nodes = m.node_tree.nodes
    bs = nodes.get('Principled BSDF')
    for key, value in [('Base Color', (*rgb, 1)), ('Metallic', metal), ('Roughness', rough),
                       ('Emission Color', (*rgb, 1)), ('Emission Strength', glow)]:
        bs.inputs[key].default_value = value
    if grain:
        wire = m.node_tree.links.new
        n = nodes.new('ShaderNodeTexNoise')
        n.inputs['Scale'].default_value = grain
        n.inputs['Detail'].default_value = 3
        wire(nodes.new('ShaderNodeTexCoord').outputs['Object'], n.inputs['Vector'])
        bump = nodes.new('ShaderNodeBump')
        bump.inputs['Distance'].default_value = .075/grain
        bump.inputs['Strength'].default_value = .42
        wire(n.outputs[0], bump.inputs['Height'])
        wire(bump.outputs[0], bs.inputs['Normal'])
    return m


def skin(d, name, mat, loc, parent, rot, bevel, smooth=False):
    d.materials.append(mat)
    d.update()
    if smooth or bevel:
        d.polygons.foreach_set('use_smooth', [True]*len(d.polygons))
    o = make(name, d, loc, parent, rot)
    if bevel:
        m = o.modifiers.new('Edge roll', 'BEVEL')
        m.width, m.segments = bevel, 4
        m.harden_normals = True
        o.modifiers.new('Flats', 'WEIGHTED_NORMAL')
    return o


def box(name, p, size, mat, edge=0, parent=None, rot=zero):
    a, c, h = [v/2 for v in size]
    d = b.data.meshes.new(name)
    d.from_pydata([(x, y, z) for z in (-h, h) for x, y in [(-a,-c),(a,-c),(a,c),(-a,c)]],
                  [], [(0,3,2,1), (4,5,6,7)]+[(i,(i+1)%4,(i+1)%4+4,i+4) for i in range(4)])
    return skin(d, name, mat, p, parent, rot, min(edge, .49*min(size)))


def drum(name, p, r, h, mat, parent=None, rot=zero, edge=0, n=40):
    d = b.data.meshes.new(name)
    data = bmesh.new()
    bmesh.ops.create_cone(data, cap_ends=True, cap_tris=False, segments=n,
                          radius1=r, radius2=r, depth=h)
    data.to_mesh(d)
    data.free()
    return skin(d, name, mat, p, parent, rot, edge)


def turn(name, profile, mat, parent, pos=zero, rot=zero, n=80):
    # A closed section revolved around local Z.
    v = [(r*cos(tau*j/n), r*sin(tau*j/n), z) for r,z in profile for j in range(n)]
    f = []
    for i in range(len(profile)):
        k = (i+1)%len(profile)
        for j in range(n):
            l = (j+1)%n
            f.append((i*n+j, i*n+l, k*n+l, k*n+j))
    d = b.data.meshes.new(name)
    d.from_pydata(v, [], f)
    return skin(d, name, mat, pos, parent, rot, 0, True)


def pipe(name, paths, radius, mat, parent=None):
    data = b.data.curves.new(name, 'CURVE')
    data.dimensions = '3D'
    data.bevel_depth, data.bevel_resolution = radius, 2
    data.use_fill_caps = True
    data.materials.append(mat)
    for path in paths:
        spline = data.splines.new('POLY')
        spline.points.add(len(path)-1)
        for v,p in zip(spline.points, path):
            v.co = (*p, 1)
    return make(name, data, zero, parent)


def arc(r, z=0, start=0, length=tau, steps=64):
    return [(r*cos(start+length*i/steps), r*sin(start+length*i/steps), z)
            for i in range(steps+1)]


def label(text, p, size, mat, parent, rot=Y, space=1.18):
    d = b.data.curves.new('Stencil', 'FONT')
    d.body, d.size, d.space_character = text, size, space
    d.align_x = d.align_y = 'CENTER'
    d.resolution_u = 4
    d.materials.append(mat)
    return make(text, d, p, parent, rot)


def motion(o, axis, keys):
    for f, degrees in keys:
        o.rotation_euler[axis] = rad(degrees)
        o.keyframe_insert('rotation_euler', index=axis, frame=f)
    for curve in o.animation_data.action.fcurves:
        for p in curve.keyframe_points:
            p.handle_left_type = p.handle_right_type = 'AUTO_CLAMPED'


ink = surface('Pocket', (.006,.010,.014), .47)
seal = surface('Panel guide', (.004,.006,.008), .46)
paint = surface('Porcelain', (.058,.089,.119), .227, .69)
coat = paint.node_tree.nodes['Principled BSDF']
coat.inputs['Coat Weight'].default_value = .46
coat.inputs['Coat Roughness'].default_value = .13
chrome = surface('Brushed silver', (.53,.61,.64), .32, .76)
steel = surface('Oiled steel', (.148,.169,.18), .30, .81)
black = surface('Anodized', (.025,.033,.043), .32, .63, grain=260)
copper = surface('Satin bronze', (.42,.246,.115), .36, .74, grain=320)
warm = surface('Old ivory', (.55,.467,.292), .39, .18)
crash = surface('Crash padding', (.036,.044,.052), .52, grain=485)
vinyl = surface('Seat navy', (.065,.078,.087), .46, grain=535)
grip = surface('Moulded elastomer', (.016,.019,.025), .54, grain=720)
paper = surface('Screen print', (.47,.54,.52), .51, glow=.16)
mint = surface('P1', (.22,.88,.48), .36, glow=1.68)
ice = surface('P31', (.37,.77,1), .34, glow=2)
amber = surface('P3', (1,.627,.214), .33, glow=2.1)
red = surface('Guard', (.51,.053,.024), .39, .2)
signal = surface('Rear light', (1,.105,.055), .26, glow=4.6)
surface('Study light', (.52,.85,1), .18, glow=5.5)

# A thin, tinted laminate. Clear straight through, reflective at grazing angles.
glass = surface('Glazing study', (.014,.028,.042), .102, .34)
nt = glass.node_tree
mix = nt.nodes.new('ShaderNodeMixShader')
clear = nt.nodes.new('ShaderNodeBsdfTransparent')
clear.inputs[0].default_value = (.77,.868,.902,1)
layer = nt.nodes.new('ShaderNodeLayerWeight')
layer.inputs[0].default_value = .39
amount = nt.nodes.new('ShaderNodeMath')
amount.operation = 'MULTIPLY_ADD'
amount.inputs[1].default_value = .73
amount.inputs[2].default_value = .10
nt.links.new(layer.outputs['Fresnel'], amount.inputs[0])
nt.links.new(amount.outputs[0], mix.inputs[0])
nt.links.new(clear.outputs[0], mix.inputs[1])
nt.links.new(nt.nodes['Principled BSDF'].outputs[0], mix.inputs[2])
nt.links.new(mix.outputs[0], nt.nodes['Material Output'].inputs[0])

for f, name in [(1,'Acquire'),(8,'Accepted'),(13,'Released'),(44,'Boarding'),
                (72,'Clear'),(107,'Sealed'),(120,'Thrust +Y'),
                (158,'Right turn'),(198,'Brake'),(240,'Hover')]:
    sc.timeline_markers.new(name, frame=f)

def bedding(name, panel, x, width, bottom, side, parent=None):
    # The two hinge beds follow the actual underside of the closed pressings.
    # Leave a 1 mm bond line at the skin, including along the curved header.
    mesh = b.data.objects['Pressing '+panel].data
    shell = BVHTree.FromPolygons([p.co for p in mesh.vertices],
                                 [tuple(f.vertices) for f in mesh.polygons])
    vertices, faces = [], []
    for j in range(19):
        y = -.468+.024*j
        for k,z in [(-1,bottom),(-1,None),(1,None),(1,bottom)]:
            u = side*x+k*width/2
            if z is None:
                hit = shell.ray_cast((u,y,1.5),(0,0,-1),.34)[0]
                assert hit and hit.z>bottom+.002,(name,u,y)
                z = hit.z-.001
            vertices.append((u,y,z))
        if j:
            for k in range(4):
                a,c = 4*j+k,4*j+(k+1)%4
                faces.append((a-4,c-4,c,a))
    faces.extend([(3,2,1,0),(72,73,74,75)])
    bed = b.data.meshes.new(name)
    bed.from_pydata(vertices,[],faces)
    return skin(bed,name,black,zero,parent,zero,.001)


dark_chrome = surface('Black chrome',(.13,.161,.178),.24,.77)


def flush_pull(key,side,carrier,release):
    # The pull and its gasket drape over the high shoulder along the belt.
    mesh = b.data.objects['Pressing '+key].data
    bvh = BVHTree.FromPolygons([p.co for p in mesh.vertices],
                               [tuple(f.vertices) for f in mesh.polygons])

    def station(y,z,r):
        y -= .604
        pos,n,_,_ = bvh.ray_cast((side*1.3,y,.897-.056*y+z),(-side,0,0),.6)
        assert pos is not None
        return pos + n*r

    def pad(name,width,height,depth,rise,mat):
        vs,fs = [],[]
        for j in range(49):
            f = (j-24)/24
            t = max(.012,1-f**10)**.5
            for a,z in [(-1,-.0005),(-1,.0001),(-.8,rise),(-.60,rise+.0006),
                        (.60,rise+.0006),(.8,rise),(1,.0001),(1,-.0005)]:
                vs.append(station(f*width/2,a*t*height/2,z+depth))
            if j:
                for i in range(7):
                    n = 8*j+i
                    fs.append((n-8,n,n+1,n-7) if side>0 else (n-7,n+1,n,n-8))
        d = b.data.meshes.new(name)
        d.from_pydata(vs,[],fs)
        return skin(d,name,mat,zero,carrier,zero,0,True)

    pad('Release pocket '+key,.176,.028,0,.0016,seal)
    pull = pad('Flush pull '+key,.145,.015,.002,.0013,dark_chrome)
    edge = pipe('Grip edge',[[station(y/1000,.004,.00395) for y in range(-58,60,3)]],
         .00076,chrome,carrier)


    # The handle rotates out about its forward end while the bolt withdraws.
    hinge = pivot('Release spindle '+key,station(.071,0,.001),carrier)
    for o in (pull,edge):
        o.parent = hinge
        o.location = -hinge.location
    if release:
        motion(hinge,2,[(1,0),(8,0),(13,side*6),(20,side*6),(26,0)])


def roof_structure(side):
    # Connect the hinge forging to the curved headers at each end of the
    # fixed roof spine. These are closed section members, hidden by the skin.
    def spar(name,stations,w,h):
        vs,fs = [],[]
        for i,(x,y,z) in enumerate(stations):
            for k in range(8):
                a = tau*k/8+pi/8
                vs.append((side*x+w*cos(a)*.54,y,z+h*sin(a)*.54))
                if i:
                    j,n = i*8+k,i*8+(k+1)%8
                    fs.append((j-8,j,n,n-8))
        fs.extend([tuple(range(8)),tuple(reversed(range(len(vs)-8,len(vs))))])
        d = b.data.meshes.new(name)
        d.from_pydata(vs,[],fs)
        skin(d,name,black,zero,None,zero,.002)

    spar('Roof bow',[(.369,-.767,1.188),(.362,-.69,1.23),(.373,-.53,1.282),
                     (.371,-.33,1.293),(.371,-.123,1.291),(.371,.018,1.278),
                     (.37,.095,1.254)],.05,.036)
    for y,z,drop,width in ((.094,1.254,.008,.435),(-.77,1.188,.008,.401)):
        box('Header',(side*width/2,y,z-drop),(width,.048,.039),black,.009)
    for y,z in ((.086,1.258),(-.757,1.184)):
        box('Header gusset',(side*.397,y,z),(.087,.068,.042),steel,.007)
        for dy in (-.018,.018):
            drum('Roof bolt',(side*.385,y+dy,z-.022),.006,.005,steel,None,zero,.001,6)


def roof_drive(key,side,leaf):
    # A transmission sits between two fixed guides. Each capstan runs
    # on the inside of the moving arc at 30 degrees to vertical.
    # The tongue sweeps from [-78,46] to [24,148], in degrees.
    drum('Roof motor '+key,(side*.442,-.2495,1.269),.019,.164,black,None,Y,.002)
    for y in (-.321,-.178):
        drum('Drive collar',(side*.442,y,1.269),.020,.013,steel,None,Y,.001)
        box('Drive mount',(side*.415,y,1.277),(.058,.022,.034),black,.005)
        drum('Mount cap',(side*.418,y,1.258),.006,.006,steel,None,zero,.001,6)
    distance = .057
    r = .010
    x,z = .475+distance*.5, 1.316-distance*cos(pi/6)
    for y in (-.359,-.14):
        for j in (-1,1):
            box('Drive cheek',(side*.469,y+j*.036,1.268),(.094,.009,.026),black,.005)
            drum('Drive cap',(side*x,y+j*.041,z),.006,.004,steel,None,Y,.0007,6)
        drum('Drive axle',(side*x,y,z),.004,.067,steel,None,Y,.0004)
        hub = pivot('Capstan '+key,(side*x,y,z))
        drum('Traction wheel',zero,r,.010,grip,hub,Y,.00055)
        drum('Roller index',(0,-.005,.006),.0015,.001,copper,hub,Y)
        # The ring and internal roller turn in the same direction.
        driver = hub.driver_add('rotation_euler',1).driver
        v = driver.variables.new()
        v.name,v.type = 'lift','SINGLE_PROP'
        v.targets[0].id = leaf
        v.targets[0].data_path = 'rotation_euler[1]'
        driver.expression = 'lift * 6.7'


def latch(key,side,carrier,release):
    # The keeper projects forward from the fixed quarter into the fork.
    # A clear slot along the tangent lets the door peel off the pin.
    box('Strike foot '+key,(side*.889,-.747,.729),(.078,.024,.104),black,.008)
    box('Strike block',(side*.866,-.721,.729),(.059,.044,.082),black,.006)
    box('Strike plate '+key,(side*.866,-.698,.729),(.06,.009,.087),steel,.004)
    for z in (.698,.76):
        drum('Strike screw',(side*.847,-.692,z),.004,.005,chrome,None,Y,.001,6)
    for x,z in [(.870,.73),(.889,.702)]:
        drum('Strike pin',(side*x,-.676,z),.0055,.042,chrome,None,Y,.001)
    pipe('Strike bridge',[[(side*.870,-.655,.73),(side*.889,-.655,.702)]],.0055,steel)
    trim('Latch cassette '+key,.911,-.628,.746,(.049,.052,.062),black,.006)
    trim('Latch back',.903,-.666,.751,(.028,.038,.038),steel,.004)
    for d in [-1,1]:
        box('Latch guide',(side*(.874-.008*d),-.676,.733+.0115*d),
            (.043,.013,.008),steel,.002,carrier,(0,-side*.609,0))
    # A rotating pawl blocks the keeper's exit in the closed position.
    # The pawl runs forward of the fixed guide cheek in a separate plane.
    pin = (side*.853,-.664,.7355)
    axle = pivot('Latch spindle '+key,pin,carrier,(0,-side*.594,0))
    drum('Pawl bearing',(0,-.008,0),.0045,.021,steel,axle,Y,.0005)
    fork = pivot('Pawl '+key,zero,axle)
    box('Pawl finger '+key,(0,0,-.009),(.006,.005,.023),copper,.0016,fork)
    drum('Pawl nut',(0,.003,0),.003,.003,chrome,fork,Y,.0004,6)
    if release:
        motion(fork,1,[(1,0),(8,0),(13,side*88),(102,side*88),(107,0)])
    trim('Pin cover',.889,-.619,.74,(.009,.049,.044),grip,.003)
    trim('Door bolster',.820,.038,.711,(.023,1.12,.156),crash,.03)
    trim('Door bridge',.862,-.549,.716,(.089,.182,.102),black,.026)


exec(compile(Path(__file__).with_name('access.py').read_text(), 'access.py', 'exec'))

# Two roof-hinged leaves. Each rigid assembly includes the glass, reveal,
# seals and door card. The hinge sits over the continuous roof spine.
for key,side in [('L',-1),('R',1)]:
    current = b.data.collections['20 | '+key]
    origin = V((side*.475,-.257,1.316))
    leaf = pivot('Leaf '+key,origin)
    for child in list(current.objects):
        if child != leaf:
            child.parent = leaf
            child.location = -origin
    carrier = pivot('Lining '+key,-origin,leaf)

    # A tapered, padded door card with a recessed pull and vented footwell.
    def trim(name,x,y,z,dims,mat,edge):
        return box(name,(side*x,y,z),dims,mat,edge,carrier)
    roof_structure(side)
    release = iris_head(key,side)
    flush_pull(key,side,carrier,release)
    latch(key,side,carrier,release)
    boarding_step(key,side,release)
    for n in ('Reveal lip','Aperture welt'):
        obj = b.data.objects[n+' '+key]
        obj.data.materials[0] = dark_chrome if n=='Reveal lip' else grip
    trim('Door pad',.792,.046,.678,(.064,1.265,.493),crash,.028)
    trim('Waist bolster',.811,.004,.902,(.08,1.457,.092),vinyl,.036)
    trim('Release recess',.757,.287,.768,(.02,.183,.067),ink,.008)
    trim('Door release',.739,.302,.765,(.021,.122,.018),chrome,.008)
    trim('Grab rail',.725,-.091,.647,(.051,.494,.058),vinyl,.024)
    for y in (-.313,.133):
        trim('Rail ferrule',.751,y,.647,(.068,.043,.069),steel,.011)
        drum('Fixing',(side*.709,y,.647),.011,.02,copper,carrier,X,.002,6)
    for i in range(11):
        trim('Speaker',.759,.452,.511+i*.009,(.006,.195,.004),ink,.001)
    trim('Step light',.757,-.144,.49,(.012,.21,.012),amber,.004)
    trim('Kick plate',.766,-.146,.543,(.019,.675,.064),black,.009)
    roof_drive(key,side,leaf)
    # Follow the roof across the opening with a short headliner and a metal
    # backing strip. The fixed member lies between the two moving returns.
    box('Roof spar',(side*.346,-.249,1.285),(.096,.555,.046),crash,.018)
    bedding('Roof bed','Fixed',.357,.072,1.301,side)
    box('Hinge carrier',(side*.543,-.246,1.242),(.04,.489,.036),black,.014,carrier)
    bedding('Carrier bed',key,.546,.035,1.252,side,carrier)
    # A forged sector in each shoe. The two wear strips run outboard of
    # the capstan. Only the centre track is part of the drive surface.
    for y in (-.359,-.14):
        def race(offset,start,end,r=.072):
            return [(origin.x+side*r*sin(rad(a)),y+offset,origin.z-r*cos(rad(a)))
                    for a in range(start,end+1,2)]
        for j in (-1,1):
            pipe('Slide liner',[race(j*.0205,-68,38)],.0018,grip)
            pipe('Roof guide',[race(j*.027,-68,38)],.0055,steel)
            box('Guide foot',(side*.402,y+j*.027,1.274),(.04,.011,.043),black,.004)
            pipe('Slide insert',[race(j*.012,-76,45,.0779)],.0012,copper,carrier)
        # Slide across the centre of the two bearing cheeks.
        vs,fs = [],[]
        for j,a in enumerate(range(-78,47,2)):
            for w,r in ((-.018,.0673),(-.018,.078),(.018,.078),(.018,.0673)):
                vs.append((origin.x+side*r*sin(rad(a)),y+w,origin.z-r*cos(rad(a))))
            if j:
                for k in range(4):
                    p,q = 4*j+k,4*j+(k+1)%4
                    fs.append((p-4,q-4,q,p))
        fs.extend([(3,2,1,0),tuple(range(len(vs)-4,len(vs)))])
        tongue = b.data.meshes.new('Sector')
        tongue.from_pydata(vs,[],fs if side>0 else [f[::-1] for f in fs])
        skin(tongue,'Hinge tongue',steel,zero,carrier,zero,.0013)
        trim('Runner',.529,y,1.256,(.029,.036,.035),steel,.003)
        for j in (-1,1):
            drum('Runner stud',(side*.537,y+j*.012,1.239),.0042,.006,black,carrier,zero,.001,6)
    if release:
        motion(leaf,1,[(1,0),(14,0),(42,-side*102),(72,-side*102),(101,0),(240,0)])


current = group('Pressure cell')
if driver_take:
    exec(compile(Path(__file__).with_name('touring.py').read_text(), 'touring.py', 'exec'))
else:
    box('Tunnel floor', (0,-.01,.247), (1.302,2.26,.074), ink,.028)
    box('Aft stop', (0,-1.04,.601), (1.296,.197,.711), crash,.06)
    box('Toe box', (0,1.024,.551), (1.298,.132,.64), crash,.03)
    box('Upper beam', (0,.861,.856), (1.369,.254,.171), crash,.058)
    box('Lower beam', (0,.774,.673), (1.423,.251,.284), vinyl,.045)
    box('Parcel shelf', (0,-1.197,.915), (1.51,.45,.082), vinyl,.035)
    for side in (-1,1):
        box('Threshold', (side*.703,0,.293), (.133,1.803,.052),steel,.021)
        box('Step', (side*.728,0,.326), (.08,1.73,.015), black,.005)
        for j in range(3):
            box('Step groove', (side*(.706+j*.02),0,.335), (.004,1.55,.002),chrome,.0008)
        for sy in (-1,1):
            box('Jamb', (side*.716,sy*.923,.638), (.131,.014,.576),crash,.031)
        for row in range(2):
            root = pivot('Seat', (side*.365, -.024-row*.646, .352))
            h = .66-row*.09
            box('Squab', (0,0,0), (.514,.491,.115), vinyl,.051,root)
            back = pivot('Back', (0,-.196,.022),root,(.19,0,0))
            box('Pan', (0,0,h/2), (.452,.105,h),crash,.05,back)
            for j in (-1,1):
                box('Bolster', (j*.199,.066,.286), (.115,.149,.51), vinyl,.05,back)
                box('Side roll', (j*.211,0,.046), (.082,.458,.087), vinyl,.039,root)
                pipe('Welt', [[(j*.15,.132,.09),(j*.15,.132,.458)]],.0025,steel,back)
            for i in range(7):
                box('Flute', (0,.074,.084+i*.066),(.289,.074,.065),vinyl,.018,back)
            box('Restraint', (0,.02,h+.069),(.31,.153,.193),vinyl,.056,back)
            box('Buckle',(-side*.27,-.061,.062),(.038,.065,.078),black,.009,root)
            box('Eject',(-side*.27,-.061,.102),(.027,.044,.006),red,.002,root)
    box('Spine',(0,.127,.419),(.21,1.21,.219),crash,.039)
    box('Armrest',(0,-.135,.558),(.23,.454,.078),vinyl,.032)

# Tilt the entire duct about the transverse trunnion, then bias the two
# stations differently for yaw. The local +Z axis is the reaction vector.
pitch = [(1,0),(108,0),(120,-23),(158,-12),(198,21),(240,0)]
for station,y in [('F',1.414),('R',-1.38)]:
    for side in (-1,1):
        key = station + ('L' if side < 0 else 'R')
        current = group('Vector '+key)
        # Rear haunch stands further out than the front one.
        front_track = 1.095 if driver_take else 1.079
        x = side*(front_track if station=='F' else 1.116)
        origin = (x,y,.375)
        # Duplex forged cradle. The drive reacts into a wall-mounted
        # thrust bearing. Both arms stop at the duct's fore and aft pivots.
        stop = abs(x)-.381
        drum('Wall bearing '+key,(side*.663,y,.375),.142,.026,black,None,X,.008)
        drum('Shoulder ring',(side*.679,y,.375),.115,.014,steel,None,X,.004)
        drum('Trunnion stem '+key,(side*(stop+.667)/2,y,.375),.062,
             stop-.645,steel,None,X,.004)
        for j in range(8):
            a = j*tau/8
            drum('Plate bolt',(side*.684,y+.097*cos(a),.375+.097*sin(a)),
                 .01,.019,chrome,None,X,.002,6)
        if driver_take:
            wheelhouse(key, side, y)
        fork = pivot('Trunnion '+key,origin)
        drum('Rotary union',(-side*.381,0,0),.078,.036,black,fork,X,.004)
        drum('Supply ring',(-side*.39,0,0),.081,.014,copper,fork,X,.003)
        for z in (-.034,.034):
            rail = [(-side*.386*cos(a*pi/96),.378*sin(a*pi/96),z) for a in range(-48,49)]
            pipe('Load arm '+key,[rail],.018,steel,fork)
        for j in range(-4,5):
            a = j*pi/10
            box('Web',(-side*.383*cos(a),.378*sin(a),0),(.024,.047,.072),black,
                .007,fork,(0,0,-side*a))
        line = [(-side*.395*cos(a*pi/96),.388*sin(a*pi/96),0) for a in range(-48,49)]
        pipe('Oil line',[line],.006,copper,fork)
        for sign in (-1,1):
            drum('Bearing block '+key,(0,sign*.3775,0),.062,.039,steel,fork,Y,.006)
            drum('Recess',(0,sign*.393,0),.048,.012,black,fork,Y,.003)
            drum('Lock ring',(0,sign*.399,0),.034,.009,copper,fork,Y,.002)
            drum('Axle nut',(0,sign*.404,0),.022,.008,steel,fork,Y,.0015,6)
            for j in range(6):
                a = j*tau/6
                drum('Socket',(.042*sin(a),sign*.40,.042*cos(a)),.0045,.005,chrome,fork,Y,.0006,6)
        duct = pivot('Duct '+key,zero,fork)
        for sign in (-1,1):
            drum('Journal',(0,sign*.348,0),.051,.031,black,duct,Y,.004)
            drum('Thrust washer',(0,sign*.353,0),.053,.006,copper,duct,Y,.001)

        turn('Cowl',[(.322,-.117),(.343,-.082),(.346,-.075),(.346,.081),
                     (.342,.096),(.319,.128),(.301,.131),(.283,.112),(.274,.086),
                     (.274,-.118),(.286,-.145),(.301,-.149)],black,duct)
        turn('Band',[(.346,-.067),(.35,-.061),(.35,.055),(.347,.063),(.344,.047),
                     (.344,-.058)],paint,duct)
        turn('Bellmouth',[(.307,.120),(.321,.129),(.308,.139),(.286,.135),(.271,.11),
                          (.268,.088),(.271,.067),(.279,.061)],steel,duct)
        turn('Hot rim',[(.32,-.116),(.317,-.13),(.301,-.158),(.279,-.157),
                        (.262,-.132),(.272,-.108)],steel,duct)
        for z,r,mat in [(-.103,.333,steel),(-.151,.303,copper),(.11,.334,copper),
                        (.129,.28,chrome),(-.155,.277,ice)]:
            pipe('Lip',[arc(r,z,steps=80)],.003,mat,duct)
        for i in range(12):
            if i in (3,9):
                continue  # trunnion sockets
            a = i*tau/12
            clip = pivot('Shroud detail',zero,duct,(0,0,a))
            box('Bridge',(.35,0,0),(.012,.061,.108),black,.004,clip)
            for z in [-.039,.035]:
                drum('Cap screw',(.359,0,z),.007,.005,chrome,clip,X,.001,6)
            if i%3 == 0:
                pipe('Index light',[arc(.351,.017,.107,.299)],.004,amber,clip)
                pipe('Caution',[arc(.351,-.007,.107,.295)],.009,copper,clip)
            else:
                for j in range(3):
                    pipe('Cooling slot',[arc(.351,-.031+j*.024,.125,.274)],.006,ink,clip)
        # Recessed swept rotor and stationary guide vanes remain separate.
        rotor = pivot('Impeller '+key,zero,duct)
        for i in range(19):
            a = i*tau/19
            vs = []
            for j in range(10):
                t = j/9
                r = .083+t*.181
                for k in range(5):
                    u = k/4
                    angle = a+.36*t*t+u*(.57-.27*t)
                    vs.append((r*cos(angle),r*sin(angle),(.5-u)*(.099-.052*t)+.015*sin(u*pi)))
            d = b.data.meshes.new('Fan')
            d.from_pydata(vs, [], [(k,k+5,k+6,k+1) for k in range(45) if k%5!=4])
            skin(d,'Blade',steel,zero,rotor,zero,0,True)
        for i in range(7):
            a = i*tau/7
            for sign in (-1,1):
                box('Stator', (.17*cos(a),.17*sin(a),sign*.081),(.219,.022,.04),
                    black,.008,duct,(0,0,a+.187))
        drum('Hub',zero,.106,.282,black,duct,zero,.031)
        for sign in (-1,1):
            drum('Cone',(0,0,sign*.132),.078,.062,steel,duct,zero,.029)
            pipe('Hub ring',[arc(.082,sign*.14)],.003,copper,duct)
            drum('Spindle',(0,0,sign*.166),.048,.011,black,duct,zero,.004)
            drum('Latch',(0,0,sign*.174),.019,.012,chrome,duct,zero,.003,6)
        motion(fork,0,pitch)
        rest = -side*31
        yaw = 14 if station=='F' else -4
        motion(duct,1,[(1,rest),(108,rest),(120,-side*20),(158,-side*24+yaw),
                       (198,-side*28),(240,rest)])
        motion(rotor,2,[(1,0),(108,side*480),(158,side*2160),(240,side*3150)])


# The studio file is independently editable, without a dependency at playback.
exec(compile(Path(__file__).with_name('instruments.py').read_text(), 'instruments.py', 'exec'))
exec(compile(Path(__file__).with_name('dock.py').read_text(), 'dock.py', 'exec'))
