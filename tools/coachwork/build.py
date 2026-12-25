"""Blender 4.3: blender -b -t 4 -P tools/coachwork/build.py (from repo root)."""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix
from pathlib import Path

root = Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
# Model space is Godot X, height, aft. Convert to Blender Z-up exactly once.
def xyz(p):
    return Vector((p[0], -p[2], p[1]))

palette = dict(Enamel='6b8594', Carbon='111c25', Rubber='080f16', Alloy='586771',
               Inox='98a6aa', Saddle='723d30', Hide='482e28', Glass='182c39',
               Cool='73d3d7', Stop='ff3425', Beam='fff2d3', Copper='ffa347', Tint='122432')
materials = {}
for key, code in palette.items():
    m = bpy.data.materials.new(key)
    rgba = [((int(code[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4)] + [1]
    m.diffuse_color = rgba
    m.use_nodes = True
    p = m.node_tree.nodes.get('Principled BSDF')
    p.inputs['Base Color'].default_value = rgba
    p.inputs['Roughness'].default_value = .31 if key in ('Enamel','Glass') else .56
    if key == 'Glass':
        p.inputs['Alpha'].default_value = .32
    materials[key] = m

parts = {}
def make(verts, faces, mat, bevel=0, smooth=False, sub=0):
    mesh = bpy.data.meshes.new(mat)
    mesh.from_pydata([xyz(v) for v in verts], [], faces)
    mesh.materials.append(materials[mat])
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    ob = bpy.data.objects.new(mat,mesh)
    group.objects.link(ob)
    parts.setdefault(group.name,[]).append(ob)
    if smooth:
        for f in mesh.polygons:
            f.use_smooth = True
    if sub:
        md = ob.modifiers.new('Crown', 'SUBSURF')
        md.levels = md.render_levels = sub
    if bevel:
        md = ob.modifiers.new('Fold','BEVEL')
        md.width, md.segments, md.harden_normals = bevel, 2, True
        ob.modifiers.new('Panel normals','WEIGHTED_NORMAL')
    return ob

def section(name):
    global group
    group = bpy.data.collections.new(name)
    scene.collection.children.link(group)

def sweep(rings, mat, bevel=0, smooth=False, sub=0):
    n = len(rings[0])
    end = (len(rings)-1)*n
    faces = [list(reversed(range(n))), list(range(end,end+n))]
    for k in range(0,end,n):
        for i in range(n):
            a,b = k+i,k+(i+1)%n
            faces.append([a,b,b+n,a+n])
    return make(sum(rings,[]), faces, mat, bevel, smooth, sub)

def box(at, size, mat, bevel=0, tilt=0):
    x,h,z = at
    w,b,d = [v/2 for v in size]
    c,s = math.cos(tilt),math.sin(tilt)
    sweep([[(x+i,h+j*c-k*s,z+j*s+k*c) for i,j in [(-w,-b),(w,-b),(w,b),(-w,b)]]
           for k in [-d,d]],mat,bevel)

def rail(path, r, mat, n=6):
    rings=[]
    for i,pt in enumerate(path):
        t=(Vector(path[min(i+1,len(path)-1)])-Vector(path[max(0,i-1)])).normalized()
        a=t.cross(Vector((1,0,0)) if abs(t.x)<.85 else Vector((0,1,0))).normalized()
        b=t.cross(a)
        rings.append([Vector(pt)+r*(a*math.cos(j*math.tau/n)+b*math.sin(j*math.tau/n)) for j in range(n)])
    sweep(rings,mat,smooth=True)

def sheet(rows, mat, thick=.009):
    n=len(rows[0])
    ob=make(sum(rows,[]),[[j,j+1,j+n+1,j+n] for k in range(len(rows)-1)
            for j in range(k*n,k*n+n-1)],mat,smooth=True)
    md=ob.modifiers.new('Thickness','SOLIDIFY')
    md.thickness=thick
    md.offset=0

def pod(stations, mat, bevel=0, sub=0):
    rings=[]
    for z,x,h,w,b in stations:
        profile=[(-.96,-.66),(-1,.25),(-.88,.78),(-.58,.99),(0,1),(.58,.99),
                 (.88,.78),(1,.25),(.96,-.66),(.68,-1),(-.68,-1)]
        rings.append([(x+w*i,h+b*j,z) for i,j in profile])
    sweep(rings,mat,bevel,True,sub)

def waist(z):
    return .988+.082*math.exp(-((z+1.53)/.63)**2)+.115*math.exp(-((z-1.6)/.76)**2)

def flank(s,z,h):
    w=waist(z)
    return [(s*x,y,z) for x,y in [(.852,h-.024),(w-.075,h-.009),(w-.021,h-.053),
        (w,h-.102),(w-.004,h-.146),(w-.069,.401),(w-.081,.335),
        (w-.057,.298),(w-.064,.199),(.858,.16)]]

def body(lod):
    # Two broad volumes wrap around a continuous dark lift keel.
    pod([(-2.45,0,.199,.83,.114),(-2.24,0,.19,.985,.174),(-1.44,0,.144,.991,.175),
         (.84,0,.136,.948,.173),(1.96,0,.174,1.01,.215),(2.42,0,.232,.916,.143)],'Carbon')
    pod([(-2.31,0,.049,.774,.067),(-1.61,0,.002,.86,.094),(1.6,0,.002,.86,.094),
         (2.35,0,.08,.794,.091)],'Rubber')
    for aft, stations in enumerate([
        [(-2.465,.797,.507),(-2.429,.873,.526),(-2.315,.97,.574),(-2.02,1.052,.685),
         (-1.71,1.076,.756),(-1.39,1.064,.793),(-1.132,waist(-1.132),.803)],
        [(1.36,waist(1.36),.834),(1.62,1.104,.87),(1.93,1.095,.886),
         (2.245,1.039,.844),(2.434,.948,.796),(2.462,.917,.77)]]):
        rings=[]
        for z,w,h in stations:
            bottom=.355 if z< -2.31 else (.325 if z>2.32 else .152)
            q=[(.0,h-.047),(.42*w,h-.06),(.605*w,h-.067),(.738*w,h-.009),
               (.84*w,h),(.945*w,h-.023),(.989*w,h-.07),(w,h-.126),
               (.996*w,h-.165),(.94*w,bottom+.054),(.91*w,bottom),(.0,bottom)]
            rings.append([(x,y,z) for x,y in q]+[(-x,y,z) for x,y in q[-2:0:-1]])
        sweep(rings,'Enamel',.012 if not lod else 0,True)
    # Visor, two-stage lower intake, tapered tail recess.
    pod([(-2.485,0,.376,.806,.083),(-2.413,0,.374,.905,.104),(-2.252,0,.407,.97,.084)],'Rubber')
    pod([(-2.47,0,.187,.532,.085),(-2.409,0,.178,.615,.089)],'Rubber')
    pod([(2.361,0,.548,.986,.141),(2.481,0,.535,.92,.143)],'Rubber')
    box((0,.587,2.485),(1.694,.025,.016),'Stop')
    for s in [-1,1]:
        rail([(s*.305,.404,-2.49),(s*.731,.405,-2.49),(s*.852,.426,-2.449),
              (s*.929,.453,-2.338)],.021,'Beam')
        rail([(s*.55,.52,2.487),(s*.835,.52,2.487),(s*.918,.551,2.457)],.016,'Stop')
        pod([(1.45,s*.84,.224,.174,.129),(1.87,s*.864,.239,.208,.188),
             (2.399,s*.817,.249,.213,.183),(2.492,s*.795,.259,.186,.148)],'Alloy')
        pod([(2.479,s*.795,.259,.169,.126),(2.5,s*.795,.259,.157,.113)],'Rubber')
        box((s*.795,.253,2.505),(.242,.029,.012),'Cool')
        # Side channel and lift outlets.
        rail([(s*.949,.176,-1.49),(s*.968,.152,-.98),(s*.956,.145,.26),
              (s*.981,.156,1.24),(s*.982,.24,1.58)],.052,'Alloy')
        if not lod:
            for z in [-1.54,1.46]:
                box((s*.586,-.079,z),(.46,.086,.64),'Alloy',.032)
                for j in range(3):
                    box((s*.586,-.124,z+.152*(j-1)),(.345,.014,.061),'Cool')
            for j in [-1,1]:
                box((s*.795,.253+.057*j,2.507),(.22,.014,.016),'Alloy')
            rail([(s*.616,.352,-2.49),(s*.777,.352,-2.49)],.011,'Beam')
            rail([(s*.977,.417,-2.322),(s*1.028,.467,-2.12)],.013,'Copper')
            # Follow the hood valley without crossing its surface.
            rail([(s*w*.602,h-.061,z) for z,w,h in [
                (-2.315,.97,.574),(-2.02,1.052,.685),(-1.71,1.076,.756),
                (-1.39,1.064,.793),(-1.14,waist(-1.14),.803)]],.006,'Carbon')
    for s in [-1,1]:
        foot=(s*.919,.773,-1.141)
        front=(s*.732,1.276,-.402)
        back=(s*.751,1.29,1.016)
        tail=(s*.948,.86,1.923)
        rail([foot,(s*.812,1.105,-.72),front],.04,'Carbon')
        rail([back,(s*.825,1.174,1.371),tail],.046,'Carbon')
        rail([(s*.938,.784,.26),(s*.757,1.346,.26)],.046,'Rubber')
        box((s*.89,.467,.261),(.069,.645,.056),'Rubber')
        sheet([[back,(s*.835,1.148,1.358),tail],
               [(s*.843,1.126,1.36),(s*.946,.812,1.36),(s*.952,.846,1.912)]],'Tint')
    # Compound windscreen and rear light.
    for bottom,top in [((.919,.773,-1.141),(.732,1.276,-.402)),((.948,.86,1.923),(.751,1.29,1.016))]:
        rows=[]
        for t in [0,.33,.67,1]:
            w,h,z = Vector(bottom).lerp(Vector(top),t)
            rows.append([(u*w,h+(.024+.025*t)*(1-u*u),z+math.copysign(.079*(1-u*u),z)) for u in [-1,-.67,-.33,0,.33,.67,1]])
        sheet(rows,'Tint' if lod else 'Glass')
    pod([(-.453,0,1.293,.762,.037),(-.374,0,1.318,.798,.058),(-.09,0,1.356,.826,.069),
         (.467,0,1.374,.833,.070),(.932,0,1.338,.805,.063),(1.111,0,1.294,.772,.047),
         (1.14,0,1.284,.744,.036)],'Enamel',sub=0 if lod else 1)
    if not lod:
        box((0,.145,.075),(1.816,.06,2.79),'Carbon')
        for j in range(3):
            box((0,.146+.04*j,-2.478),(1.017,.012,.017),'Alloy')

def door(s,rear,lod):
    a,b=(.29,1.35) if rear else (-1.122,.232)
    steps=3 if lod else 7
    rows=[]
    for i in range(steps):
        z=a+(b-a)*i/(steps-1)
        rows.append(flank(s,z,.81+.026*z))
    sweep(rows,'Enamel',.008 if not lod else 0,True)
    p=(s*.922,.778+.026*a,a)
    q=(s*.922,.778+.026*b,b)
    u=(s*.761,1.34,a) if rear else (s*.735,1.28,-.397)
    v=(s*.756,1.29,1.01) if rear else (s*.761,1.34,b)
    edge=(s*.835,1.148,b) if rear else v
    rail([p,q],.035,'Rubber')
    rail([p,u,v]+([edge] if rear else [])+[q],.029,'Carbon')
    sheet([[p,Vector(p).lerp(Vector(q),.68),q],
           [u,v if rear else Vector(u).lerp(Vector(v),.68),edge]],'Tint' if lod else 'Glass')
    if not lod:
        box((s*.86,.476,(a+b)/2),(.053,.479,b-a-.054),'Carbon',.023)
        box((s*.802,.506,(a+b)/2),(.102,.077,.526),'Hide',.024)
        z=b-.222
        rail([(s*(waist(k)-.015),.625,k) for k in [z-.088,z+.088]],.016,'Rubber')
        rail([(s*.76,1.321,u[2]+.062),(s*.76,1.321,v[2]-.048)],.037,'Alloy')

def interior():
    for s in [-1,1]:
        x=s*.42
        for z in [.12,1.05]:
            h=.36 if z<1 else .4
            box((x,.236,z),(.525,.149,.475),'Rubber',.025)
            box((x,h-.065,z),(.549,.13,.53),'Saddle',.052)
            box((x,h+.268,z+.306),(.532,.64,.141),'Hide',.064,-.155)
            box((x,h+.271,z+.24),(.358,.505,.095),'Saddle',.041,-.155)
            box((x,h+.666,z+.365),(.322,.182,.143),'Hide',.064)
            for j in [-1,1]:
                box((x+.223*j,h+.202,z+.209),(.111,.39,.142),'Hide',.052,-.2)
    box((0,.313,.135),(.212,.279,1.41),'Carbon',.037)
    box((0,.61,-.883),(1.779,.245,.45),'Carbon',.065)
    box((-.42,.714,-.699),(.534,.176,.143),'Rubber',.032,-.24)
    for s in [-1,1]:
        x=-.42+s*.144
        for i in range(11):
            a=(i-5)*.357
            box((x+.071*math.sin(a),.688+.071*math.cos(a),-.612),(.007,.012,.009),
                'Copper' if i>8 else 'Cool')
        rail([(x,.688,-.611),(x+.031*s,.734,-.611)],.003,'Stop',4)
    for i in range(5):
        box((-.42,.686+.016*i,-.61),(.079 if i%2 else .046,.005,.006),'Cool')
    box((.102,.602,-.651),(.31,.142,.049),'Rubber',.016)
    for i in range(8):
        box((.004+i*.027,.615,-.624),(.018,.036,.008),'Copper')
    box((-.42,.611,-.55),(.084,.079,.268),'Alloy',.017,-.35)

def yoke():
    box((0,0,0),(.165,.102,.097),'Carbon',.024)
    box((0,.001,.049),(.057,.007,.006),'Cool')
    for s in [-1,1]:
        rail([(s*.051,0,0),(s*.159,-.066,0),(s*.19,-.06,0)],.024,'Alloy',8)
        rail([(s*.18,-.075,0),(s*.191,.012,0),(s*.201,.101,0)],.03,'Rubber',10)
        box((s*.191,.092,0),(.081,.062,.074),'Alloy',.014)
        box((s*.176,.09,.039),(.024,.018,.007),'Stop' if s>0 else 'Copper')

section('Shell')
body(0)
interior()
pivots={}
for i in range(4):
    s=1 if i%2 else -1
    name='Leaf'+str(i)
    section(name)
    door(s,i>=2,False)
    pivots[name]=(s*.766,1.33,0)
section('Controls')
yoke()
section('CabSign')
pod([(.165,0,1.477,.209,.037),(.254,0,1.495,.25,.059),(.394,0,1.47,.27,.04)],'Rubber')
box((0,1.482,.159),(.38,.043,.013),'Copper')
section('Cruise')
body(1)
for s in [-1,1]:
    for rear in [False,True]:
        door(s,rear,True)
section('Horizon')
pod([(-2.47,0,.296,.836,.196),(-1.48,0,.377,1.07,.419),(1.6,0,.405,1.078,.451),
     (2.46,0,.437,.909,.312)],'Enamel')
pod([(-1.209,0,.734,.912,.05),(-.38,0,1.03,.767,.321),(.96,0,1.04,.778,.325),
     (1.933,0,.795,.925,.056)],'Tint')
pod([(-.421,0,1.311,.753,.045),(.23,0,1.365,.836,.074),(1.09,0,1.307,.764,.045)],'Enamel')
box((0,.21,-2.448),(1.645,.195,.087),'Rubber')
box((0,.129,.002),(1.836,.21,4.34),'Carbon')
box((0,.57,2.466),(1.71,.049,.021),'Stop')
for s in [-1,1]:
    box((s*.542,.393,-2.474),(.48,.047,.018),'Beam')

for name,obs in parts.items():
    pivot=xyz(pivots.get(name,(0,0,0)))
    for ob in obs:
        ob.data.transform(Matrix.Translation(-pivot))
        ob.location=pivot
        if name=='Controls':
            ob.location=xyz((-.42,.66,-.42))
            ob.rotation_euler.x=-.35
    group=scene.collection.children[name]
    group.hide_render=group.hide_viewport=name in ('Cruise','Horizon','CabSign')
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=os.environ.get('COACH_BLEND',str(root/'tools/coachwork/Blackrock.blend')),compress=True)

exec((root/'tools/coachwork/export.py').read_text())
