"""PO-16. Blender 4.3. Run with blender -b -P tools/coachwork/form.py.
A metre-scale, mirrored Catmull-Clark cage. Nose +Y. No runtime dependencies."""
import bpy as b
from math import pi,sin,cos,radians
from mathutils import Vector as V
from pathlib import Path
import os
b.ops.wm.read_factory_settings(use_empty=True)
sc=b.context.scene
out=Path(os.getenv('OUT',str(Path.home()/'PO16')))
out.mkdir(exist_ok=True,parents=True)
# Distance aft, half-beam, roof, roof rail, glass shoulder, channel,
# fender root, haunch apex, outer roll, belt, and longitudinal plan sweep.
stations=[
(-2.265, 0.838, 0.432, 0.43, 0.425, 0.401, 0.588, 0.748, 0.653, 0.35, 0.169),
(-2.233, 0.885, 0.562, 0.559, 0.543, 0.507, 0.763, 0.849, 0.734, 0.401, 0.175),
(-2.185, 0.923, 0.671, 0.664, 0.639, 0.584, 0.842, 0.924, 0.802, 0.455, 0.166),
(-2.08, 0.976, 0.828, 0.811, 0.772, 0.692, 0.842, 0.944, 0.842, 0.53, 0.16),
(-1.87, 1.006, 0.95, 0.931, 0.896, 0.818, 0.852, 0.954, 0.851, 0.609, 0.087),
(-1.58, 1.02, 0.982, 0.967, 0.939, 0.868, 0.919, 0.97, 0.9, 0.66, 0.01),
(-1.29, 1.006, 0.987, 0.974, 0.95, 0.905, 0.927, 0.958, 0.909, 0.68, 0),
(-1.09, 0.971, 0.988, 0.979, 0.958, 0.936, 0.951, 0.962, 0.918, 0.695, 0),
(-0.94, 0.952, 0.994, 0.986, 0.97, 0.957, 0.967, 0.971, 0.927, 0.703, 0),
(-0.81, 0.941, 1.032, 1.021, 0.999, 0.98, 0.977, 0.974, 0.933, 0.714, 0),
(-0.57, 0.934, 1.156, 1.135, 1.067, 0.993, 0.979, 0.977, 0.934, 0.719, 0),
(-0.332, 0.932, 1.253, 1.225, 1.158, 1.011, 0.98, 0.978, 0.937, 0.724, 0),
(-0.085, 0.934, 1.321, 1.288, 1.212, 1.025, 0.984, 0.982, 0.937, 0.727, 0),
(0.285, 0.949, 1.352, 1.314, 1.239, 1.034, 0.984, 0.982, 0.936, 0.733, 0),
(0.548, 0.969, 1.313, 1.297, 1.235, 1.035, 0.983, 0.982, 0.938, 0.734, 0),
(0.79, 0.997, 1.258, 1.236, 1.175, 1.014, 0.978, 0.981, 0.94, 0.728, 0),
(1.018, 1.042, 1.175, 1.156, 1.09, 0.975, 0.961, 0.99, 0.937, 0.716, 0),
(1.264, 1.087, 1.084, 1.061, 1.004, 0.95, 0.946, 1.003, 0.948, 0.706, 0),
(1.483, 1.096, 1.009, 1.0, 0.963, 0.952, 0.966, 0.982, 0.91, 0.668, -0.017),
(1.682, 1.082, 0.94, 0.934, 0.919, 0.921, 0.919, 0.919, 0.837, 0.606, -0.06),
(1.916, 1.05, 0.866, 0.857, 0.845, 0.823, 0.815, 0.801, 0.726, 0.551, -0.158),
(2.103, 0.993, 0.771, 0.769, 0.763, 0.751, 0.75, 0.737, 0.671, 0.488, -0.24),
(2.246, 0.983, 0.645, 0.643, 0.63, 0.607, 0.606, 0.573, 0.527, 0.412, -0.285),
(2.275, 0.984, 0.523, 0.524, 0.526, 0.52, 0.511, 0.501, 0.479, 0.36, -0.297)]
# Explicit transverse control points in mm, from roof to outer shoulder.
# Keep a continuous roll across the daylight opening and the rear arch.
# Rows follow stations 11 through 20. The sill, belt and centre are independent.
quarter_sections=[
    [(251,1263), (494,1241), (619,1193), (707,1032), (731,978), (781,977), (853,970), (899,936)],
    [(252,1331), (500,1307), (611,1234.6), (696,1025.4), (729,981.7), (785,981.7), (855,972.6), (901,937)],
    [(256,1359), (506,1334.7), (620,1253), (705,1038.2), (740,989.1), (796,982.8), (869,976.1), (920,936.2)],
    [(261,1328.2), (510,1316), (629,1227.1), (716,1051.7), (756,997.3), (811,980.8), (891,980.9), (949,937.5)],
    [(267,1267.6), (520,1244.3), (641,1159.1), (730,1047.1), (779,1004.3), (838,985.3), (920,983.8), (989,940.6)],
    [(273,1181.2), (526,1144.9), (650,1082.3), (741,1038.2), (803,1013.8), (865,995.3), (957,976.7), (1048,949.5)],
    [(274,1088.9), (522,1052.4), (651,1024.7), (746,1008.3), (813,1001.8), (884,998.2), (993,988.6), (1104,948.8)],
    [(260,1005.1), (495,982.5), (627,968.4), (728,961.7), (803,959.7), (878,958.6), (998,947), (1114,896.4)],
    [(243,925.7), (463,914.2), (593,904.8), (690,898.3), (768,893.7), (852,887), (980,860.7), (1086,798.6)],
    [(235,832.8), (431,825.6), (556,817.3), (658,807.1), (741,795.2), (835,782.9), (950,739.4), (1035,655.3)],
]
verts=[];faces=[]
for i,(y,w,c,r,g,v,h,a,k,z,s) in enumerate(stations):
    # Narrow glasshouse through the waist, rising shoulder behind B pillar.
    u=min(1,max(0,(i-8)/3),max(0,(19-i)/3))
    rail=[(0,c),(.22*w,c-.006*u),(.4*w,r),(.516*w,g),(.615*w,v),
          (.695*w,h),(.794*w,a),(.906*w,a*.81+k*.19),(.977*w,k),
          (w*1.006,z),(w*.997,.335),(.94*w,.221),(.74*w,.175),(.28*w,.17),(0,.17)]
    # Pull the hood channel inboard and concentrate the outer crown above the lamp.
    blend=min(1,max(0,(6-i)/3))
    for j,dx in ((3,-.033),(4,-.068),(5,-.058),(6,.001),(7,-.029)):
        rail[j]=(rail[j][0]+blend*dx,rail[j][1])
    # Relax the flat centre rail and continue the crown along the arch.
    if i<10:
        rail[1]=(rail[1][0],c+(r-c)*.31)
    # The belt reaches maximum beam over the arch. Fade the undercut before
    # the middle of the door, preserving the station heights on the upper skin.
    flare=(0,0,0,.1,.56,.95,1,.88,.68,.46,.22,.06,0)[i] if i<=12 else 0
    for j,dx,dz in ((7,.006,.001),(8,.013,-.015),(9,.027,.058),
                    (10,-.036,.075),(11,-.018,.005)):
        x0,z0=rail[j]
        rail[j]=(x0+flare*dx,z0+flare*dz)
    # Broader outside radius. Ease off before the optical bucket and A pillar.
    roll=(0,0,.08,.46,.9,1,.89,.44,.11,0)[i] if i<10 else 0
    for j,dx,dz in ((6,-.008,0),(7,-.012,-.016),(8,-.009,-.038),(9,.003,-.007)):
        x0,z0=rail[j]
        rail[j]=(x0+roll*dx,z0+roll*dz)
    # Fill the narrow trough inboard of each lamp. Keep the centre
    # and outer crown independent of the two rails defining the trough.
    if i<8:
        lift=(.008,.041,.076,.089,.068,.046,.028,.009)[i]
        for j,weight in ((3,.23),(4,1),(5,.32)):
            x0,z0=rail[j]
            rail[j]=(x0,z0+lift*weight)
    # Seat the forward corner of the side glass on the rising screen rail.
    if i in (9,10):
        rail[2:6]=[
            [(.456,1.026),(.562,1.012),(.641,.990),(.697,.976)],
            [(.483,1.142),(.604,1.114),(.687,1.031),(.720,.979)],
        ][i-9]
    # Draw the rocker under the door, with a longer return aft.
    if 5<=i<=18:
        tuck=(.04,.29,.68,.88,.99,1,1,1,.98,.88,.61,.31,.09,.01)[i-5]
        for j,dx,dz in ((9,.008,.038),(10,-.066,.074),(11,-.082,.034),
                        (12,-.054,.018),(13,0,.009),(14,0,.009)):
            x0,z0=rail[j]
            rail[j]=(x0+dx*tuck,z0+dz*tuck)
    # Sweep the waist in below the shoulder and recover volume ahead of
    # the rear well. Leave both the rocker and glasshouse rails attached.
    if 7<=i<=20:
        waist=(.04,.25,.55,.87,1,.96,.67,.25,.03,0,0,0,0,0)[i-7]
        hip=(0,0,0,0,0,0,.02,.13,.36,.69,.99,1,.64,.18)[i-7]
        for j,pinch,flare_out,rise in ((7,.002,.014,.004),(8,.012,.038,.016),
                                      (9,.048,.054,.066),(10,.018,.006,.008)):
            x0,z0=rail[j]
            rail[j]=(x0-pinch*waist+flare_out*hip,z0+rise*hip)
    if 14<=i<=22:
        blend=(.06,.30,.65,.94,1,.86,.63,.36,.12)[i-14]
        x0,z0=rail[9]
        rail[9]=(x0+.017*blend,z0-.019*blend)
        if i>20:
            for j,dx,dz in ((4,0,.012),(5,0,.009),(6,-.012,-.023),
                            (7,-.014,-.032),(8,.005,-.039)):
                x0,z0=rail[j]
                rail[j]=(x0+blend*dx,z0+blend*dz)
    # Flatten the middle of the front lip, carrying its turn closer to the corners.
    lip=max(0,1-i/4)
    for j,dx,dz in [(10,-.012,-.028),(11,-.008,-.022),(12,.039,-.003)]:
        rail[j]=(rail[j][0]+lip*dx,rail[j][1]+lip*dz)
    # Shift the outer glass rail outboard in the cabin.
    rail=[(x+w*u*dx,zz) for (x,zz),dx in zip(rail,[0,.05,.134,.137,.131,.083,.042,.011,0,0,0,0,0,0,0])]
    for j,(x,zz) in enumerate(rail):
        if 11<=i<=20 and 1<=j<=8:
            x_mm,z_mm=quarter_sections[i-11][j-1]
            x,zz=x_mm*.001,z_mm*.001
        else:
            zz+=.047*min(1,max(0,(zz-.965)/.31))
            zz-=.07*max(0,zz-.91)*max(0,1-(x/w)**4)
        depth=y+s*(x/w)**(2.15 if y>0 else 2.6)
        # Stretch the last part of the bonnet into a ramp, fading to zero
        # before the headlamp. Leave the undertray and inlet walls alone.
        if i<5 and j<6:
            weight=(1,1,.96,.84,.46,.11)[j]
            depth+=weight*(-.016,.015,.022,.023,.004)[i]
            zz-=weight*(0,.024,.023,.021,0)[i]
        if i==len(stations)-1 and j>=9:
            break
        if i in (19,20,21) and j>=10:
            # Keep hidden sill stations in increasing depth order under the deck.
            depth=(1.60,1.73,1.842)[i-19]
            if i==21:
                x=(1.018,.985,.826,.375,0)[j-10]
                zz=(.328,.223,.177,.17,.17)[j-10]
        if i==len(stations)-2 and j>=9:
            x,depth,zz=[(1.014,1.954,.464),(1.009,1.949,.347),(.979,1.938,.256),
                        (.925,1.926,.191),(.79,1.923,.174),(0,1.924,.17)][j-9]
        verts.append((x,-depth,zz))
    if i:
        for j in range(8 if i==len(stations)-1 else 14):
            p=(i-1)*15+j
            faces.append((p,p+15,p+16,p+1))
