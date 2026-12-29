"""PO-17. Build an articulated lighting study from apertures.py's Press.blend."""
import os
from pathlib import Path
from math import cos, sin, radians as rad, pi, tau
import random
import bpy as b
import bmesh
from mathutils import Vector as V

out = Path(os.environ['OUT']).resolve()
out.mkdir(exist_ok=True, parents=True)
sc = b.context.scene
assert sc.get('PO17 apertures')
sc.frame_start, sc.frame_end = 1, 240
sc.render.fps = 24
zero = (0, 0, 0)
X, Y = (0, pi/2, 0), (pi/2, 0, 0)
rng = random.Random(17)


def group(name):
    c = b.data.collections.new('17 | '+name)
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

for f, name in [(1,'Standby'),(44,'Boarding'),(86,'Sealed'),(120,'Thrust +Y'),
                (158,'Right turn'),(198,'Brake'),(240,'Hover')]:
    sc.timeline_markers.new(name, frame=f)

# A common Y pin with an independent stop on each of the four leaves.
for key in ['FL','FR','RL','RR']:
    current = b.data.collections['17 | '+key]
    side = -1 if key[1]=='L' else 1
    front = key[0]=='F'
    y0, y1 = (-.237,.903) if front else (-.914,-.237)
    ym, w = (y0+y1)/2, (y1-y0)
    origin = V((side*.48, .004 if front else -.509, 1.329))
    leaf = pivot('Leaf '+key, origin)
    for child in list(current.objects):
        if child != leaf:
            child.parent = leaf
            child.location = -origin
    carrier = pivot('Lining '+key, -origin, leaf)
    def trim(name, x, z, dims, mat, edge, shift=0):
        box(name, (side*x,ym+shift,z), dims, mat, edge, carrier)
    trim('Door pad', .777, .663, (.081,w-.043,.532), crash,.047)
    trim('Waist',.791, .91, (.123,w-.038,.088), vinyl,.034)
    trim('Rail',.739,.792,(.022,w-.095,.016),steel,.006)
    trim('Pull',.729,.637,(.064,w*.64,.087),vinyl,.022)
    trim('Release recess',.736,.734,(.031,.156,.048),ink,.012)
    trim('Release',.714,.737,(.017,.108,.015),chrome,.006)
    trim('Courtesy lamp',.742,.445,(.008,.18,.009),amber,.003)
    # A sliding ram on each side of the window header, aimed at the
    # opposing clevis. Both slide together without scripted drivers.
    for j in (-1,1):
        y = origin.y+j*.086
        shoe = pivot('Rail pin '+key,(side*.407,y,1.225))
        eye = pivot('Door pin '+key,(side*.559,y,1.185),carrier)
        for pin,other,length,radius,mat in [(shoe,eye,.146,.011,black),(eye,shoe,.145,.006,chrome)]:
            drum('Clevis',zero,.015,.039,steel,pin,Y,.003)
            cylinder = pivot('Bearing',zero,pin)
            track = cylinder.constraints.new('DAMPED_TRACK')
            track.target,track.track_axis = other,'TRACK_Z'
            drum('Piston',(0,0,length/2),radius,length,mat,cylinder,zero,.001)
        box('Rail bracket',(side*.403,y,1.249),(.042,.049,.072),black,.008)
        box('Leaf bracket',(side*.557,y,1.205),(.034,.045,.059),steel,.007,carrier)
    for j in range(7):
        trim('Speaker', .736, .512+j*.009,(.006,.142,.004),ink,.001,.245 if front else .118)
    offset = (0 if front else 5)+(0 if side<0 else 3)
    motion(leaf, 1, [(1,0),(6+offset,0),(36+offset,-side*(78 if front else 74)),
                     (49+offset,-side*(78 if front else 74)),(78+offset,0),(240,0)])

current = group('Pressure cell')
box('Tunnel floor', (0,-.01,.247), (1.302,2.26,.074), ink,.028)
box('Aft stop', (0,-1.04,.601), (1.296,.197,.711), crash,.06)
box('Toe box', (0,1.024,.551), (1.298,.132,.64), crash,.03)
box('Upper beam', (0,.861,.856), (1.53,.254,.171), crash,.058)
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
pitch = [(1,0),(86,0),(120,-23),(158,-12),(198,21),(240,0)]
for station,y in [('F',1.414),('R',-1.38)]:
    for side in (-1,1):
        key = station + ('L' if side < 0 else 'R')
        current = group('Vector '+key)
        # Rear haunch stands further out than the front one.
        x = side*(1.047 if station=='F' else 1.116)
        origin = (x,y,.375)
        # The transverse shaft stops at the well wall. The half hoop
        # carries the Y bearings around the swept volume of the fan.
        stop = abs(x)-.373
        drum('Trunnion', (side*(stop+.645)/2,y,.375),.063,stop-.645,steel,None,X,.003)
        drum('Oil seal',(side*.661,y,.375),.084,.018,black,None,X,.003)
        fork = pivot('Trunnion '+key,origin)
        path = [(-side*.378*cos(a*pi/96), .385*sin(a*pi/96), 0) for a in range(-48,49)]
        pipe('Fork',[path],.012,steel,fork)
        pipe('Return line',[[(x1,y1,.014) for x1,y1,_ in path]],.004,copper,fork)
        for sign in (-1,1):
            drum('Pivot cap',(0,sign*.367,0),.042,.05,steel,fork,Y,.004)
            drum('Hex',(0,sign*.396,0),.023,.011,copper,fork,Y,.003,6)
        duct = pivot('Duct '+key, zero, fork)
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
        motion(duct,1,[(1,rest),(86,rest),(120,-side*20),(158,-side*24+yaw),
                       (198,-side*28),(240,rest)])
        motion(rotor,2,[(1,0),(86,side*480),(158,side*2160),(240,side*3150)])


# The studio file is independently editable, without a dependency at playback.
exec(compile(Path(__file__).with_name('instruments.py').read_text(), 'instruments.py', 'exec'))
exec(compile(Path(__file__).with_name('dock.py').read_text(), 'dock.py', 'exec'))
