"""PO-05. Blender 4.3. Run with blender -b -P tools/coachwork/form.py.
A metre-scale, mirrored Catmull-Clark cage. Nose +Y. No runtime dependencies."""
import bpy as b
from math import pi,sin,cos,radians
from mathutils import Vector as V
from pathlib import Path
import os
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
out=Path(os.getenv('OUT',str(Path.home()/'PO05')))
out.mkdir(exist_ok=True,parents=True)
# Distance aft, half-beam, roof, roof rail, glass shoulder, channel,
# fender root, haunch apex, outer roll, belt, and longitudinal plan sweep.
stations=[
(-2.265, 0.838, 0.424, 0.429, 0.432, 0.43, 0.594, 0.665, 0.53, 0.35, 0.227),
(-2.257, 0.885, 0.548, 0.548, 0.536, 0.536, 0.708, 0.765, 0.62, 0.401, 0.229),
(-2.21, 0.923, 0.641, 0.644, 0.631, 0.622, 0.763, 0.832, 0.71, 0.455, 0.214),
(-2.08, 0.976, 0.759, 0.757, 0.739, 0.72, 0.803, 0.892, 0.79, 0.53, 0.16),
(-1.87, 1.006, 0.851, 0.85, 0.831, 0.813, 0.869, 0.942, 0.858, 0.609, 0.087),
(-1.58, 1.02, 0.905, 0.901, 0.881, 0.862, 0.911, 0.972, 0.9, 0.66, 0.01),
(-1.29, 1.006, 0.929, 0.923, 0.906, 0.887, 0.909, 0.958, 0.909, 0.68, 0),
(-1.09, 0.971, 0.937, 0.933, 0.922, 0.891, 0.897, 0.933, 0.886, 0.653, 0),
(-0.94, 0.944, 0.955, 0.948, 0.931, 0.898, 0.893, 0.917, 0.872, 0.648, 0),
(-0.81, 0.923, 1.011, 0.997, 0.949, 0.9, 0.895, 0.899, 0.849, 0.628, 0),
(-0.57, 0.906, 1.155, 1.141, 1.067, 0.921, 0.889, 0.889, 0.844, 0.621, 0),
(-0.332, 0.895, 1.271, 1.249, 1.175, 0.954, 0.893, 0.885, 0.839, 0.618, 0),
(-0.085, 0.891, 1.341, 1.309, 1.228, 0.976, 0.891, 0.885, 0.832, 0.621, 0),
(0.285, 0.91, 1.352, 1.32, 1.236, 0.986, 0.907, 0.896, 0.843, 0.634, 0),
(0.548, 0.94, 1.313, 1.297, 1.234, 0.985, 0.919, 0.911, 0.86, 0.659, 0),
(0.79, 0.982, 1.258, 1.236, 1.173, 0.97, 0.924, 0.943, 0.901, 0.678, 0),
(1.018, 1.037, 1.175, 1.156, 1.086, 0.944, 0.917, 0.974, 0.924, 0.706, 0),
(1.264, 1.087, 1.084, 1.061, 1.002, 0.939, 0.925, 0.996, 0.944, 0.704, 0),
(1.483, 1.096, 1.009, 1.0, 0.963, 0.928, 0.933, 0.988, 0.917, 0.668, -0.017),
(1.682, 1.082, 0.94, 0.934, 0.919, 0.909, 0.904, 0.947, 0.874, 0.606, -0.06),
(1.916, 1.05, 0.866, 0.857, 0.845, 0.837, 0.85, 0.857, 0.79, 0.551, -0.158),
(2.103, 0.993, 0.771, 0.769, 0.763, 0.751, 0.75, 0.737, 0.671, 0.488, -0.24),
(2.246, 0.936, 0.645, 0.643, 0.63, 0.607, 0.581, 0.546, 0.508, 0.397, -0.322),
(2.26, 0.917, 0.545, 0.545, 0.54, 0.532, 0.52, 0.481, 0.367, 0.332, -0.327)]
verts=[];faces=[]
for i,(y,w,c,r,g,v,h,a,k,z,s) in enumerate(stations):
    # Narrow glasshouse through the waist, rising shoulder behind B pillar.
    u=min(1,max(0,(i-8)/3),max(0,(19-i)/3))
    rail=[(0,c),(.22*w,c-.006*u),(.4*w,r),(.516*w,g),(.615*w,v),
          (.695*w,h),(.794*w,a),(.906*w,a*.81+k*.19),(.977*w,k),
          (w*1.006,z),(w*.997,.335),(.94*w,.221),(.74*w,.175),(.28*w,.17),(0,.17)]
    # Shift the outer glass rail outboard in the cabin.
    rail=[(x+w*u*dx,zz) for (x,zz),dx in zip(rail,[0,.05,.134,.137,.131,.083,.042,.011,0,0,0,0,0,0,0])]
    for x,zz in rail:
        zz+=.047*min(1,max(0,(zz-.965)/.31))
        zz-=.07*max(0,zz-.91)*max(0,1-(x/w)**4)
        verts.append((x,-y-s*(x/w)**(3.5 if y>0 else 2.6),zz))
    if i:
        for j in range(14):
            p=(i-1)*15+j
            faces.append((p,p+15,p+16,p+1))