# End closures from crown to undertray.
for row in [0,len(stations)-1]:
    start=row*15
    if row:
        # Carry the deck rails around the bumper. Reduce density under the floor.
        edge=start-15+9
        prev=list(range(start,start+9))+[edge]
        faces.append((start+8,edge,edge-1))
        for step,(depth,z,width,sweep) in enumerate([
            (2.298,.415,1.026,.281),(2.306,.315,1.016,.292),
            (2.215,.195,.952,.251),(2.077,.17,.818,.121)],1):
            ring=[]
            for j in range(9):
                t=verts[start+j][0]/stations[row][1]
                ring.append(len(verts))
                # The bumper rolls into the floor on these same shell faces.
                rise=(.003,.012,.023,.016)[step-1]*t**4
                verts.append((width*t,-depth+sweep*t**2.15,z+rise))
            ring.append(edge+step)
            for j in range(9):
                faces.append((ring[j],ring[j+1],prev[j+1],prev[j]))
            prev=ring
        for j in range(9):
            faces.append((prev[j],edge+5,prev[j+1]))
        continue
    # Bridge the nose and sill with three intermediate horizontal rings.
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
            point.y+=.016*(1-j/9)*sin(step*pi/4)
            point.y+=.032*(1-(j/9)**2)*(step/4)**3
            ring.append(len(verts))
            verts.append(tuple(point))
        ring.append(start+9)
        def bridge(ids):
            face=tuple(dict.fromkeys(ids))
            faces.append(face)
        for j in range(9):
            bridge([upper[j],upper[j+1],ring[j+1],ring[j]])
        upper=ring
    for j in range(9):
        bridge([upper[j],upper[j+1],lower[round((j+1)/9*5)],lower[round(j/9*5)]])
