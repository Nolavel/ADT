# rough volumes of the first place: the lane of 27 m between cty_021 and cty_020. X along the lane, Y from one tower to the other.
#   blender -b -P tools/street_kit/sketch_feet.py -- v=street|lane|up|over out=x.png s=32   (docs/tower_feet_plan.md)
import os,sys,random,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); import kit; from kit import *
arg=dict(a.split('=') for a in sys.argv[sys.argv.index('--')+1:]); PI=math.pi; begin((.10,.15,.17),.55); k=Kit(); k.street_power=700; r=random.Random(5); I=Matrix.Identity(4)
g=Part('ground'); g.box(-40,0,-.5,70,27,0,k.paving); g.box(-40,7.7,-.02,70,8.0,.03,k.pale); g.box(-40,16.2,-.10,70,16.9,.02,k.water); g.done()
def tower(y0,y1,face):
    t=Part('tower'); t.box(-38,y0,-1,66,y1,120,k.heavy); s=1 if face>0 else -1; y=y1 if face>0 else y0; am=glow('amber%d'%face,(1,.42,.1),3.0,uneven=0); t.box(-38,min(y,y+.25*s),12.2,66,max(y,y+.25*s),12.8,am)
    q=place(0,y,0,0 if face>0 else PI)
    for f in range(24):
        for i in range(24):
            x=-36+i*4.2; z=15+f*3.6; t.box(x,min(y,y+.12*s),z,x+2.0,max(y,y+.12*s),z+1.7,k.warm if r.random()<.16 else k.dark)
    for x in (-20,2,24,46): t.box(x,min(y,y+.9*s),-1,x+1.6,max(y,y+.9*s),120,k.wall[2])
    t.done()
tower(-30,0,1); tower(27,57,-1)
def row(x,y,yaw,n,fl,deep,seed,**h):
    k.house(place(x,y,0,yaw),n,3.2,fl,deep,seed,lit=.5,pods=.38,cages=.35,**h)
C=lambda *n:tuple(('counter',a) if a else ('shut',None) for a in n)
for i,(x,n,fl) in enumerate(((-24,4,3),(-10.8,3,2),(-.8,4,3),(12.4,3,2),(22.4,4,3))): row(x,7.2,0,n,fl,6.6,20+i,arcade=1.0,ground=3.4,shops=(('door',None),('shut',None)),name='a%d'%i,room=.8)
for i,(x,n,fl) in enumerate(((-12,3,1),(-1.6,3,2),(11.4,4,1),(24.6,3,2))): row(x,15.4,0,n,fl,5.6,40+i,arcade=1.6,ground=3.5,shops=C(('WIRE',None),('SCRAP','PARTS'),(None,'MOTORS'),('GLASS',None))[i] if False else C(*(('WIRE',None),('SCRAP','PARTS'),(None,'MOTORS'),('GLASS',None))[i]),name='m%d'%i,back=True,room=1.2)
for i,(x,n,fl) in enumerate(((-8,4,4),(5.2,3,2),(15.2,4,4),(28.4,4,3))): row(x,20.4,PI,n,fl,6.3,60+i,arcade=2.4,ground=4.0,shops=C(*(('BROTH',None),('BATTERIES',),(None,'TEA'),('BOLTS',None))[i]),canopy='SORTING' if i==0 else None,name='b%d'%i,room=1.4)
p=Part('life')
for x in (-6,8,20): # bridges from roof to roof, wires, what has come down
    p.box(x,7.2,9.4,x+1.3,20.4,9.6,k.rust); p.rail([(x,7.2,9.6),(x,20.4,9.6)],k.rust); p.rail([(x+1.3,7.2,9.6),(x+1.3,20.4,9.6)],k.rust)
for _ in range(16): x=r.uniform(-20,34); p.wire((x,7.4,r.uniform(6,11)),(x+r.uniform(-4,4),20.2,r.uniform(6,12)),k.dark,.9,.02)
for x in (-14,1,16,30): p.tube([(x,.4,40),(x,1.6,16),(x,3.0,11)],.45,k.pipe[1],None,10,3.0,k.iron); p.tube([(x+5,26.6,44),(x+5,25.4,18),(x+5,24,13)],.38,k.pipe[0],None,10,3.0,k.iron)
for x,y in ((3,19.4),(9.5,16.9),(21,19.2),(-3,16.9),(14,9.2),(27,17.1)): k.clutter(p,x,y,I,r,7,1.1)
k.sign(p,6.0,6.0,5.0,place(0,15.4),'SCRAP',k.sign_red,1.1,.95); p.done()
for i,(x,y,a) in enumerate(((0,17.8,0),(4.5,18.6,PI),(9,18.0,0),(12,17.5,PI),(17,18.8,0),(22,18.2,PI),(2,8.8,0),(9,8.6,PI),(-4,18.2,0),(28,18.4,PI))): person('walk',i*3+1,x,y,0,a)
light('AREA',(-30,13,34),(8,14,0),9000,(.66,.82,.92),16); light('AREA',(56,14,40),(8,14,0),8000,(.55,.75,.85),18)
for x in (-8,2,12,22): light('POINT',(x,18,5.2),(0,0,0),190,(1,.66,.34),.4); light('POINT',(x+4,8.7,4.2),(0,0,0),110,(1,.6,.3),.3)
V=dict(street=((-9.5,17.9,1.7),(16,18.6,4.6),22),lane=((-11,8.55,1.7),(14,8.9,4.4),20),up=((-5.5,18.6,1.6),(3.5,10.5,15.5),17),over=((-26,30.5,33),(12,13,3),24))
cam,look,lens=V[arg['v']]; 
if arg['v']=='over':
    for o in list(bpy.context.scene.objects):
        if o.name.startswith('tower') and max((o.matrix_world@Vector(c)).y for c in o.bound_box)>50: bpy.data.objects.remove(o)
shoot(arg['out'],cam,look,lens,(1280,720),int(arg.get('s',40)),fog=(.10,.15,.165),near=20,far=95,thick=.8,paint_size=4,exposure=.8,bloom=.45)