# End closures from crown to undertray.
for row in [0,len(stations)-1]:
    start=row*15
    # Bridge crown and sill with two intermediate horizontal rings.
    upper=list(range(start,start+10))
    lower=[start+14,start+13,start+12,start+11,start+10,start+9]
    for step in [1,2,3]:
        ring=[]
        for j in range(9):
            a=V(verts[start+j])
            t=(j/9)**1.43*5
            k=int(t)
            low=V(verts[lower[k]]).lerp(V(verts[lower[k+1]]),t-k)
            point=a.lerp(low,step/4)
            point.y+=(.016 if row==0 else -.05)*(1-j/9)*sin(step*pi/4)
            ring.append(len(verts))
            verts.append(tuple(point))
        ring.append(start+9)
        def bridge(ids):
            face=tuple(dict.fromkeys(ids))
            faces.append(face if row==0 else face[::-1])
        for j in range(9):
            bridge([upper[j],upper[j+1],ring[j+1],ring[j]])
        upper=ring
    for j in range(9):
        bridge([upper[j],upper[j+1],lower[round((j+1)/9*5)],lower[round(j/9*5)]])
d=b.data.meshes.new('Shoulder rails');d.from_pydata(verts,[],faces);d.update()
body=b.data.objects.new('pipilazio ordinata  |  PO-05',d);sc.collection.objects.link(body)
for f in d.polygons:f.use_smooth=True
mirror=body.modifiers.new('Symmetry','MIRROR');mirror.use_clip=True
sub=body.modifiers.new('Curvature','SUBSURF');sub.levels=3;sub.render_levels=3
def material(name,color):
    m=b.data.materials.new(name);m.use_nodes=True
    m.diffuse_color=(*color,1)
    node=m.node_tree.nodes.get('Principled BSDF')
    node.inputs['Base Color'].default_value=(*color,1);node.inputs['Roughness'].default_value=.34
    return m
clay=material('Porcelain',(.68,.716,.745));inner=material('Pocket',(.12,.145,.17))
body.data.materials.append(clay);body.data.materials.append(inner)
cutters=b.data.collections.new('Editable openings');sc.collection.children.link(cutters)
def pocket(name,p,rot,r,length):
    b.ops.mesh.primitive_cylinder_add(vertices=80,radius=r,depth=length,location=p,rotation=rot)
    o=b.context.object;o.name=name;o.hide_render=True;o.display_type='WIRE'
    sc.collection.objects.unlink(o);cutters.objects.link(o)
    o.hide_set(True);o.data.materials.append(inner)
    mod=body.modifiers.new(name,'BOOLEAN');mod.show_viewport=False;mod.solver='FAST';mod.operation='DIFFERENCE';mod.object=o;mod.material_mode='TRANSFER'
for side in [-1,1]:
    for y in [1.414,-1.38]:
        pocket('Module well',(side*1.074,y,.341),(0,pi/2,0),.446,.824)
    pocket('Lamp well',(side*.751,2.199,.688),(radians(103),0,0),.139,.528)