# Turn the quarter into the bumper after the module well. Apply the
# same continuous taper across the closure rings and the deck edges.
for idx,(x,y,z) in enumerate(verts):
    t=min(1,max(0,(-y-1.46)/.64))
    tuck=t*t*(3-2*t)
    x*=1+tuck*(.022-.12*max(0,.49-z))
    z-=.042*tuck*min(1,max(0,(z-.27)/.36))
    if y < -1.4:
        # Fair the high-curvature bumper corners on a common oval.
        r=((x/1.216)**2+((-y-1.4)/.91)**2)**.5
        factor=1-tuck*(1-(1+r**15)**(-1/15))
        x*=factor
        y=-1.4+(y+1.4)*factor
    verts[idx]=(x,y-.055*tuck*(1-x*x),z+.058*tuck*max(0,1-z/.49))
d=b.data.meshes.new('Shoulder rails');d.from_pydata(verts,[],faces);d.update()
body=b.data.objects.new('pipilazio ordinata  |  PO-16',d);sc.collection.objects.link(body)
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
# The side ducts rise continuously around the optical buckets.
outline=[(0,.406),(.327,.41),(.398,.418),(.424,.46),(.447,.536),
         (.486,.562),(.567,.607),(.581,.696),(.598,.768),(.648,.825),
         (.727,.846),(.808,.829),(.865,.766),(.884,.674),(.876,.457),
         (.86,.339),(.825,.272),(.751,.218),(.574,.194),(0,.19)]
outline+= [(-x,z) for x,z in outline[-2:0:-1]]
for _ in range(3):
    outline=[(x*(1-t)+xx*t,z*(1-t)+zz*t)
             for (x,z),(xx,zz) in zip(outline,outline[1:]+outline[:1]) for t in [.25,.75]]
n=len(outline)
points=[(x,y,z) for y in [1.927,2.5] for x,z in outline]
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
# Bolt-in dividers. The distance to the throat increases toward the centre.
ducts=b.data.collections.new('Inlet vanes')
sc.collection.children.link(ducts)
lamps=b.data.collections.new('Optical study | hide for clay')
sc.collection.children.link(lamps)
def solid(name,pts,faces,mat,bevel=0,group=ducts):
    data=b.data.meshes.new(name)
    data.from_pydata(pts,[],faces)
    data.update()
    import bmesh
    bm=bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:])
    bm.to_mesh(data)
    bm.free()
    data.materials.append(mat)
    obj=b.data.objects.new(name,data)
    group.objects.link(obj)
    if bevel:
        mod=obj.modifiers.new('Edge radius','BEVEL')
        mod.width=bevel
        mod.segments=4
        mod.harden_normals=True
        obj.modifiers.new('Weighted shading','WEIGHTED_NORMAL')
    return obj

def loft(name,rings,mat,radius=0,group=ducts):
    n=len(rings[0])
    end=(len(rings)-1)*n
    faces=[list(range(n)),list(range(end,end+n))]
    for i in range(0,end,n):
        for j in range(n):
            a=i+j
            k=i+(j+1)%n
            faces.append((a,k,k+n,a+n))
    return solid(name,[p for ring in rings for p in ring],faces,mat,radius,group)

# Sweep one continuous undertray lip. The last two sections return into the corners.
lip_profile=[
    (0,2.292,.167),(.22,2.287,.167),(.44,2.273,.167),
    (.57,2.254,.168),(.66,2.232,.171),(.735,2.205,.178),
    (.786,2.17,.19),(.816,2.133,.208),(.835,2.106,.226),
    (.842,2.077,.242),(.843,2.042,.25)]
lip_rings=[]
for x,y,z in [(-x,y,z) for x,y,z in lip_profile[:0:-1]]+lip_profile:
    lip_rings.append([(x,y+dy,z+dz) for dy,dz in
                      [(-.164,.002),(-.009,0),(0,.006),(-.004,.014),
                       (-.026,.019),(-.164,.019)]])
splitter=loft('Front undertray',lip_rings,inner,.003)

for side in (-1,1):
    sections=[]
    for x,y,z,t in [(.409,2.17,.406,.032),(.49,2.174,.431,.054),
                    (.634,2.157,.459,.07),(.747,2.131,.469,.073),
                    (.833,2.078,.465,.073),(.892,2.036,.464,.061)]:
        sections.append([(x*side,depth,height) for depth,height in
                         [(1.93,z-t),(y-.027,z-t),(y,z-.007),(y-.004,z+.009),
                          (y-.051,z+.027),(1.93,z+.036)]])
    loft('Inlet wing',sections,clay,.009)
    for x,top,bottom,y in [(.267,.42,.181,2.239),(.447,.448,.186,2.156)]:
        ring=[(x*side,1.925,top),(x*side,y-.039,top),
              ((x+.024)*side,y,bottom),((x+.024)*side,1.925,bottom)]
        loft('Duct fence',[[(a+u,b,c) for a,b,c in ring] for u in [-.008,.008]],inner,.004)