# One continuous lower mouth, with raised corners under each lamp.
outline=[(0,.348),(.36,.362),(.41,.39),(.47,.455),(.54,.476),
         (.76,.49),(.836,.513),(.872,.453),(.846,.344),
         (.805,.282),(.71,.246),(.46,.217),(0,.21)]
outline+= [(-x,z) for x,z in outline[-2:0:-1]]
for _ in range(3):
    outline=[(x*(1-t)+xx*t,z*(1-t)+zz*t)
             for (x,z),(xx,zz) in zip(outline,outline[1:]+outline[:1]) for t in [.25,.75]]
n=len(outline)
points=[(x,y,z) for y in [1.917,2.5] for x,z in outline]
polys=[tuple(reversed(range(n))),tuple(range(n,2*n))]
polys.extend((j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n))
duct=b.data.meshes.new('Lower inlet')
duct.from_pydata(points,[],polys)
duct.update()
o=b.data.objects.new('Lower inlet',duct)
cutters.objects.link(o)
o.hide_render=True
o.display_type='WIRE'
o.hide_set(True)
o.data.materials.append(inner)
mod=body.modifiers.new('Inlet','BOOLEAN')
mod.solver='FAST'
mod.operation='DIFFERENCE'
mod.object=o
mod.material_mode='TRANSFER'
for modifier in body.modifiers:modifier.show_viewport=True
bev=body.modifiers.new('Rolled reveals','BEVEL');bev.width=.012;bev.segments=4;bev.limit_method='ANGLE';bev.angle_limit=.43
# Removable styling bucks. Project each patch down to the evaluated skin.
guides=b.data.collections.new('Surface guides | hide to inspect clay')
sc.collection.children.link(guides)
glass=material('Glazing study',(.085,.136,.185))
seam=material('Panel guide',(.03,.042,.058))
skin=body.evaluated_get(b.context.evaluated_depsgraph_get())
def on_skin(x,y):
    ok,p,n,_=skin.ray_cast((x,y,3),(0,0,-1))
    if not ok:raise ValueError((x,y))
    return p+n*.002
def line(name,points,r=.0025):
    d=b.data.curves.new(name,'CURVE')
    d.dimensions='3D'
    d.bevel_depth=r
    d.bevel_resolution=2
    spline=d.splines.new('POLY')
    spline.points.add(len(points)-1)
    for v,p in zip(spline.points,points):v.co=(*p,1)
    d.materials.append(seam)
    guides.objects.link(b.data.objects.new(name,d))
def patch(name,fn):
    m,n=80,40
    vs=[on_skin(*fn(2*i/m-1,j/n)) for j in range(n+1) for i in range(m+1)]
    quads=[]
    for j in range(n):
        for i in range(m):
            a=i+j*(m+1)
            q=(a,a+1,a+m+2,a+m+1)
            quads.append(q if (vs[a+1]-vs[a]).cross(vs[a+m+1]-vs[a]).z>0 else q[::-1])
    data=b.data.meshes.new(name)
    data.from_pydata(vs,[],quads)
    data.update()
    for f in data.polygons:f.use_smooth=True
    data.materials.append(glass)
    guides.objects.link(b.data.objects.new(name,data))
    rim=vs[:m]+vs[m::m+1]+vs[-2:-m-2:-1]+vs[-2*m-2::-m-1]
    line(name+' seal',rim,.004)
def screen(u,v):
    width=.567+.147*v-.054*(1-v)**8-.052*v**10
    return u*width,(.17-.025*u**4+.045*u**12)*(1-v)+(1.148-.187*u*u-.05*u**8)*v
def backlight(u,v):
    return u*(.606-.20*(1-v)**9),-(.826+.103*u**4+v*(.465-.157*u**4))
patch('Windscreen',screen)
patch('Backlight',backlight)
for side in (-1,1):
    def quarter(u,v):
        t=(u+1)/2
        width=.004+.17*(1-u*u)**.82*(1-.09*u)
        x=.735+.052*t+.008*(1-u*u)-width*(1-v)
        return side*x,.679-1.764*t-.079*(1-v)
    patch('Side daylight',quarter)
    shut=[on_skin(side*(.648-.214*t),.918+1.255*t) for t in (i/100 for i in range(101))]
    start_z=shut[-1].z
    for j in range(1,41):
        ok,p,n,_=skin.ray_cast((side*(.434-.046*j/40),3,start_z-(start_z-.407)*j/40),(0,-1,0))
        if not ok:raise ValueError(j)
        shut.append(p+n*.002)
    line('Bonnet shut',shut)