# Taper the optical housings with the swept fenders, keeping the hood clear.
rim=material('Graphite rim',(.038,.05,.068))
lens=material('Smoked optical cover',(.006,.012,.022))
lens.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value=.18
light=material('Study light',(.38,.65,1))
led=light.node_tree.nodes.get('Principled BSDF')
led.inputs['Emission Color'].default_value=(.40,.70,1,1)
led.inputs['Emission Strength'].default_value=2.2
for side in (-1,1):
    def optic(name,x,y,z,size):
        def pos(u,v,d):
            return (side*(x+u),y+d-.375*u-.137*v,z+v)
        def circles(profile):
            return [[pos(size*r*cos(i*pi/40),size*r*sin(i*pi/40),size*d)
                     for i in range(80)] for r,d in profile]
        shell=loft(name,circles([(1,-.67),(1,-.094),(.976,-.025),(.94,0),
                                 (.915,-.009),(.892,-.055),(.886,-.108)]),rim,0,lamps)
        for f in shell.data.polygons:
            f.use_smooth=len(f.vertices)==4
        cover=loft(name+' lens',circles([(.885,-.107),(.869,-.069),(.73,-.055),
                         (.50,-.03),(.27,-.02),(.09,-.019)]),lens if size>.1 else light,0,lamps)
        for f in cover.data.polygons:
            f.use_smooth=len(f.vertices)==4
        if size>.1:
            strip=[]
            for j in range(-18,19):
                t=j/18
                strip.append([pos(.092*t,.002*t+.005*t*t+dz,-.002-.006*t*t+d)
                              for dz,d in [(-.003,-.004),(-.003,.001),(.003,.001),(.003,-.004)]])
            loft('Daylight strip',strip,light,.001,lamps)
    # Recessed secondary light bezel, swept with the cross-vane.
    bezel=[]
    for j in range(64):
        angle=j*2*pi/64
        bezel.append([((.72+radius*cos(angle))*side,
                       2.141+depth-.375*radius*cos(angle)-.137*radius*sin(angle),
                       .416+radius*sin(angle))
                      for radius,depth in ((.034,-.021),(.041,-.019),(.042,-.006),
                                           (.039,-.002),(.034,-.003))])
    # Join both loops without overlapping end caps.
    frames=bezel
    faces=[(5*j+i,5*j+(i+1)%5,5*((j+1)%64)+(i+1)%5,5*((j+1)%64)+i)
           for i in range(5) for j in range(64)]
    trim=solid('Auxiliary bezel',[p for ring in frames for p in ring],faces,rim,0,lamps)
    for f in trim.data.polygons:
        f.use_smooth=True
    optic('Main projector',.726,2.087,.691,.124)
    optic('Auxiliary projector',.72,2.141,.416,.035)
    for i in range(21):
        x=.502+i*.016
        top=min(.68,.528+(x-.502)*.92)
        rings=[[(side*(x+dx),y,z) for dx,y in [(-.003,1.93),(.003,1.93),
                    (.003,2.049-.35*(x-.502)),(-.003,2.049-.35*(x-.502))]]
               for z in [.491,top]]
        loft('Cooling vane',rings,inner,.001,lamps)

# Removable styling bucks. Project each patch down to the evaluated skin.
guides=b.data.collections.new('Surface guides | hide to inspect clay')
sc.collection.children.link(guides)
glass=material('Glazing study',(.085,.136,.185))
seam=material('Panel guide',(.03,.042,.058))
skin=body.evaluated_get(b.context.evaluated_depsgraph_get())
# Project the pocket and panel on the uninterrupted deck before cutting it.
deck=b.data.collections.new('Rear deck')
sc.collection.children.link(deck)
def vent_limits(x):
    u=abs(x)/.577
    start=1.471-.112*u*u
    end=1.566+.477*(1-u**2.5)**.53-.088*u*u
    return start,end

def deck_z(x,d):
    ok,p,_,_=skin.ray_cast((x,-d,2),(0,0,-1))
    if not ok:raise ValueError((x,d))
    return p.z

# Closed cutter with a curved floor 23 mm below the outer skin.
sections=[]
for i in range(-44,45):
    x=.577*sin(i*pi/88)
    start,end=vent_limits(x)
    floor=[]
    for j in range(17):
        d=start+(end-start)*j/16
        floor.append((x,-d,deck_z(x,d)-.023))
    sections.append(floor+[(x,-end,1.24),(x,-start,1.24)])
pocket_mesh=loft('Deck recess',sections,inner,0,cutters)
pocket_mesh.hide_render=True
pocket_mesh.hide_set(True)
pocket_mesh.display_type='WIRE'

# One pressed panel. Run the enamel uninterrupted between actual open
# slots and around their ends. The narrow perimeter gap exposes the pocket.
def grille_panel():
    pts=[]
    quads=[]
    border=set()
    def position(x,d):
        pts.append((x,-d,deck_z(x,d)-.0008))
        return len(pts)-1
    def column(x,first,last,full=True):
        front,rear=vent_limits(x*.577/.574)
        rows=[front+.003,first]
        if full:
            rows.extend(first+(last-first)*i/24 for i in range(1,24))
        rows.extend((last,rear-.003))
        if not all(a<b for a,b in zip(rows,rows[1:])):
            raise ValueError(('Bad slot at',x))
        return [position(x,d) for d in rows]
    def join(left,right,slot=False):
        for i in ((0,-2) if slot else range(len(left)-1)):
            face=(left[i],right[i],right[i+1],left[i+1])
            quads.append(face)
            for a,b in zip(face,face[1:]+face[:1]):
                if (b,a) in border:
                    border.remove((b,a))
                else:
                    border.add((a,b))

    def side(x):
        front,rear=vent_limits(x*.577/.574)
        return column(x,front+.014,rear-.014)

    prev=side(-.574)
    radius=.0043
    for i in range(46):
        centre=(i-22.5)*.025
        front=vent_limits(abs(centre)-radius)[0]+.016
        rear=vent_limits((abs(centre)+radius)*.577/.574)[1]-.016
        for k in range(7):
            angle=k*pi/6
            x=centre-radius*cos(angle)
            cap=radius*sin(angle)
            row=column(x,front-cap,rear+cap,k in (0,6))
            join(prev,row,k>0)
            prev=row
    join(prev,side(.574))

    # Close the 6 mm return around every opening and the perimeter.
    n=len(pts)
    pts.extend((x,y,z-.006) for x,y,z in pts[:])
    count=len(quads)
    faces=quads+[tuple(k+n for k in reversed(q)) for q in quads]
    faces.extend((a,a+n,b+n,b) for a,b in sorted(border))
    panel=solid('Slotted deck',pts,faces,clay,0,deck)
    panel.data.materials.append(inner)
    for f in panel.data.polygons:
        f.use_smooth=f.index<count
        f.material_index=0 if f.use_smooth else 1
    return panel

panel=grille_panel()
# Preserve uncut deck normals on the paint around the boolean lip.
donor=body.copy()
donor.name='Deck shading source'
cutters.objects.link(donor)
donor.hide_render=True
donor.hide_set(True)
donor.display_type='WIRE'
mod=body.modifiers.new('Deck pocket','BOOLEAN')
mod.operation='DIFFERENCE'
mod.solver='FAST'
mod.object=pocket_mesh
mod.material_mode='TRANSFER'
# Collapse coincident cut edges before transferring normals. The fast
# inlet boolean can otherwise leave a zero-area triangle at the nose.
cleanup=body.modifiers.new('Cut cleanup','WELD')
cleanup.mode='CONNECTED'
cleanup.merge_threshold=.000001
# The surfaces on both sides of each gap share the uncut deck normals.
for target,name,limit in ((body,'Deck normals',.001),(panel,'Panel normals',.002)):
    normals=target.modifiers.new(name,'DATA_TRANSFER')
    normals.object=donor
    normals.use_loop_data=True
    normals.data_types_loops={'CUSTOM_NORMAL'}
    normals.loop_mapping='POLYINTERP_NEAREST'
    normals.use_max_distance=True
    normals.max_distance=limit
b.context.view_layer.update()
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
def patch(name,fn,seal=.004):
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
    line(name+' seal',rim,seal)
def screen(u,v):
    width=.569+.153*v-.081*(1-v)**6-.042*v**9
    # Keep the cowl corners on datum. Let the screen wrap farther
    # over the side rail and carry more of the tint up to the header.
    width+=.0064*(1-v**6)+.005*(1-v)**3
    return u*width,(.071+.046*u**2+.064*u**8)*(1-v)+(1.148-.187*u*u-.05*u**8)*v
def backlight(u,v):
    # Cubic sides sweep from the shallow roof arc to a near-vertical
    # tangent at the deck. The sill bows towards the grille at centre.
    a=1-v
    width=.443*a**3+3*.579*a*a*v+3*.590*a*v*v+.590*v**3
    edge=.860*a**3+3*.901*a*a*v+3*.984*a*v*v+1.174*v**3
    mid=.824+.454*v
    return u*width,-(mid+(edge-mid)*u*u-.029*a**3*u*u*(1-u*u))
patch('Windscreen',screen)
patch('Backlight',backlight,.0018)
# Meet both shut lines at the same projected points on the leading edge.
def hood_edge(t):
    return .638-.205*t+.014*t*(1-t),.972+1.187*t