line('Nose shut',[on_skin(.457*u,2.045-.032*u*u) for u in (i/60 for i in range(-60,61))])
def tail(u):
    ok,p,n,_=skin.ray_cast((.987*u,-3,.603+.004*u*u),(0,1,0))
    if not ok:raise ValueError(u)
    return p+n*.002
line('Tail reveal',[tail(i/120) for i in range(-120,121)],.006)
def valance(u):
    ok,p,n,_=skin.ray_cast((.922*u,-3,.414-.033*u**4),(0,1,0))
    if not ok:raise ValueError(u)
    return p+n*.002
line('Valance split',[valance(i/120) for i in range(-120,121)],.0025)
sc.world=b.data.worlds.new('Softbox');sc.world.use_nodes=True
bg=sc.world.node_tree.nodes.get('Background');bg.inputs[0].default_value=(.24,.29,.37,1);bg.inputs[1].default_value=.56
def area(p,w,h,e):
    b.ops.object.light_add(type='AREA',location=p);o=b.context.object
    o.data.shape='RECTANGLE';o.data.size=w;o.data.size_y=h;o.data.energy=e
    o.rotation_euler=(V((0,0,.55))-o.location).to_track_quat('-Z','Y').to_euler()
area((-4,1,5),6,2,370);area((2,-4,4),5,1.3,380);area((4,3,3),4,1,150)
b.ops.object.camera_add();cam=b.context.object;sc.camera=cam
sc.render.engine='CYCLES';sc.cycles.samples=int(os.getenv('SAMPLES','16'));sc.cycles.use_denoising=False;sc.cycles.max_bounces=2;sc.cycles.use_adaptive_sampling=False
sc.render.resolution_x=1200;sc.render.resolution_y=850;sc.render.resolution_percentage=int(os.getenv('PCT','85'))
sc.render.film_transparent=True
views={'Three':((3.49,9.235,1.123),78),'Front':((0,6.733,2.594),53),'Rear':((-3.37,-9.57,2.42),76),'Top':((0,-7.09,9.505),60),'Profile':((9,0,1.1),58)}
def setcam(p,lens):
    cam.location=p;cam.data.lens=lens;cam.rotation_euler=(V((0,0,.679))-cam.location).to_track_quat('-Z','Y').to_euler()
setcam(*views['Three'])
b.ops.object.select_all(action='DESELECT');body.select_set(True);b.context.view_layer.objects.active=body
b.ops.wm.save_as_mainfile(filepath=str(out/'PO05.blend'),compress=True)
for name,params in views.items():
    if name in os.getenv('VIEWS',' '.join(views)):
        setcam(*params)
        sc.render.filepath=str(out/(name+'.png'));b.ops.render.render(write_still=True)
if 'Zebra' in os.getenv('VIEWS','Zebra'):
    guides.hide_render=True
    setcam(*views['Rear'])
    nodes=clay.node_tree.nodes
    link=clay.node_tree.links.new
    coord=nodes.new('ShaderNodeTexCoord')
    sep=nodes.new('ShaderNodeSeparateXYZ')
    link(coord.outputs['Reflection'],sep.inputs[0])
    value=sep.outputs['Z']
    for op,x in [('MULTIPLY',21),('SINE',0),('GREATER_THAN',0)]:
        node=nodes.new('ShaderNodeMath')
        node.operation=op
        node.inputs[1].default_value=x
        link(value,node.inputs[0])
        value=node.outputs[0]
    emit=nodes.new('ShaderNodeEmission')
    link(value,emit.inputs[0])
    link(emit.outputs[0],nodes.get('Material Output').inputs[0])
    sc.cycles.samples=6
    sc.render.filepath=str(out/'Zebra.png')
    b.ops.render.render(write_still=True)