for side in (-1,1):
    def quarter(u,v):
        # Paired cubics in plan. The sill rolls out into the hip, while the
        # upper edge leaves the roof on one tangent, tapering into the pillar.
        t=(u+1)/2
        a=1-t
        def curve(p,q,r,s):
            return a**3*p+3*a*a*t*q+3*a*t*t*r+t**3*s
        top=curve(.708,.569,.599,.742)
        sill=curve(.732,.802,.823,.765)
        x=top+(sill-top)*v
        y=curve(.681,.047,-.707,-.994)+v*curve(.025,.035,.011,.027)
        return side*x,y
    patch('Side daylight',quarter,.0018)
    # Continue the roof cuts to the glass, then pick them up between the
    # lower glass corners and the shoulders of the slotted panel.
    def roof_line(t):
        x=.488-.045*t+.022*t*(1-t)
        return on_skin(side*x,.181-1.041*t)
    def deck_line(t):
        x=.590-.013*t
        d=1.174+(vent_limits(.577)[0]-1.174)*t
        return on_skin(side*x,-d)
    line('Roof joint',[roof_line(i/80) for i in range(81)],.0011)
    line('Deck joint',[deck_line(i/24) for i in range(25)],.0013)
    shut=[on_skin(side*x,y) for x,y in (hood_edge(i/100) for i in range(101))]
    start_z=shut[-1].z
    for j in range(1,41):
        ok,p,n,_=skin.ray_cast((side*(.433-.045*j/40),3,start_z-(start_z-.445)*j/40),(0,-1,0))
        if not ok:raise ValueError(j)
        shut.append(p+n*.002)
    line('Bonnet shut',shut)
edge_x,edge_y=hood_edge(.9)
line('Nose shut',[on_skin(edge_x*u,edge_y+.078*(1-u*u))
                  for u in (i/60 for i in range(-60,61))])
# Sweep the light and its gasket along the rounded rear edge.
def strip(name,mat,width,offset):
    d=b.data.curves.new(name,'CURVE')
    d.dimensions='3D'
    d.bevel_depth=width
    d.bevel_resolution=4
    spline=d.splines.new('POLY')
    spline.points.add(320)
    for i,v in enumerate(spline.points):
        u=(i-160)/160
        ok,p,n,_=skin.ray_cast((.994*u,-3,.572+.047*u**2),(0,1,0))
        if not ok:raise ValueError(u)
        v.co=(*(p+n*offset),1)
        v.radius=min(1,(160-abs(i-160))/5)
    d.materials.append(mat)
    deck.objects.link(b.data.objects.new(name,d))
ruby=material('Rear light',(.48,.013,.006))
node=ruby.node_tree.nodes.get('Principled BSDF')
node.inputs['Emission Color'].default_value=(1,.112,.046,1)
node.inputs['Emission Strength'].default_value=3.7
strip('Light seal',lens,.009,0)
strip('Tail ribbon',ruby,.0029,.009)
# The joint follows the integrated return. Only the shut line is separate.
def lower_joint(t):
    x=.984*t
    z=.416+.011*t*t-.033*t**8
    ok,p,n,_=skin.ray_cast((x,-3,z),(0,1,0))
    if not ok:raise ValueError(t)
    return p+n*.0008
line('Valance split',[lower_joint(i/180) for i in range(-180,181)],.0022)

# Conform a small silver wordmark to the panel just above the tail lamp.
typeface=b.data.curves.new('pipilazio ordinata','FONT')
typeface.body='pipilazio ordinata'
typeface.align_x='CENTER'
typeface.align_y='CENTER'
typeface.space_character=1.24
typeface.extrude=.016
typeface.resolution_u=5
badge=b.data.objects.new('Rear script',typeface)
deck.objects.link(badge)
b.context.view_layer.update()
scale=.324/badge.dimensions.x
letters=b.data.meshes.new_from_object(badge.evaluated_get(b.context.evaluated_depsgraph_get()))
b.data.objects.remove(badge,do_unlink=True)
for v in letters.vertices:
    x,h,d=v.co*scale
    ok,p,n,_=skin.ray_cast((x,-3,.634+h*.72),(0,1,0))
    if not ok:raise ValueError(x)
    v.co=p+n*(.002+d)
letters.update()
# Font extrusion duplicates vertices along cap boundaries.
import bmesh
glyphs=bmesh.new()
glyphs.from_mesh(letters)
bmesh.ops.remove_doubles(glyphs,verts=glyphs.verts[:],dist=.00001)
glyphs.to_mesh(letters)
glyphs.free()
silver=material('Brushed silver',(.68,.72,.74))
silver.node_tree.nodes.get('Principled BSDF').inputs['Metallic'].default_value=.58
letters.materials.append(silver)
deck.objects.link(b.data.objects.new('pipilazio ordinata | badge',letters))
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
lamps.hide_render=True
lamps.hide_viewport=True
b.ops.wm.save_as_mainfile(filepath=str(out/'PO16.blend'),compress=True)
for name,params in views.items():
    lamps.hide_render=True
    if name in os.getenv('VIEWS',' '.join(views)):
        setcam(*params)
        sc.render.filepath=str(out/(name+'.png'));b.ops.render.render(write_still=True)
if 'Zebra' in os.getenv('VIEWS','Zebra'):
    lamps.hide_render=True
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

# Evaluate highlights without baking a finish into the saved clay model.
if 'Paint' in os.getenv('VIEWS','Paint'):
    lamps.hide_render=False
    lamps.hide_viewport=False
    guides.hide_render=False
    output=clay.node_tree.nodes.get('Material Output')
    shader=clay.node_tree.nodes.get('Principled BSDF')
    clay.node_tree.links.new(shader.outputs[0],output.inputs[0])
    shader.inputs['Base Color'].default_value=(.046,.088,.155,1)
    shader.inputs['Metallic'].default_value=.69
    shader.inputs['Roughness'].default_value=.28
    shader.inputs['Coat Weight'].default_value=.52
    shader.inputs['Coat Roughness'].default_value=.19
    pane=glass.node_tree.nodes.get('Principled BSDF')
    pane.inputs['Base Color'].default_value=(.009,.019,.036,1)
    pane.inputs['Roughness'].default_value=.24
    inner.node_tree.nodes.get('Principled BSDF').inputs[0].default_value=(.008,.012,.019,1)
    # Soft reflections trace the two channels without blowing out the screen.
    for lamp in (o for o in sc.objects if o.type=='LIGHT'):
        lamp.data.energy*=.46
    area((1,0,6),8,3,185)
    area((-4,-3,2),6,.6,160)
    sc.cycles.samples=int(os.getenv('SAMPLES','16'))
    splitter.data.materials[0]=rim
    # Dedicated side inspections share the same studio and strip reflection.
    paint_views=('Three','Front','Detail','Shoulder','Haunch','Plan','Flank','Deck','Tail','Quarter','Roof')
    requested=os.getenv('PAINT_VIEWS',' '.join(paint_views)).split()
    for view in paint_views:
        if view=='Haunch':
            area((4,-2,1.65),.5,5,100)
        if view=='Plan':
            cam.data.type='ORTHO'
            cam.data.ortho_scale=4.96
            cam.location=(0,0,9)
            cam.rotation_euler=(0,0,pi/2)
        elif view=='Flank':
            cam.data.type='PERSP'
            cam.location=(6.45,3.25,1.62)
            cam.rotation_euler=(V((.32,0,.71))-cam.location).to_track_quat('-Z','Y').to_euler()
            cam.data.lens=46
        elif view=='Quarter':
            # Lower sightline to inspect the sweep from C-pillar to bumper.
            cam.data.type='PERSP'
            setcam((-2.54,-5.91,2.14),51)
            cam.data.shift_x=.08
            cam.data.shift_y=-.076
        elif view=='Roof':
            cam.data.shift_x=0
            # Elevated rear view for comparing the opening with the concept.
            cam.data.type='PERSP'
            cam.location=(0,-5.9169,9.06)
            cam.rotation_euler=(V((0,0,.679))-cam.location).to_track_quat('-Z','Y').to_euler()
            cam.data.lens=108
            cam.data.shift_y=-.337
        elif view=='Deck':
            cam.location=(-1.12,-4.59,2.54)
            cam.rotation_euler=(V((0,-1.59,.82))-cam.location).to_track_quat('-Z','Y').to_euler()
            cam.data.lens=51
        elif view=='Tail':
            setcam((0,-6.7,1.96),63)
        elif view=='Haunch':
            setcam((-3.55,-8.55,3.36),71)
        elif view=='Shoulder':
            # Grazing light to read the crown over the wheel arch.
            area((3.7,0,1.85),.32,6,98)
            cam.location=(4.58,3.9,1.72)
            cam.rotation_euler=(V((.56,1.02,.76))-cam.location).to_track_quat('-Z','Y').to_euler()
            cam.data.lens=68
        elif view=='Detail':
            cam.location=(2.25,4.44,1.33)
            cam.rotation_euler=(V((.598,2.07,.61))-cam.location).to_track_quat('-Z','Y').to_euler()
            cam.data.lens=85
        else:
            setcam(*views[view])
        if view not in requested:
            continue
        sc.render.filepath=str(out/('Paint'+view+'.png'))
        b.ops.render.render(write_still=True)
